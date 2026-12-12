# CI、固定频道与缓存

[English CI guide](CI.en.md)

`build-single` 对应 `userdata`，`build-dual` 对应 `linux`。两条工作流均使用 ARM64 runner。自动运行求值镜像声明并构建 TTY 系统闭包。单系统工作流另外检查个人配置样板和外设包，双系统工作流验证自身配置。手动运行默认 `image=none`，只导出 TTY 更新闭包。显式选择镜像时，先构建该系统闭包，再封装可刷 rootfs。自动运行和手动运行使用不同并发组。手动选择 `image=niri` 或 `image=umbriel` 可构建相应的桌面镜像。 [Noctalia 桌面产物](noctalia.md)

`channels.scm` 固定 Guix 和 midnight。缓存分别保存已编译的 Guix profile、板级内核和系统 store 闭包。系统闭包的精确键按架构、变体、布局和源码区分。精确键未命中时，依次尝试同布局旧缓存、另一布局的同变体缓存、旧版共享缓存。Guix 按当前声明计算 store 路径并复用匹配的项。系统闭包已构建成功而镜像封装失败时，仍可保存已完成的闭包缓存。

CI 将登录账号、密码哈希、自动登录和外设开关写入临时 `images/settings.scm`。手动输入的初始密码会出现在运行元数据中。本地构建无该文件时使用 `images/base.scm` 的默认值。

| 产物 | 内容 |
| --- | --- |
| `sheng-kernel-closure` | 签名内核闭包、输出路径、构建提交、频道锁定、公钥和校验和。见[内核闭包导入](kernel-update.md) |
| `sheng-single-closures` / `sheng-dual-closures` | 系统路径、签名系统及 Guix profile 归档、公钥、校验和 |
| `sheng-single-images` / `sheng-dual-images` | 手动镜像构建的开机镜像与 sparse rootfs |
| `sheng-*-system-build-diagnostics` | 系统闭包失败时的诊断日志 |

镜像脚本从分区表定位 ext4，检查启动配置并完成 store 数据库注册，再生成 Android sparse 镜像。失败时先定位第一个失败步骤。若系统闭包通过，再检查镜像封装和上传结果。平板端见[闭包更新与回退](offline-updates.md)。

## 依赖更新

`Update dependencies` 每周五北京时间 10:23 运行，也支持手动触发。
Guix 主频道与板级内核分别开 PR，提交号或归档哈希写进 PR。
Guix 频道保留签名认证，根目录与最小示例的固定提交一起更新。
内核只在上游默认分支切到更高版本的 `sheng-X.Y.Z` 时更新，继续用 Guix 配方构建。
Midnight、U-Boot、固件和板级工具按需审查。

更新工作流使用独立的 **Guix-sheng Dependency Updates** App 开 PR 并启用 GitHub squash 自动合并。
仓库配置 `SHENG_UPDATE_APP_CLIENT_ID` 和 Actions Secret `SHENG_UPDATE_APP_PRIVATE_KEY`。
App 仅授权本仓库，具有 Contents 和 Pull requests 写入权限。

`main` 的[分支规则](https://github.com/Murkiness4095/Guix-sheng/rules/28387141)
要求候选基于最新 `main`，且通过 `Single-system ARM64` 和 `Dual-system ARM64` 检查。
单系统依赖 PR 构建会关闭自动登录，确认并上传非空的 `sheng-boot.img` 和
`single-tty.sparse.img`。双系统 PR 构建验证配置并导出更新闭包。
可刷双系统镜像由手动运行 `build-dual` 并选择 `image=tty` 生成。

`main` 更新时，工作流会同步落后的自动更新 PR 并触发新一轮 PR CI。
构建失败时保留 PR，从第一处失败排查。实机 `login:` 结果单独记入交接记录。
纯 Markdown 文档 PR 会报告两项必需检查为跳过，依赖、脚本和工作流改动仍跑 ARM64 构建。
涉及板级配置或补丁差异时同步更新 [debian-alignment.md](debian-alignment.md)。

镜像任务先恢复 store 缓存再检查桌面包。桌面缓存未命中时可导入 TTY 闭包来复用公共项。开机镜像按布局单独缓存。系统闭包在镜像封装前签名并缓存，开机系统路径相同时直接复用为更新归档。镜像日志分别记录根文件系统生成、store 注册与校验、sparse 转换耗时。

同一桌面变体的单、双系统共用一份系统缓存。niri 和 Umbriel 另共用一份 Noctalia 包归档。Guix profile 缓存被清理后，尝试从频道锁匹配的最新 Release 恢复签名归档。两处均无法导入时才恢复 Git checkout 缓存并运行 guix pull。Ubuntu 软件包索引临时错误会在安装 Guix 前重试。

手动构建通过实际构建验证所选镜像，push 和 PR 保留镜像 dry-run 检查。仓库自带镜像直接构建 Guix 的 ext4 分区产物。无法识别分区派生时，从整盘镜像提取 ext4。镜像上传使用 ZIP level 1。内核和 Guix profile 的缓存输出及公钥匹配时直接复用签名归档。

Guix 和内核更新共用一个候选名额。定时任务先检查 Guix，没有候选再检查内核。自动更新 PR 合并后，工作流从最新默认分支检查另一项。已有更新 PR 时保留其候选及手工修正。名额空闲时，手动触发可指定要检查的依赖。

公共仓库的 `pull_request_target` 自 2026-12-02 起默认被 GitHub 阻止。仓库的 Actions event policy 仅对 `update-dependencies.yml` 放行 `push`、`schedule`、`workflow_dispatch` 和 `pull_request_target`；删除该策略会让合并更新 PR 后的运行在启动阶段失败。

普通 PR 按改动范围运行 Greeter 和外设包的专项构建。两项必需的 ARM64 检查及系统求值继续执行。

## 内核 Release

`main` 的板级内核版本变化时触发 **Publish kernel release**。同一提交构建两种布局的 TTY、niri、Umbriel、KDE 和 GNOME，默认开启自动登录。十套构建及产物校验通过后，才发布 `sheng-<version>-r1`。每套构建通过后立即校验并上传到草稿，上传和其余镜像构建可以并行。可在 Release 的 **Assets** 直接下载单系统 `flash-userdata-*.zip`、双系统 `flash-linux-*.zip`、签名更新闭包 `closure-*.zip`、独立内核闭包、每版一份 `sheng-guix-profile.zip` 和 `SHA256SUMS`。超过 GitHub 单附件上限的 ZIP 分卷上传。桌面与配置更新继续通过 Actions 产物交付。

同一内核需要重发镜像时，可在 `main` 手动运行 **Publish kernel release**，填写尚未使用的 `release_revision`（从 `2` 开始）。新版使用独立标签并重新构建十套镜像。
