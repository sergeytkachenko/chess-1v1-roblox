#!/usr/bin/env bash
set -euo pipefail

url=$1
sha256=$2
tools="$RUNNER_TEMP/tools"
archive=$(mktemp)

mkdir -p "$tools"
curl --silent --show-error --fail --location --retry 5 --max-time 120 --output "$archive" "$url"
echo "$sha256  $archive" | sha256sum --check --quiet

case "$url" in
  *.zip) unzip -q -o "$archive" -d "$tools" ;;
  *.tar.gz) tar -xzf "$archive" -C "$tools" ;;
  *) cp "$archive" "$tools/${url##*/}" ;;
esac
chmod -R u+x "$tools"
