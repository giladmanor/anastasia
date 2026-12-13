#!/usr/bin/env python3
"""Make a small SoundFont (SF2) that keeps only some presets of a large one.

The music lab uses a small number of General MIDI instruments. A full GM
SoundFont is too large for the repository. This script reads a source SF2
file, keeps the presets in the list, and writes a new SF2 file. It keeps the
instruments and the samples that the kept presets use (and the linked samples
of stereo pairs). It removes all other data.

The script uses the Python standard library only.

Usage:
  python3 -I tools/music/subset_sf2.py [--mono] [--max-rate HZ] \
      SOURCE.sf2 OUT.sf2 BANK:PROGRAM ...

Options:
  --mono         Keep only the left sample of each stereo pair, and play it
                 in the center. This removes about half of the stereo data.
  --max-rate HZ  Halve the sample rate of each sample that has a higher rate
                 than HZ (a simple low-pass filter, then each second point).

BANK and PROGRAM are 0-based, as in the SF2 file. The GM drum kits are in
bank 128. Example: 0:0 (Acoustic Grand Piano), 128:0 (Standard drum kit).
"""

import array
import struct
import sys

PHDR = struct.Struct("<20sHHHIII")
BAG = struct.Struct("<HH")
MOD = struct.Struct("<HHhHH")
GEN = struct.Struct("<HH")
INST = struct.Struct("<20sH")
SHDR = struct.Struct("<20sIIIIIBbHH")

GEN_PAN = 17
GEN_INSTRUMENT = 41
GEN_SAMPLE_ID = 53
# The SF2 specification asks for 46 zero sample points after each sample.
SAMPLE_PAD = 46


def read_chunks(data, start, end):
    """Return a list of (id, offset, size) for the chunks in data[start:end]."""
    chunks = []
    pos = start
    while pos + 8 <= end:
        cid, size = struct.unpack_from("<4sI", data, pos)
        chunks.append((cid, pos + 8, size))
        pos += 8 + size + (size & 1)
    return chunks


def parse(data):
    """Return the INFO bytes, the sample bytes, and the pdta records."""
    riff, _size, form = struct.unpack_from("<4sI4s", data, 0)
    if riff != b"RIFF" or form != b"sfbk":
        raise SystemExit("not a SoundFont 2 file")
    info = smpl = None
    pdta = {}
    for cid, off, size in read_chunks(data, 12, len(data)):
        if cid != b"LIST":
            continue
        kind = data[off:off + 4]
        subs = read_chunks(data, off + 4, off + size)
        if kind == b"INFO":
            info = data[off - 8:off + size]
        elif kind == b"sdta":
            for sid, soff, ssize in subs:
                if sid == b"smpl":
                    smpl = data[soff:soff + ssize]
        elif kind == b"pdta":
            for sid, soff, ssize in subs:
                pdta[sid.decode()] = data[soff:soff + ssize]
    if info is None or smpl is None or len(pdta) < 9:
        raise SystemExit("the SoundFont has missing chunks")

    def records(name, st):
        raw = pdta[name]
        return [st.unpack_from(raw, i) for i in range(0, len(raw), st.size)]

    return info, smpl, {
        "phdr": records("phdr", PHDR),
        "pbag": records("pbag", BAG),
        "pmod": records("pmod", MOD),
        "pgen": records("pgen", GEN),
        "inst": records("inst", INST),
        "ibag": records("ibag", BAG),
        "imod": records("imod", MOD),
        "igen": records("igen", GEN),
        "shdr": records("shdr", SHDR),
    }


def zones(headers, bags, gens, mods, index, bag_field):
    """Return the zones of header [index]: a list of (gens, mods)."""
    first = headers[index][bag_field]
    last = headers[index + 1][bag_field]
    result = []
    for b in range(first, last):
        g0, m0 = bags[b]
        g1, m1 = bags[b + 1]
        result.append((gens[g0:g1], mods[m0:m1]))
    return result


def halve(points):
    """Return the points at half the rate: a [1, 2, 1] / 4 filter."""
    n = len(points)
    out = array.array("h", bytes(2 * ((n + 1) // 2)))
    for j, i in enumerate(range(0, n, 2)):
        left = points[i - 1] if i > 0 else points[i]
        right = points[i + 1] if i + 1 < n else points[i]
        out[j] = (left + 2 * points[i] + right) // 4
    return out


def make_mono(inst_zones, shdr):
    """Remove the zones of right samples. Center the zones of left samples."""
    for i, zs in inst_zones.items():
        kept = []
        for gens, mods in zs:
            sid = next((g[1] for g in gens if g[0] == GEN_SAMPLE_ID), None)
            stype = shdr[sid][9] & 0x7 if sid is not None else 0
            if stype == 2:  # right sample
                continue
            if stype == 4:  # left sample: play it in the center
                gens = [g for g in gens if g[0] != GEN_PAN]
            kept.append((gens, mods))
        inst_zones[i] = kept


def subset(pd, smpl, keep, mono=False, max_rate=0):
    phdr, inst, shdr = pd["phdr"], pd["inst"], pd["shdr"]
    presets = [
        i for i in range(len(phdr) - 1) if (phdr[i][2], phdr[i][1]) in keep
    ]
    found = {(phdr[i][2], phdr[i][1]) for i in presets}
    missing = sorted(set(keep) - found)
    if missing:
        raise SystemExit("presets not in the source: %s" % missing)

    preset_zones = {
        i: zones(phdr, pd["pbag"], pd["pgen"], pd["pmod"], i, 3) for i in presets
    }
    inst_ids = sorted({
        g[1] for zs in preset_zones.values() for gens, _ in zs
        for g in gens if g[0] == GEN_INSTRUMENT
    })
    inst_zones = {
        i: zones(inst, pd["ibag"], pd["igen"], pd["imod"], i, 1) for i in inst_ids
    }
    if mono:
        make_mono(inst_zones, shdr)
    sample_ids = {
        g[1] for zs in inst_zones.values() for gens, _ in zs
        for g in gens if g[0] == GEN_SAMPLE_ID
    }
    # Keep the linked sample of each stereo pair.
    for s in list(sample_ids) if not mono else []:
        link, stype = shdr[s][8], shdr[s][9]
        if stype & 0x7 in (2, 4, 8) and link < len(shdr) - 1:
            sample_ids.add(link)
    sample_ids = sorted(sample_ids)
    inst_map = {old: new for new, old in enumerate(inst_ids)}
    sample_map = {old: new for new, old in enumerate(sample_ids)}

    # Sample data: 16-bit points. The offsets in shdr count points.
    new_smpl = bytearray()
    new_shdr = []
    for s in sample_ids:
        name, start, end, sloop, eloop, rate, pitch, corr, link, stype = shdr[s]
        new_start = len(new_smpl) // 2
        points = array.array("h", smpl[start * 2:end * 2])
        sloop, eloop = sloop - start, eloop - start
        if max_rate and rate > max_rate:
            points = halve(points)
            rate //= 2
            sloop, eloop = sloop // 2, eloop // 2
        new_smpl += points.tobytes()
        new_smpl += b"\0" * (SAMPLE_PAD * 2)
        new_link = sample_map.get(link, 0)
        if stype & 0x7 in (2, 4, 8) and link not in sample_map:
            stype = (stype & ~0x7) | 1  # mono
        new_shdr.append((name, new_start, new_start + len(points),
                         new_start + sloop, new_start + eloop, rate, pitch,
                         corr, new_link, stype))
    new_shdr.append((b"EOS", 0, 0, 0, 0, 0, 0, 0, 0, 0))

    def build(headers_out, zone_lists, remap_oper, remap):
        bags, gens, mods = [], [], []
        for zs in zone_lists:
            for zgens, zmods in zs:
                bags.append((len(gens), len(mods)))
                for oper, amount in zgens:
                    if oper == remap_oper:
                        amount = remap[amount]
                    gens.append((oper, amount))
                mods.extend(zmods)
        bags.append((len(gens), len(mods)))
        gens.append((0, 0))
        mods.append((0, 0, 0, 0, 0))
        return bags, gens, mods

    # Presets: sort by bank, then program, as the specification asks.
    presets.sort(key=lambda i: (phdr[i][2], phdr[i][1]))
    new_phdr = []
    bag_count = 0
    for i in presets:
        name, prog, bank, _bag, lib, genre, morph = phdr[i]
        new_phdr.append((name, prog, bank, bag_count, lib, genre, morph))
        bag_count += len(preset_zones[i])
    new_phdr.append((b"EOP", 0, 0, bag_count, 0, 0, 0))
    pbag, pgen, pmod = build(
        new_phdr, [preset_zones[i] for i in presets], GEN_INSTRUMENT, inst_map)

    new_inst = []
    bag_count = 0
    for i in inst_ids:
        new_inst.append((inst[i][0], bag_count))
        bag_count += len(inst_zones[i])
    new_inst.append((b"EOI", bag_count))
    ibag, igen, imod = build(
        new_inst, [inst_zones[i] for i in inst_ids], GEN_SAMPLE_ID, sample_map)

    return bytes(new_smpl), {
        "phdr": (PHDR, new_phdr), "pbag": (BAG, pbag), "pmod": (MOD, pmod),
        "pgen": (GEN, pgen), "inst": (INST, new_inst), "ibag": (BAG, ibag),
        "imod": (MOD, imod), "igen": (GEN, igen), "shdr": (SHDR, new_shdr),
    }


def chunk(cid, payload):
    pad = b"\0" if len(payload) & 1 else b""
    return struct.pack("<4sI", cid, len(payload)) + payload + pad


def write(path, info, smpl, pd):
    sdta = chunk(b"LIST", b"sdta" + chunk(b"smpl", smpl))
    parts = b"pdta"
    for name in ("phdr", "pbag", "pmod", "pgen", "inst", "ibag", "imod",
                 "igen", "shdr"):
        st, recs = pd[name]
        parts += chunk(name.encode(), b"".join(st.pack(*r) for r in recs))
    body = b"sfbk" + info + sdta + chunk(b"LIST", parts)
    with open(path, "wb") as handle:
        handle.write(struct.pack("<4sI", b"RIFF", len(body)) + body)


def main(argv):
    argv = list(argv)
    mono = "--mono" in argv
    if mono:
        argv.remove("--mono")
    max_rate = 0
    if "--max-rate" in argv:
        at = argv.index("--max-rate")
        max_rate = int(argv[at + 1])
        del argv[at:at + 2]
    if len(argv) < 4:
        print(__doc__)
        return 2
    keep = set()
    for item in argv[3:]:
        bank, program = item.split(":")
        keep.add((int(bank), int(program)))
    with open(argv[1], "rb") as handle:
        data = handle.read()
    info, smpl, pd = parse(data)
    new_smpl, new_pd = subset(pd, smpl, keep, mono=mono, max_rate=max_rate)
    write(argv[2], info, new_smpl, new_pd)
    print("Kept %d presets, %d instruments, %d samples. Sample data: %.1f MB."
          % (len(new_pd["phdr"][1]) - 1, len(new_pd["inst"][1]) - 1,
             len(new_pd["shdr"][1]) - 1, len(new_smpl) / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
