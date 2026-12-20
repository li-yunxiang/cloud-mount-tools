#!/usr/bin/env bash
# /data 增量备份到 OneDrive（restic + rclone）
# 用法:
#   bash backup-onedrive.sh install   # 首次部署：装 restic、建仓库、装定时任务
#   bash backup-onedrive.sh run       # 立即备份一次
#   bash backup-onedrive.sh status    # 看快照列表
#   bash backup-onedrive.sh uninstall # 删定时任务（不删云端备份）
set -e

# ===== 按需改这里 =====
BACKUP_DIR="/data"
REPO="rclone:onedrive:servers/bj-aliyun"
CRON_TIME="30 3 * * *"          # 每天 03:30
LIMIT_UPLOAD_KBPS=2048          # 限速约 16Mbps，0 = 不限
EXCLUDES=(
  --exclude /data/115/p115fuse
  --exclude /data/clouddrive2/cloudnas
  --exclude /data/115-test
  --exclude '*.log'
)
# ======================

PASS_FILE="$HOME/.restic-onedrive-password"
EXCLUDE_FILE="$HOME/.restic-onedrive-excludes"
CONFIG_FILE="$HOME/.restic-onedrive-config"
# 已保存的设置（备份目录等）优先于脚本顶部默认值
[ -f "$CONFIG_FILE" ] && . "$CONFIG_FILE"
LOG_FILE="/var/log/restic-onedrive.log"
SELF="$(readlink -f "$0")"

load_env() {
  export RESTIC_REPOSITORY="$REPO"
  if [ -f "$PASS_FILE" ]; then
    export RESTIC_PASSWORD_FILE="$PASS_FILE"
  fi
}

cmd_install() {
  if ! command -v restic >/dev/null 2>&1; then
    echo "==> 安装 restic"
    sudo apt-get update && sudo apt-get install -y restic
  fi
  if ! rclone listremotes 2>/dev/null | grep -qx "onedrive:"; then
    echo "还没绑定 OneDrive，先跑 onedrive-mount.sh 选 1 安装绑定"
    exit 1
  fi
  if [ ! -f "$PASS_FILE" ]; then
    read -rsp "设置 restic 仓库密码（丢了备份无法恢复，自己记好）: " PW; echo
    read -rsp "再输一次确认: " PW2; echo
    [ "$PW" = "$PW2" ] || { echo "两次密码不一致"; exit 1; }
    printf '%s' "$PW" > "$PASS_FILE"
    chmod 600 "$PASS_FILE"
    echo "密码已存到 $PASS_FILE（权限 600）"
  fi
  load_env
  if restic snapshots >/dev/null 2>&1; then
    echo "==> 仓库已存在，跳过 init"
  else
    echo "==> 初始化仓库 $REPO"
    restic init
  fi
  echo "==> 设置备份目录"
  read -rp "要备份的目录 [默认 $BACKUP_DIR，直接回车用默认]: " CUSTOM_DIR
  [ -n "$CUSTOM_DIR" ] && BACKUP_DIR="$CUSTOM_DIR"
  if [ ! -d "$BACKUP_DIR" ]; then
    echo "目录 $BACKUP_DIR 不存在，正在创建"
    mkdir -p "$BACKUP_DIR"
  fi
  printf 'BACKUP_DIR=%q\n' "$BACKUP_DIR" > "$CONFIG_FILE"
  echo "备份目录: $BACKUP_DIR（已存到 $CONFIG_FILE）"
  echo "==> 设置排除目录（不备份的路径，每行一个）"
  echo "默认排除:"
  printf '  %s\n' /data/115/p115fuse /data/clouddrive2/cloudnas /data/115-test '*.log'
  read -rp "直接回车用默认，或输入自定义排除（空格分隔多个）: " CUSTOM_EXCLUDES
  if [ -n "$CUSTOM_EXCLUDES" ]; then
    printf '%s\n' $CUSTOM_EXCLUDES > "$EXCLUDE_FILE"
  else
    printf '%s\n' /data/115/p115fuse /data/clouddrive2/cloudnas /data/115-test '*.log' > "$EXCLUDE_FILE"
  fi
  echo "排除清单已存到 $EXCLUDE_FILE，之后直接改这个文件也行:"
  cat "$EXCLUDE_FILE"
  echo "==> 安装定时任务（$CRON_TIME）"
  ( crontab -l 2>/dev/null | grep -v "backup-onedrive.sh" || true
    echo "$CRON_TIME bash $SELF run >> $LOG_FILE 2>&1" ) | crontab -
  crontab -l | grep backup-onedrive
  echo "部署完成。立即备份一次: bash $SELF run"
}

cmd_run() {
  load_env
  # 防重复运行
  exec 9>/tmp/restic-onedrive.lock
  flock -n 9 || { echo "已有备份在跑，退出"; exit 0; }
  echo "[$(date '+%F %T')] 开始备份 $BACKUP_DIR -> $REPO"
  LIMIT=()
  [ "$LIMIT_UPLOAD_KBPS" -gt 0 ] && LIMIT=(--limit-upload "$LIMIT_UPLOAD_KBPS")
  if [ -f "$EXCLUDE_FILE" ]; then
    EXCLUDES=()
    while IFS= read -r line; do
      [ -n "$line" ] && EXCLUDES+=(--exclude "$line")
    done < "$EXCLUDE_FILE"
  fi
  echo "排除目录: ${EXCLUDES[*]:-无}"
  restic backup "$BACKUP_DIR" "${EXCLUDES[@]}" "${LIMIT[@]}"
  echo "[$(date '+%F %T')] 清理旧快照（保留 7天/4周/6月）"
  restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6
  # prune 每周日跑，回收空间
  if [ "$(date +%u)" = "7" ]; then
    echo "[$(date '+%F %T')] 周日 prune"
    restic prune
  fi
  echo "[$(date '+%F %T')] 备份完成"
}

cmd_status() {
  load_env
  restic snapshots
  restic stats --mode raw-data latest 2>/dev/null || true
}

cmd_uninstall() {
  ( crontab -l 2>/dev/null | grep -v "backup-onedrive.sh" || true ) | crontab -
  echo "定时任务已删除。云端备份和密码文件 $PASS_FILE 未动，需要的话手动删。"
}

case "${1:-}" in
  install)   cmd_install ;;
  run)       cmd_run ;;
  status)    cmd_status ;;
  uninstall) cmd_uninstall ;;
  *) echo "用法: bash $0 [install|run|status|uninstall]"; exit 1 ;;
esac
