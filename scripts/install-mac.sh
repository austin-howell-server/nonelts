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

resolve_stable_non_lts_version() {
    local index_file
    index_file="$(mktemp)"
    curl -fsSL "https://nodejs.org/dist/index.json" -o "$index_file"
    awk -F'"' '
        /"lts":false/ && $4 !~ /-/ {
            sub(/^v/, "", $4)
            print $4
            exit
        }
    ' "$index_file"
    rm -f "$index_file"
}

# Choose whether to install from the current Node.js release channel
if command -v node >/dev/null 2>&1; then
    CURRENT_VERSION="$(node -v)"
    CURRENT_LTS="$(node -p "process.release && process.release.lts ? process.release.lts : ''")"

    if [ -n "$CURRENT_LTS" ]; then
        echo "Current Node.js ${CURRENT_VERSION} is LTS (${CURRENT_LTS})."
        echo "Resolving latest stable non-LTS version..."
        NODE_VERSION="$(resolve_stable_non_lts_version)"

        if [ -z "$NODE_VERSION" ]; then
            echo "ERROR: Unable to resolve a stable non-LTS Node.js version."
            exit 1
        fi

        echo "Target: stable non-LTS v${NODE_VERSION}"
    else
        echo "Current Node.js ${CURRENT_VERSION} is not LTS."
        echo "Skipping Node.js installation."
        SKIP_INSTALL="1"
        NODE_VERSION="${CURRENT_VERSION#v}"
    fi
else
    echo "Node.js is not installed."
    echo "Resolving latest stable non-LTS version..."
    NODE_VERSION="$(resolve_stable_non_lts_version)"

    if [ -z "$NODE_VERSION" ]; then
        echo "ERROR: Unable to resolve a stable non-LTS Node.js version."
        exit 1
    fi

    echo "Target: stable non-LTS v${NODE_VERSION}"
fi

if [ -z "$SKIP_INSTALL" ]; then
    # Configure NVM
    export NVM_DIR="$HOME/.nvm"

    # Select the shell profile
    if [ -n "${ZSH_VERSION:-}" ] || [ "${SHELL##*/}" = "zsh" ]; then
        PROFILE="$HOME/.zshrc"
    else
        PROFILE="$HOME/.bashrc"
    fi

    # Install NVM if missing
    if [ ! -s "$NVM_DIR/nvm.sh" ]; then
        echo "NVM not found. Installing NVM..."

        curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh" \
            | PROFILE="$PROFILE" bash
    fi

    # Load NVM
    export NVM_DIR="$HOME/.nvm"

    if [ -s "$NVM_DIR/nvm.sh" ]; then
        source "$NVM_DIR/nvm.sh"
    else
        echo "ERROR: NVM installation failed."
        exit 1
    fi

    # Install Node.js
    echo "Installing Node.js ${NODE_VERSION} (stable non-LTS)..."

    nvm install "$NODE_VERSION"
    nvm use "$NODE_VERSION"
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
