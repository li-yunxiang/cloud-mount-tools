# restic 备份恢复说明

备份仓库：OneDrive `servers/bj-aliyun`（restic 仓库）。
恢复需要仓库密码，密码丢了备份无法恢复。

## Linux 恢复

前提：已用 `onedrive-mount.sh` 绑定 OneDrive（rclone 配置名 `onedrive`），
密码文件在 `~/.restic-onedrive-password`。

```bash
export RESTIC_REPOSITORY="rclone:onedrive:servers/bj-aliyun"
export RESTIC_PASSWORD_FILE="$HOME/.restic-onedrive-password"

# 看快照列表
restic snapshots

# 恢复最新快照到 /tmp/restore（文件在 /tmp/restore/data/ 下）
restic restore latest --target /tmp/restore

# 恢复指定快照（ID 从 snapshots 输出里看）
restic restore e0d12c8a --target /tmp/restore

# 只恢复某个文件或目录
restic restore latest --target /tmp/restore --include /data/某个文件
```

确认恢复出的文件没问题后，再拷回原位置覆盖。

## Windows 恢复

只装 restic 一个工具：https://github.com/restic/restic/releases
下载 `restic_版本号_windows_amd64.zip`，解压出 `restic.exe`。

### 方式一：本地已有 OneDrive 同步文件（推荐）

仓库已同步到本地 OneDrive 目录时，不用 rclone，直接指本地路径。
PowerShell 里运行（在 restic.exe 所在目录）：

```powershell
# 不要把密码写进命令（会进 PowerShell 历史）；不设密码变量，restic 会提示隐藏输入
.\restic.exe -r "$env:USERPROFILE\OneDrive\servers\bj-aliyun" snapshots
.\restic.exe -r "$env:USERPROFILE\OneDrive\servers\bj-aliyun" restore latest --target "E:\restore"
```

恢复完文件在目标目录的 `data\` 子目录下。

注意：OneDrive 文件若是云朵图标（仅云端占位），restic 读取时会自动
下载，需要等一会；先右键仓库文件夹选「始终保留在此设备上」会更快。

### 方式二：本地没有同步文件，走 rclone

再装 rclone（https://rclone.org/downloads/ Windows amd64 zip），
`rclone config` 绑定 OneDrive（名字 `onedrive`，浏览器自动配置选 y），然后：

```powershell
$env:RESTIC_REPOSITORY = "rclone:onedrive:servers/bj-aliyun"
# 同上，密码在 restic 提示时隐藏输入，不要写进命令
.\restic.exe snapshots
.\restic.exe restore latest --target "E:\restore"
```
