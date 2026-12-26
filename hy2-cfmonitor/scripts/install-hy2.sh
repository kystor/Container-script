#!/usr/bin/env bash
# HY2 原版管理脚本下载与首次节点配置。
set -Eeuo pipefail
ROOT="${HY2_CF_ROOT:-/opt/hy2-cfmonitor}"
HY2_SCRIPT_URL="https://raw.githubusercontent.com/kystor/tuic-hy2-node.js-python/refs/heads/main/hy2.sh"
MANAGER="/opt/hy2/scripts/hy2.sh"
LOCAL_COPY="$ROOT/scripts/hy2-upstream.sh"
log(){ printf '[HY2] %s\n' "$*" >&2; }
die(){ printf '[HY2][错误] %s\n' "$*" >&2; exit 1; }
download_manager(){
  mkdir -p "$(dirname "$MANAGER")" "$ROOT/scripts"
  local tmp="${MANAGER}.tmp"
  if command -v curl >/dev/null 2>&1; then curl -fL --retry 3 --connect-timeout 10 "$HY2_SCRIPT_URL" -o "$tmp"
  elif command -v wget >/dev/null 2>&1; then wget -qO "$tmp" "$HY2_SCRIPT_URL"
  else die "缺少 curl/wget，无法下载 HY2 管理脚本。"; fi
  bash -n "$tmp" || { rm -f "$tmp"; die "HY2 管理脚本语法检查失败。"; }
  chmod 700 "$tmp"; mv -f "$tmp" "$MANAGER"; cp -f "$MANAGER" "$LOCAL_COPY"
}
ensure_manager(){
  [[ -s "$MANAGER" ]] || { log "首次安装 HY2 管理脚本..."; download_manager; }
  bash -n "$MANAGER" || die "HY2 管理脚本损坏：$MANAGER"
}
has_nodes(){
  [[ -d /opt/hy2/nodes ]] && find /opt/hy2/nodes -mindepth 1 -maxdepth 1 -type d -name 'node-*' -print -quit 2>/dev/null | grep -q .
}
case "${1:-ensure}" in
  ensure)
    ensure_manager
    if ! has_nodes; then
      log "尚未发现 HY2 节点，打开原版管理菜单完成首次配置。"
      bash "$MANAGER"
    fi ;;
  menu) ensure_manager; exec bash "$MANAGER" ;;
  update) download_manager; log "HY2 管理脚本已更新；节点数据未修改。" ;;
  restore) ensure_manager; bash "$MANAGER" </dev/null ;;
  *) die "未知操作：$1" ;;
esac
