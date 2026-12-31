# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

ALS (Another Looking-glass Server): a single Go binary (`backend/`) that serves an embedded Vue 3 UI (`ui/`) and exposes network diagnostics (ping, iperf3 server, speedtest.net CLI, LibreSpeed HTML5 speedtest, static-file speedtest, interface traffic graph, and a restricted web shell for ping/traceroute/nexttrace/mtr/speedtest). Configuration is entirely via environment variables (table in `README.md`; mapping in `backend/config/load_from_env.go`, defaults in `backend/config/init.go`).

## Commands

UI (from `ui/`, npm):
- `git submodule update --init --recursive` — required first; `ui/speedtest` is the librespeed submodule, and `vite build` copies `speedtest/speedtest_worker.js` over the tracked `ui/public/speedtest_worker.js` (revert that file after local builds).
- `npm ci` (dependencies are pinned by `ui/package-lock.json`; Dockerfiles and CI use `npm ci`, so update the lockfile when changing `package.json`), `npm run dev` (Vite dev server; proxies `/session` and `/method` to `http://127.0.0.1:8080`), `npm run build`, `npm run lint`, `npm run format`.
- `vue3-apexcharts` is pinned to `~1.4.4`: 1.8+ requires apexcharts ≥4 and breaks the install.
- `npm run lint` reports many pre-existing errors repo-wide (mostly `no-undef` for Vue APIs auto-imported by `unplugin-auto-import`); lint touched files individually.

Backend (from `backend/`, Go 1.21):
- The UI must be built and copied into `backend/embed/ui/` before building (`//go:embed ui` in `embed/ui.go`); that directory is gitignored except `.gitkeep`. E.g. `cp -r ../ui/dist/* embed/ui/ && go build -o als`.
- Linux-only (netlink, pty): on Windows/macOS cross-compile with `GOOS=linux` and run under WSL/Linux. `GOOS=linux go vet ./...` needs the embedded UI present.
- Run locally against the dev UI: `HTTP_PORT=8080 ./als`.
- Full image: `docker build -t als .` from repo root (`Dockerfile.cn` is the China-mirror variant). Runtime tools (iperf3, mtr, traceroute, nexttrace, speedtest CLI) are installed by `scripts/install-software.sh` in the image; iperf3 is auto-disabled if not on PATH.
- No test suite exists. When testing handlers with `httptest`, give each request a cancellable context: `client.HandleQueue` blocks until the queued request's context is done, which a real server does when the handler returns.

CI: `.github/workflows/docker-image.yml` builds multi-arch images and pushes them to `ghcr.io/<owner>/<repo>` (tags: `latest` on `master`, git tag, `sha-*`; PRs build without pushing). `release.yml` (tag push, or manual run without publishing) builds static (`CGO_ENABLED=0`) linux/darwin amd64/arm64 binaries with `-X main.version=<tag>`, packages `als-linux-*.tar.gz` from `packaging/linux/` (`install.sh`, `uninstall.sh`, `als.service`, `als.env`), and publishes a GitHub release with `SHA256SUMS`.

**Non-Docker install** (`packaging/linux/`): POSIX `sh` scripts (must also run under `dash`/BusyBox; `.gitattributes` keeps them LF and git tracks them as executable). The systemd unit runs as user `als` with ambient `CAP_NET_RAW` + `CAP_NET_BIND_SERVICE` (raw-ICMP ping, ports < 1024; inherited by web-shell tools). Don't add `NoNewPrivileges` (breaks setuid `mtr-packet`). Never reuse `scripts/install-speedtest.sh` on a host — it ends with `rm -rf /tmp/*`.

## Architecture

**Session model (SSE-centric).** The browser opens `GET /session` as an EventSource (`als/controller/session/session.go`). The server generates a UUID, registers a `client.ClientSession` (a message channel + request context) in the global `client.Clients` map, then emits `SessionId`, `Config` (the `ALSConfig` JSON plus client IP), and `InterfaceCache` events. The connection stays open and forwards every `client.Message` pushed onto that session's channel. The session is removed when the SSE request closes.

**Method calls push results over SSE, not in the HTTP response.** Routes in `als/route.go`:
- `/method/*` — session id sent in the `session` header (`MiddlewareSessionOnHeader`). Handlers (e.g. `ping`, `iperf3/server`, `speedtest_dot_net`) stream progress by writing named messages to `clientSession.Channel`; the UI listens for those event names on its EventSource (`ui/src/stores/app.js` → `requestMethod`, components in `ui/src/components/Utilities/`).
- `/session/:session/*` — session id in the URL (`MiddlewareSessionOnUrl`) for things that can't set headers: the WebSocket shell and the speedtest download/upload/file endpoints.
- Routes are only registered when the corresponding `Feature*` flag is enabled, and the config JSON tells the UI which features to show — add new features in both places.
- `ClientSession.GetContext` derives a context cancelled when either the SSE session or the method request ends; use it in long-running handlers so work stops when the user leaves.
- Background goroutines (`als/timer/`) broadcast to all sessions via `client.BroadCastMessage` (interface traffic, memory usage). `client/queue.go` serializes some jobs.

**Fake shell.** `/session/:id/shell` upgrades to WebSocket and spawns the same binary with `--shell` under a pty (`als/controller/shell/shell.go`). In that mode `main.go` loads config only and runs `fakeshell/` — a `reeflective/console` + cobra REPL that exposes only whitelisted executables (per feature flags) and filters dangerous args (e.g. ping flood `-f`). Any new shell command must go through this whitelist.

**Static UI.** Served from the embedded FS by explicit routes (`/`, `/assets/:filename`, `/speedtest_worker.js`, `/favicon.ico`); new top-level static files need a route. Vite `base: './'` keeps paths relative.

**UI.** Vue 3 + Pinia (single store `stores/app.js`) + Naive UI (auto-imported via unplugin), vue-i18n with `src/locales/{en-US,zh-CN}.json` (fallback is English) — add strings to both locale files.
