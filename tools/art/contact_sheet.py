#!/usr/bin/env python3
"""Make a contact sheet of transparent sprites, to check the transparency.

Each sprite shows two times: on a pink felt-like background and on a grey
checkerboard. A halo, a hole, or a cut-off part is easy to see there.

Usage:
  python3 tools/art/contact_sheet.py OUT.png SPRITE.png [SPRITE.png ...]
      [--cell 360] [--felt "#F6C6D8"]
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw


def felt(size, color):
    rng = np.random.default_rng(7)
    base = np.array(Image.new("RGB", (1, 1), color)).astype(np.float64)[0, 0]
    noise = rng.normal(0, 6, (size[1], size[0], 1))
    arr = np.clip(base + noise, 0, 255).astype(np.uint8)
    return Image.fromarray(arr).convert("RGBA")


def checker(size, step=16):
    img = Image.new("RGBA", size, (255, 255, 255, 255))
    draw = ImageDraw.Draw(img)
    for y in range(0, size[1], step):
        for x in range(0, size[0], step):
            if (x // step + y // step) % 2:
                draw.rectangle([x, y, x + step - 1, y + step - 1], fill=(200, 200, 200, 255))
    return img


def main(argv):
    parser = argparse.ArgumentParser()
    parser.add_argument("out")
    parser.add_argument("sprites", nargs="+")
    parser.add_argument("--cell", type=int, default=360)
    parser.add_argument("--felt", default="#F6C6D8")
    args = parser.parse_args(argv)

    cell = args.cell
    cols = len(args.sprites)
    sheet = Image.new("RGBA", (cols * cell, 2 * cell + 24), (255, 255, 255, 255))
    rows = [felt((cols * cell, cell), args.felt), checker((cols * cell, cell))]
    for r, bg in enumerate(rows):
        sheet.paste(bg, (0, r * cell))
    draw = ImageDraw.Draw(sheet)
    for i, path in enumerate(args.sprites):
        sprite = Image.open(path).convert("RGBA")
        sprite.thumbnail((cell - 20, cell - 20), Image.Resampling.LANCZOS)
        for r in range(2):
            x = i * cell + (cell - sprite.width) // 2
            y = r * cell + (cell - sprite.height) // 2
            sheet.alpha_composite(sprite, (x, y))
        name = os.path.splitext(os.path.basename(path))[0]
        draw.text((i * cell + 8, 2 * cell + 6), name, fill=(0, 0, 0, 255))
    sheet.convert("RGB").save(args.out)
    print(args.out)


if __name__ == "__main__":
    main(sys.argv[1:])
