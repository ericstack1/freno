#!/bin/zsh
# Builds dist/Freno.app. With --install, also copies it to ~/Applications.
set -euo pipefail
cd "${0:A:h}/.."
swift build -c release --product Freno
swift build -c release --product FrenoIconos
app=dist/Freno.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/Freno" "$app/Contents/MacOS/Freno"
cp -R Resources "$app/Contents/Resources"
cp scripts/Info.plist "$app/Contents/Info.plist"
# "--options runtime" keeps other programs from loading their code into Freno and using its permissions
# the only part with internet, in a sandbox of its own
helper="$app/Contents/XPCServices/local.freno.iconos.xpc"
mkdir -p "$helper/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/FrenoIconos" "$helper/Contents/MacOS/FrenoIconos"
cp scripts/Iconos.plist "$helper/Contents/Info.plist"
codesign --force --sign - --options runtime --identifier local.freno.iconos --entitlements scripts/Iconos.entitlements "$helper"
codesign --force --sign - --options runtime --identifier local.freno --entitlements scripts/Freno.entitlements "$app"
codesign --verify --strict --deep "$app"
if [[ "${1:-}" == "--install" ]]; then
  if pgrep -xq Freno; then echo "Freno is open: quit it and try again." >&2; exit 1; fi
  mkdir -p ~/Applications
  rm -rf ~/Applications/Freno.app
  cp -R "$app" ~/Applications/Freno.app
  echo "Installed in ~/Applications/Freno.app"
fi
