# 待办与验收标准

- [x] 单系统 TTY 实机验收。已验证自动登录及关闭自动登录后的用户名、密码登录，见[维护交接](docs/HANDOVER.md)。
- [ ] niri 登录修复验收，检查设备会话、120Hz、Noctalia 和输入设备。分别验证全新 rootfs 与闭包更新。
- [ ] 验收 niri 的 Luciole 默认目录关联，以及 Umbriel 的 Greeter 登录、Noctalia Shell、Luciole、触屏和 120Hz。
- [ ] 验证标准闭包切换和回退，确认旧世代可从 extlinux 菜单启动。
- [ ] 复验双系统安装、槽位切换和根分区保护。
- [ ] 验收 KDE、GNOME 和板级外设，按[外设验证](docs/peripheral-validation.md)记录实际交互结果。
