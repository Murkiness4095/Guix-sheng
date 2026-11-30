# 导入 CI 内核闭包

简体中文 · [English](kernel-update.en.md)

已有 Guix-sheng、用个人配置执行 `guix system reconfigure` 的平板，可以导入 ARM64 CI 构建的 `linux-sheng` 及其运行时引用。单、双系统使用同一份内核闭包。导入后继续用个人配置生成 initrd 和系统世代。

## 1. 更新个人配置的频道锁定

先记录当前世代，再将个人 `channels.scm` 里的 `guix-sheng` 提交更新到目标版本。对照该提交的仓库频道锁定，核对 Guix 主频道和 Midnight 的提交。个人配置覆盖内核、补丁或构建输入时，先用重配预览确认是否能复用 CI 的内核。匹配依据是 Guix store 路径，内核版本号只用于辨识版本。

```bash
guix system list-generations
readlink -f /run/booted-system
```

## 2. 下载对应的 ARM64 CI 产物

在目标提交的成功构建中，从 [build-single](https://github.com/Murkiness4095/Guix-sheng/actions/workflows/build-single.yml) 或 [build-dual](https://github.com/Murkiness4095/Guix-sheng/actions/workflows/build-dual.yml) 下载 `sheng-kernel-closure`。优先选 `main` 上对应提交的构建。也可在电脑下载并把解压目录传到平板。

```bash
# 把 RUN_ID 换成实际的运行编号。
artifact=$(mktemp -d)
gh run download RUN_ID --repo Murkiness4095/Guix-sheng \
  --name sheng-kernel-closure --dir "$artifact"
```

归档目录包含内核闭包 `kernel.nar.zst`、`kernel-outputs.txt`、`signing.pub`、`SHA256SUMS`、实际构建提交 `revision.txt` 和 CI 使用的 `channels.scm`。从浏览器下载时，把 `artifact` 指向解压目录。产物过期时，可对目标提交重跑 ARM64 构建。

## 3. 校验并导入

先通过可信渠道核对签名公钥，再执行下面的命令。仓库配置了固定签名密钥时，可使用已核实的公钥。使用 runner 临时密钥时，先确认这份公钥来自你信任的 CI 运行。授权公钥会让本机 Guix 信任该密钥签发的归档。

```bash
(
  set -euo pipefail
  cd "${artifact:?请先设置闭包目录}"
  sha256sum -c SHA256SUMS
  cat revision.txt kernel-outputs.txt
  sudo guix archive --authorize < signing.pub
  zstd -dc kernel.nar.zst | sudo guix archive --import
  while IFS= read -r path; do
    guix gc --references "$path" >/dev/null
  done < kernel-outputs.txt
)
```

## 4. 预览重配并重启验证

把以下两个路径换成自己的频道和系统配置。先空跑。若计划仍要编译 `linux-sheng`，先核对频道和内核配置，再找匹配的闭包。initrd、系统世代和其他缺少缓存的组件仍可能在本机构建。

```bash
channels=/绝对路径/Guix-config/channels.scm
system=/绝对路径/Guix-config/system.scm
sudo -i guix time-machine -C "$channels" -- system build --dry-run "$system"
# 确认计划后执行。
sudo -i guix time-machine -C "$channels" -- system reconfigure "$system"
```

重启后用 `uname -r`、`readlink -f /run/booted-system` 和 `guix system list-generations` 核对。回退或直接切换 CI 预构建的整套系统，见[闭包更新与回退](offline-updates.md)。
