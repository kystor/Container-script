# HY2 + CF Server Monitor 一键容器方案

日常只需运行：

```bash
bash start.sh
```

所有数据统一放在 `/opt/hy2-cfmonitor/`。为兼容两个上游项目的固定路径，启动器创建软链接：

- `/opt/hy2` -> `/opt/hy2-cfmonitor/data/hy2`
- `/opt/cfmonitor` -> `/opt/hy2-cfmonitor/data/cfmonitor`

不会修改上游程序内部路径。旧的普通目录会复制到统一目录，并在 `legacy/` 中保留旧目录备份；如果旧目录是独立挂载点，脚本会停止，避免误操作挂载数据。

## 首次部署：提供探针专属配置

CF Monitor 后台生成的安装命令包含节点专属配置。仓库是公开的，因此不会把你的 Base64 配置提交到 GitHub（Base64 只是编码，不是加密）。

在容器平台环境变量中设置：

- 变量名：`CFMONITOR_CONFIG_B64`
- 变量值：原安装命令中 `printf %s '...'` 的引号内部完整 Base64 字符串，不要带引号。

也可以在容器内创建本地配置文件：

```bash
mkdir -p /opt/hy2-cfmonitor/config
chmod 700 /opt/hy2-cfmonitor/config
printf '%s' '这里替换为完整Base64配置' > /opt/hy2-cfmonitor/config/cfmonitor-config.b64
chmod 600 /opt/hy2-cfmonitor/config/cfmonitor-config.b64
```

本地配置文件不会被脚本覆盖，也不要提交到 GitHub。

## 首次运行

在容器工作目录（即包含本目录 `start.sh` 的目录）执行：

```bash
bash start.sh
```

脚本会自动：

1. 将启动器和功能模块安装/更新到 `/opt/hy2-cfmonitor`。
2. 创建统一数据目录及兼容软链接。
3. 如果 CF Monitor 未安装，下载官方 `https://server.star6.us.ci/install.sh`，验证响应头 SHA256，解码节点配置并执行安装。
4. 如果 HY2 未安装，下载原版 `hy2.sh`；如果还没有节点，自动打开原版 HY2 菜单。请创建节点并在菜单中启动。
5. 通过 `/opt/cfmonitor/container-start` 启动探针，再恢复已启用的 HY2 节点。
6. 保持容器主进程运行。

后续容器重启仍然只需要 `bash start.sh`。探针不会重复注册，已有节点、证书、UUID、密码、流量记录和启用状态不会重新初始化。

## 管理命令

```bash
bash start.sh           # 自动检查、补齐并启动两个服务
bash start.sh menu      # 打开原版 HY2 管理菜单
bash start.sh status    # 查看安装状态和进程
bash start.sh update    # 更新启动器模块及 HY2 上游管理脚本
```

容器重启请使用平台的 Restart 功能；平台再次执行 `bash start.sh` 后会自动恢复。不要在同一容器中额外启动第二个前台实例。

## 唯一持久化目录

容器平台只需要持久化：

```text
/opt/hy2-cfmonitor/
```

目录结构：

```text
/opt/hy2-cfmonitor/
├── start.sh
├── scripts/       # 启动器模块及 HY2 上游脚本副本
├── config/        # 本地探针配置（敏感）
├── data/
│   ├── hy2/       # HY2 节点、证书、流量与运行状态
│   └── cfmonitor/ # CF Monitor Agent、认证配置及数据
├── logs/
└── legacy/        # 迁移旧目录时保留的备份
```

请保护整个目录，尤其是 `config/` 和 `data/cfmonitor/`。

## 注意

- CF Monitor 在容器中采集的是容器可见资源，不一定等于宿主机整台 VPS 的完整指标。
- 容器重建时必须挂载持久化目录 `/opt/hy2-cfmonitor`。
- 需要 Bash、curl/wget；探针安装还需要 awk、sha256sum、base64 和 gzip。
- 方案尚未在你的实际容器平台完成端到端测试，首次运行需确认平台允许交互式 HY2 菜单，以及 CF Monitor 的 `container-start` 能正常启动。
