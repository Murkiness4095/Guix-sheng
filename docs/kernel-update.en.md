# Import a CI kernel closure

[简体中文](kernel-update.md) · English

If your tablet runs Guix-sheng with a personal system configuration, you can import the ARM64 CI build of `linux-sheng` and its runtime references. Both layouts use the same kernel closure. After import, Guix can use the cached kernel when building the initrd and system generation for your own configuration.

## 1. Update your channel pins

Record the working generation, then update the `guix-sheng` pin in your personal `channels.scm`. Compare the Guix and Midnight pins with the repository's pins at that revision. Kernel overrides, patches, or different build inputs can change the kernel store path even when the kernel version is the same.

```bash
guix system list-generations
readlink -f /run/booted-system
```

## 2. Download the matching ARM64 artifact

Find a successful [build-single](https://github.com/Murkiness4095/Guix-sheng/actions/workflows/build-single.yml) or [build-dual](https://github.com/Murkiness4095/Guix-sheng/actions/workflows/build-dual.yml) run for the revision you pinned. Prefer a run on `main` for that revision. Download the `sheng-kernel-closure` artifact, or transfer the extracted directory to the tablet.

```bash
# Replace RUN_ID with the actual run number.
artifact=$(mktemp -d)
gh run download RUN_ID --repo Murkiness4095/Guix-sheng \
  --name sheng-kernel-closure --dir "$artifact"
```

The artifact contains `kernel.nar.zst`, `kernel-outputs.txt`, `signing.pub`, `SHA256SUMS`, the built revision in `revision.txt`, and the CI channel pins in `channels.scm`. If you used the browser, set `artifact` to the extracted directory. If the artifact expired, rerun the ARM64 build at the target revision.

## 3. Verify and import

Verify the signing public key through a trusted channel before authorizing it. Use a previously verified key if the repository has a persistent signing key configured. For a temporary runner key, verify that it came from the CI run you trust. Authorization allows the local Guix daemon to accept archives signed with that key.

```bash
(
  set -euo pipefail
  cd "${artifact:?Set the extracted artifact directory first}"
  sha256sum -c SHA256SUMS
  cat revision.txt kernel-outputs.txt
  sudo guix archive --authorize < signing.pub
  zstd -dc kernel.nar.zst | sudo guix archive --import
  while IFS= read -r path; do
    guix gc --references "$path" >/dev/null
  done < kernel-outputs.txt
)
```

## 4. Preview, reconfigure, and verify

Use your actual channel and system configuration paths. If the dry run still plans to build `linux-sheng`, check your channel pins and kernel configuration before proceeding. Guix may still build the initrd, the system generation, and other uncached components.

```bash
channels=/absolute/path/to/Guix-config/channels.scm
system=/absolute/path/to/Guix-config/system.scm
sudo -i guix time-machine -C "$channels" -- system build --dry-run "$system"
# Run after checking the plan.
sudo -i guix time-machine -C "$channels" -- system reconfigure "$system"
```

After rebooting, check `uname -r`, `readlink -f /run/booted-system`, and `guix system list-generations`. For rollback or switching to an entire CI-built system generation, see [offline system updates and rollback](offline-updates.md).
