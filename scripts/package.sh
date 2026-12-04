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
cp THIRD_PARTY_NOTICES.md "$app/Contents/Resources/THIRD_PARTY_NOTICES.txt"
signing_identity="${SIMVIEW_SIGNING_IDENTITY:-SimView Local Development}"
user_name="${USER:-$(id -un)}"
signing_keychain="${SIMVIEW_SIGNING_KEYCHAIN:-/Users/${user_name}/Library/Keychains/SimView Development.keychain-db}"
if [[ -f "$signing_keychain" ]]; then
  # A stable local identity keeps macOS Screen Recording permission attached
  # to SimView across rebuilds. Release builds may override both values with
  # a Developer ID identity and its keychain.
  security unlock-keychain -p "" "$signing_keychain" >/dev/null 2>&1 || true
  security set-key-partition-list -S apple-tool:,apple: -s -k "" "$signing_keychain" >/dev/null 2>&1 || true
  codesign --force --sign "$signing_identity" --keychain "$signing_keychain" "$app"
else
  echo "SimView: no stable signing identity found; using ad-hoc signing."
  codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"
ditto -c -k --keepParent "$app" "$out/SimView-macOS-$(uname -m).zip"
