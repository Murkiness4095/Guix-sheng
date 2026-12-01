#!/usr/bin/env bash
# Export the pinned Guix profile or reuse its cache with the current signing key.
set -euo pipefail
profile=$1
out=$2
cache="$RUNNER_TEMP/sheng-guix-profile"

if [[ ${GUIX_PROFILE_CACHE_READY:-} == true &&
      -s "$cache/profile.nar.zst" && -f "$cache/profile" &&
      "$profile" == "$(cat "$cache/profile")" ]] &&
   sudo cmp -s "$cache/signing.pub" /etc/guix/signing-key.pub; then
  cp --reflink=auto "$cache/profile.nar.zst" "$out"
else
  "$GUIX" archive --export -r "$profile" | zstd -T0 -o "$out"
fi
