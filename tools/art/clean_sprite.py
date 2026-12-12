#!/usr/bin/env python3
"""Clean a photo of a drawing on paper into a transparent sprite.

The script does these steps:

1. It finds the paper: the bright pixels with a low saturation.
2. It fits a smooth surface (a 2D polynomial) to the paper, for each color
   channel. It divides the image by this surface. This removes the uneven
   light and the shadows, and it makes the paper white (white balance).
3. It calculates the "ink" value of each pixel (the darkness and the color).
4. It finds the background: the paper pixels that connect to the border of
   the image (flood fill). The white areas inside the lines of the drawing
   stay opaque.
5. It removes small specks (small parts that are not the drawing).
6. It gives soft (anti-aliased) edges. It removes the white fringe from the
   edge pixels (it un-blends the paper color).
7. It increases the contrast a little and makes the colors a little stronger.
8. It trims the sprite, adds an even margin, and writes the PNG files.

Usage:
  python3 tools/art/clean_sprite.py INPUT.jpg OUT_DIR NAME [--size 512]
      [--scales 1,2] [--keep 0.02] [--ground 0] [--erase x0,y0,x1,y1] [--colors 0]

The script writes OUT_DIR/NAME.png (the 1x size: the longest side is --size
pixels) and OUT_DIR/<s>.0x/NAME.png for each other scale s (the Flutter
resolution variants). With --colors N (for example 256), the script reduces
the PNG to a palette of N colors to make the file smaller.

Requirements: Pillow, numpy, scipy (see tools/art/requirements.txt).
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage


def fit_paper(rgb, paper_mask, degree=3, step=4):
    """Return the paper color of each pixel (a smooth surface per channel)."""
    h, w, _ = rgb.shape
    ys, xs = np.nonzero(paper_mask[::step, ::step])
    ys = ys * step
    xs = xs * step
    yn = ys / h * 2 - 1
    xn = xs / w * 2 - 1
    terms = [(i, j) for i in range(degree + 1) for j in range(degree + 1 - i)]
    a = np.stack([xn**i * yn**j for i, j in terms], axis=1)
    gy, gx = np.mgrid[0:h, 0:w]
    gyn = gy / h * 2 - 1
    gxn = gx / w * 2 - 1
    out = np.zeros_like(rgb)
    for c in range(3):
        values = rgb[ys, xs, c]
        coef, *_ = np.linalg.lstsq(a, values, rcond=None)
        # Fit again without the outliers (ink that looks like paper).
        resid = values - a @ coef
        good = np.abs(resid) < 2.5 * resid.std() + 1e-6
        coef, *_ = np.linalg.lstsq(a[good], values[good], rcond=None)
        surf = np.zeros((h, w))
        for k, (i, j) in enumerate(terms):
            surf += coef[k] * gxn**i * gyn**j
        out[..., c] = surf
    return np.clip(out, 0.05, None)


def smoothstep(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def clean(path, keep_fraction, ground=0.0, erase=None):
    img = Image.open(path).convert("RGB")
    rgb = np.asarray(img).astype(np.float64) / 255.0

    # 1. A first guess of the paper: bright and grey pixels.
    lum = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    # The frame of the photo (the outer 4 percent) is almost all paper.
    h, w = lum.shape
    fy, fx = max(4, h // 25), max(4, w // 25)
    frame = np.zeros_like(lum, dtype=bool)
    frame[:fy] = frame[-fy:] = True
    frame[:, :fx] = frame[:, -fx:] = True
    frame_lum = np.median(lum[frame])
    paper0 = (sat < 0.10) & (lum > frame_lum - 0.15)

    # 2. Flatten the light and set the white balance. Fit two more times: each
    # time, use only the pixels that are near white after the last fit.
    paper = fit_paper(rgb, paper0, degree=2)
    for _ in range(2):
        flat = rgb / paper
        flat_sat = flat.max(axis=2) - flat.min(axis=2)
        paper0 = (flat.min(axis=2) > 0.88) & (flat_sat < 0.08)
        paper = fit_paper(rgb, paper0, degree=3)
    flat = np.clip(rgb / paper, 0.0, 1.2)

    # 3. The ink value: the distance from white.
    flat_lum = flat.mean(axis=2)
    flat_sat = flat.max(axis=2) - flat.min(axis=2)
    ink = np.maximum(1.0 - flat.min(axis=2), flat_sat * 1.2)
    ink = ndimage.gaussian_filter(ink, 0.7)

    # The noise level of the paper sets the thresholds.
    paper_ink = ink[paper0]
    noise = np.percentile(paper_ink, 99) if paper_ink.size else 0.1
    t_soft = max(noise, 0.06)
    t_hard = t_soft + 0.10

    # 4. The hard foreground and the specks.
    fg = ink > t_hard
    fg = ndimage.binary_opening(fg, iterations=1)

    # Optional: remove the thin pencil lines of the ground under the feet. In
    # the bottom band of the drawing (a fraction of its height), a vertical
    # opening removes the strokes that are thinner than about 1.2 percent of
    # the drawing height. The feet are taller, so they stay.
    if ground > 0:
        rows = np.nonzero(fg.any(axis=1))[0]
        top, bottom = rows.min(), rows.max()
        band_top = int(bottom - ground * (bottom - top))
        k = max(5, int(0.012 * (bottom - top)))
        opened = ndimage.binary_opening(fg, structure=np.ones((k, 1), dtype=bool))
        fg[band_top:] = opened[band_top:]

    # Optional: erase boxes (fractions of the image size) with stray marks.
    for x0, y0, x1, y1 in erase or ():
        fg[int(y0 * h) : int(y1 * h), int(x0 * w) : int(x1 * w)] = False

    # Remove the specks: keep only the parts that are at least keep_fraction
    # of the biggest part.
    labels, count = ndimage.label(fg)
    if count == 0:
        raise SystemExit("No drawing found in " + path)
    sizes = ndimage.sum(fg, labels, range(1, count + 1))
    keep_ids = np.nonzero(sizes >= keep_fraction * sizes.max())[0] + 1
    fg = np.isin(labels, keep_ids)

    # 5. The background: not foreground and connected to the border.
    not_fg = ~fg
    lab_bg, _ = ndimage.label(not_fg)
    border = np.unique(
        np.concatenate([lab_bg[0], lab_bg[-1], lab_bg[:, 0], lab_bg[:, -1]])
    )
    border = border[border != 0]
    background = np.isin(lab_bg, border)

    # The holes inside the lines (for example the white of an eye) stay opaque.
    solid = ~background

    # 6. Soft edges. In a thin band on each side of the edge of the drawing,
    # the alpha follows the ink value. The edge pixels of a dark outline are a
    # mix of the line and the paper: they get a part alpha, and the un-blend
    # step below makes them dark again. This prevents a light halo.
    dist_out = ndimage.distance_transform_edt(~solid)
    dist_in = ndimage.distance_transform_edt(solid)
    edge = (background & (dist_out <= 2.5)) | (solid & (dist_in <= 2.0))
    alpha = np.where(solid, 1.0, 0.0)
    alpha = np.where(edge, smoothstep(ink, t_soft, max(t_hard + 0.05, 0.45)), alpha)
    alpha = ndimage.gaussian_filter(alpha, 0.6)
    alpha = np.where(solid & ~edge, 1.0, alpha)
    alpha[alpha < 0.03] = 0.0

    # Un-blend the white paper from the edge pixels.
    a3 = np.clip(alpha, 1e-3, 1.0)[..., None]
    color = np.clip((np.minimum(flat, 1.0) - (1.0 - a3)) / a3, 0.0, 1.0)
    color = np.where(alpha[..., None] > 0.999, np.minimum(flat, 1.0), color)

    # 7. A small color correction: levels and saturation.
    inside = alpha > 0.5
    black = np.percentile(color[inside].mean(axis=1), 0.5) * 0.8
    color = np.clip((color - black) / (1.0 - black), 0.0, 1.0)
    grey = color.mean(axis=2, keepdims=True)
    color = np.clip(grey + (color - grey) * 1.12, 0.0, 1.0)
    # A little more contrast around the middle grey.
    color = np.clip(0.5 + (color - 0.5) * 1.05, 0.0, 1.0)

    rgba = np.dstack([color, alpha])
    return (rgba * 255.0 + 0.5).astype(np.uint8)


def trim_and_pad(rgba, margin_fraction=0.03):
    alpha = rgba[..., 3]
    ys, xs = np.nonzero(alpha > 0)
    y0, y1 = ys.min(), ys.max() + 1
    x0, x1 = xs.min(), xs.max() + 1
    crop = rgba[y0:y1, x0:x1]
    h, w = crop.shape[:2]
    m = int(round(max(h, w) * margin_fraction))
    out = np.zeros((h + 2 * m, w + 2 * m, 4), dtype=np.uint8)
    out[m : m + h, m : m + w] = crop
    return out


def save_png(image, path, colors):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    if colors:
        image = image.quantize(colors=colors, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    image.save(path, optimize=True)


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("input")
    parser.add_argument("out_dir")
    parser.add_argument("name")
    parser.add_argument("--size", type=int, default=512, help="longest side at 1x")
    parser.add_argument("--scales", default="1,2", help="for example 1,2 or 1,2,3")
    parser.add_argument("--keep", type=float, default=0.02, help="minimum part size (fraction of the biggest part)")
    parser.add_argument("--ground", type=float, default=0.0, help="remove grey ground lines in this bottom fraction")
    parser.add_argument(
        "--erase",
        action="append",
        type=lambda v: tuple(float(x) for x in v.split(",")),
        help="x0,y0,x1,y1 as fractions of the image: a box with a stray mark to remove (repeatable)",
    )
    parser.add_argument("--colors", type=int, default=0, help="palette size, 0 for full color")
    args = parser.parse_args(argv)

    rgba = trim_and_pad(clean(args.input, args.keep, args.ground, args.erase))
    full = Image.fromarray(rgba)
    for scale in [float(s) for s in args.scales.split(",")]:
        side = int(round(args.size * scale))
        img = full.copy()
        ratio = side / max(img.size)
        if ratio < 1:
            img = img.resize(
                (max(1, round(img.width * ratio)), max(1, round(img.height * ratio))),
                Image.Resampling.LANCZOS,
            )
        if scale == 1:
            out = os.path.join(args.out_dir, args.name + ".png")
        else:
            out = os.path.join(args.out_dir, "%gx" % scale if scale % 1 else "%d.0x" % scale, args.name + ".png")
        save_png(img, out, args.colors)
        print("%s %dx%d %d bytes" % (out, img.width, img.height, os.path.getsize(out)))


if __name__ == "__main__":
    main(sys.argv[1:])
