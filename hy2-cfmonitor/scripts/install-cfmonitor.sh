#!/usr/bin/env bash
# 下载官方安装器、校验 SHA256、解码节点配置并执行。
set -Eeuo pipefail
ROOT="${HY2_CF_ROOT:-/opt/hy2-cfmonitor}"
CONFIG_FILE="${CFMONITOR_CONFIG_FILE:-$ROOT/config/cfmonitor-config.b64}"
INSTALL_URL="https://server.star6.us.ci/install.sh"
log(){ printf '[CF-Monitor] %s\n' "$*" >&2; }
die(){ printf '[CF-Monitor][错误] %s\n' "$*" >&2; exit 1; }

if [[ -x /opt/cfmonitor/container-start ]]; then
  log "探针已安装，跳过重复安装。"; exit 0
fi
[[ -n "${CFMONITOR_CONFIG_B64:-}" || -s "$CONFIG_FILE" ]] || die "缺少探针配置。请设置环境变量 CFMONITOR_CONFIG_B64，或将配置保存到 $CONFIG_FILE。只需复制原安装命令中 printf %s 后面的 Base64 字符串。Base64 不是加密，切勿提交到公开仓库。"
for cmd in curl awk sha256sum base64 gzip; do command -v "$cmd" >/dev/null 2>&1 || die "缺少依赖：$cmd"; done
umask 077
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT HUP INT TERM
log "正在下载并验证 CF Monitor 最新正式版安装脚本..."
if ! curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --tlsv1.2 --connect-timeout 10 --max-time 60 "$INSTALL_URL" -D "$tmpdir/headers" -o "$tmpdir/install.sh"; then
  die "最新 Release 暂不可用，请稍后重试或检查后台发布状态。"
fi
digest="$(awk 'tolower($1)=="x-cfmonitor-sha256:" {gsub("\r", "", $2); digest=$2} END {print digest}' "$tmpdir/headers")"
case "$digest" in ''|*[!0-9a-fA-F]*) die "安装脚本摘要无效，已停止执行。" ;; esac
[[ "${#digest}" -eq 64 ]] || die "安装脚本摘要长度无效，已停止执行。"
printf '%s  %s\n' "$digest" "$tmpdir/install.sh" | sha256sum -c - >/dev/null 2>&1 || die "安装脚本校验失败，已停止执行。"
if [[ -n "${CFMONITOR_CONFIG_B64:-}" ]]; then config_b64="$CFMONITOR_CONFIG_B64"; else config_b64="$(tr -d '\r\n' < "$CONFIG_FILE")"; fi
printf '%s' "$config_b64" | base64 -d | gzip -d > "$tmpdir/config.json" || die "节点配置解码失败，已停止执行。"
log "校验通过，开始安装 CF Monitor；安装期间终端可能重连。"
sh "$tmpdir/install.sh" < "$tmpdir/config.json"
[[ -x /opt/cfmonitor/container-start ]] || die "安装程序已退出，但未找到 /opt/cfmonitor/container-start。请检查安装日志。"
log "CF Monitor 安装完成。"
