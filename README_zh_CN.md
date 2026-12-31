[![docker image build](https://github.com/Gkimins/als/actions/workflows/docker-image.yml/badge.svg)](https://github.com/Gkimins/als/actions/workflows/docker-image.yml)


语言: [English](README.md) | 简体中文

# ALS - 另一个 Looking-glass 服务器

> 本仓库是 [wikihost-opensource/als](https://github.com/wikihost-opensource/als) 的分支，参见 [本分支的改动](#本分支的改动)。

## 快速开始 (Docker 环境)
```
docker run -d --name looking-glass --restart always --network host ghcr.io/gkimins/als:latest
```

镜像发布在 [GitHub Container Registry](https://github.com/Gkimins/als/pkgs/container/als)，支持 `linux/amd64` 和 `linux/arm64`。标签：`latest`（`master` 分支）、发布版本的 `<git 标签>`，以及对应某次构建的 `sha-<提交>`。

[DEMO](http://lg.hk1-bgp.hkg.50network.com/)（上游演示站）

如果不想使用 Docker，请参见 [不使用 Docker 运行](#不使用-docker-运行)。

## 不使用 Docker 运行
每个 [Release](https://github.com/Gkimins/als/releases) 都提供静态编译的 Linux 安装包（amd64 / arm64），已内置网页界面，不需要 Docker，也不依赖任何系统库。

```
# ARM 服务器请使用 als-linux-arm64.tar.gz
curl -fLO https://github.com/Gkimins/als/releases/latest/download/als-linux-amd64.tar.gz
tar xzf als-linux-amd64.tar.gz
cd als-linux-amd64
sudo ./install.sh --port 8080 --with-tools
```

`install.sh` 会安装 `/usr/local/bin/als`，创建 `/etc/als/als.env`，并启动名为 `als` 的 systemd 服务。服务以无特权的 `als` 用户运行，只授予 ping 和监听 1024 以下端口所需的权限。选项：

| 选项             | 说明                                                                                     |
| ---------------- | ---------------------------------------------------------------------------------------- |
| `--port N`       | HTTP 端口（默认 80）                                                                     |
| `--listen-ip IP` | 只监听这个地址（默认：全部）                                                             |
| `--with-tools`   | 同时安装 iperf3、mtr、traceroute、ping（通过包管理器）以及 nexttrace 和 speedtest.net CLI |
| `--no-service`   | 只安装程序和配置，不创建 systemd 服务                                                    |

- 修改配置：编辑 `/etc/als/als.env`（变量与[下方环境变量表](#环境变量表)相同），然后执行 `sudo systemctl restart als`。
- 查看日志：`journalctl -u als -f`
- 升级：运行新版本安装包中的 `install.sh`，已有的 `als.env` 会保留。
- 卸载：`sudo ./uninstall.sh`（加 `--purge` 会同时删除配置和 `als` 用户）。
- 不安装直接试用：`sudo HTTP_PORT=8080 ./als`，以 root 运行才能使用 ping。
- 如果没有安装对应工具（iperf3、mtr、traceroute、nexttrace、speedtest），相关功能会被隐藏，或在网页 shell 中提示未安装。
- 每个 Release 也附带 macOS 版本的程序。

## 配置要求
 - 内存: 32MB 或更好

## 如何修改配置
```
# 你需要在 docker 命令中传递环境变量设置参数: -e KEY=VALUE
# 你可以在 环境变量表 中找到 KEY
# 例如，将监听端口改为 8080
docker run -d \
    --name looking-glass \
    -e HTTP_PORT=8080 \
    --restart always \
    --network host \
    ghcr.io/gkimins/als:latest
``` 

## 环境变量表
| Key                       | 示例                                                                | 默认                                                    | 描述                                                                             |
| ------------------------- | ---------------------------------------------------------------------- | ---------------------------------------------------------- | --------------------------------------------------------------------------------------- |
| LISTEN_IP                 | 127.0.0.1                                                              | (全部  IP)                                                   | 监听在哪一个 IP 上                                                     |
| HTTP_PORT                 | 80                                                                     | 80                                                         | 监听在哪一个端口上                                                              |
| SPEEDTEST_FILE_LIST       | 100MB 1GB                                                              | 1MB 10MB 100MB 1GB                                         | 静态文件大小列表, 使用空格隔开                                          |
| LOCATION                  | "this is location"                                                     | (请求 ipapi.co 获取) | 服务器位置的文本                                                                         |
| PUBLIC_IPV4               | 1.1.1.1                                                                | (从在线获取)                            | 服务器的 IPv4 地址                                                          |
| PUBLIC_IPV6               | fe80::1                                                                | (从在线获取)                            | 服务器的 IPv6 地址                                                          |
| DISPLAY_TRAFFIC           | true                                                                   | true                                                       | 实时流量开关                                                      |
| ENABLE_SPEEDTEST          | true                                                                   | true                                                       | 测速功能开关                                                            |
| UTILITIES_PING            | true                                                                   | true                                                       | Ping 功能开关                                                                 |
| UTILITIES_SPEEDTESTDOTNET | true                                                                   | true                                                       | Speedtest.net 功能开关                                                        |
| UTILITIES_FAKESHELL       | true                                                                   | true                                                       | Shell 功能开关                                                           |
| UTILITIES_IPERF3          | true                                                                   | true                                                       | iPerf3 服务器功能开关                                                               |
| UTILITIES_IPERF3_PORT_MIN | 30000                                                                  | 30000                                                      | iPerf3 服务器端口范围 - 开始                                                         |
| UTILITIES_IPERF3_PORT_MAX | 31000                                                                  | 31000                                                      | iPerf3 服务器端口范围 - 结束                                                           |
| SPONSOR_MESSAGE           | "Test message" or "/tmp/als_readme.md" or "http://some_host/114514.md" | ''                                                         | 显示节点赞助商信息 (支持 Markdown, 支持 URL/文字/文件 (文件需要映射到容器中, 使用映射后的路径) |


## 功能
- [x] HTML 5 速度测试
- [x] 文件下载测试 / 100MB 文件上传测试
- [x] Ping - IPv4 / IPv6
- [x] iPerf3 服务器控制
- [x] 实时网卡流量显示
- [x] Speedtest.net 客户端
- [x] 在线 shell 盒子 (限制命令)
- [x] [NextTrace](https://github.com/nxtrace/NTrace-core) 支持

## 本分支的改动
- **100MB 上传测试**：在文件下载测试下方新增“文件上传测试”按钮。浏览器向 `POST /session/<id>/speedtest/upload/100MB` 上传 100MB 数据，显示进度、实时速度，以及由服务器计时得出的最终 Mbps。与文件下载测试使用同一个功能开关和同一个排队队列。
- **Docker 镜像发布到 GHCR**：`.github/workflows/docker-image.yml` 构建多架构镜像，并在每次推送到 `master`、推送标签、每周定时以及手动触发时推送到 `ghcr.io/gkimins/als`。Pull Request 只构建、不推送。
- **可复现的 UI 构建**：提交了 `ui/package-lock.json`，Dockerfile 和发布工作流改用 `npm ci`。`vue3-apexcharts` 固定为 `~1.4.4`，因为新版本需要 apexcharts 4+，会导致构建失败。
- **翻译修正**：修正了 HTML5 测速中文界面里上行/下行标签颠倒的问题。
- **无需 Docker 安装**：Release 中提供静态编译的程序，以及包含 `install.sh`（systemd 服务、`--port`、`--listen-ip`、`--with-tools`）和 `uninstall.sh` 的 `als-linux-*.tar.gz` 安装包。`als --version` 可显示版本号。

## Thanks to
https://github.com/librespeed/speedtest

https://www.jetbrains.com/

## License

Code is licensed under MIT Public License.

* If you wish to support my efforts, keep the "Powered by WIKIHOST Opensource - ALS" link intact.

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=wikihost-opensource/als&type=Date)](https://star-history.com/#wikihost-opensource/als&Date)
