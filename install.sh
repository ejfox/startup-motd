#!/usr/bin/env bash
set -euo pipefail

# Simple installer:
# - Copies config.sample.sh to ~/.config/startup-motd/config.sh if missing
# - Symlinks bin/startup-motd to ~/.local/bin/startup-motd (or path you choose)
# - Runs --check to show readiness

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_SRC="$ROOT_DIR/bin/startup-motd"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/startup-motd"
CONFIG_PATH="$CONFIG_DIR/config.sh"
TARGET_BIN_DIR="${STARTUP_MOTD_BIN_DIR:-$HOME/.local/bin}"
TARGET_BIN="$TARGET_BIN_DIR/startup-motd"

echo "Installing startup-motd..."

mkdir -p "$CONFIG_DIR"
if [ ! -f "$CONFIG_PATH" ]; then
  cp "$ROOT_DIR/config.sample.sh" "$CONFIG_PATH"
  echo "  Created config at $CONFIG_PATH"
else
  echo "  Config already exists at $CONFIG_PATH (left untouched)"
fi

mkdir -p "$TARGET_BIN_DIR"
ln -sf "$BIN_SRC" "$TARGET_BIN"
echo "  Symlinked $TARGET_BIN"

echo "Running readiness check:"
"$TARGET_BIN" --check || true

echo
echo "Add to your shell (e.g. ~/.zshrc):"
echo "  startup-motd"
