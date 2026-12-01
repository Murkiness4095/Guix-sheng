# Guix-sheng

English · [简体中文](./README.md)

[English documentation index](docs/index.en.md)

Guix-sheng ports GNU Guix System to the Xiaomi Pad 6S Pro 12.4 (sheng). It uses a [pinned board kernel](packages/kernel.scm), U-Boot, and extlinux. The port follows the board implementation in [nixos-sheng](https://github.com/Murkiness4095/nixos-sheng) and uses [debian-sheng](https://github.com/ianchb/debian-sheng) to fill gaps and cross-check device support.

Single-system TTY boot, automatic login, and manual login have been verified on hardware. A signed niri closure was imported on the tablet and booted as a new system generation. The login fix and the boot menu for older generations still need retesting. See the [peripheral validation record](docs/peripheral-validation.md) for individual device features.

| Task | Guide |
| --- | --- |
| First installation and boot chain | [Single-system installation](docs/boot-chain.en.md) |
| Keep an existing Android or NixOS installation | [Dual-boot guide](docs/dual-boot.en.md) |
| Update an existing installation or roll back | [Offline updates and rollback](docs/offline-updates.en.md), [kernel closure](docs/kernel-update.en.md) |
| Install niri or Umbriel | [Noctalia desktops](docs/noctalia.en.md) |
| Write a custom system configuration | [Minimal example](examples/minimal/README.md) |
| Build, debug, or maintain the port | [English CI guide](docs/CI.en.md), [development guide](docs/DEVELOPMENT.md), [maintainer handover](docs/HANDOVER.md) |
| Review upstream differences and outstanding tests | [Upstream alignment](docs/debian-alignment.md), [TODO](TODO.md) |

## Build images

| Guix root partition | GitHub Actions workflow | Boot image | TTY root image |
| --- | --- | --- | --- |
| `userdata` | `build-single` | `sheng-boot.img` | `single-tty.sparse.img` |
| `linux` | `build-dual` | `sheng-boot-dual.img` | `dual-tty.sparse.img` |

Open [GitHub Actions](https://github.com/Murkiness4095/Guix-sheng/actions), select the workflow, and run it on `main`. The default manual input, `image=none`, exports a TTY update closure. Select `tty`, `niri`, `umbriel`, `kde`, or `gnome` to build a flashable image. Use `tty` for the first device test. Push and PR builds check the system configuration and export closures.

Manual builds default to the username and initial password `sheng`. Automatic login and peripheral services are enabled by default.

## Install or update

For a first installation, use the boot and root images from the same workflow run. Flashing the root image overwrites the target partition. If you are keeping another system, verify the root partition and A/B slot against the [dual-boot guide](docs/dual-boot.en.md) before flashing. An existing Guix installation can be updated in place with a signed closure built for the same layout.

See [LICENSE](LICENSE).
