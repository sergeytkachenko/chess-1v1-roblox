#!/usr/bin/env bash
set -euo pipefail

gitleaks=$1
config=$(cd "$(dirname "$0")/.." && pwd)/.gitleaks.toml
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

random() {
  openssl rand -hex "$1" | tr -d '\n'
}

expect() {
  local rule=$1 file=$2 text=$3 repo
  repo=$(mktemp -d "$work/XXXXXX")
  git init --quiet "$repo"
  printf '%s\n' "$text" > "$repo/$file"
  git -C "$repo" add --force "$file"
  git -C "$repo" -c user.name=test -c user.email=test@example.com commit --quiet --message test
  "$gitleaks" git "$repo" --config "$config" --redact --no-banner --log-level error \
    --exit-code 0 --report-format json --report-path "$work/report.json"
  if ! jq -e --arg rule "$rule" 'any(.[]; .RuleID == $rule)' "$work/report.json" > /dev/null; then
    echo "MISSED $rule in $file"
    exit 1
  fi
  echo "caught $rule in $file"
}

jwt="$(printf 'eyJhbGciOiJSUzI1NiJ9.eyJ%s.%s' "$(random 100)" "$(random 100)" | base64 | tr -d '\n')"
expect roblox-open-cloud-key note.md "$(random 24)$jwt"
expect roblox-account-cookie note.md "_|WARNING:-DO-NOT-SHARE-THIS.--Sharing-this-will-allow-someone-to-log-in.|_GgIQAQ.$(random 100)"
expect elevenlabs-key note.md "sk_$(random 24)"
expect google-auth-key note.md "AQ.$(random 25)"
for file in .env .env.local server.PEM .key; do
  expect secret-file "$file" "NAME=value"
done
