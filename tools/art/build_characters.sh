#!/bin/sh
# Make the character sprites of the store from the source photos.
#
# Usage: sh tools/art/build_characters.sh SOURCE_DIR OUT_DIR
# Example: sh tools/art/build_characters.sh art/source/characters assets/characters
#
# Each line gives the options of one drawing. --ground removes the grey pencil
# lines of the ground under the feet (see tools/art/clean_sprite.py).
set -e
SRC=${1:?source folder}
OUT=${2:?output folder}
TOOL="$(dirname "$0")/clean_sprite.py"
OPTS="--size 400 --scales 1,2 --colors 256"

python3 "$TOOL" "$SRC/pinky.jpg" "$OUT" pinky $OPTS --ground 0.06
python3 "$TOOL" "$SRC/blinky.jpg" "$OUT" blinky $OPTS --ground 0.06
python3 "$TOOL" "$SRC/sprout.jpg" "$OUT" sprout $OPTS --ground 0.06
python3 "$TOOL" "$SRC/hornlet.jpg" "$OUT" hornlet $OPTS --ground 0.06
python3 "$TOOL" "$SRC/shaggy.jpg" "$OUT" shaggy $OPTS --ground 0.08
python3 "$TOOL" "$SRC/spiky.jpg" "$OUT" spiky $OPTS --ground 0.06 --erase 0.637,0.803,0.697,0.90
python3 "$TOOL" "$SRC/roary.jpg" "$OUT" roary $OPTS
