# CI、固定频道与缓存

[English CI guide](CI.en.md)

`build-single` 对应 `userdata`，`build-dual` 对应 `linux`。两条工作流均使用 ARM64 runner。自动运行求值四种镜像声明并构建 TTY 系统闭包。单系统工作流另外检查个人配置样板和外设包，双系统工作流验证自身配置。手动运行默认 `image=none`，只导出 TTY 更新闭包。显式选择镜像时，先构建该系统闭包，再封装可刷 rootfs。自动运行和手动运行使用不同并发组。

`channels.scm` 固定 Guix 和 midnight。缓存分别保存已编译的 Guix profile、板级内核和系统 store 闭包。系统闭包的精确键按架构、变体、布局和源码区分。精确键未命中时，依次尝试同布局旧缓存、另一布局的同变体缓存、旧版共享缓存。Guix 按当前声明计算 store 路径并复用匹配的项。系统闭包已构建成功而镜像封装失败时，仍可保存已完成的闭包缓存。

CI 将登录账号、密码哈希、自动登录和外设开关写入临时 `images/settings.scm`。手动输入的初始密码会出现在运行元数据中。本地构建无该文件时使用 `images/base.scm` 的默认值。

| 产物 | 内容 |
| --- | --- |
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

每个更新 PR 创建或刷新后，工作流主动派发候选分支的 `build-single`，
输入 `image=tty` 和 `auto_login=false`。构建成功且同一轮包含 `sheng-boot.img` 和
`single-tty.sparse.img` 时，自动合并流程会检查 PR 仍指向已验证的提交，且该提交包含当前 `main`。
同一时间只处理一个自动合并。候选落后时更新 PR 分支并重新派发 TTY 构建，
候选在新基线上通过后才 squash 合并。
构建失败时保留 PR 供手动排查。实机 `login:` 验收结果单独记入交接记录。
PR 列表通过 `sheng/dependency-build` 显示构建状态，并链接到对应的 Actions 运行。
涉及板级配置或补丁差异时同步更新 `debian-alignment.md`。
此工作流需要仓库允许 GitHub Actions 创建 PR。

### 切换 GitHub 原生自动合并

依赖更新 PR 的 `Single-system ARM64` 检查会关闭自动登录，构建单系统 TTY，
确认两个镜像文件均非空并上传。此检查在每个 PR 都会报告，便于配置为必需检查。

1. 将更新 App 安装到 Guix-sheng，授权 Contents 和 Pull requests 写入。
   设置仓库变量 `SHENG_UPDATE_APP_CLIENT_ID` 和 Actions secret
   `SHENG_UPDATE_APP_PRIVATE_KEY`。
2. 等旧流程创建的更新 PR 处理完毕。启用仓库 Allow auto-merge，
   对 `main` 启用 Ruleset，把 GitHub Actions 的 `Single-system ARM64`
   设为必需检查，并开启 Require branches to be up to date before merging。
   这条规则也适用于普通 PR。
3. 设置仓库变量 `SHENG_NATIVE_AUTO_MERGE=true`。
   手动运行 `Update dependencies`，有新版本时核对 App PR 的原生检查和配对镜像。
   `main` 更新后，工作流用同一个 App 同步落后的自动更新分支并触发新的 PR CI。

启用原生模式前，现有派发、状态回写和合并流程继续处理更新。
迁移逻辑参考 nixos-sheng 的 `update-dependencies.yml`，文件 Git 对象
`43f025405a564908c931f426a5465b8fe81660ff`。
