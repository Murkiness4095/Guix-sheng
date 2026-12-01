# 与 debian-sheng 的功能对齐

第一参考是 [nixos-sheng](https://github.com/Murkiness4095/nixos-sheng) 的
`2be57fe7da35b0b98963cc5da233ad6765d5c134`。
[debian-sheng](https://github.com/ianchb/debian-sheng) 的 `a93aaa1`
用于补缺和交叉核对。系统集成按 Guix 和 Shepherd 接口实现。

专有设备移植：固件 blob、非自由内核配置、专有用户态组件按 debian-sheng 的
清单直接使用，不以 Guix 的自由软件默认值为准。

## 基准来源

| 项 | debian-sheng | 本仓库 |
| --- | --- | --- |
| 内核 | 默认使用 `ianchb/sm8550-mainline` 的预编译 release | 按 nixos-sheng `2be57fe` 从 `87ac0f2` 编译，复用 Debian 全量配置及 NixOS 配置片段和源码修改 |
| 内核 ARM64 头文件生成 | NixOS 构建环境能访问 `/bin/sh` | Guix 沙箱改用 Kbuild 的 `$(CONFIG_SHELL)`（CI #44020864761） |
| 固件 | `ianchb/sheng-firmware` | 同源，`packages/firmware.scm` 固定提交 |
| boot.img | `mkbootimg`（header v2） | `packages/mkbootimg-v2.py`，输出与 AOSP 逐字节一致 |
| UCM / 传感器 / 充电 / 指纹 / 笔 | 各 DEBIAN 包 + systemd 单元 | `packages/peripherals.scm` 对应原 NixOS 配方；独立 CI 验证，Shepherd 接线待完成 |
| 指纹构建 | 上游脚本构建 QTEE 后端与 libfprint | Guix 构建 libfprint 时临时将后端目录加入动态库搜索路径（CI #44061201439）；在已安装的 QTEE listener 中加入 Guix glibc RUNPATH（CI #44064086877） |
| 根文件系统 | Debian rootfs + systemd | Guix 镜像 + shepherd |
| 刷机 | `boot.img` + `rootfs.img` 到 `boot`/`userdata` 或 `linux` | `scripts/install-single.sh` / 双系统待做 |

## 已对齐

- 内核上游仓库。
- 固件仓库与提交。
- boot.img header v2 的字段与 AOSP/ debian 的 `mkbootimg` 一致。
- 单系统根分区 `userdata`，双系统根分区 `linux`。

## 已知差异（需逐项消掉）

| 差异 | 原因 | 处理 |
| --- | --- | --- |
| U-Boot defconfig | Debian 直启没有此步骤；NixOS 用 `buildUBoot` | 固定的 U-Boot 提交 `7025b79` 中 `CONFIG_CLK_QCOM_SM8550=y` 重复两次，Guix 构建拒绝重复项（CI #43688501887）；源补丁删除一条，保留同一取值；配置阶段直接调用 make sm8550_defconfig，对齐 NixOS，避开 Guix 额外的一致性检查（CI #43945937332） |
| U-Boot 菜单 | nixos-sheng `2be57fe` 生成 `sheng-bootmenu.env`，通过 `pxe_label_override` 选择世代 | Guix 从 Extlinux 条目生成同格式的主菜单，保留 Fastboot 入口。Extlinux 关闭数字输入提示。镜像、重配和闭包切换实机待验。 |
| 启动方式 | 内核 `Image.gz` + 追加 dtb 的 boot.img，ABL 直接启动，无 initrd；cmdline 仅 `root=PARTLABEL=` | U-Boot → extlinux，内核 `Image` + 独立 `FDT` + Guix initrd | 首个 TTY 沿用 NixOS 的 U-Boot 路线；Debian 直启保留为参考 |
| 根文件系统初始化 | Debian `/sbin/init` | Guix initrd + `gnu.system=` | 镜像构建注册 store 闭包并关闭 WAL，构建后检查 SQLite；旧镜像需单独处理 |
| 用户态服务：systemd 单元 | Guix 用 shepherd | 按 `services/` 逐项等价实现 |
| 桌面：debian 可选 GNOME/KDE/server | Guix 提供 tty/kde/gnome/niri/noctalia | 保留现有变体，功能对齐 debian 的 server/GNOME/KDE |

## 记录规则

- 新增或消除差异时更新本表，并在 `TODO.md` 保留对应待办。
- 参考的 debian-sheng 版本变化时，重新核对内核分支、配置和固件提交。

## 外设服务接线

`sheng-os` 可用 `#:vendor-services? #t` 接入首批外设配置。当前包括
合并板级和通用 UCM2 配置后的 `ALSA_CONFIG_UCM2`，以及等待触控驱动
节点后启动 THP 的 Shepherd 服务，以及 FastRPC 的可写 SSC 注册表、
传感器代理及其 udev、D-Bus、Polkit 接线。参考 nixos-sheng 的
`modules/audio.nix`、`modules/firmware.nix` 和 THP systemd 单元。
默认 TTY 首启镜像仍可单独验证。WirePlumber、HiFi 启动应用、
指纹、充电和其余设备服务待接线，实机触控和音频待验证。

根分区扩容参照 nixos-sheng `2be57fe` 的 `modules/hardware.nix` 中
`fileSystems."/".autoResize`。Guix 由 Shepherd 在根分区挂载和 udev 就绪后
运行 `resize2fs`。只有当前可写的 ext4 根挂载与工作流对应的
`userdata` 或 `linux` 指向同一设备时才扩容。每次启动均可安全重试。

`libssc` 仍固定到 nixos-sheng 使用的 `033e2a32095c024d6dbdfb1d4ae1db4a94be32f1`。
由于 GitHub runner 多次从 Codeberg 下载返回 504（如 #44161062321），
仓库保存原始归档，SHA-256 为
`80eb911009fccea52ab0ea0dcc78572a00757abd840e8dc81e9b72cd230526b8`。
QMI 重试补丁在解包后应用。

## 键盘盖认证

参考 nixos-sheng `2be57fe7da35b0b98963cc5da233ad6765d5c134` 的固件模块。所有 Guix 镜像默认由 Shepherd 启动 QTEE 安全文件系统配置、QTEE 监听器和 `xiaomi_devauth`。认证程序沿用固定源码与 `devauth.mbn`，通过 `/dev/nanosic_auth` 与驱动通信。QTEE 运行时仍来自现有 sheng-fingerprint 软件包。待验证实机认证和键盘空闲后输入。

## NixOS 板级服务核对

Niri 会话显式 include 外设启动配置，在启用 `vendor_services` 时启动手写笔状态托盘和键盘麦克风静音辅助程序。此前仅安装 XDG autostart 条目，当前 niri 启动接线没有运行这些条目。此修复待 CI 和实机验证，参考版本仍为 `2be57fe`。

| 功能 | 当前 Guix 状态 |
| --- | --- |
| 键盘盖 | 认证接线在 `codex/keyboard-auth` 验证中。折叠角度策略接入 `vendor_services`。麦克风静音灯同步和背光权限规则还未接线。 |
| 音频 | 板级 UCM 需启用 `vendor_services`。WirePlumber 板级规则和开机 HiFi verb 尚未接入。 |
| 触控、触控笔、传感器 | THP、FastRPC 和传感器代理需启用 `vendor_services`。桌面镜像启用同一选项时启动触控笔状态托盘。 |
| 指纹和充电 | MIPPS 充电认证规则接入 `vendor_services`。fprintd 后端和固件路径、充电模式服务尚未接到系统。 |
| 摄像头 | 尚未接入 libcamera/WirePlumber 摄像头发现及 Qt GStreamer 环境。 |
| 桌面与存储 | 已接入内部 UFS 维护分区隐藏规则。KDE 登录界面的屏幕键盘尚未接入。 |
| 双系统与更新 | extlinux 和根分区扩容已接线。启动槽成功标记仍是骨架。旧 CI 镜像的 store 数据库注册阻碍现有世代的可靠滚动更新。EFI 在单独分支。 |

外设扩展继续参考 nixos-sheng `2be57fe`。`vendor_services` 启用 HiFi UCM 初始化、WirePlumber 音频规则、键盘灯权限和按内核参数启动的充电界面。桌面同时启用键盘静音灯辅助程序、摄像头配置和板级 fprintd 服务。接线待 CI 构建和实机验收。

Niri 的自动登录与 greeter 入口统一通过 `dbus-run-session` 启动；启动程序等待 PipeWire socket 后启动 Pulse 兼容服务和 WirePlumber，再启动 noctalia 与可选外设程序。实机确认原镜像没有用户 D-Bus 和音频进程。Zed 包显式提供 Mesa Freedreno ICD，实机指定该驱动后创建窗口成功。上述改动待新 CI 镜像和重启验收。

桌面镜像增加微软官方 ARM64 VS Code 1.147.0，固定发布提交 `8a14f0cc1b08d531eb83255ea3764ae22aa932b5` 与 SHA-256 `b137f53a29a1debf9fc30027823556863202f94c10d924dd70f2d2370795412d`。通过原生 Wayland 启动并启用 Wayland IME。Zed 的 Wayland 触屏支持由上游 issue #13698 跟踪，当前未将 Zed 宣称为已通过触屏验收。

## 2026-11-22 对齐复核

基准仍为 nixos-sheng `2be57fe7da35b0b98963cc5da233ad6765d5c134`。

- MiPPS 原规则使用 `SYSTEMD_WANTS`，`--usb-online-trigger` 也调用 systemctl。Guix 改由 udev 写入请求文件、Shepherd 监视请求并通过 flock 调用固定版本认证程序。尚待原装充电器下确认协商结果和实际功率。
- 未对齐：`modules/boot-slot.scm` 仍为空实现，没有 NixOS 的 qbootctl 成功标记。SDDM 虚拟键盘接线仍缺少 NixOS 的 kwin input-method 配置。可选 tmpfs-root/preservation 与 Nix bootstrap 属于不同系统机制，未移植。
- 相机 Guix 的 GStreamer plugin union 缺少 NixOS 使用的 libcamera 项，补入。实际相机画面、指纹识别、传感器旋转、充电功率、长期休眠和键盘稳定性仍未完成验收。
- “已打包”“已接线”“实机功能通过”分别记录，当前不能宣称完全对齐。

设备仓库使用上游 niri 默认配置并追加内屏 120Hz、Xwayland 和外设启动接线。个人主题、壁纸、logo、快捷键与辅助包由独立 Guix-config 管理。

## 2026-11-22 逐模块复核与补线

以下表格更新前文的旧状态。固定参考为远程 main 与本地一致的 `2be57fe7da35b0b98963cc5da233ad6765d5c134`，未升级板级源码。

| NixOS 模块 | Guix 对应及本轮处理 | 验证范围 |
| --- | --- | --- |
| hardware | sheng/system.scm，统一追加 DSI-1 120Hz 内核模式请求；niri 另有 compositor 输出模式 | compositor 可自行选择模式，KDE/GNOME 仍待实机确认 |
| boot-slot | modules/boot-slot.scm 从空实现改为 Shepherd oneshot，调用 qbootctl 0.2.2 -m | 固定归档 SHA-256，尚未构建及实机写槽位验证 |
| serial-console | services/serial-console.scm，USB agetty 登录与 g_serial.use_acm=1 | 尚未实机验证 |
| firmware | 现有 FastRPC、SSC、THP、QTEE、键盘认证、指纹、充电、LED/折叠服务 | 已有接线不等于完整功能验收 |
| firmware/MiPPS | 保留上游 online debounce 与通知处理，Python 调度入口改为 Shepherd 请求文件；Type-C attach 直接请求认证，flock 排他执行 | 补丁 dry-run 通过，快充功率待验证 |
| Bluetooth | nixos-sheng 默认启用蓝牙；Guix 显式启用 BlueZ 的 `AutoEnable`，使控制器开机自动上电 | 手写笔已配对后重启自动重连待实机验证 |
| audio | UCM union、HiFi verb、Speaker/Mic3、WirePlumber 节点规则 | niri 热修复已枚举音频节点，实际播放待验收 |
| camera | WirePlumber libcamera monitor 与 GStreamer 插件搜索路径 | 已补 libcamera，画面待验收 |
| internal-storage | 维护分区 UFS+GPT 过滤规则一致 | 源码核对 |
| virtual-keyboard | pinned Guix SDDM 服务默认使用 X11 greeter，不能直接套用 NixOS KWin compositor 字段；改为 Qt6 virtualkeyboard 插件封装及 InputMethod 配置 | 适配实现，登录界面待验收 |
| extlinux/image | 现有 Guix 世代菜单、闭包注册和 ext4 提取 | 旧 TTY 有 CI/实机记录，本次未构建 |
| desktop | 原生 Guix KDE/GNOME 服务，niri 自有用户 D-Bus、音频、托盘和 Xwayland 接线 | 不安装个人主题或壁纸 |
| 电源档位 | 参考 nixos-sheng 固定 nixpkgs 的 GNOME/Plasma 默认服务，在 Guix 的 niri、KDE 和 GNOME 镜像启用 power-profiles-daemon | Snapdragon 驱动支持的档位及实际调频效果待实机验证 |
| tmpfs-root / preservation | NixOS 可选持久化布局尚未提供 Guix 对应开关 | 明确未对齐，普通 ext4 root 不依赖该特性 |
| nix-bootstrap | Nix daemon 的初始化属于 NixOS 专属机制 | Guix 使用镜像 store DB 注册及 Guix daemon |

全部代码本轮仅进行语法读取、差异检查及 MiPPS 补丁匹配检查，未启动构建。不能据此宣布全功能对齐或实机验收完成。

## CI 工作流

参考 nixos-sheng `2be57fe7da35b0b98963cc5da233ad6765d5c134` 的单系统、双系统与独立 EFI 实验结构。Guix 保留 `build-single` 和 `build-dual`，将外设包编译和个人配置样板求值合入 `build-single` 的 push/PR 检查。样板现在使用当前 checkout 和 CI 固定的 Guix、midnight，原手动工作流对已发布固定 Guix-sheng 频道的集成检查退役。push 和 PR 验证镜像声明并构建、导出 TTY 系统闭包。手动默认 none，仅导出 TTY 闭包；显式选择变体才生成可刷镜像。镜像封装失败时，仍可保存已经构建的系统闭包缓存。自动检查与手动构建使用不同并发组。旧 Guix EFI bundle 在当前分支无工作流文件，GitHub 上保留的是禁用的历史入口。

niri 系统默认文件管理器改为固定 Guix 频道的 PCManFM-Qt 2.4.0，随系统提供 Qt Wayland 后端。平板的 ARM64 dry-run 确认该包可从 substitute 下载。此变更移除了 niri 通过 Thunar 引入 GVfs、GNOME Online Accounts 与 WebKitGTK 的依赖路径。

## Noctalia 桌面变体

固定的 nixos-sheng 板级基准 `2be57fe` 未提供 Luciole 或 Umbriel 接线。Guix 的 niri 镜像改用 Luciole 打开文件夹，新增同为 sheng 定制的 Umbriel 镜像，支持 `userdata` 和 `linux` 两种根分区布局。Umbriel 使用 Noctalia Shell、Luciole、Noctalia Greeter，以及 Umbriel 的 XDG portal，复用 niri 的 PipeWire、输入法和可选外设会话启动逻辑，并请求 DSI-1 的 120 Hz 模式。

Umbriel（`d3bff0f`）、其 portal（`5695142`）、Noctalia Shell 和 Greeter 复用固定的 midnight `8e0dc3c5d2942ab3ff0b558c2a1a262ac94fec23`。Luciole 配方取自 midnight `59e22d16b68517b805c0f59a0e5a14f0e9b3f97f`，源码固定为 `dacbc1d62c3903723ca8e622bb51ae0a85e47475`，关闭构建机专用 CPU 优化，以便 CI 产物用于平板。

ARM64 CI 的 Git checkout 失败后，Luciole、Umbriel、Umbriel portal 与 libdisplay-info 改用同一提交或标签的上游源码归档及固定 SHA-256。Umbriel 和 portal 保留 Midnight 的构建配方。

Luciole 的 GVfs 在 niri 和 Umbriel 使用关闭 GOA、Google Drive、OneDrive 后端的变体，继续提供回收站、SFTP、SMB 等后端。GNOME 镜像不使用该变体。

## 板级重启目标

NixOS 通过 systemd 传递重启参数。参考 nixos-sheng `c3c126f0fc372968719f0856ec8631e0e45fe25c` 的板级内核配置，Guix 沿用固定内核 `dad79b2aad08bfda4c18be5e1252d493ca58c5f7` 的 PMIC NVMEM 重启模式。该内核的板级设备树提供 `bootloader` 和 `recovery`。Guix 在 Shepherd 的关机路径末尾传递所选目标，并在关机前检查驱动已绑定。两个模式均已在单系统 TTY 实机验证。
