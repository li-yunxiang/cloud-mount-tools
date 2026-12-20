# cloud-mount-tools：各种网盘挂载到本地的工具合集

偶尔需要把某个网盘挂成本地目录时用的小工具，按网盘分目录整理。
每个工具都是单脚本、带菜单（安装 / 修复 / 卸载 / 全部清理）。

## 目录

| 网盘 | 工具 | 平台 | 说明 |
|---|---|---|---|
| OneDrive | [onedrive/onedrive-mount.sh](onedrive/onedrive-mount.sh) | Linux | rclone 挂载指定目录，免 Windows 授权 |
| OneDrive 备份 | [onedrive/backup-onedrive.sh](onedrive/backup-onedrive.sh) | Linux | restic 增量备份到 OneDrive，每天定时 |
| 115 网盘 | [p115fuse-mount](https://github.com/li-yunxiang/p115fuse-mount) | Linux Docker / Windows | 独立仓库，只挂指定目录、可读写、扫码登录 |

## OneDrive（Linux）

```bash
bash onedrive/onedrive-mount.sh servers/bj /mnt/onedrive-bj
```

服务器上直接下载运行（公网 raw 链接）：

```bash
curl -O https://raw.githubusercontent.com/li-yunxiang/cloud-mount-tools/main/onedrive/onedrive-mount.sh && bash onedrive-mount.sh servers/bj /mnt/onedrive-bj
```

运行后选：1 安装 / 2 修复 / 3 卸载 / 4 全部清理。
不带参数默认挂根目录到 `/mnt/onedrive`。
rclone 用官方脚本装最新版；授权在服务器上出链接，
任意浏览器登录后粘回 URL 拿 token，不用在 Windows 装 rclone。

## OneDrive 自动备份（Linux）

服务器上直接下载运行（公网 raw 链接）：

```bash
curl -O https://raw.githubusercontent.com/li-yunxiang/cloud-mount-tools/main/onedrive/backup-onedrive.sh && bash backup-onedrive.sh install
```

```bash
bash onedrive/backup-onedrive.sh install   # 首次部署：装 restic、建仓库、装定时任务
bash onedrive/backup-onedrive.sh run       # 立即备份一次
bash onedrive/backup-onedrive.sh status    # 看快照
bash onedrive/backup-onedrive.sh uninstall # 删定时任务
```

默认每天 03:30 把 `/data` 增量备份到 `onedrive:servers/bj-aliyun`，
限速约 16Mbps，保留 7 天 / 4 周 / 6 月，周日 prune。
备份目录、仓库路径、排除项改脚本顶部配置区。
仓库密码存 `~/.restic-onedrive-password`（权限 600），丢了备份无法恢复。
恢复方法（Linux / Windows）见 [onedrive/RESTORE.md](onedrive/RESTORE.md)。

## 免责声明

- 本仓库工具与各网盘官方无关，未获得其授权或认可。
- 通过非官方接口或第三方工具访问网盘服务，可能违反其服务条款，
  账号存在被限制、封禁的风险；接口随时可能变更或失效。
- 使用即自行承担全部风险，作者不承担账号异常、数据丢失等责任。
- 请勿用于违反法律法规或各网盘服务条款的用途。
