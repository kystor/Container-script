# HY2 + CF Server Monitor 容器方案

本目录提供一个独立的容器启动方案，不修改仓库根目录原有的 `start.sh`、`komari/` 等脚本。

它将两个项目组合起来：

- **HY2 节点**：使用你自己的 `kystor/tuic-hy2-node.js-python` 仓库中的 `hy2.sh`。
- **监控探针**：使用你自己的 `kystor/server-monitor`（CF Server Monitor Pro）Linux/容器 Agent。

## 一、首次配置

在容器内部使用 root 终端执行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/kystor/Container-script/refs/heads/main/hy2-cfmonitor/start.sh) setup
```

脚本会下载并启动原版 `hy2.sh` 管理菜单。

在 HY2 菜单中：

1. 选择创建节点。
2. 按提示完成节点配置。
3. 创建完成后，选择启动节点。
4. 退出 HY2 菜单。

原版 HY2 脚本负责保存节点配置、证书、认证信息、流量统计和启用状态。容器模式下，节点启用状态保存在 `/opt/hy2/runtime/enabled/`，下次运行启动器时会自动恢复，不需要重新创建节点。

## 二、安装 CF Server Monitor 探针

1. 打开已经部署好的 CF Server Monitor 面板。
2. 在后台节点列表中添加一个节点。
3. 点击该节点的“复制安装”，选择 Linux / 容器命令。
4. 在目标容器内部的 root 终端执行整条命令。
5. 等待安装器显示安装完成，并确认指标服务和网页终端服务均握手成功。

**不要自行拼接 API_SECRET、node_id 或通信 Token。** 应直接使用后台为该节点生成的完整安装命令。密钥由安装器写入 `/opt/cfmonitor` 的受保护配置，不需要写进本仓库，也不要提交到 GitHub。

## 三、设置容器启动命令（关键）

CF Server Monitor 的容器 Agent 不是只执行一次安装命令就能跨容器重启自动恢复。需要让容器平台每次启动时都调用它提供的 `container-start` 入口。

在容器平台的“启动命令 / Start Command”中填写：

```bash
/opt/cfmonitor/container-start bash /root/.hy2-cfmonitor/start.sh run
```

这里假设容器使用 root 用户，且 root 的 HOME 是 `/root`。

如果实际 HOME 不为 `/root`，请把路径替换为首次 setup 后脚本输出的启动器保存路径。

这个启动命令的执行顺序是：

1. `/opt/cfmonitor/container-start` 启动 CF Server Monitor 的指标探针和网页终端服务。
2. 它再执行本目录的 `start.sh run`。
3. `start.sh run` 调用原版 HY2 管理脚本进行初始化。
4. 原版 HY2 脚本根据已保存的 enabled 标记，恢复之前启用的 HY2 节点。
5. 启动器以 `sleep infinity` 保持容器主进程。

探针启动失败时，CF 项目的 `container-start` 仍会继续执行传入的业务命令；但应查看安装日志并修复探针问题。

## 四、日常管理

进入容器终端后，使用 HY2 原有快捷命令：

```bash
sr
```

也可以直接执行：

```bash
bash /root/.hy2-cfmonitor/start.sh setup
```

再次进入原版 HY2 菜单后，可照常创建、查看、启动、停止、删除节点以及管理流量额度。

CF Server Monitor 的维护菜单：

```bash
starmt
```

查看 CF Agent 安装日志：

```bash
tail -n 80 /opt/cfmonitor/install.log
```

HY2 容器模式日志位于：

```text
/opt/hy2/logs/
```

## 五、数据持久化与限制

如果容器平台只重启容器但保留原可写层，HY2 和 CF Agent 会在启动入口执行后恢复。

如果平台会删除并重建容器，必须把以下目录挂载到持久化存储，或在镜像构建阶段预装并保留：

- `/opt/hy2`：HY2 核心、节点配置、证书、认证、流量统计和节点启用状态。
- `/opt/cfmonitor`：CF Agent、通信密钥、节点配置和备份。
- `/root/.hy2-cfmonitor`：本启动器及下载的 HY2 脚本（如果使用了不同 HOME，请对应调整）。

其中 `/opt/cfmonitor` 和 `/opt/hy2` 含有敏感配置，持久化目录应限制访问权限，不要公开分享。

CF Server Monitor 在容器内采集的是**当前容器可见的资源和网络命名空间**，不是宿主机整台 VPS 的完整指标。容器需要正常提供可读的 `/proc`、当前容器 cgroup 和可用的 `/dev/pts`。不应为此开启特权容器或共享宿主机 PID/网络命名空间。

## 六、手动启动和排错

只启动 HY2 恢复流程（不经过 CF 探针入口）：

```bash
bash /root/.hy2-cfmonitor/start.sh run
```

检查 HY2 进程和日志：

```bash
ps aux | grep '[h]ysteria'
ls -l /opt/hy2/runtime/enabled/
ls -lh /opt/hy2/logs/
```

检查 CF Agent：

```bash
starmt
```

请注意：`run` 模式会保持前台运行，适合配置为容器平台的主启动命令；不要在同一个容器中重复启动多个 `run` 实例。
