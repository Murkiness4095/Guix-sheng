# Offline updates and rollback

English · [简体中文](offline-updates.md)

An existing Guix installation can import a signed system closure built by CI. Use an archive for the same root partition layout. Importing a closure keeps existing data and generations. Flashing a sparse root image overwrites them.

## Import a signed closure

Download `sheng-single-closures` or `sheng-dual-closures` from the selected run. Verify the run and the origin of the signing key. This example uses single-system Umbriel.

```sh
set -o pipefail
sha256sum -c SHA256SUMS &&
sudo guix archive --authorize < signing-key.pub &&
zstd -dc single-umbriel.nar.zst | sudo guix archive --import
```

The `guix-*.nar.zst` in the release’s `sheng-guix-profile.zip` or the regular CI bundle contains the pinned Guix profile used in CI. Importing it adds that profile to the store. Choose the executable explicitly when switching generations. [Kernel-only closure](kernel-update.en.md)

## Switch and roll back

The `single-umbriel.system` file records the target store path. Use an installed Guix profile with the `guix-sheng` channel and its `sheng-extlinux` bootloader module.

```sh
sudo env GUIX=/absolute/path/to/guix bash /absolute/path/to/guix-sheng/scripts/sheng-switch.sh "$(cat single-umbriel.system)"
```

The script registers the system generation and switches to it. Before rebooting, verify the system profile and default boot entry. If Guix reports `sheng-extlinux: no such bootloader`, check that the profile contains `gnu/bootloader/sheng.scm`. Standard scripted switching still needs a hardware retest.

Use `guix system list-generations` to list generations. Select one with the volume keys in the U-Boot menu and press the power button to boot. After calling `guix system roll-back` or `guix system switch-generation` directly, run `sudo bash scripts/sheng-bootmenu.sh` from the checkout to refresh the menu before rebooting.
