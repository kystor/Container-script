#!/usr/bin/env bash
# HY2 + CF Monitor 总入口；具体功能拆分在 scripts/。
set -Eeuo pipefail
ROOT="${HY2_CF_ROOT:-/opt/hy2-cfmonitor}"
BASE_URL="https://raw.githubusercontent.com/kystor/Container-script/refs/heads/main/hy2-cfmonitor"

log(){ printf '[HY2-CF] %s\n' "$*" >&2; }
die(){ printf '[HY2-CF][错误] %s\n' "$*" >&2; exit 1; }
download(){
  local url="$1" out="$2"
  if command -v curl >/dev/null 2>&1; then curl -fsSL --retry 3 --connect-timeout 10 "$url" -o "$out"
  elif command -v wget >/dev/null 2>&1; then wget -qO "$out" "$url"
  else die "缺少 curl/wget，无法获取管理脚本。"; fi
}
install_component(){
  local url="$1" dest="$2" tmp="${dest}.tmp"
  mkdir -p "$(dirname "$dest")"
  if download "$url" "$tmp" && bash -n "$tmp"; then
    chmod 700 "$tmp"; mv -f "$tmp" "$dest"; return 0
  fi
  rm -f "$tmp"
  [[ -s "$dest" ]] || die "无法下载组件：$url"
  bash -n "$dest" || die "本地组件语法检查失败：$dest"
  log "网络暂不可用，继续使用本地组件：$dest"
}
mkdir -p "$ROOT/scripts" "$ROOT/config" "$ROOT/logs"
chmod 700 "$ROOT" "$ROOT/config" 2>/dev/null || true
# 无论从仓库目录还是 curl | bash 启动，都把启动器和模块安装到统一目录。
install_component "${BASE_URL}/start.sh" "$ROOT/start.sh"
install_component "${BASE_URL}/scripts/controller.sh" "$ROOT/scripts/controller.sh"
install_component "${BASE_URL}/scripts/install-cfmonitor.sh" "$ROOT/scripts/install-cfmonitor.sh"
install_component "${BASE_URL}/scripts/install-hy2.sh" "$ROOT/scripts/install-hy2.sh"
exec bash "$ROOT/scripts/controller.sh" "$@"
