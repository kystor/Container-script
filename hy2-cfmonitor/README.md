# HY2 + CF Server Monitor 一键容器方案

目标：把 `start.sh` 上传到容器，运行后在控制台完成探针安装命令输入和 HY2 节点脚本交互。不需要在容器平台配置环境变量。

## 首次运行

```bash
bash start.sh
```

如果探针尚未安装，启动器先检查 `start.sh` 顶部的“CF Monitor 探针安装命令填写区”：

- 已填写完整安装命令：直接执行。
- 留空：在控制台提示粘贴完整命令并按回车。
- 支持完整的 `sh -c '...'` 命令，也支持 `bash <(curl -Ls https://...)` 远程命令。
- 安装命令由 Bash 子进程执行，仍可在控制台交互。

探针安装成功后，启动器下载原版 HY2 `hy2.sh`。如果还没有节点，会自动打开 HY2 菜单，可直接在控制台输入选项和参数。完成节点配置后，脚本启动探针和 HY2 恢复流程，并保持容器运行。

## 在 start.sh 顶部填写探针命令

找到以下区域：

```bash
CFMONITOR_INSTALL_COMMAND="$(cat <<'CFMONITOR_COMMAND'
CFMONITOR_COMMAND
)"
```

将你的完整安装命令原样粘贴到两行之间，不需要额外加引号。也可以保持空白，首次运行时在控制台输入。

**安全提醒：** 你的完整命令含节点专属配置。不要把填入真实配置后的 `start.sh` 提交到公开 GitHub。公开仓库只保留空白填写区。

## 后续容器重启

探针已经安装后，启动器检测到 `/opt/cfmonitor/container-start` 就会跳过安装，不再要求输入探针命令。HY2 只恢复已启用节点，不会重新创建节点。

容器平台启动命令：

```bash
bash start.sh
```

若工作目录不是脚本所在目录，使用脚本实际路径。

## 管理命令

```bash
bash start.sh           # 自动检查、首次安装/配置并启动
bash start.sh menu      # 打开原版 HY2 管理菜单
bash start.sh status    # 查看组件状态
bash start.sh update    # 更新功能模块及 HY2 上游管理脚本
```

## 统一数据目录

所有数据统一放在 `/opt/hy2-cfmonitor/`：

```text
/opt/hy2-cfmonitor/
├── start.sh
├── scripts/
├── config/
├── data/
│   ├── hy2/
│   └── cfmonitor/
├── logs/
└── legacy/
```

通过软链接兼容上游固定目录：
- `/opt/hy2` -> `/opt/hy2-cfmonitor/data/hy2`
- `/opt/cfmonitor` -> `/opt/hy2-cfmonitor/data/cfmonitor`

容器平台只需要持久化 `/opt/hy2-cfmonitor/`。如果旧路径是独立挂载点，启动器会停止并提示，不会擅自迁移或覆盖挂载数据。

## 注意事项

- 运行安装命令和 HY2 菜单时需要交互式终端；容器平台必须允许控制台输入。
- 安装命令以当前容器用户权限执行，通常需要 root。
- `bash <(curl ...)` 需要 Bash 和可用网络；只执行可信来源的安装命令。
- CF Monitor 在容器内采集的是容器可见资源，不一定等于宿主机完整资源。
- 尚未在你的实际容器平台完成端到端测试，首次部署后需确认探针和 HY2 均正常运行。
