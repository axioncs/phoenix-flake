#!/usr/bin/env bash
set -euo pipefail

API="https://api.github.com/repos/sunbird-tools/sunbird/releases/latest"
FILE="sunbird.json"
LIST="plugins-list.json"

die() { echo "update-sunbird.sh: $*" >&2; exit 1; }

command -v jq >/dev/null || die "jq not found"
command -v curl >/dev/null || die "curl not found"
command -v nix >/dev/null || die "nix not found"
[ -f "$FILE" ] || die "run from repo root"

auth=()
[ -n "${GITHUB_TOKEN:-}" ] && auth=(-H "Authorization: Bearer $GITHUB_TOKEN")

manifest=$(curl -fsS --retry 3 -H 'Accept: application/vnd.github+json' "${auth[@]}" "$API") || die "no release manifest"
tag=$(jq -er '.tag_name' <<<"$manifest") || die "no tag_name"
ver=${tag#v}
[[ "$ver" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "unexpected tag: $tag"

asset() {
  jq -er --arg name "$1" '.assets[] | select(.name == $name)' <<<"$manifest"
}

loader_asset=$(asset libphoenix-linux-x86_64.so) || die "no linux x86_64 loader asset"
site_asset=$(asset site.tar.gz) || die "no site.tar.gz asset"

loader_url=$(jq -er '.browser_download_url' <<<"$loader_asset")
site_url=$(jq -er '.browser_download_url' <<<"$site_asset")
[[ "$loader_url" =~ ^https://github\.com/sunbird-tools/sunbird/releases/download/ ]] || die "unexpected loader url: $loader_url"
[[ "$site_url" =~ ^https://github\.com/sunbird-tools/sunbird/releases/download/ ]] || die "unexpected site url: $site_url"

loader_hex=$(jq -er '.digest | sub("^sha256:"; "")' <<<"$loader_asset")
site_hex=$(jq -er '.digest | sub("^sha256:"; "")' <<<"$site_asset")
[[ "$loader_hex" =~ ^[0-9a-f]{64}$ ]] || die "unexpected loader digest"
[[ "$site_hex" =~ ^[0-9a-f]{64}$ ]] || die "unexpected site digest"

cur=$(jq -r '.version' "$FILE")
if [ "$cur" = "$ver" ]; then
  echo "update-sunbird.sh: already at $ver" >&2
  exit 0
fi
if [ -n "$cur" ] && [ "$(printf '%s\n%s\n' "$cur" "$ver" | sort -V | tail -n1)" != "$ver" ]; then
  echo "update-sunbird.sh: $ver is older than $cur; not downgrading" >&2
  exit 0
fi

loader_hash=$(nix --extra-experimental-features nix-command hash convert --hash-algo sha256 --to sri "$loader_hex")
site_hash=$(nix --extra-experimental-features nix-command hash convert --hash-algo sha256 --to sri "$site_hex")

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --retry 3 -o "$tmp/site.tar.gz" "$site_url" || die "site download failed"
tar -xzf "$tmp/site.tar.gz" -C "$tmp" plugins/index.json || die "index.json extract failed"
jq '[.[] | {name, description, format: (.format // "js"), platform: (.platform // null)}]' \
  "$tmp/plugins/index.json" >"$LIST.tmp" || die "plugins list generation failed"
[ "$(jq length "$LIST.tmp")" -gt 0 ] || die "plugins list empty"
mv "$LIST.tmp" "$LIST"

jq -n --arg v "$ver" --arg lu "$loader_url" --arg lh "$loader_hash" \
  --arg su "$site_url" --arg sh "$site_hash" \
  '{version: $v, loader: {url: $lu, hash: $lh}, site: {url: $su, hash: $sh}}' >"$FILE.tmp"
mv "$FILE.tmp" "$FILE"
echo "update-sunbird.sh: ${cur:-none} -> $ver" >&2
