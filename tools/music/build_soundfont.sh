#!/bin/sh
# Builds the SoundFont of the music lab: assets/soundfonts/fluid_r3_lab.sf2.
#
# The script keeps only the instruments of curriculum/music/instruments.yaml
# from FluidR3_GM.sf2 (MIT license). It keeps the left sample of each stereo
# pair and halves the rate of the samples above 32 kHz, so the file stays
# small (about 21.5 MB).
#
# Usage: tools/music/build_soundfont.sh /path/to/FluidR3_GM.sf2
#
# Get FluidR3_GM.sf2 from the Debian package fluid-soundfont-gm
# (https://deb.debian.org/debian/pool/main/f/fluid-soundfont/). Unpack the
# package in a new, empty folder: ar x fluid-soundfont-gm_*.deb; tar xf data.tar.xz.
# The file is usr/share/sounds/sf2/FluidR3_GM.sf2.
#
# The presets are BANK:PROGRAM, 0-based (the GM program in the YAML data
# minus 1). Bank 128 is the drum kits. Keep this list the same as the YAML
# data. The test test/music_lab/instrument_library_test.dart checks that
# each instrument of the data is in the SoundFont.
set -eu

if [ $# -ne 1 ]; then
  echo "Usage: $0 /path/to/FluidR3_GM.sf2" >&2
  exit 2
fi

root=$(cd "$(dirname "$0")/../.." && pwd)

python3 -I "$root/tools/music/subset_sf2.py" --mono --max-rate 32000 \
  "$1" "$root/assets/soundfonts/fluid_r3_lab.sf2" \
  0:0 0:4 0:6 \
  0:9 0:10 0:12 0:13 \
  0:24 0:25 0:27 \
  0:40 0:42 0:45 0:46 \
  0:56 0:57 0:58 0:60 \
  0:65 0:68 0:71 \
  0:72 0:73 0:75 0:79 \
  128:0
