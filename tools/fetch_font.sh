#!/bin/sh
# The HUD needs a CJK font. We do not ship Apple's Hiragino in the repo, so this
# script copies it from the local system (macOS path first, then common Linux
# Noto locations). Run once after cloning.
set -e
dst="$(dirname "$0")/../assets/fonts/cjk.ttc"
mkdir -p "$(dirname "$dst")"
for src in \
  "/System/Library/Fonts/Hiragino Sans GB.ttc" \
  "/System/Library/Fonts/STHeiti Medium.ttc" \
  "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc" \
  "/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc"
do
  if [ -f "$src" ]; then
    cp "$src" "$dst"
    echo "copied $src -> $dst"
    exit 0
  fi
done
echo "no CJK font found; the HUD will fall back to the system font" >&2
exit 1
