#!/usr/bin/env bash
# 全新機器一鍵入口（可 curl 直接跑）：
#   curl -fsSL https://raw.githubusercontent.com/leo-play-code/agent-installer/main/bootstrap.sh | bash
# 做最少的事：確保 git → clone 本安裝器 → 交給 install.sh（重接終端機以支援互動）。
set -euo pipefail
REPO="https://github.com/leo-play-code/agent-installer.git"
DIR="$HOME/agent-installer"

if ! command -v git >/dev/null 2>&1; then
  if [ "$(uname -s)" = Darwin ]; then
    echo "請先安裝 Homebrew 與 git：https://brew.sh"; exit 1
  else
    sudo apt-get update -qq && sudo apt-get install -y git curl
  fi
fi

if [ -d "$DIR/.git" ]; then git -C "$DIR" pull --ff-only || true; else git clone "$REPO" "$DIR"; fi
chmod +x "$DIR"/*.sh 2>/dev/null || true
exec "$DIR/install.sh" </dev/tty
