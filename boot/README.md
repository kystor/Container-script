# 通用容器启动脚本

把旧的 Argosbx + 哪吒探针方式，换成自己的 HY2 节点脚本 + CF Monitor 探针。平台无关：Altare、Render、Docker、LXC、普通 VPS 都能用，不写死任何平台路径。

## 用法

把 `start.sh` 放到容器里（例如 `/root/start.sh`），平台启动命令填：

```bash
/bin/bash /root/start.sh
```

或直接远程运行：

```bash
bash <(curl -Ls https://raw.githubusercontent.com/kystor/Container-script/main/boot/start.sh)
```

## 行为

- 自我更新：从本仓库 `boot/start.sh` 拉取最新版到 `$HOME/start.sh`
- 开机自启：写 crontab `@reboot`（有 crontab 才写，没有跳过）
- 主业务：运行 `/opt/hy2-cfmonitor/start.sh`（缺失时自动下载 hy2-cfmonitor 入口，首次会提示粘贴探针安装命令），setsid 脱离会话，关终端不中断；无 setsid 时用 nohup 兜底
- 探针兜底：`/opt/cfmonitor/container-start` 存在时直接拉起
- 哪吒可选：有 `nezha.yml` 或 `NZ_CMD` 才启动；非交互（开机自启）不等待输入
