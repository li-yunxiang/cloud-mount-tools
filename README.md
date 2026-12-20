# cloud-mount-tools：各种网盘挂载到本地的工具合集

偶尔需要把某个网盘挂成本地目录时用的小工具，按网盘分目录整理。
每个工具都是单脚本、带菜单（安装 / 修复 / 卸载 / 全部清理）。

## 目录

| 网盘 | 工具 | 平台 | 说明 |
|---|---|---|---|
| OneDrive | [onedrive/onedrive-mount.sh](onedrive/onedrive-mount.sh) | Linux | rclone 挂载指定目录，免 Windows 授权 |
| 115 网盘 | [p115fuse-mount](https://github.com/li-yunxiang/p115fuse-mount) | Linux Docker / Windows | 独立仓库，只挂指定目录、可读写、扫码登录 |

## OneDrive（Linux）

```bash
bash onedrive/onedrive-mount.sh servers/bj /mnt/onedrive-bj
```

运行后选：1 安装 / 2 修复 / 3 卸载 / 4 全部清理。
不带参数默认挂根目录到 `/mnt/onedrive`。
rclone 用官方脚本装最新版；授权在服务器上出链接，
任意浏览器登录后粘回 URL 拿 token，不用在 Windows 装 rclone。

## 免责声明

- 本仓库工具与各网盘官方无关，未获得其授权或认可。
- 通过非官方接口或第三方工具访问网盘服务，可能违反其服务条款，
  账号存在被限制、封禁的风险；接口随时可能变更或失效。
- 使用即自行承担全部风险，作者不承担账号异常、数据丢失等责任。
- 请勿用于违反法律法规或各网盘服务条款的用途。
