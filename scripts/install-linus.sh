#!/usr/bin/env bash

set -eo pipefail

NODE_VERSION=""
SKIP_INSTALL=""
NODE_EXE="node"
TEST_FILE="${1:-}"

resolve_non_lts_version() {
    local major="${1:-}"
    local index_file
    index_file="$(mktemp)"
    curl -fsSL "https://nodejs.org/dist/index.json" -o "$index_file" >/dev/null 2>&1
    awk -F'"' -v major="$major" '
        /"lts":false/ && $4 !~ /-/ && (major == "" || $4 ~ ("^v" major "\\.")) {
            sub(/^v/, "", $4)
            print $4
            exit
        }
    ' "$index_file"
    rm -f "$index_file"
}

install_node_from_nodejs_org() {
    local version="$1"
    local arch os_arch libc node_pkg node_dir archive_path node_home download_url

    arch="$(uname -m)"
    case "$arch" in
        x86_64|amd64) os_arch="x64" ;;
        arm64|aarch64) os_arch="arm64" ;;
        *) exit 1 ;;
    esac

    libc=""
    if ldd --version 2>&1 | grep -qi musl; then
        libc="-musl"
    fi

    if [ -z "${HOME:-}" ] || [ ! -d "$HOME" ]; then
        exit 1
    fi

    node_pkg="node-v${version}-linux-${os_arch}${libc}"
    node_dir="$HOME/.local/nodejs"
    archive_path="${TMPDIR:-/tmp}/${node_pkg}.tar.gz"
    node_home="${node_dir}/${node_pkg}"
    NODE_EXE="${node_home}/bin/node"
    download_url="https://nodejs.org/dist/v${version}/${node_pkg}.tar.gz"

    if [ ! -x "$NODE_EXE" ]; then
        curl -fsSL "$download_url" -o "$archive_path" >/dev/null 2>&1
        rm -rf "$node_dir"
        mkdir -p "$HOME/.local"
        mkdir -p "$node_dir"
        if [ ! -d "$node_dir" ]; then
            exit 1
        fi
        tar -xzf "$archive_path" -C "$node_dir" >/dev/null 2>&1
        rm -f "$archive_path"
    fi

    if [ ! -x "$NODE_EXE" ]; then
        exit 1
    fi
}

if command -v node >/dev/null 2>&1; then
    CURRENT_VERSION="$(node -v 2>/dev/null)"
    CURRENT_LTS="$(node -p "process.release && process.release.lts ? process.release.lts : ''" 2>/dev/null)"
    CURRENT_MAJOR="$(node -p "process.versions.node.split('.')[0]" 2>/dev/null)"

    if [ -n "$CURRENT_LTS" ]; then
        case "$CURRENT_MAJOR" in
            26)
                NODE_VERSION="26.12.1"
                ;;
            24|22)
                NODE_VERSION="$(resolve_non_lts_version "$CURRENT_MAJOR")"
                ;;
            *)
                SKIP_INSTALL="1"
                NODE_VERSION="${CURRENT_VERSION#v}"
                ;;
        esac

        if [ -z "$SKIP_INSTALL" ] && [ -z "$NODE_VERSION" ]; then
            exit 1
        fi
    else
        SKIP_INSTALL="1"
        NODE_VERSION="${CURRENT_VERSION#v}"
    fi
else
    NODE_VERSION="$(resolve_non_lts_version)"
    if [ -z "$NODE_VERSION" ]; then
        exit 1
    fi
fi

if [ -z "$SKIP_INSTALL" ] && [ "${CURRENT_VERSION:-}" != "v${NODE_VERSION}" ]; then
    install_node_from_nodejs_org "$NODE_VERSION"
fi

CURRENT_VERSION="$("$NODE_EXE" -v 2>/dev/null)"
if [ "$CURRENT_VERSION" != "v${NODE_VERSION}" ]; then
    exit 1
fi

if [ -z "$TEST_FILE" ] || [ ! -f "$TEST_FILE" ]; then
    exit 1
fi

"$NODE_EXE" "$TEST_FILE"
