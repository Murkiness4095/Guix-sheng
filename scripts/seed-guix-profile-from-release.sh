#!/usr/bin/env bash
# Recover the pinned Guix profile if GitHub has evicted the Actions cache.
set -euo pipefail
out=${1:?usage: $0 CACHE_DIRECTORY}
repo=${GITHUB_REPOSITORY:?}
tag=$(gh api "repos/$repo/releases/latest" --jq .tag_name)
[[ "$tag" =~ ^sheng-[0-9]+\.[0-9]+\.[0-9]+-r[0-9]+$ ]]

# The release must have used exactly the same channel lock as this build.
gh api "repos/$repo/contents/channels.scm?ref=$tag" --jq .content |
  base64 -d | cmp -s channels.scm -
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
asset=sheng-guix-profile.zip
assets=$(gh release view "$tag" --repo "$repo" --json assets --jq '.assets[].name')
if grep -Fxq "$asset" <<< "$assets"; then
  gh release download "$tag" --repo "$repo" --pattern "$asset" --dir "$work"
elif grep -Fxq "$asset.part-000" <<< "$assets"; then
  gh release download "$tag" --repo "$repo" --pattern "$asset.part-*" --dir "$work"
  export LC_ALL=C
  cat -- "$work/$asset".part-* > "$work/$asset"
else
  asset=closure-userdata-tty.zip
  gh release download "$tag" --repo "$repo" --pattern "$asset" --dir "$work"
fi
archive="$work/$asset"
entry=$(unzip -Z1 "$archive" | grep -E '^guix-[0-9a-z]{32}-profile\.nar\.zst$')
[[ "$entry" =~ ^guix-([0-9a-z]{32}-profile)\.nar\.zst$ ]]
profile="/gnu/store/${BASH_REMATCH[1]}"
digest=$(unzip -p "$archive" SHA256SUMS | awk -v entry="./$entry" '$2 == entry { print $1 }')
[[ "$digest" =~ ^[0-9a-f]{64}$ ]]
unzip -p "$archive" "$entry" > "$work/profile.nar.zst"
printf '%s  %s\n' "$digest" "$work/profile.nar.zst" | sha256sum -c
unzip -p "$archive" signing-key.pub > "$work/signing.pub"
mkdir -p "$out"
mv "$work/profile.nar.zst" "$work/signing.pub" "$out/"
printf '%s\n' "$profile" > "$out/profile"
