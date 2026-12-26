#!/usr/bin/env bash
# HY2 + CF Monitor 总入口。
# 可在下方 heredoc 填入探针安装命令；留空则首次运行时在控制台粘贴。
set -Eeuo pipefail
ROOT="${HY2_CF_ROOT:-/opt/hy2-cfmonitor}"
BASE_URL="https://raw.githubusercontent.com/kystor/Container-script/refs/heads/main/hy2-cfmonitor"

# ===== CF Monitor 探针安装命令填写区 =====
# 将完整命令原样粘贴到下面两行之间，不需要额外加引号。
# 支持 sh -c '...' 和 bash <(curl -Ls https://...)。
# 留空时，首次运行会在控制台提示输入。
# 不要把包含真实节点凭据的版本提交到公开 GitHub。
CFMONITOR_INSTALL_COMMAND="$(cat <<'CFMONITOR_COMMAND'
CFMONITOR_COMMAND
)"

log(){ printf '[HY2-CF] %s\n' "$*" >&2; }
die(){ printf '[HY2-CF][错误] %s\n' "$*" >&2; exit 1; }
download(){
  local url="$1" out="$2"
  if command -v curl >/dev/null 2>&1; then curl -fsSL --retry 3 --connect-timeout 10 "$url" -o "$out"
  elif command -v wget >/dev/null 2>&1; then wget -qO "$out" "$url"
  else die "缺少 curl/wget，无法获取管理脚本。"; fi
}
install_component(){
  # 注意：依赖 dest 的 tmp 必须单独赋值，否则 set -u 下会触发 unbound variable。
  local url="$1"
  local dest="$2"
  local tmp="${dest}.tmp"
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

# 只更新功能模块，不覆盖当前 start.sh，避免覆盖用户填写的命令。
install_component "${BASE_URL}/scripts/controller.sh" "$ROOT/scripts/controller.sh"
install_component "${BASE_URL}/scripts/install-cfmonitor.sh" "$ROOT/scripts/install-cfmonitor.sh"
install_component "${BASE_URL}/scripts/install-hy2.sh" "$ROOT/scripts/install-hy2.sh"

if [[ ! -x /opt/cfmonitor/container-start ]]; then
  if [[ -z "$CFMONITOR_INSTALL_COMMAND" ]]; then
    printf '\n========== CF Monitor 首次安装 ==========\n'
    printf '请粘贴 CF Monitor 后台生成的完整安装命令，然后按回车：\n'
    printf '支持完整 sh -c ... 或 bash <(curl ...) 命令。\n'
    IFS= read -r -p '> ' CFMONITOR_INSTALL_COMMAND || true
  fi
  [[ -n "$CFMONITOR_INSTALL_COMMAND" ]] || die "没有输入探针安装命令，已停止。"
  export HY2_CFMONITOR_INSTALL_COMMAND="$CFMONITOR_INSTALL_COMMAND"
fi

# 本地执行时复制用户当前脚本；通过 bash <(curl ...) 远程执行时，
# $0 是 /dev/fd/*，不能直接 cp（管道内容已被读取），因此重新下载到持久路径。
if [[ "$0" == /dev/fd/* || "$0" == /proc/self/fd/* ]]; then
  tmp_start="$ROOT/start.sh.tmp"
  if download "${BASE_URL}/start.sh" "$tmp_start" && bash -n "$tmp_start"; then
    chmod 700 "$tmp_start"
    mv -f "$tmp_start" "$ROOT/start.sh"
  else
    rm -f "$tmp_start"
    die "远程启动器无法保存到 $ROOT/start.sh"
  fi
elif [[ -f "$0" && "$0" != "$ROOT/start.sh" ]]; then
  cp -f "$0" "$ROOT/start.sh"
  chmod 700 "$ROOT/start.sh"
fi
exec bash "$ROOT/scripts/controller.sh" "$@"
