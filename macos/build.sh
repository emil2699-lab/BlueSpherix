#!/usr/bin/env bash
set -euo pipefail

if [[ $(uname -s) != Darwin ]]; then
  printf 'La build richiede macOS con gli strumenti da riga di comando di Xcode.\n' >&2
  exit 1
fi

cd "$(dirname "$0")/.."

npm run security:secrets
BLUESPHERIX_DESKTOP_BUILD=true npm run build
npm run security:secrets

work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
sparkle_root=${SPARKLE_ROOT:-"$work_dir/Sparkle"}
if [[ ! -d "$sparkle_root/Sparkle.framework" || ! -x "$sparkle_root/bin/sign_update" ]]; then
  ./macos/fetch-sparkle.sh "$sparkle_root"
fi

bundle="$work_dir/BlueSpherix.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources/Licenses" "$bundle/Contents/Frameworks"
cp macos/Info.plist "$bundle/Contents/Info.plist"
cp macos/BlueSpherix.icns "$bundle/Contents/Resources/BlueSpherix.icns"
cp "$sparkle_root/LICENSE" "$bundle/Contents/Resources/Licenses/Sparkle-LICENSE"
ditto "$sparkle_root/Sparkle.framework" "$bundle/Contents/Frameworks/Sparkle.framework"
mkdir -p "$bundle/Contents/Resources/Dashboard"
cp -R out/. "$bundle/Contents/Resources/Dashboard/"

sdk=$(xcrun --sdk macosx --show-sdk-path)
sources=(
  macos/BlueSpherixApp.swift
  macos/StaticSite.swift
  macos/MyfxbookDesktopStore.swift
  macos/native/Models.swift
  macos/native/MyfxbookAPI.swift
  macos/native/SecureStorage.swift
)
for arch in arm64 x86_64; do
  xcrun --sdk macosx swiftc -sdk "$sdk" -target "$arch-apple-macosx15.0" -swift-version 5 -O \
    -F "$sparkle_root" -framework Sparkle \
    -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
    "${sources[@]}" -o "$work_dir/BlueSpherix-$arch"
done
xcrun lipo -create "$work_dir/BlueSpherix-arm64" "$work_dir/BlueSpherix-x86_64" \
  -output "$bundle/Contents/MacOS/BlueSpherix"
xcrun lipo "$bundle/Contents/MacOS/BlueSpherix" -verify_arch arm64 x86_64
codesign --force --deep --sign - "$bundle/Contents/Frameworks/Sparkle.framework"
codesign --force --sign - "$bundle"
codesign --verify --deep --strict --verbose=2 "$bundle"

if [[ ${1:-} == --test ]]; then
  python3 - "$bundle" <<'PY'
import pathlib
import subprocess
import sys

app = pathlib.Path(sys.argv[1])
subprocess.run([str(app / 'Contents/MacOS/BlueSpherix'), '--smoke-test'], check=True, timeout=30)
PY
fi

mkdir -p dist/macos
archive="dist/macos/BlueSpherix-macOS.zip"
rm -f "$archive"
ditto -c -k --keepParent "$bundle" "$archive"
printf '%s\n' "$archive"
