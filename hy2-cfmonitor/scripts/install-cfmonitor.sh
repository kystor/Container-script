#!/usr/bin/env bash
# 执行用户在 start.sh 顶部填写或首次运行时粘贴的探针安装命令。
set -Eeuo pipefail
log(){ printf '[CF-Monitor] %s\n' "$*" >&2; }
die(){ printf '[CF-Monitor][错误] %s\n' "$*" >&2; exit 1; }
if [[ -x /opt/cfmonitor/container-start ]]; then
  log "探针已安装，跳过重复安装。"
  exit 0
fi
command_text="${HY2_CFMONITOR_INSTALL_COMMAND:-}"
if [[ -z "$command_text" ]]; then
  printf '请输入 CF Monitor 完整安装命令：\n'
  IFS= read -r -p '> ' command_text || true
fi
[[ -n "$command_text" ]] || die "没有提供探针安装命令。"
log "开始执行用户提供的安装命令（当前容器用户权限）。"
# bash -c 同时兼容 sh -c '...' 和 bash <(curl ...) 进程替换形式。
bash -c "$command_text"
[[ -x /opt/cfmonitor/container-start ]] || die "安装命令结束，但没有检测到 /opt/cfmonitor/container-start。请检查安装输出。"
log "CF Monitor 安装完成。"
