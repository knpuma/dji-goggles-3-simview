#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-$PWD/dist}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
name="DJI Goggles 3 SimView.app"
scratch="$(mktemp -d "$out/.simview-package.XXXXXX")"
cleanup() {
  if [[ -d "$scratch/previous.app" && ! -e "$out/$name" ]]; then
    mv "$scratch/previous.app" "$out/$name" || return 1
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT
app="$scratch/$name"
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
cp Sources/SimView/Artwork/FlightCourse.jpg "$app/Contents/Resources/"
mkdir -p "$app/Contents/Resources/ReceiverPayload"
cp Sources/SimView/ReceiverPayload/* "$app/Contents/Resources/ReceiverPayload/"
mkdir -p "$app/Contents/Resources/PlatformTools"
install -m 755 Sources/SimView/PlatformTools/adb "$app/Contents/Resources/PlatformTools/adb"
cp LICENSE "$app/Contents/Resources/LICENSE.txt"
cp THIRD_PARTY_NOTICES.md "$app/Contents/Resources/THIRD_PARTY_NOTICES.txt"
cp -R ThirdParty/Receiver "$app/Contents/Resources/ThirdParty-Receiver"
cp -R ThirdParty/PlatformTools "$app/Contents/Resources/ThirdParty-PlatformTools"
signing_identity="${SIMVIEW_SIGNING_IDENTITY:-SimView Local Development}"
updates="$HOME/Library/Keychains/SimView Updates.keychain-db"
legacy="$HOME/Library/Keychains/SimView Development.keychain-db"
if [[ -n "${SIMVIEW_SIGNING_KEYCHAIN:-}" ]]; then
  codesign --force --sign "$signing_identity" --keychain "$SIMVIEW_SIGNING_KEYCHAIN" "$app"
elif [[ -n "${SIMVIEW_SIGNING_IDENTITY:-}" ]]; then
  codesign --force --sign "$signing_identity" "$app"
elif [[ -f "$updates" ]]; then
  /usr/bin/python3 scripts/unlock-signing-keychain.py "$updates"
  codesign --force --sign "$signing_identity" --keychain "$updates" "$app"
elif [[ -f "$legacy" ]]; then
  codesign --force --sign "$signing_identity" --keychain "$legacy" "$app"
else
  echo "SimView: no stable signing identity found; using ad-hoc signing."
  codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"
archive="SimView-macOS-$(uname -m).zip"
ditto -c -k --keepParent "$app" "$scratch/$archive"
if [[ -e "$out/$name" ]]; then
  if ! codesign -dvv "$out/$name" 2>&1 | grep -q '^Signature=adhoc'; then
    old_requirement="$(codesign -dr - "$out/$name" 2>&1 | sed -n 's/^designated => //p')"
    [[ -n "$old_requirement" ]] || exit 1
    codesign --verify --strict -R "=$old_requirement" "$app"
  fi
  mv "$out/$name" "$scratch/previous.app"
fi
mv "$app" "$out/$name"
mv -f "$scratch/$archive" "$out/$archive"
