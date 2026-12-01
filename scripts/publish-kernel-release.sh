#!/usr/bin/env bash
# Publish the artifacts of a completed kernel release build matrix.
set -euo pipefail

version=${RELEASE_VERSION:?}
revision=${GITHUB_SHA:?}
run=${GITHUB_RUN_ID:?}
repo=${GITHUB_REPOSITORY:?}
[[ "$version" =~ ^[0-9]+[.][0-9]+[.][0-9]+$ ]]
tag="sheng-$version-r1"
stage=$(mktemp -d "${RUNNER_TEMP:-/tmp}/sheng-release.XXXXXX")
trap 'rm -r -- "$stage"' EXIT
export TMPDIR="$stage"
title="Guix-sheng · Linux $version-sheng"
kernel_commit=$(sed -nE '/^[(]define %sheng-kernel-commit$/{n;s/^  "([0-9a-f]{40})"[)]$/\1/p;}' packages/kernel.scm)
[[ "$kernel_commit" =~ ^[0-9a-f]{40}$ ]]
url="https://github.com/$repo"
cat > "$stage/notes.md" <<NOTES
Board kernel: \`$kernel_commit\`
Guix-sheng commit: \`$revision\`
[Build run]($url/actions/runs/$run)

## Downloads

For a first installation, choose a layout and desktop. Download every part of
its \`images.tar.zst\` archive. Each archive contains a matched boot and root image
from one build. Single-system images use \`userdata\`. Dual-system images use
\`linux\`. Back up the target partitions before flashing.

Verify the downloaded parts before extraction. This example uses single-system
TTY.

\`\`\`sh
grep '  single-tty-images.tar.zst.part-' SHA256SUMS | sha256sum -c
cat single-tty-images.tar.zst.part-* | tar --zstd -xf -
\`\`\`

For an existing installation, use the signed \`closures.tar.zst\` archive for
your layout. Each closure bundle includes its public key and checksums.
Use the installation guides to check the slot and partition layout. CI builds
verify image generation. See the handover for device testing.

[中文安装说明]($url/blob/$revision/docs/boot-chain.md) ·
[Single-system installation]($url/blob/$revision/docs/boot-chain.en.md) ·
[Dual boot]($url/blob/$revision/docs/dual-boot.en.md) ·
[Offline updates]($url/blob/$revision/docs/offline-updates.en.md) ·
[Device validation]($url/blob/$revision/docs/HANDOVER.md)
NOTES

if release=$(gh release view "$tag" --json isDraft,targetCommitish 2>"$stage/view.err"); then
  if [[ "$(jq -r .isDraft <<< "$release")" != true ]]; then
    echo "Release $tag is already published."
    exit 0
  fi
  test "$(jq -r .targetCommitish <<< "$release")" = "$revision"
else
  if ! grep -qx 'release not found' "$stage/view.err"; then
    cat "$stage/view.err" >&2
    exit 1
  fi
  gh release create "$tag" --draft --target "$revision" --title "$title" --notes-file "$stage/notes.md"
fi

: > "$stage/SHA256SUMS"
pack_and_upload() {
  local stem=$1 source=$2
  shift 2
  local parts=()
  tar -C "$source" -cf - "$@" | zstd -q -T2 -3 |
    split -b 1900MiB -d -a 3 - "$stage/$stem.tar.zst.part-"
  parts=("$stage/$stem.tar.zst.part-"*)
  cat "${parts[@]}" | zstd -q -t
  (cd "$stage" && sha256sum "$stem.tar.zst.part-"*) >> "$stage/SHA256SUMS"
  gh release upload "$tag" "${parts[@]}" --clobber
  rm -- "${parts[@]}"
}

for layout in single dual; do
  boot=sheng-boot.img
  [[ "$layout" != dual ]] || boot=sheng-boot-dual.img
  for desktop in tty niri umbriel kde gnome; do
    variant="$layout-$desktop"
    images="$stage/images"
    closures="$stage/closures"
    gh run download "$run" -n "sheng-$layout-images-$desktop" -D "$images"
    root="$variant.sparse.img"
    test "$(head -c 8 "$images/$boot")" = ANDROID!
    test "$(od -An -tx1 -N4 "$images/$root" | tr -d ' \n')" = 3aff26ed
    pack_and_upload "$variant-images" "$images" "$boot" "$root"
    rm -r -- "$images"

    gh run download "$run" -n "sheng-$layout-closures-$desktop" -D "$closures"
    test -s "$closures/$variant.system"
    test -s "$closures/$variant.nar.zst"
    test -s "$closures/signing-key.pub"
    (cd "$closures" && sha256sum -c SHA256SUMS)
    pack_and_upload "$variant-closures" "$closures" .
    rm -r -- "$closures"
  done
done

kernel="$stage/kernel"
gh run download "$run" -n sheng-kernel-closure-single-tty -D "$kernel"
(cd "$kernel" && sha256sum -c SHA256SUMS)
test "$(cat "$kernel/revision.txt")" = "$revision"
tar -C "$kernel" -cf - . | zstd -q -T2 -1 > "$stage/sheng-$version-kernel.tar.zst"
zstd -q -t "$stage/sheng-$version-kernel.tar.zst"
(cd "$stage" && sha256sum "sheng-$version-kernel.tar.zst") >> "$stage/SHA256SUMS"
gh release upload "$tag" "$stage/sheng-$version-kernel.tar.zst" "$stage/SHA256SUMS" --clobber

# Refuse to publish if a partial upload or a stale draft asset remains.
sort "$stage/SHA256SUMS" -o "$stage/SHA256SUMS"
{ awk '{print $2}' "$stage/SHA256SUMS"; echo SHA256SUMS; } | sort > "$stage/expected"
gh release view "$tag" --json assets --jq '.assets[].name' | sort > "$stage/uploaded"
diff -u "$stage/expected" "$stage/uploaded"
gh release edit "$tag" --title "$title" --notes-file "$stage/notes.md" --draft=false
