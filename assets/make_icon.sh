#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
swift make_icon.swift mMOUSE_1024.png
S=$(mktemp -d)/mMOUSE.iconset; mkdir -p "$S"
for n in 16 32 128 256 512; do
  sips -z $n $n mMOUSE_1024.png --out "$S/icon_${n}x${n}.png" >/dev/null
  sips -z $((n*2)) $((n*2)) mMOUSE_1024.png --out "$S/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns "$S" -o mMOUSE.icns
