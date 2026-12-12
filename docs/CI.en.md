# CI and dependency updates

[简体中文](CI.md)

## Image builds

Both image workflows run on ARM64. Select the workflow that matches the target root partition.

| Root partition | Workflow | Boot image | TTY root image |
| --- | --- | --- | --- |
| `userdata` | `build-single` | `sheng-boot.img` | `single-tty.sparse.img` |
| `linux` | `build-dual` | `sheng-boot-dual.img` | `dual-tty.sparse.img` |

Run the workflows from [GitHub Actions](https://github.com/Murkiness4095/Guix-sheng/actions). The manual default, `image=none`, exports a TTY update closure. Choose `image=tty` for initial device validation. Use the boot and root images from the same run. The dependency-update image disables automatic login so the device can be tested at the `login:` prompt. Manual builds still enable automatic login by default.

Choose `image=niri` for niri with Luciole or `image=umbriel` for the Umbriel desktop. A successful manual image run publishes `sheng-single-images` or `sheng-dual-images` with the boot and root images, plus the corresponding signed closure artifact. [Noctalia desktop image names](noctalia.en.md)

CI writes the build-time login settings to `images/settings.scm`. A password entered through workflow inputs is visible in run metadata.

`channels.scm` pins Guix and Midnight. CI caches the Guix profile, the kernel, and system store closures separately. Guix recalculates store paths and can reuse matching items from an older cached closure.

Both image workflows publish [`sheng-kernel-closure`](kernel-update.en.md) with the signed kernel archive and its build metadata.

## Scheduled updates

`Update dependencies` runs on Fridays at 10:23 Beijing time (02:23 UTC). It also supports manual dispatch. Guix and the board kernel are proposed in separate PRs. Guix channel authentication remains enabled, and the main and minimal-example pins are updated together. Kernel updates require a newer `sheng-X.Y.Z` upstream default branch with a matching kernel version. Midnight, U-Boot, firmware, and board tools are updated as needed.

## Native GitHub auto-merge

The dedicated **Guix-sheng Dependency Updates** App opens PRs and enables GitHub squash auto-merge. It has Contents and Pull requests write access for Guix-sheng. The repository supplies `SHENG_UPDATE_APP_CLIENT_ID` as an Actions variable and `SHENG_UPDATE_APP_PRIVATE_KEY` as an Actions secret.

The [main branch ruleset](https://github.com/Murkiness4095/Guix-sheng/rules/28387141) requires an up-to-date branch and both ARM64 checks. **Single-system ARM64** disables automatic login for dependency PRs, verifies both TTY images are nonempty, and uploads them. **Dual-system ARM64** validates dual-system configuration and exports an update closure. To build a flashable dual-system image, dispatch `build-dual` with `image=tty`.

A push to `main` refreshes outdated dependency PRs with auto-merge enabled and triggers fresh PR checks. A failed build leaves the PR open. Record real-device login separately in the [handover](HANDOVER.md).
Pull requests limited to Markdown documentation report both required checks as skipped. Dependency, script, and workflow changes still run the ARM64 builds.

## Troubleshooting

Open the run linked from the PR and start with the first failing step. If the system closure built successfully, check image packaging and artifact upload. Build diagnostics appear in `sheng-*-system-build-diagnostics` when the closure fails. For device-side updates and rollback, see the [offline update guide](offline-updates.en.md).

Image jobs restore their store cache before the desktop checks. A desktop cache miss can fall back to the TTY store closure for common items. The boot image has its own cache per layout. The signed system cache is saved before image packaging and reused as the update archive when the boot system path matches. Image logs time root filesystem generation, store registration and validation, and sparse conversion separately.

Single- and dual-system builds now share one system cache per desktop variant. niri and Umbriel also share an archive of their common Noctalia packages. If the pinned Guix profile cache is missing, the job tries the signed profile from the latest release with a matching channel lock. The Git checkout cache and guix pull are used if neither source can be imported. Temporary Ubuntu package index errors are retried before Guix installation.

Manual image runs evaluate their selected system through the actual build. Push and PR runs retain image dry-run checks. The built-in images build Guix’s ext4 partition directly. The packager falls back to extracting the ext4 partition from a disk image if it cannot identify the partition derivation. Image uploads use ZIP level 1. Kernel and Guix profile archives can be reused when the cached outputs and signing key match.

Guix and kernel updates share one proposal slot. The scheduled run checks Guix first and tries the kernel if no Guix candidate is available. When an automatic update merges, the workflow checks the other dependency against the current default branch. An open update PR keeps its slot and any manual fixes. Manual dispatch can select which dependency to check when the slot is free.

GitHub blocks `pull_request_target` by default in public repositories since 2026-12-02. The repository Actions event policy allows `push`, `schedule`, `workflow_dispatch`, and `pull_request_target` only for `update-dependencies.yml`; removing it makes post-merge runs fail at startup.

Ordinary PRs run the explicit Greeter and peripheral package builds when the changed files affect them. Both required ARM64 checks and their system evaluation remain in place.

## Kernel releases

A push to `main` that changes the board kernel version starts **Publish kernel release**. The workflow builds TTY, niri, Umbriel, KDE and GNOME for both layouts at the same commit with automatic login enabled. It publishes `sheng-<version>-r1` after all ten builds and asset checks pass. Each image build starts verification and draft uploads as soon as it succeeds, overlapping uploads with the remaining builds. Download single-system `flash-userdata-*.zip`, dual-system `flash-linux-*.zip`, signed `closure-*.zip` bundles, the standalone kernel closure, one `sheng-guix-profile.zip` per release, and `SHA256SUMS` directly from the release **Assets**. ZIPs that exceed GitHub's single-asset size limit are split. Desktop and configuration updates continue through Actions artifacts.

To publish updated images for the same kernel, run **Publish kernel release** on `main` with an unused `release_revision` starting at `2`. The workflow builds all ten layouts and profiles and publishes them under a separate tag.
