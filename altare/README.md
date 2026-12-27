# Altare 启动脚本

适配 Altare 沙盒容器：开机自动恢复 HY2 节点与 CF Monitor 探针。

## 用法

Altare 后台 Startup command 填：

```bash
/bin/bash /root/start.sh
```

首次部署把本目录 `start.sh` 放到容器 `/root/start.sh`。脚本会自我更新（从本仓库 altare/start.sh 拉取）、写 crontab @reboot、拉起 `/opt/hy2-cfmonitor/start.sh`（缺失时自动下载 hy2-cfmonitor 入口），并兜底运行探针 `container-start`。哪吒为可选：有 nezha.yml 或 NZ_CMD 才启动，非交互启动不等待输入。
