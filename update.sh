#!/usr/bin/env bash
set -euo pipefail

CHANNEL="${CHANNEL:-canary}"
API="https://discord.com/api/updates/distributions/phoenix/manifests/latest?channel=${CHANNEL}&platform=linux&arch=x64"
FILE="version.json"

die() { echo "update.sh: $*" >&2; exit 1; }

command -v jq >/dev/null || die "jq not found"
command -v nix >/dev/null || die "nix not found"
[ -f "$FILE" ] || die "run from repo root"

manifest=$(curl -fsS --retry 3 "$API") || die "manifest request failed"
ver=$(jq -er '.full.host_version | join(".")' <<<"$manifest") || die "no version"
url=$(jq -er '.full.url' <<<"$manifest") || die "no url"
hex=$(jq -er '.full.package_sha256' <<<"$manifest") || die "no sha256"

[[ "$url" =~ ^https://[A-Za-z0-9.-]+\.dl2\.discordapp\.net/distro/phoenix/ ]] || die "unexpected url: $url"

hash=$(nix --extra-experimental-features nix-command hash convert --hash-algo sha256 --to sri "$hex")

cur=$(jq -r '.version' "$FILE")
if [ -n "$cur" ] && [ "$(printf '%s\n%s\n' "$cur" "$ver" | sort -V | tail -n1)" != "$ver" ]; then
  echo "update.sh: $ver is older than $cur; not downgrading" >&2
  exit 0
fi

jq -n --arg v "$ver" --arg u "$url" --arg h "$hash" \
  '{version: $v, url: $u, hash: $h}' >"$FILE.tmp"
mv "$FILE.tmp" "$FILE"
echo "update.sh: ${cur:-none} -> $ver" >&2
