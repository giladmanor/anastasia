# Licenses of the SoundFonts

| File | Content | Source | License |
|------|---------|--------|---------|
| `fluid_r3_lab.sf2` | A subset of the Fluid (R3) General MIDI SoundFont: 25 instruments and the Standard drum kit (see `curriculum/music/instruments.yaml`). Mono (the left sample of each stereo pair), and the samples above 32 kHz at half rate. About 21.5 MB. | `FluidR3_GM.sf2` (148 MB) from the Debian package `fluid-soundfont-gm` 3.1-6 (https://deb.debian.org/debian/pool/main/f/fluid-soundfont/). SHA-256 of the source file: `74594e8f4250680adf590507a306655a299935343583256f3b722c48a1bc1cb0`. Made with `tools/music/build_soundfont.sh` on 2026-12-12. | MIT (see below) |

## Fluid (R3) SoundFont: the license

Copyright (c) 2000-2002, 2008 Frank Wen <getfrank@gmail.com>

Copyright (c) 2008 Toby Smithe

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
associated documentation files (the "Software"), to deal in the Software without restriction,
including without limitation the rights to use, copy, modify, merge, publish, distribute,
sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or
substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT
OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

The subset (the selection of the presets, the mono samples, and the lower sample rate) is a
change by the Anastasia project (https://github.com/giladmanor/anastasia), under the same MIT
license.
