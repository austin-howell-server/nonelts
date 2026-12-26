#!/usr/bin/env bash

set -eo pipefail

NODE_VERSION=""
NVM_VERSION="v0.40.3"
SKIP_INSTALL=""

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

load_nvm() {
    export NVM_DIR="$HOME/.nvm"

    if [ ! -s "$NVM_DIR/nvm.sh" ]; then
        exit 1
    fi

    # nvm is not compatible with set -e / pipefail.
    set +e
    set +o pipefail
    # shellcheck disable=SC1091
    . "$NVM_DIR/nvm.sh" >/dev/null 2>&1
    set -e
    set -o pipefail

    if ! command -v nvm >/dev/null 2>&1; then
        exit 1
    fi
}

install_node_with_nvm() {
    local version="$1"

    if [ -n "${ZSH_VERSION:-}" ] || [ "${SHELL##*/}" = "zsh" ]; then
        PROFILE="$HOME/.zshrc"
    else
        PROFILE="$HOME/.bashrc"
    fi

    export NVM_DIR="$HOME/.nvm"

    if [ ! -s "$NVM_DIR/nvm.sh" ]; then
        curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh" \
            | PROFILE="$PROFILE" bash >/dev/null 2>&1
    fi

    load_nvm

    set +e
    set +o pipefail
    nvm install "$version" >/dev/null 2>&1
    local install_status=$?
    nvm use "$version" >/dev/null 2>&1
    local use_status=$?
    nvm alias default "$version" >/dev/null 2>&1
    set -e
    set -o pipefail

    if [ "$install_status" -ne 0 ]; then
        exit 1
    fi

    if [ "$use_status" -ne 0 ]; then
        exit 1
    fi

    hash -r
}

# Choose whether to install from the current Node.js release channel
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

        if [ -z "$SKIP_INSTALL" ]; then
            if [ -z "$NODE_VERSION" ]; then
                exit 1
            fi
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

if [ -z "$SKIP_INSTALL" ]; then
    install_node_with_nvm "$NODE_VERSION"
fi

# Verify version
CURRENT_VERSION="$(node -v 2>/dev/null)"

if [ "$CURRENT_VERSION" != "v${NODE_VERSION}" ]; then
    exit 1
fi

if [ -z "$TEST_FILE" ] || [ ! -f "$TEST_FILE" ]; then
    exit 1
fi

node "$TEST_FILE"
