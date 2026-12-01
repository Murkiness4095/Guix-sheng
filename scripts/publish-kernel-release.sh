#!/usr/bin/env bash
set -euo pipefail

version=${RELEASE_VERSION:?}
release_revision=${RELEASE_REVISION:?}
revision=${GITHUB_SHA:?}
run=${GITHUB_RUN_ID:?}
export GH_REPO=${GITHUB_REPOSITORY:?}
[[ "$version" =~ ^[0-9]+[.][0-9]+[.][0-9]+$ ]]
[[ "$release_revision" =~ ^[1-9][0-9]*$ ]]
tag="sheng-$version-r$release_revision"
stage=$(mktemp -d "${RUNNER_TEMP:-/tmp}/sheng-release.XXXXXX")
trap 'rm -r -- "$stage"' EXIT

prepare_draft() {
  local release kernel_commit url
  if release=$(gh release view "$tag" --json isDraft,targetCommitish 2>"$stage/view.err"); then
    if [[ "$(jq -r .isDraft <<< "$release")" != true ]]; then
      echo "Release $tag is already published."
      return
    fi
    test "$(jq -r .targetCommitish <<< "$release")" = "$revision"
  else
    if ! grep -qx 'release not found' "$stage/view.err"; then
      cat "$stage/view.err" >&2
      return 1
    fi
    kernel_commit=$(sed -nE '/^[(]define %sheng-kernel-commit$/{n;s/^  "([0-9a-f]{40})"[)]$/\1/p;}' packages/kernel.scm)
    [[ "$kernel_commit" =~ ^[0-9a-f]{40}$ ]]
    url="https://github.com/$GH_REPO"
    cat > "$stage/notes.md" <<NOTES
在 **Assets** 下载对应桌面的刷机 ZIP。单系统选 \`flash-userdata-*.zip\`，双系统选 \`flash-linux-*.zip\`。已有 Guix 安装可下载对应的 \`closure-*.zip\` 更新。

Choose a desktop from **Assets**. Use \`flash-userdata-*.zip\` for a single-system installation and \`flash-linux-*.zip\` for dual boot. Each flash ZIP contains a matched boot and sparse root image. The matching \`closure-*.zip\` contains the signed update and its public key.

可选桌面 · Available profiles: TTY, Niri, Umbriel, KDE, GNOME.

用 \`SHA256SUMS\` 校验所选文件。分卷需全部下载并按顺序合并。
Verify your downloads against \`SHA256SUMS\`. Download every part of a split ZIP and join them in order before extracting.

\`\`\`sh
grep '  flash-linux-gnome.zip.part-' SHA256SUMS | sha256sum -c
cat flash-linux-gnome.zip.part-* > flash-linux-gnome.zip
unzip flash-linux-gnome.zip
\`\`\`

固定频道 Guix profile 可单独下载 · Pinned Guix profile: `sheng-guix-profile.zip`.
独立内核闭包 · Standalone kernel closure: \`sheng-kernel-closure.zip\`.
内核提交 · Kernel commit: \`$kernel_commit\`.
构建提交 · Build commit: \`$revision\`. [CI]($url/actions/runs/$run)

[中文安装说明]($url/blob/$revision/docs/boot-chain.md) ·
[Single-system installation]($url/blob/$revision/docs/boot-chain.en.md) ·
[Dual boot]($url/blob/$revision/docs/dual-boot.en.md) ·
[Offline updates]($url/blob/$revision/docs/offline-updates.en.md) ·
[Device validation]($url/blob/$revision/docs/HANDOVER.md)
NOTES
    gh release create "$tag" --draft --target "$revision" \
      --title "Guix-sheng · Linux $version-sheng · r$release_revision" \
      --notes-file "$stage/notes.md"
  fi

  echo "upload=true" >> "$GITHUB_OUTPUT"
}

download_zip() {
  local name=$1 dest=$2 id
  id=$(gh api --paginate "repos/$GH_REPO/actions/runs/$run/artifacts?per_page=100" \
    --jq ".artifacts[] | select(.name == \"$name\" and .expired == false) | .id")
  [[ "$id" =~ ^[0-9]+$ ]]
  curl --fail --silent --show-error --location --retry 5 --retry-all-errors \
    -H "Authorization: Bearer $GH_TOKEN" \
    "https://api.github.com/repos/$GH_REPO/actions/artifacts/$id/zip" -o "$dest"
}

upload_zip() {
  local file=$1
  local parts=("$file")
  if (( $(stat -c %s "$file") >= 2 * 1024 * 1024 * 1024 )); then
    split -b 1900MiB -d -a 3 "$file" "$file.part-"
    parts=("$file.part-"*)
    rm -- "$file"
  fi
  sha256sum "${parts[@]}" >> "$sums"
  gh release upload "$tag" "${parts[@]}" --clobber
  rm -- "${parts[@]}"
}

upload_variant() {
  local layout=$1 desktop=$2 sums=$3
  local variant="$layout-$desktop" partition=userdata boot=sheng-boot.img
  if [[ "$layout" == dual ]]; then
    partition=linux
    boot=sheng-boot-dual.img
  fi
  local profile_entry root="$variant.sparse.img"
  local image="flash-$partition-$desktop.zip" closure="closure-$partition-$desktop.zip"
  cd "$stage"
  : > "$sums"

  download_zip "sheng-$layout-images-$desktop" raw.zip
  zip -q -U raw.zip "$boot" "$root" --out "$image"
  rm -- raw.zip
  test "$(unzip -Z1 "$image" | sort)" = "$(printf '%s\n' "$boot" "$root" | sort)"
  # Consume both streams fully so unzip checks CRCs and pipefail catches errors.
  test "$(unzip -p "$image" "$boot" | { head -c 8; cat >/dev/null; })" = ANDROID!
  test "$(unzip -p "$image" "$root" | { od -An -tx1 -N4; cat >/dev/null; } | tr -d ' \n')" = 3aff26ed
  upload_zip "$image"

  download_zip "sheng-$layout-closures-$desktop" "$closure"
  unzip -q "$closure" -d closures
  test -s "closures/$variant.system"
  test -s "closures/$variant.nar.zst"
  test -s closures/signing-key.pub
  (cd closures && sha256sum -c SHA256SUMS)
  rm -r -- closures
  upload_zip "$closure"

  if [[ "$variant" == single-tty ]]; then
    download_zip sheng-release-guix-profile sheng-guix-profile.zip
    unzip -q sheng-guix-profile.zip -d profile
    profile_entry=$(unzip -Z1 sheng-guix-profile.zip | grep -E '^guix-[0-9a-z]{32}-profile\.nar\.zst$')
    test -s "profile/$profile_entry"
    test -s profile/signing-key.pub
    (cd profile && sha256sum -c SHA256SUMS)
    upload_zip sheng-guix-profile.zip

    download_zip sheng-kernel-closure-single-tty sheng-kernel-closure.zip
    unzip -q sheng-kernel-closure.zip -d kernel
    (cd kernel && sha256sum -c SHA256SUMS)
    test "$(cat kernel/revision.txt)" = "$revision"
    upload_zip sheng-kernel-closure.zip
  fi
}

publish_release() {
  local manifests=$1 layout desktop manifest
  for layout in single dual; do
    for desktop in tty niri umbriel kde gnome; do
      manifest="$manifests/release-sums-$layout-$desktop/SHA256SUMS"
      test -s "$manifest"
      cat "$manifest" >> "$stage/SHA256SUMS"
    done
  done
  sort -k2 "$stage/SHA256SUMS" -o "$stage/SHA256SUMS"
  gh release upload "$tag" "$stage/SHA256SUMS" --clobber
  (cd "$stage" && sha256sum SHA256SUMS) >> "$stage/SHA256SUMS.expected"
  cat "$stage/SHA256SUMS" >> "$stage/SHA256SUMS.expected"
  sort -k2 "$stage/SHA256SUMS.expected" -o "$stage/SHA256SUMS.expected"
  gh release view "$tag" --json assets \
    --jq '.assets[] | select(.state == "uploaded") | "\(.digest | ltrimstr("sha256:"))  \(.name)"' |
    sort -k2 > "$stage/uploaded"
  diff -u "$stage/SHA256SUMS.expected" "$stage/uploaded"
  gh release edit "$tag" --draft=false
}

case "$1" in
  draft) prepare_draft ;;
  upload) upload_variant "$2" "$3" "$4" ;;
  publish) publish_release "$2" ;;
  *) exit 2 ;;
esac
