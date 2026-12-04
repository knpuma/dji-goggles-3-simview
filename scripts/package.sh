#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-$PWD/dist}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
app="$out/DJI Goggles 3 SimView.app"
scratch="$(mktemp -d)"
builddir="${SIMVIEW_BUILD_DIR:-$PWD/.build}"
swift build -c release --scratch-path "$builddir"
bin="$(swift build -c release --scratch-path "$builddir" --show-bin-path)/SimView"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$scratch/SimView.iconset"
install -m 755 "$bin" "$app/Contents/MacOS/SimView"
swiftc Sources/SimView/Optics.swift scripts/main.swift -o "$scratch/draw-icon"
"$scratch/draw-icon" "$scratch/icon.png"
for n in 16 32 128 256 512; do
  sips -z "$n" "$n" "$scratch/icon.png" --out "$scratch/SimView.iconset/icon_${n}x${n}.png" >/dev/null
  sips -z "$((2*n))" "$((2*n))" "$scratch/icon.png" --out "$scratch/SimView.iconset/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns "$scratch/SimView.iconset" -o "$app/Contents/Resources/SimView.icns"
cp AppInfo.plist "$app/Contents/Info.plist"
cp LICENSE "$app/Contents/Resources/LICENSE.txt"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto -c -k --keepParent "$app" "$out/SimView-macOS-$(uname -m).zip"
