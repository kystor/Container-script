#!/usr/bin/env bash
# ============================================================
# HY2 + CF Server Monitor 容器启动入口
#
# setup：首次配置 HY2 节点，进入原 hy2.sh 管理菜单
# run：容器启动时恢复已启用的 HY2 节点，然后保持主进程运行
#
# CF Server Monitor Agent 由后台生成的官方安装命令安装；
# 容器启动时通过 /opt/cfmonitor/container-start 统一拉起探针。
# ============================================================

set -Eeuo pipefail

SELF_URL="https://raw.githubusercontent.com/kystor/Container-script/refs/heads/main/hy2-cfmonitor/start.sh"
HY2_SCRIPT_URL="https://raw.githubusercontent.com/kystor/tuic-hy2-node.js-python/refs/heads/main/hy2.sh"

# 启动器和下载的 HY2 管理脚本放在 HOME 下，便于容器持久化目录挂载。
APP_HOME="${HY2_CF_HOME:-${HOME}/.hy2-cfmonitor}"
LAUNCHER_FILE="${APP_HOME}/start.sh"
HY2_DOWNLOAD="${APP_HOME}/hy2.sh"
HY2_INSTALLED="/opt/hy2/scripts/hy2.sh"

log() {
    # 日志写入 stderr，避免 get_hy2_manager 的命令替换把提示文字误当成文件路径。
    printf '[HY2-CF] %s\n' "$*" >&2
}

die() {
    printf '[HY2-CF][错误] %s\n' "$*" >&2
    exit 1
}

need_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        die "HY2 管理脚本需要 root 权限，请在容器 root 终端执行。"
    fi
}

download() {
    local url="$1" output="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 3 --connect-timeout 10 "$url" -o "$output"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$output" "$url"
    else
        die "系统中没有 curl 或 wget，无法下载脚本。"
    fi
}

install_launcher_copy() {
    mkdir -p "$APP_HOME"
    chmod 700 "$APP_HOME" 2>/dev/null || true

    # 进程替换方式 bash <(curl ...) 无法直接复制 /dev/fd 文件，
    # 因此统一从仓库 Raw 地址下载正式副本。
    local tmp="${LAUNCHER_FILE}.tmp"
    if download "$SELF_URL" "$tmp"; then
        if bash -n "$tmp"; then
            mv -f "$tmp" "$LAUNCHER_FILE"
            chmod 700 "$LAUNCHER_FILE"
            log "启动器已保存到：$LAUNCHER_FILE"
        else
            rm -f "$tmp"
            die "下载的启动器语法检查失败。"
        fi
    else
        rm -f "$tmp"
        if [[ ! -s "$LAUNCHER_FILE" ]]; then
            die "无法下载启动器，且本地没有可用副本。"
        fi
        log "无法刷新启动器，继续使用本地已有版本。"
    fi
}

get_hy2_manager() {
    mkdir -p "$APP_HOME"

    # hy2.sh 首次运行后会把正式管理脚本固定安装到 /opt/hy2/scripts/hy2.sh。
    if [[ -s "$HY2_INSTALLED" ]]; then
        printf '%s\n' "$HY2_INSTALLED"
        return 0
    fi

    if [[ ! -s "$HY2_DOWNLOAD" ]] || ! bash -n "$HY2_DOWNLOAD"; then
        log "正在下载你的 HY2 管理脚本..."
        local tmp="${HY2_DOWNLOAD}.tmp"
        download "$HY2_SCRIPT_URL" "$tmp" || {
            rm -f "$tmp"
            die "HY2 脚本下载失败。"
        }
        bash -n "$tmp" || {
            rm -f "$tmp"
            die "HY2 脚本语法检查失败，已停止执行。"
        }
        mv -f "$tmp" "$HY2_DOWNLOAD"
        chmod 700 "$HY2_DOWNLOAD"
    fi

    printf '%s\n' "$HY2_DOWNLOAD"
}

setup_mode() {
    need_root
    install_launcher_copy
    local manager
    manager="$(get_hy2_manager)"

    echo
    echo "=================================================="
    echo " HY2 + CF Server Monitor 容器方案：首次配置"
    echo "=================================================="
    echo "接下来将打开原版 hy2.sh 管理菜单。"
    echo "请在菜单中创建节点，并选择启动节点。"
    echo "节点配置和启用状态由原 HY2 脚本保存。"
    echo
    bash "$manager"

    echo
    log "HY2 菜单已退出。"
    log "下一步：在 CF Server Monitor 后台添加节点，复制 Linux/容器安装命令。"
    log "在当前容器 root 终端执行该命令，等待指标与终端两个服务握手成功。"
    log "完成后按照本目录 README，将容器启动命令设置为 container-start + 本启动器 run。"
}

run_mode() {
    need_root
    install_launcher_copy

    local manager
    manager="$(get_hy2_manager)"

    log "正在恢复 HY2 已启用节点..."
    # hy2.sh 初始化阶段会自动恢复容器模式下已保存为 enabled 的节点。
    # 将 stdin 指向 /dev/null，使其完成初始化后自动退出菜单，不阻塞容器启动。
    if ! bash "$manager" </dev/null; then
        log "HY2 初始化/节点恢复返回非零状态，请检查 /opt/hy2/logs。"
    fi

    log "HY2 恢复流程结束。"
    log "CF Server Monitor 探针由 /opt/cfmonitor/container-start 在本脚本之前启动。"

    # 保持容器主进程；HY2 节点和 CF Agent 各自作为后台守护进程运行。
    if command -v sleep >/dev/null 2>&1; then
        exec sleep infinity
    fi

    while true; do
        sleep 3600
    done
}

show_help() {
    cat <<'EOF'
用法：
  bash start.sh setup   首次安装/配置 HY2 节点，进入 hy2.sh 菜单
  bash start.sh run     容器启动模式：恢复已启用节点并保持主进程
  bash start.sh help    显示帮助

首次使用：
  1. 执行 setup，创建 HY2 节点并在 HY2 菜单中启动节点。
  2. 在 CF Server Monitor 后台添加节点，复制 Linux/容器安装命令。
  3. 在容器 root 终端执行后台生成的安装命令。
  4. 按项目 README 设置容器启动命令：
     /opt/cfmonitor/container-start bash /root/.hy2-cfmonitor/start.sh run

注意：
  - /root/.hy2-cfmonitor 路径以 root 用户 HOME 为 /root 为例。
  - 如果容器 HOME 不为 /root，请替换成实际路径。
  - 容器重建时，必须持久化 /opt/hy2、/opt/cfmonitor 和启动器目录。
EOF
}

main() {
    local action="${1:-help}"
    case "$action" in
        setup|install|menu) setup_mode ;;
        run|start) run_mode ;;
        help|-h|--help) show_help ;;
        *) show_help; die "未知参数：$action" ;;
    esac
}

main "$@"
