# Noctalia desktops on sheng

English · [简体中文](noctalia.md)

The niri image runs Noctalia Shell and uses Luciole to open folders. The Umbriel image brings together Umbriel, Noctalia Shell, Luciole, and Noctalia Greeter. Umbriel also includes its XDG desktop portal and selects Luciole for portal file dialogs.

## Build and install

In GitHub Actions, select `image=niri` or `image=umbriel`. Use the boot and root images from the same successful run. Set `auto_login=false` to sign in through Noctalia Greeter. [CI guide](CI.en.md)

| Guix root partition | Workflow | Boot image | niri root image | Umbriel root image |
| --- | --- | --- | --- | --- |
| `userdata` | `build-single` | `sheng-boot.img` | `single-niri.sparse.img` | `single-umbriel.sparse.img` |
| `linux` | `build-dual` | `sheng-boot-dual.img` | `dual-niri.sparse.img` | `dual-umbriel.sparse.img` |

For a first installation, back up the target partitions and follow the installation guide for your layout. Substitute the matching desktop root image for the TTY example. Flashing erases the target root partition. [Single-system installation](boot-chain.en.md) · [Dual boot](dual-boot.en.md)

For an existing Guix installation, use the matching signed system closure to update and keep your data and previous generations. For example, the single-system Umbriel archive is `single-umbriel.nar.zst`. [Offline updates and rollback](offline-updates.en.md)

## Package sources and device settings

The existing Midnight pin `8e0dc3c5d2942ab3ff0b558c2a1a262ac94fec23` provides Noctalia Shell, Noctalia Greeter, Umbriel (`d3bff0f`) and its portal (`5695142`). The Luciole recipe comes from Midnight `59e22d16b68517b805c0f59a0e5a14f0e9b3f97f` and pins Luciole source `dacbc1d62c3903723ca8e622bb51ae0a85e47475`. CPU tuning for the build machine is disabled for the tablet build. [Luciole package](../packages/luciole.scm) · [Board alignment record](debian-alignment.md)

The two sessions share the PipeWire and input method startup code. Umbriel also requests the tablet's `3048x2032@120` mode for `DSI-1`. Its user configuration at `~/.config/umbriel/config.toml` takes precedence over the system default.

The niri and Umbriel images use GVfs with its online-account, Google Drive, and OneDrive backends disabled. Trash, SFTP, and SMB remain available.
