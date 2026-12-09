#!/usr/bin/env bash
set -euo pipefail

private_key_file=${1:?"Indica il file contenente la chiave privata Sparkle."}
tag=${2:?"Indica il tag della release macOS."}
sparkle_root=${SPARKLE_ROOT:?"SPARKLE_ROOT non configurato."}
archive=dist/macos/BlueSpherix-macOS.zip
appcast=dist/macos/appcast.xml
signer="$sparkle_root/bin/sign_update"

[[ -f "$private_key_file" ]] || { printf 'Chiave Sparkle non trovata.\n' >&2; exit 1; }
[[ -f "$archive" ]] || { printf 'Archivio macOS non trovato.\n' >&2; exit 1; }
[[ -x "$signer" ]] || { printf 'Signer Sparkle non trovato.\n' >&2; exit 1; }

display_version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' macos/Info.plist)
bundle_version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' macos/Info.plist)
signature=$("$signer" --ed-key-file "$private_key_file" --print-only-signature "$archive")
archive_length=$(stat -f '%z' "$archive")

node scripts/create-macos-appcast.mjs \
  "$appcast" "$tag" "$display_version" "$bundle_version" "$signature" "$archive_length"

"$signer" --ed-key-file "$private_key_file" "$appcast" >/dev/null
"$signer" --ed-key-file "$private_key_file" --verify "$archive" "$signature"
"$signer" --ed-key-file "$private_key_file" --verify "$appcast"

shasum -a 256 "$archive" > "$archive.sha256"
printf 'Archivio e appcast %s firmati e verificati.\n' "$display_version"
