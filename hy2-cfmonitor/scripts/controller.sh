#!/usr/bin/env bash
# 总控：统一数据目录、兼容上游固定路径、安装组件并启动。
set -Eeuo pipefail
ROOT="${HY2_CF_ROOT:-/opt/hy2-cfmonitor}"
DATA="$ROOT/data"
HY2_DATA="$DATA/hy2"
CF_DATA="$DATA/cfmonitor"
SCRIPTS="$ROOT/scripts"
ACTION="${1:-start}"
log(){ printf '[HY2-CF] %s\n' "$*" >&2; }
die(){ printf '[HY2-CF][错误] %s\n' "$*" >&2; exit 1; }
need_root(){ [[ "${EUID}" -eq 0 ]] || die "请使用 root 用户运行。"; }
is_mountpoint(){ awk -v p="$1" '$2==p {found=1} END {exit !found}' /proc/mounts 2>/dev/null; }
link_data_dir(){
  local legacy="$1" target="$2" name="$3"
  mkdir -p "$target" "$ROOT/legacy"
  if [[ -L "$legacy" ]]; then
    local resolved; resolved="$(readlink -f "$legacy" 2>/dev/null || true)"
    [[ "$resolved" == "$target" ]] || die "$legacy 已指向其他位置（$resolved），为避免覆盖数据已停止。"
    return
  fi
  if [[ -e "$legacy" ]]; then
    is_mountpoint "$legacy" && die "$legacy 是独立挂载点。请先取消该挂载，再使用统一数据目录方案。"
    log "迁移旧数据：$legacy -> $target"
    cp -a "$legacy/." "$target/"
    mv "$legacy" "$ROOT/legacy/${name}-$(date +%Y%m%d%H%M%S)"
  fi
  ln -s "$target" "$legacy"
}
prepare_layout(){
  mkdir -p "$ROOT" "$DATA" "$ROOT/config" "$ROOT/logs" "$SCRIPTS"
  chmod 700 "$ROOT" "$ROOT/config" 2>/dev/null || true
  link_data_dir /opt/hy2 "$HY2_DATA" hy2
  link_data_dir /opt/cfmonitor "$CF_DATA" cfmonitor
  log "统一数据目录：$ROOT"
}
ensure_probe(){
  if [[ ! -x /opt/cfmonitor/container-start ]]; then bash "$SCRIPTS/install-cfmonitor.sh"
  else log "CF Monitor 已安装，跳过重复安装。"; fi
}
ensure_hy2(){ bash "$SCRIPTS/install-hy2.sh" ensure; }
start_runtime(){
  [[ -x /opt/cfmonitor/container-start ]] || die "找不到 CF Monitor container-start，探针未安装。"
  log "通过 CF Monitor container-start 启动探针..."
  exec /opt/cfmonitor/container-start bash "$ROOT/start.sh" __run
}
run_internal(){
  need_root
  [[ -s /opt/hy2/scripts/hy2.sh ]] || die "找不到 HY2 管理脚本。"
  log "正在恢复已启用的 HY2 节点..."
  bash "$SCRIPTS/install-hy2.sh" restore || die "HY2 节点恢复失败。"
  log "HY2 恢复完成，容器进入保活状态。"
  while true; do sleep 3600; done
}
show_status(){
  echo "========== HY2 + CF Monitor 状态 =========="
  [[ -x /opt/cfmonitor/container-start ]] && echo "CF Monitor：已安装" || echo "CF Monitor：未安装"
  [[ -s /opt/hy2/scripts/hy2.sh ]] && echo "HY2 管理脚本：已安装" || echo "HY2 管理脚本：未安装"
  if [[ -d /opt/hy2/runtime/enabled ]]; then
    count="$(find /opt/hy2/runtime/enabled -maxdepth 1 -type f -name 'hy2@node-*.service' 2>/dev/null | wc -l)"
    echo "HY2 已启用节点标记：$count"
  else echo "HY2 已启用节点标记：0"; fi
  echo "统一数据目录：$ROOT"
  echo "-------------------------------------------"
  ps -eo pid,args 2>/dev/null | grep -E '[h]ysteria|[c]fmonitor|[c]f-monitor' || true
}
case "$ACTION" in
  start|run)
    need_root; prepare_layout; ensure_probe; ensure_hy2; start_runtime ;;
  __run) need_root; run_internal ;;
  setup|menu)
    need_root; prepare_layout; bash "$SCRIPTS/install-hy2.sh" menu ;;
  status) prepare_layout; show_status ;;
  update)
    need_root; prepare_layout
    bash "$SCRIPTS/install-hy2.sh" update
    log "启动器模块在本次运行时已更新。"
    ;;
  restart)
    die "请在容器平台执行 Restart。容器重启后重新运行 bash start.sh 即可恢复两个服务，避免重复启动探针进程。" ;;
  *)
    cat <<'EOF'
用法：
  bash start.sh           首次自动安装/配置，之后自动启动全部服务
  bash start.sh menu      打开原版 HY2 管理菜单
  bash start.sh status    查看探针、HY2 和启用节点状态
  bash start.sh update    更新启动器模块及 HY2 上游管理脚本
  bash start.sh restart   显示容器平台重启说明
EOF
    ;;
esac
