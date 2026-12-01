# Single-system installation and first boot

English · [简体中文](boot-chain.md)

ABL loads a version 2 Android boot image containing board-specific U-Boot. U-Boot locates the root partition by its GPT name and uses `/boot/extlinux/extlinux.conf` to load the kernel, initrd, and device tree from the Guix store.

## Install on userdata

Run `build-single` with `image=tty` for a console image, or select a desktop variant. Download `sheng-boot.img` and the corresponding `single-*.sparse.img` from the same successful run. Back up the target partitions and boot slots, and verify that the expanded sparse image fits in `userdata`. [CI guide](CI.en.md) · [Noctalia desktop images](noctalia.en.md)

This command writes both boot slots and erases `userdata`. To keep Android or NixOS, use the instructions for your partition and slot layout. [Dual-boot installation](dual-boot.en.md)

With the tablet in ABL fastboot, run the installer from the repository checkout. The example uses the TTY root image.

```sh
scripts/install-single.sh sheng-boot.img single-tty.sparse.img
fastboot reboot
```

The system expands the ext4 root filesystem to the partition boundary on first boot. Check its size with `df -h /` after signing in.

## Verify first boot

1. Check the U-Boot menu and its fastboot entry.
2. With automatic login disabled, sign in at `login:` on TTY or through the greeter on a desktop image.
3. Run `uname -r` and `findmnt /` to confirm the kernel and root partition, and check that `/gnu/store` is readable.
4. Record the run, artifacts, and device result. If boot fails, record the last visible menu or log line. [Maintainer handover](HANDOVER.md)

To return to ABL fastboot from Guix, run `sudo reboot` and select **Reboot to fastboot (bootloader)** in U-Boot.
New system generations support `sudo sheng-reboot bootloader` for ABL fastboot and `sudo sheng-reboot recovery` for an installed, bootable recovery. Both commands check the driver and shut down through Shepherd. Both targets were verified on a tablet running the single-system TTY image.
