[![docker image build](https://github.com/Gkimins/als/actions/workflows/docker-image.yml/badge.svg)](https://github.com/Gkimins/als/actions/workflows/docker-image.yml)


Language: English | [简体中文](README_zh_CN.md)

# ALS - Another Looking-glass Server

> This is a fork of [wikihost-opensource/als](https://github.com/wikihost-opensource/als). See [Changes in this fork](#changes-in-this-fork).

## Quick start
```
docker run -d --name looking-glass --restart always --network host ghcr.io/gkimins/als:latest
```

Images are published to [GitHub Container Registry](https://github.com/Gkimins/als/pkgs/container/als) for `linux/amd64` and `linux/arm64`. Tags: `latest` (the `master` branch), `<git tag>` for releases, and `sha-<commit>` for a specific build.

[DEMO](http://lg.hk1-bgp.hkg.50network.com/) (upstream demo)

If you don't want to use Docker, see [Run without Docker](#run-without-docker).

## Run without Docker
Each [release](https://github.com/Gkimins/als/releases) has a static Linux package (amd64 / arm64) with the web UI built in. It doesn't need Docker or any libraries.

```
# use als-linux-arm64.tar.gz on ARM servers
curl -fLO https://github.com/Gkimins/als/releases/latest/download/als-linux-amd64.tar.gz
tar xzf als-linux-amd64.tar.gz
cd als-linux-amd64
sudo ./install.sh --port 8080 --with-tools
```

`install.sh` installs `/usr/local/bin/als`, creates `/etc/als/als.env` and starts a systemd service `als`. The service runs as an unprivileged `als` user with only the permissions ping and ports below 1024 need. Options:

| Option           | Description                                                                                          |
| ---------------- | ---------------------------------------------------------------------------------------------------- |
| `--port N`       | HTTP port (default 80)                                                                               |
| `--listen-ip IP` | Only listen on this address (default: all)                                                           |
| `--with-tools`   | Also install iperf3, mtr, traceroute, ping (package manager), nexttrace and the speedtest.net CLI    |
| `--no-service`   | Only install the binary and config, no systemd service                                               |

- Change settings: edit `/etc/als/als.env` (the same variables as the [table below](#environment-variable-table)), then `sudo systemctl restart als`.
- Logs: `journalctl -u als -f`
- Upgrade: run `install.sh` from a newer package. Your `als.env` is kept.
- Uninstall: `sudo ./uninstall.sh` (add `--purge` to also delete the config and the `als` user).
- Try it without installing: `sudo HTTP_PORT=8080 ./als`. It runs as root so ping works.
- Features whose tool isn't installed (iperf3, mtr, traceroute, nexttrace, speedtest) are hidden or report "not installed" in the web shell.
- Binaries for macOS are also attached to each release.

## Host Requirements
 - RAM: 32MB or more

## How to change config
```
# you need pass -e KEY=VALUE to docker command
# you can find the KEY below the [Image Environment Variables]
# for example, change the listen port to 8080
docker run -d \
    --name looking-glass \
    -e HTTP_PORT=8080 \
    --restart always \
    --network host \
    ghcr.io/gkimins/als:latest
``` 

## Environment variable table
| Key                       | Example                                                                | Default                                                    | Description                                                                             |
| ------------------------- | ---------------------------------------------------------------------- | ---------------------------------------------------------- | --------------------------------------------------------------------------------------- |
| LISTEN_IP                 | 127.0.0.1                                                              | (all ip)                                                   | which IP address will be listen use                                                     |
| HTTP_PORT                 | 80                                                                     | 80                                                         | which HTTP port should use                                                              |
| SPEEDTEST_FILE_LIST       | 100MB 1GB                                                              | 1MB 10MB 100MB 1GB                                         | size of static test files, separate with space                                          |
| LOCATION                  | "this is location"                                                     | (request from http://ipapi.co) | location string                                                                         |
| PUBLIC_IPV4               | 1.1.1.1                                                                | (fetch from http://ifconfig.co)                            | The IPv4 address of the server                                                          |
| PUBLIC_IPV6               | fe80::1                                                                | (fetch from http://ifconfig.co)                            | The IPv6 address of the server                                                          |
| DISPLAY_TRAFFIC           | true                                                                   | true                                                       | Toggle the streaming traffic graph                                                      |
| ENABLE_SPEEDTEST          | true                                                                   | true                                                       | Toggle the speedtest feature                                                            |
| UTILITIES_PING            | true                                                                   | true                                                       | Toggle the ping feature                                                                 |
| UTILITIES_SPEEDTESTDOTNET | true                                                                   | true                                                       | Toggle the speedtest.net feature                                                        |
| UTILITIES_FAKESHELL       | true                                                                   | true                                                       | Toggle the HTML Shell feature                                                           |
| UTILITIES_IPERF3          | true                                                                   | true                                                       | Toggle the iperf3 feature                                                               |
| UTILITIES_IPERF3_PORT_MIN | 30000                                                                  | 30000                                                      | iperf3 listen port range - from                                                         |
| UTILITIES_IPERF3_PORT_MAX | 31000                                                                  | 31000                                                      | iperf3 listen port range - to                                                           |
| SPONSOR_MESSAGE           | "Test message" or "/tmp/als_readme.md" or "http://some_host/114514.md" | ''                                                         | Show server sponsor message (support markdown file, required mapping file to container) |


## Features
- [x] HTML 5 Speed Test
- [x] File download test / 100MB file upload test
- [x] Ping - IPv4 / IPv6
- [x] iPerf3 server
- [x] Streaming traffic graph
- [x] Speedtest.net Client
- [x] Online shell box (limited commands)
- [x] [NextTrace](https://github.com/nxtrace/NTrace-core) Support

## Changes in this fork
- **100MB upload test**: a "File Upload Test" button under the file download test. The browser uploads 100MB to `POST /session/<id>/speedtest/upload/100MB` and shows progress, live speed and a final Mbps result timed by the server. It is controlled by the same switch as the file download test and uses the same queue.
- **Docker image on GHCR**: `.github/workflows/docker-image.yml` builds multi-arch images and pushes them to `ghcr.io/gkimins/als` on every push to `master`, on tags, weekly and on manual runs. Pull requests build without pushing.
- **Reproducible UI build**: `ui/package-lock.json` is committed and the Dockerfiles and release workflow use `npm ci`. `vue3-apexcharts` is pinned to `~1.4.4`, because newer versions require apexcharts 4+ and broke the build.
- **Translation fix**: the swapped zh-CN upload/download labels in the HTML5 speed test are corrected.
- **Docker-free install**: releases include static binaries and `als-linux-*.tar.gz` packages with `install.sh` (systemd service, `--port`, `--listen-ip`, `--with-tools`) and `uninstall.sh`. `als --version` prints the release version.

## Thanks to
https://github.com/librespeed/speedtest

https://www.jetbrains.com/

## License

Code is licensed under MIT Public License.

* If you wish to support my efforts, keep the "Powered by WIKIHOST Opensource - ALS" link intact.

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=wikihost-opensource/als&type=Date)](https://star-history.com/#wikihost-opensource/als&Date)
