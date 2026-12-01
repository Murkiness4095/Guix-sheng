# Dual-boot installation and switching

English · [简体中文](dual-boot.md)

ABL selects an operating system by its A/B slot. Guix's U-Boot reads extlinux from the root partition identified by its boot image. [Pinned nixos-sheng reference](https://github.com/Murkiness4095/nixos-sheng/blob/2be57fe7da35b0b98963cc5da233ad6765d5c134/docs/dual-boot.md)

| Guix root partition | Workflow | Boot image | TTY root image |
| --- | --- | --- | --- |
| `userdata` | `build-single` | `sheng-boot.img` | `single-tty.sparse.img` |
| `linux` | `build-dual` | `sheng-boot-dual.img` | `dual-tty.sparse.img` |

Use both files from the same successful run. Back up the target root partition, boot slot, and DTBO. Confirm the expanded sparse image fits and that `fastboot devices` lists only the target tablet. The commands below erase the named root partition, including any existing data. The single-system helper writes both boot slots.

## Keep NixOS on linux

This layout has booted on hardware with NixOS on slot B and `linux`, its EFI files on `sheng-esp`, and Guix on slot A and `userdata`. If NixOS uses slot A, adjust the A/B suffixes and active slot to match your device.

```sh
fastboot erase dtbo_a &&
fastboot flash boot_a sheng-boot.img &&
fastboot erase userdata &&
fastboot flash userdata single-tty.sparse.img &&
fastboot set_active a &&
fastboot reboot
```

## Keep Android on slot A

This layout assumes a bootable Android slot A and an existing `linux` partition available for Guix. Guix on slot B with this layout still needs hardware validation.

```sh
fastboot erase dtbo_b &&
fastboot flash boot_b sheng-boot-dual.img &&
fastboot erase linux &&
fastboot flash linux dual-tty.sparse.img &&
fastboot set_active b &&
fastboot reboot
```

For a desktop installation, use the corresponding root image for the same layout. To switch systems, return to ABL fastboot, run `fastboot set_active a` or `fastboot set_active b` for the destination, and reboot. [Desktop image names](noctalia.en.md) · [First-boot checks](boot-chain.en.md#verify-first-boot)
