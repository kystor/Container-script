# Container-script

容器启动脚本合集，面向只能通过启动命令、控制台或少量环境变量拉起服务的容器平台。

仓库里有几套相互独立的入口，分别组合 [Argosbx](https://github.com/yonggekkk/argosbx)、[哪吒探针](https://github.com/nezhahq/agent)、Komari 探针，以及 HY2 + CF Server Monitor。先按下面的表格选入口，再看对应目录的详细说明。

## 选哪个入口

| 场景 | 入口 | 说明 |
| --- | --- | --- |
| Argosbx + 哪吒探针 | [`start.sh`](start.sh) | Shell 版；同目录还有 Python 版 [`start.py`](start.py) 和 Node.js 版 [`start-best.js`](start-best.js)，按容器里可用的运行时选 |
| Argosbx + 哪吒 / Komari 探针，并自动探测容器端口 | [`komari/start.sh`](komari/start.sh) | 功能最全的一套，同样有 Python / Node.js 版本；用法见 [`komari/README.md`](komari/README.md) |
| HY2 节点 + CF Server Monitor 探针，不想在平台上配环境变量 | [`hy2-cfmonitor/start.sh`](hy2-cfmonitor/start.sh) | 单入口交互式部署，首次运行在控制台输入探针安装命令；用法见 [`hy2-cfmonitor/README.md`](hy2-cfmonitor/README.md) |
| 只能以 Java 插件 / jar 形式启动的环境 | [`Java/`](Java/) | Java 启动器，读取 `env.sh` 配置，启动哪吒探针和 `argosbx.sh` 后保活 |

## 快速开始

### Argosbx + 哪吒 / Komari（komari 目录）

有 `curl` 时直接远程运行：

```bash
bash <(curl -Ls https://raw.githubusercontent.com/kystor/Container-script/refs/heads/main/komari/start.sh)
```

没有 `curl` 时可以用 `wget`：

```bash
bash <(wget -qO- https://raw.githubusercontent.com/kystor/Container-script/refs/heads/main/komari/start.sh)
```

环境变量写在命令前面即可，会透传给内部的 `argosbx.sh`。例如指定协议端口：

```bash
hypt="1" tupt="2" bash <(curl -Ls https://raw.githubusercontent.com/kystor/Container-script/refs/heads/main/komari/start.sh)
```

末尾参数会原样透传给 `argosbx.sh`；不带参数时默认执行 `rep`：

| 参数 | 作用 |
| --- | --- |
| `rep` | 默认启动 / 恢复（可省略） |
| `list` | 查看节点信息 |
| `del` | 卸载 |
| `res` | 重启 |
| `upx` | 升级 Xray 内核 |
| `ups` | 升级 Sing-box 内核 |

探针可以通过环境变量传入，也可以运行后按提示粘贴官方安装命令；本地已有配置（`nezha.yml` / `komari-agent.args`）时会自动复用：

```bash
# 哪吒
NZ_CMD='NZ_SERVER=example.com:5555 NZ_CLIENT_SECRET=your-secret NZ_TLS=false' \
  bash <(curl -Ls https://raw.githubusercontent.com/kystor/Container-script/refs/heads/main/komari/start.sh)

# Komari
KOMARI_CMD='-e https://example.com -t your-token' \
  bash <(curl -Ls https://raw.githubusercontent.com/kystor/Container-script/refs/heads/main/komari/start.sh)
```

脚本还会自动探测容器平台分配的端口（`SERVER_PORT`、`PORT`、`PANEL_PORT` 等），并在未手动指定 `hypt` 时把检测到的端口赋给它。更多细节见 [`komari/README.md`](komari/README.md)。

### HY2 + CF Server Monitor（hy2-cfmonitor 目录）

把 [`hy2-cfmonitor/start.sh`](hy2-cfmonitor/start.sh) 上传到容器后运行：

```bash
bash start.sh
```

首次运行会在控制台提示粘贴 CF Monitor 探针的完整安装命令（也可以提前填进脚本顶部的填写区），随后打开 HY2 菜单完成节点配置；之后容器重启会自动恢复探针和已启用的 HY2 节点，不再重复询问。

管理命令：

```bash
bash start.sh          # 自动检查、首次安装/配置并启动
bash start.sh menu     # 打开原版 HY2 管理菜单
bash start.sh status   # 查看组件状态
bash start.sh update   # 更新功能模块及 HY2 上游管理脚本
```

所有数据统一放在 `/opt/hy2-cfmonitor/`，容器平台只需要持久化这个目录。首次运行需要交互式终端和通常为 root 的权限；这套方案尚未在实际容器平台完成端到端测试，部署后请确认探针和 HY2 都在正常运行。完整说明见 [`hy2-cfmonitor/README.md`](hy2-cfmonitor/README.md)。

### 根目录三语言版本

如果只需要 Argosbx + 哪吒，或者容器里没有 Bash，可以按可用运行时选根目录的版本：

```bash
bash start.sh        # Shell
python3 start.py     # Python
node start-best.js   # Node.js
```

## 目录结构

```text
.
├── start.sh / start.py / start-best.js   # Argosbx + 哪吒，三种语言版本
├── komari/                               # Argosbx + 哪吒 / Komari + 容器端口探测
│   ├── start.sh / start.py / start-best.js
│   └── README.md
├── hy2-cfmonitor/                        # HY2 + CF Server Monitor 单入口部署
│   ├── start.sh
│   ├── scripts/
│   └── README.md
└── Java/                                 # Java 启动器与 jar 兜底方案
```

## 安全与注意事项

- 这些脚本会从上游仓库下载并执行最新版的 Argosbx、探针 agent 等组件。远程运行前请先审查脚本内容，只在你信任的来源上使用 `curl` / `wget` 远程执行的方式；上游更新也可能改变行为。
- 探针安装命令、哪吒 `NZ_CLIENT_SECRET`、Komari token 等都属于敏感配置。**不要把填入真实配置后的脚本提交到公开仓库**，公开仓库只保留空白填写区和占位示例。
- 探针在容器内采集的是容器可见的资源，不一定等于宿主机的完整资源。
- 容器重启后能否恢复，取决于平台是否持久化了脚本同步的本地文件和配置目录；换平台部署时请先确认持久化路径。
