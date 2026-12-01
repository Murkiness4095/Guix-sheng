# sheng 的 Noctalia 桌面

[English](noctalia.en.md) · 简体中文

niri 镜像运行 Noctalia Shell，默认用 Luciole 打开文件夹。Umbriel 镜像集成 Umbriel、Noctalia Shell、Luciole 和 Noctalia Greeter，并使用 Umbriel 的 XDG portal 和 Luciole 文件选择器。

## 构建与安装

在 GitHub Actions 选择 `image=niri` 或 `image=umbriel`。开机镜像和根镜像取自同一轮成功构建。设置 `auto_login=false` 可从 Noctalia Greeter 登录。 [CI 指南](CI.md)

| Guix 根分区 | 工作流 | 开机镜像 | niri 根镜像 | Umbriel 根镜像 |
| --- | --- | --- | --- | --- |
| `userdata` | `build-single` | `sheng-boot.img` | `single-niri.sparse.img` | `single-umbriel.sparse.img` |
| `linux` | `build-dual` | `sheng-boot-dual.img` | `dual-niri.sparse.img` | `dual-umbriel.sparse.img` |

首次安装按实际布局备份和刷写，将指南中的 TTY 根镜像换成对应的桌面根镜像。刷写会清空目标根分区。 [单系统安装](boot-chain.md) · [双系统安装](dual-boot.md)

已经装了 Guix 时，可以导入同布局的签名桌面闭包，保留数据和旧系统世代。单系统 Umbriel 的归档名为 `single-umbriel.nar.zst`。 [闭包更新与回退](offline-updates.md)

## 依赖和设备配置

Umbriel、portal、Noctalia Shell 和 Greeter 使用现有的 midnight 固定提交。Luciole 的配方和源码单独固定，并关闭构建机专用 CPU 优化。两种会话共用 PipeWire 和输入法启动逻辑。Umbriel 请求 `DSI-1` 的 `3048x2032@120` 模式，用户的 `~/.config/umbriel/config.toml` 优先于系统默认配置。 [依赖来源](debian-alignment.md#noctalia-桌面变体)

niri 和 Umbriel 使用关闭在线账号后端的 GVfs，保留回收站、SFTP 和 SMB，省去经该后端引入的 GNOME Online Accounts、Google Drive 和 OneDrive。
