#!/usr/bin/env bash
set -euo pipefail

if [[ $(uname -s) != Darwin ]]; then
  printf 'Sparkle deve essere preparato su macOS.\n' >&2
  exit 1
fi

destination=${1:?"Indica la cartella di destinazione per Sparkle."}
cd "$(dirname "$0")/.."
source macos/Sparkle-version.env

if [[ -d "$destination/Sparkle.framework" && -x "$destination/bin/sign_update" ]]; then
  exit 0
fi

download=$(mktemp)
staging=$(mktemp -d)
trap 'rm -f "$download"; rm -rf "$staging"' EXIT

curl --fail --location --silent --show-error "$SPARKLE_URL" --output "$download"
actual_hash=$(shasum -a 256 "$download" | awk '{print $1}')
if [[ "$actual_hash" != "$SPARKLE_SHA256" ]]; then
  printf 'Checksum Sparkle non valido: atteso %s, ricevuto %s.\n' "$SPARKLE_SHA256" "$actual_hash" >&2
  exit 1
fi

tar -xJf "$download" -C "$staging"
mkdir -p "$destination/bin"
ditto "$staging/Sparkle.framework" "$destination/Sparkle.framework"
cp "$staging/bin/sign_update" "$destination/bin/sign_update"
cp "$staging/LICENSE" "$destination/LICENSE"
chmod 755 "$destination/bin/sign_update"

printf 'Sparkle %s verificato e preparato.\n' "$SPARKLE_VERSION"
