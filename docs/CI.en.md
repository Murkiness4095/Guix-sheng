# CI and dependency updates

[简体中文](CI.md)

## Image builds

Both image workflows run on ARM64. Select the workflow that matches the target root partition.

| Root partition | Workflow | Boot image | TTY root image |
| --- | --- | --- | --- |
| `userdata` | `build-single` | `sheng-boot.img` | `single-tty.sparse.img` |
| `linux` | `build-dual` | `sheng-boot-dual.img` | `dual-tty.sparse.img` |

Run the workflows from [GitHub Actions](https://github.com/Murkiness4095/Guix-sheng/actions). The manual default, `image=none`, exports a TTY update closure. Choose `image=tty` for initial device validation. Use the boot and root images from the same run. The dependency-update image disables automatic login so the device can be tested at the `login:` prompt. Manual builds still enable automatic login by default.

CI writes the build-time login settings to `images/settings.scm`. A password entered through workflow inputs is visible in run metadata.

`channels.scm` pins Guix and Midnight. CI caches the Guix profile, the kernel, and system store closures separately. Guix recalculates store paths and can reuse matching items from an older cached closure.

## Scheduled updates

`Update dependencies` runs on Fridays at 10:23 Beijing time (02:23 UTC). It also supports manual dispatch. Guix and the board kernel are proposed in separate PRs. Guix channel authentication remains enabled, and the main and minimal-example pins are updated together. Kernel updates require a newer `sheng-X.Y.Z` upstream default branch with a matching kernel version. Midnight, U-Boot, firmware, and board tools are updated as needed.

The current workflow dispatches a single-system TTY build. The PR status `sheng/dependency-build` links to that run. The merge workflow checks the tested commit and paired images, then refreshes and rebuilds a candidate if it is behind `main`. A failed build leaves the PR open. Successful CI establishes image readiness. Record real-device login separately in the [handover](HANDOVER.md).

## Native GitHub auto-merge

The migration uses a dedicated GitHub App with write access to Contents and Pull requests for Guix-sheng. The repository supplies `SHENG_UPDATE_APP_CLIENT_ID` as an Actions variable and `SHENG_UPDATE_APP_PRIVATE_KEY` as an Actions secret.

1. Let the old dependency PR finish before switching.
2. Enable **Allow auto-merge**. Configure a ruleset on `main` that requires the GitHub Actions check **Single-system ARM64** and requires branches to be up to date. This rule also applies to regular PRs.
3. Set `SHENG_NATIVE_AUTO_MERGE=true`. Run **Update dependencies** when a newer pin is available. Confirm that the App's PR runs the native check, uploads both TTY images, and merges after passing on the latest base.

On a dependency PR, **Single-system ARM64** verifies that both image files are nonempty and uploads them from the build runner. A push to `main` refreshes outdated open PRs with auto-merge enabled. The App's branch update triggers another PR build. The existing dispatch and status-reporting flow continues until native mode is enabled.

## Troubleshooting

Open the run linked from the PR and start with the first failing step. If the system closure built successfully, check image packaging and artifact upload. Build diagnostics appear in `sheng-*-system-build-diagnostics` when the closure fails. For device-side updates and rollback, see the [offline update guide](offline-updates.md).
