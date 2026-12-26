#!/usr/bin/env bash

set -eo pipefail

NODE_VERSION=""
NVM_VERSION="v0.40.3"
SKIP_INSTALL=""

echo "====================================="
echo "        Node.js Installer"
echo "====================================="

# Find the installer directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

resolve_non_lts_version() {
    local major="${1:-}"
    local index_file
    index_file="$(mktemp)"
    curl -fsSL "https://nodejs.org/dist/index.json" -o "$index_file"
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
        echo "ERROR: NVM installation failed."
        exit 1
    fi

    # nvm is not compatible with set -e / pipefail.
    set +e
    set +o pipefail
    # shellcheck disable=SC1091
    . "$NVM_DIR/nvm.sh"
    set -e
    set -o pipefail

    if ! command -v nvm >/dev/null 2>&1; then
        echo "ERROR: NVM failed to load."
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
        echo "NVM not found. Installing NVM..."
        curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh" \
            | PROFILE="$PROFILE" bash
    fi

    load_nvm

    echo "Installing Node.js ${version} (non-LTS)..."

    set +e
    set +o pipefail
    nvm install "$version"
    local install_status=$?
    nvm use "$version"
    local use_status=$?
    nvm alias default "$version" >/dev/null
    set -e
    set -o pipefail

    if [ "$install_status" -ne 0 ]; then
        echo "ERROR: nvm install failed."
        exit 1
    fi

    if [ "$use_status" -ne 0 ]; then
        echo "ERROR: nvm use failed."
        exit 1
    fi

    hash -r
}

# Choose whether to install from the current Node.js release channel
if command -v node >/dev/null 2>&1; then
    CURRENT_VERSION="$(node -v)"
    CURRENT_LTS="$(node -p "process.release && process.release.lts ? process.release.lts : ''")"
    CURRENT_MAJOR="$(node -p "process.versions.node.split('.')[0]")"

    if [ -n "$CURRENT_LTS" ]; then
        echo "Current Node.js ${CURRENT_VERSION} is LTS (${CURRENT_LTS})."

        case "$CURRENT_MAJOR" in
            26)
                NODE_VERSION="26.12.1"
                ;;
            24|22)
                echo "Resolving latest Node.js ${CURRENT_MAJOR} non-LTS version..."
                NODE_VERSION="$(resolve_non_lts_version "$CURRENT_MAJOR")"
                ;;
            *)
                echo "No install target for Node.js ${CURRENT_MAJOR} LTS."
                echo "Skipping Node.js installation."
                SKIP_INSTALL="1"
                NODE_VERSION="${CURRENT_VERSION#v}"
                ;;
        esac

        if [ -z "$SKIP_INSTALL" ]; then
            if [ -z "$NODE_VERSION" ]; then
                echo "ERROR: Unable to resolve a non-LTS Node.js version."
                exit 1
            fi

            echo "Target: non-LTS v${NODE_VERSION}"
        fi
    else
        echo "Current Node.js ${CURRENT_VERSION} is not LTS."
        echo "Skipping Node.js installation."
        SKIP_INSTALL="1"
        NODE_VERSION="${CURRENT_VERSION#v}"
    fi
else
    echo "Node.js is not installed."
    echo "Resolving latest stable non-LTS version..."
    NODE_VERSION="$(resolve_non_lts_version)"

    if [ -z "$NODE_VERSION" ]; then
        echo "ERROR: Unable to resolve a stable non-LTS Node.js version."
        exit 1
    fi

    echo "Target: stable non-LTS v${NODE_VERSION}"
fi

if [ -z "$SKIP_INSTALL" ]; then
    install_node_with_nvm "$NODE_VERSION"
fi

# Verify version
CURRENT_VERSION="$(node -v)"

if [ "$CURRENT_VERSION" != "v${NODE_VERSION}" ]; then
    echo "ERROR: Incorrect Node.js version."
    exit 1
fi

echo "Node.js version: $CURRENT_VERSION"

# Check local test.js
if [ ! -f "$SCRIPT_DIR/test.js" ]; then
    echo "ERROR: test.js not found."
    echo "Place test.js in the same folder as install-mac.sh."
    exit 1
fi

# Run test.js
echo "Running test.js..."
echo "====================================="

node "$SCRIPT_DIR/test.js"

echo "====================================="
echo "Completed."
