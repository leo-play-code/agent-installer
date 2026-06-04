#!/usr/bin/env bash
# 安裝基礎工具鏈與 Claude 工具層（claude code / gstack / gbrain）。跨 macOS 與 Debian/Ubuntu。
# 需先 source lib/common.sh。

ensure_gh() {
  have gh && return 0
  say "安裝 GitHub CLI (gh)"
  case "$OS" in
    macos) brew install gh ;;
    linux|wsl)
      curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
        | $SUDO dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg 2>/dev/null
      $SUDO chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg
      echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        | $SUDO tee /etc/apt/sources.list.d/github-cli.list >/dev/null
      $SUDO apt-get update -qq && $SUDO apt-get install -y -qq gh ;;
  esac
}

ensure_node() {
  have node && return 0
  say "安裝 Node.js"
  case "$OS" in
    macos) brew install node ;;
    linux|wsl)
      curl -fsSL https://deb.nodesource.com/setup_22.x | $SUDO -E bash - >/dev/null 2>&1
      $SUDO apt-get install -y -qq nodejs ;;
  esac
}

ensure_python() {
  case "$OS" in
    macos) brew list python@3.12 >/dev/null 2>&1 || brew install python@3.12 ;;
    linux|wsl) pkg_install python3 ; pkg_install python3-venv ; pkg_install python3-pip ;;
  esac
}

ensure_bun() { have bun && return 0; say "安裝 bun"; curl -fsSL https://bun.sh/install | bash >/dev/null 2>&1; }

ensure_base_tools() {
  say "基礎工具鏈"
  pkg_install git
  pkg_install curl
  ensure_gh
  ensure_node
  ensure_python
  have pnpm || npm install -g pnpm >/dev/null 2>&1 || true
  ensure_bun
  export PATH="$HOME/.bun/bin:$PATH"
  ok "基礎工具完成"
}

ensure_claude() {
  have claude && { ok "Claude Code 已安裝"; return 0; }
  say "安裝 Claude Code"
  npm install -g @anthropic-ai/claude-code >/dev/null 2>&1 || warn "Claude Code 安裝失敗（可手動裝）"
}

ensure_gstack() {
  local dir="$HOME/.claude/skills/gstack"
  [ -d "$dir/.git" ] && { ok "gstack 已安裝（更新用 /gstack-upgrade）"; return 0; }
  say "安裝 gstack"
  rm -rf "$dir"; mkdir -p "$(dirname "$dir")"
  git clone --depth 1 https://github.com/garrytan/gstack.git "$dir" \
    && ( cd "$dir" && ./setup ) || warn "gstack 安裝失敗"
}

ensure_gbrain() {
  export PATH="$HOME/.bun/bin:$PATH"
  have gbrain && { ok "gbrain 已安裝"; return 0; }
  say "安裝 gbrain CLI"
  bun add -g github:garrytan/gbrain >/dev/null 2>&1 || warn "gbrain 安裝失敗"
}
