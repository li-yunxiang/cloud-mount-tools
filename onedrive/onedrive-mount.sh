#!/usr/bin/env bash
# OneDrive 挂载管理（rclone）
# 用法: bash onedrive-mount.sh [云端目录] [本地挂载点]
# 例:   bash onedrive-mount.sh servers/bj /mnt/onedrive-bj
set -e

CLOUD_DIR="${1:-}"
MOUNT_POINT="${2:-/mnt/onedrive}"
REMOTE="onedrive"

# root 直接跑不用 sudo（有些机器 root 下没装 sudo）；普通用户才用 sudo
if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
elif command -v sudo >/dev/null 2>&1; then
  SUDO="sudo"
else
  echo "当前不是 root 且没有 sudo，装软件和建挂载点会失败，先切 root 再跑"
  exit 1
fi

install_rclone() {
  echo "==> 用官方脚本安装/升级 rclone（apt 版太旧）"
  curl https://rclone.org/install.sh | $SUDO bash
  if ! command -v fusermount3 >/dev/null 2>&1; then
    echo "==> 安装 fuse3"
    $SUDO apt-get update && $SUDO apt-get install -y fuse3
  fi
  rclone version | head -1
}

bind_onedrive() {
  if rclone listremotes | grep -qx "${REMOTE}:"; then
    echo "已绑定 ${REMOTE}:，跳过授权"
    return
  fi
  cat <<'EOF'
还没绑定 OneDrive。接下来会打印一个微软登录链接：
  1) 在手机或电脑浏览器打开链接，登录并同意授权
  2) 页面会跳到一个打不开的 localhost 地址，把地址栏整串 URL 复制回来
  3) 粘贴到终端提示处回车，得到 token JSON（以 { 开头、} 结尾）
然后进入 rclone config，严格按下面顺序选（顺序错一位后面全错）：
  n 新建 -> 名字 onedrive -> 类型输入 onedrive（别记编号，编号随版本变）
  -> client_id 直接回车 -> client_secret 直接回车
  -> region 直接回车 (global) -> tenant 直接回车
  -> 高级配置 n -> 浏览器自动配置 n
  -> config_token 粘贴刚才的 JSON
  -> config_type 选 1 -> config_driveid 选 OneDrive (personal) 那项
  -> Drive OK y -> Keep remote y -> q 退出
EOF
  rclone authorize --auth-no-open-browser "onedrive"
  rclone config
  # 授权没走完就退出的话，配置里没有 onedrive，别带着空配置去挂载
  if ! rclone listremotes | grep -qx "${REMOTE}:"; then
    echo "没检测到 ${REMOTE}: 配置，授权可能没走完，重新跑脚本选 1 再试"
    exit 1
  fi
}

do_mount() {
  if [ -n "$CLOUD_DIR" ]; then
    rclone lsd "${REMOTE}:${CLOUD_DIR}" >/dev/null \
      || { echo "云端目录 ${CLOUD_DIR} 不存在，先用 rclone lsd ${REMOTE}: 看有哪些目录"; exit 1; }
  fi
  if [ ! -d "$MOUNT_POINT" ]; then
    $SUDO mkdir -p "$MOUNT_POINT"
    # 普通用户挂载需要对挂载点有写权限，root 建的目录要转给当前用户
    [ -n "$SUDO" ] && $SUDO chown "$(id -un)" "$MOUNT_POINT"
  fi
  if mountpoint -q "$MOUNT_POINT"; then
    echo "已挂载，跳过"
  else
    rclone mount "${REMOTE}:${CLOUD_DIR}" "$MOUNT_POINT" \
      --vfs-cache-mode full \
      --vfs-cache-max-size 20G \
      --daemon
    # --daemon 返回不等于挂上了，等几秒确认真的挂载成功
    for _ in 1 2 3 4 5; do
      mountpoint -q "$MOUNT_POINT" && break
      sleep 1
    done
    if ! mountpoint -q "$MOUNT_POINT"; then
      echo "挂载没成功。手动跑下面这条看报错："
      echo "  rclone mount ${REMOTE}:${CLOUD_DIR} ${MOUNT_POINT} --vfs-cache-mode full -vv"
      exit 1
    fi
  fi
  ls -la "$MOUNT_POINT" | head
  echo "完成。卸载: fusermount3 -u ${MOUNT_POINT}"
}

do_unmount() {
  if mountpoint -q "$MOUNT_POINT"; then
    fusermount3 -u "$MOUNT_POINT" || $SUDO umount -l "$MOUNT_POINT"
    echo "已卸载 ${MOUNT_POINT}"
  else
    echo "${MOUNT_POINT} 没挂载，无需卸载"
  fi
}

echo "OneDrive 挂载管理（云端目录: ${CLOUD_DIR:-根目录}，本地: ${MOUNT_POINT}）"
echo "  1) 安装：装 rclone/fuse3 + 绑定账号 + 挂载"
echo "  2) 修复：升级 rclone + 重新授权 + 重新挂载"
echo "  3) 卸载：只卸载挂载，保留配置"
echo "  4) 全部清理：卸载 + 删配置/token + 清缓存 + 删 rclone"
read -rp "请选择 [1-4]: " CHOICE

case "$CHOICE" in
  1)
    install_rclone
    bind_onedrive
    do_mount
    ;;
  2)
    install_rclone
    do_unmount
    # 先备份旧配置：重新授权中途失败时，旧 token 还能恢复
    BACKUP=""
    if [ -f ~/.config/rclone/rclone.conf ]; then
      BACKUP=~/.config/rclone/rclone.conf.bak.$(date +%Y%m%d%H%M%S)
      cp ~/.config/rclone/rclone.conf "$BACKUP"
      echo "旧配置已备份到 ${BACKUP}（含 token，修复成功后自动删）"
    fi
    echo "==> 删除旧配置，重新授权"
    rclone config delete "$REMOTE" 2>/dev/null || true
    bind_onedrive
    do_mount
    [ -n "$BACKUP" ] && rm -f "$BACKUP" && echo "修复成功，旧配置备份已删"
    ;;
  3)
    do_unmount
    ;;
  4)
    read -rp "确认全部清理？配置和 token 会删掉，重新用要重新授权 [y/N]: " CONFIRM
    [ "$CONFIRM" = "y" ] || [ "$CONFIRM" = "Y" ] || { echo "已取消"; exit 0; }
    do_unmount
    echo "==> 删除 rclone 配置（token）"
    rclone config delete "$REMOTE" 2>/dev/null || true
    echo "==> 清理缓存"
    rm -rf ~/.cache/rclone
    echo "==> 删除 rclone 程序"
    $SUDO rm -f /usr/bin/rclone /usr/local/bin/rclone
    $SUDO rm -f /usr/local/share/man/man1/rclone.1
    rmdir "$MOUNT_POINT" 2>/dev/null || true
    echo "清理完成。微软账号侧的授权如需彻底撤销，去 https://account.live.com/consent/Manage 删除 rclone 权限。"
    ;;
  *)
    echo "无效选择，请输入 1-4"
    exit 1
    ;;
esac
