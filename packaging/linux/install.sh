#!/bin/sh
# Install ALS (Another Looking-glass Server) without Docker.
#
#   sudo ./install.sh [--port N] [--listen-ip IP] [--with-tools] [--no-service]
#
#   --port N         HTTP port to listen on (default 80)
#   --listen-ip IP   only listen on this address (default: all addresses)
#   --with-tools     also install the diagnostic tools used by the web UI:
#                    iperf3, mtr, traceroute, ping (package manager),
#                    nexttrace and the speedtest.net CLI (downloaded)
#   --no-service     only install the binary and config, don't set up systemd
#
# Running it again upgrades the binary and keeps /etc/als/als.env;
# --port / --listen-ip update just those values in it.
set -eu

BIN_DIR=/usr/local/bin
CONF_DIR=/etc/als
UNIT_FILE=/etc/systemd/system/als.service
SERVICE_USER=als

WITH_TOOLS=0
WITH_SERVICE=1
PORT_ARG=""
LISTEN_ARG=""

usage() { awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; }
die() { echo "$*" >&2; exit 1; }

ORIG_ARGS="$*"
while [ $# -gt 0 ]; do
    case "$1" in
        --port) [ $# -ge 2 ] || die "--port needs a value"; PORT_ARG=$2; shift ;;
        --port=*) PORT_ARG=${1#*=} ;;
        --listen-ip) [ $# -ge 2 ] || die "--listen-ip needs a value"; LISTEN_ARG=$2; shift ;;
        --listen-ip=*) LISTEN_ARG=${1#*=} ;;
        --with-tools) WITH_TOOLS=1 ;;
        --no-service) WITH_SERVICE=0 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "Unknown option: $1" ;;
    esac
    shift
done

if [ -n "$PORT_ARG" ]; then
    case "$PORT_ARG" in
        ''|*[!0-9]*) die "Invalid --port: $PORT_ARG (must be a number 1-65535)" ;;
    esac
    if [ "$PORT_ARG" -lt 1 ] || [ "$PORT_ARG" -gt 65535 ]; then
        die "Invalid --port: $PORT_ARG (must be a number 1-65535)"
    fi
fi

if [ -n "$LISTEN_ARG" ]; then
    case "$LISTEN_ARG" in
        *[!0-9a-fA-F.:\[\]]*) die "Invalid --listen-ip: $LISTEN_ARG (use an IPv4 or IPv6 address)" ;;
    esac
    # The server listens on "LISTEN_IP:PORT", so IPv6 needs brackets.
    case "$LISTEN_ARG" in
        \[*) ;;
        *:*) LISTEN_ARG="[$LISTEN_ARG]" ;;
    esac
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "Please run as root, e.g. sudo $0 $ORIG_ARGS" >&2
    exit 1
fi

SRC_DIR=$(cd "$(dirname "$0")" && pwd)
if [ ! -f "$SRC_DIR/als" ]; then
    echo "Cannot find the als binary next to this script ($SRC_DIR)." >&2
    exit 1
fi

info() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }

has_systemd() {
    command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]
}

download() { # url dest
    if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 3 -o "$2" "$1"
    elif command -v wget >/dev/null 2>&1; then
        wget -q -O "$2" "$1"
    else
        warn "Neither curl nor wget is available, cannot download $1"
        return 1
    fi
}

# ---------------------------------------------------------------- binary
info "Installing $BIN_DIR/als"
mkdir -p "$BIN_DIR"
# Copy then rename, so upgrading a running binary is safe.
cp "$SRC_DIR/als" "$BIN_DIR/.als.new"
chmod 0755 "$BIN_DIR/.als.new"
mv -f "$BIN_DIR/.als.new" "$BIN_DIR/als"

# ---------------------------------------------------------------- config
mkdir -p "$CONF_DIR"
if [ -f "$CONF_DIR/als.env" ]; then
    info "Keeping existing $CONF_DIR/als.env"
else
    info "Creating $CONF_DIR/als.env"
    cp "$SRC_DIR/als.env" "$CONF_DIR/als.env"
    chmod 0644 "$CONF_DIR/als.env"
fi

# Set KEY=VALUE in als.env, replacing any existing (or commented-out) KEY line.
set_env() {
    awk -v k="$1" -v v="$2" '
        $0 ~ "^[[:space:]]*#?[[:space:]]*" k "=" { if (!done) { print k "=" v; done = 1 } next }
        { print }
        END { if (!done) print k "=" v }
    ' "$CONF_DIR/als.env" > "$CONF_DIR/.als.env.new"
    chmod 0644 "$CONF_DIR/.als.env.new"
    mv -f "$CONF_DIR/.als.env.new" "$CONF_DIR/als.env"
    info "Set $1=$2 in $CONF_DIR/als.env"
}
[ -z "$PORT_ARG" ] || set_env HTTP_PORT "$PORT_ARG"
[ -z "$LISTEN_ARG" ] || set_env LISTEN_IP "$LISTEN_ARG"

# ---------------------------------------------------------------- tools
install_tools() {
    info "Installing diagnostic tools"
    if command -v apt-get >/dev/null 2>&1; then
        DEBIAN_FRONTEND=noninteractive apt-get update -y || true
        DEBIAN_FRONTEND=noninteractive apt-get install -y iperf3 mtr-tiny traceroute iputils-ping \
            || warn "Some packages failed to install"
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y iperf3 mtr traceroute iputils || warn "Some packages failed to install"
    elif command -v yum >/dev/null 2>&1; then
        yum install -y iperf3 mtr traceroute iputils || warn "Some packages failed to install"
    elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache iperf3 mtr traceroute iputils || warn "Some packages failed to install"
    elif command -v pacman >/dev/null 2>&1; then
        pacman -S --noconfirm --needed iperf3 mtr traceroute iputils || warn "Some packages failed to install"
    elif command -v zypper >/dev/null 2>&1; then
        zypper --non-interactive install iperf3 mtr traceroute iputils || warn "Some packages failed to install"
    else
        warn "Unknown package manager: install iperf3, mtr, traceroute and ping yourself"
    fi

    case "$(uname -m)" in
        x86_64|amd64) NT_ARCH=amd64; ST_ARCH=x86_64 ;;
        aarch64|arm64) NT_ARCH=arm64; ST_ARCH=aarch64 ;;
        *) NT_ARCH=""; ST_ARCH="" ;;
    esac

    if command -v nexttrace >/dev/null 2>&1; then
        info "nexttrace already installed"
    elif [ -n "$NT_ARCH" ]; then
        info "Downloading nexttrace"
        if download "https://github.com/nxtrace/NTrace-core/releases/latest/download/nexttrace_linux_$NT_ARCH" \
            "$BIN_DIR/.nexttrace.new"; then
            chmod 0755 "$BIN_DIR/.nexttrace.new"
            mv -f "$BIN_DIR/.nexttrace.new" "$BIN_DIR/nexttrace"
        else
            rm -f "$BIN_DIR/.nexttrace.new"
            warn "nexttrace download failed"
        fi
    else
        warn "No nexttrace build for $(uname -m)"
    fi

    if command -v speedtest >/dev/null 2>&1; then
        info "speedtest CLI already installed"
    elif [ -n "$ST_ARCH" ]; then
        info "Downloading the speedtest.net CLI"
        TMP=$(mktemp -d)
        if download "https://install.speedtest.net/app/cli/ookla-speedtest-1.2.0-linux-$ST_ARCH.tgz" "$TMP/st.tgz" \
            && tar -xzf "$TMP/st.tgz" -C "$TMP" speedtest; then
            chmod 0755 "$TMP/speedtest"
            mv -f "$TMP/speedtest" "$BIN_DIR/speedtest"
        else
            warn "speedtest CLI download failed"
        fi
        rm -rf "$TMP"
    else
        warn "No speedtest CLI build for $(uname -m)"
    fi
}

if [ "$WITH_TOOLS" -eq 1 ]; then
    install_tools
fi

# ---------------------------------------------------------------- service
if [ "$WITH_SERVICE" -eq 1 ] && has_systemd; then
    if ! id "$SERVICE_USER" >/dev/null 2>&1; then
        info "Creating system user $SERVICE_USER"
        NOLOGIN=$(command -v nologin 2>/dev/null || echo /bin/false)
        if command -v useradd >/dev/null 2>&1; then
            useradd --system --no-create-home --home-dir /var/lib/als --shell "$NOLOGIN" "$SERVICE_USER"
        else
            adduser -S -D -H -h /var/lib/als -s "$NOLOGIN" "$SERVICE_USER"
        fi
    fi

    info "Installing systemd service"
    cp "$SRC_DIR/als.service" "$UNIT_FILE"
    chmod 0644 "$UNIT_FILE"
    systemctl daemon-reload
    systemctl enable als >/dev/null 2>&1
    systemctl restart als

    sleep 1
    if systemctl is-active --quiet als; then
        info "ALS is running."
    else
        warn "The service did not start. Check: journalctl -u als -n 50"
    fi
    PORT=$(sed -n 's/^[[:space:]]*HTTP_PORT=["]\{0,1\}\([0-9]*\).*/\1/p' "$CONF_DIR/als.env" | tail -n 1)
    LISTEN=$(sed -n 's/^[[:space:]]*LISTEN_IP=["]\{0,1\}\([^"]*\).*/\1/p' "$CONF_DIR/als.env" | tail -n 1)
    echo
    if [ -n "$LISTEN" ] && [ "$LISTEN" != "0.0.0.0" ]; then
        echo "Open http://$LISTEN:${PORT:-80}/ in your browser."
    else
        echo "Open http://<this server's IP>:${PORT:-80}/ in your browser."
    fi
    echo "Settings: $CONF_DIR/als.env  (then: systemctl restart als)"
    echo "Logs:     journalctl -u als -f"
else
    if [ "$WITH_SERVICE" -eq 1 ]; then
        warn "systemd not found, the service was not installed."
    fi
    echo
    echo "Start ALS manually (as root, so ping and port 80 work):"
    echo "  set -a; . $CONF_DIR/als.env; set +a; $BIN_DIR/als"
fi
