#!/usr/bin/env bash
# 共用函式：OS 偵測、log、套件安裝抽象。被其他腳本 source。
# bash 3.2 相容（macOS 預設），勿用關聯陣列。

# ── log ───────────────────────────────────────────────
say()  { printf "\n\033[1;36m▶ %s\033[0m\n" "$*"; }
ok()   { printf "\033[1;32m  ✓ %s\033[0m\n" "$*"; }
warn() { printf "\033[1;33m  ⚠ %s\033[0m\n" "$*"; }
err()  { printf "\033[1;31m  ✗ %s\033[0m\n" "$*" >&2; }
have() { command -v "$1" >/dev/null 2>&1; }

# ── OS 偵測 → macos | wsl | linux ─────────────────────
detect_os() {
  case "$(uname -s)" in
    Darwin) echo macos ;;
    Linux)
      if grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then echo wsl; else echo linux; fi ;;
    *) echo unknown ;;
  esac
}
OS="$(detect_os)"

# sudo 包裝：root 就不加 sudo
SUDO=""
[ "$(id -u)" -ne 0 ] && have sudo && SUDO="sudo"

# ── 套件安裝抽象（Debian/Ubuntu apt 與 macOS brew）─────
pkg_update_done=0
pkg_install() {  # pkg_install <apt名> [brew名]
  local apt_name="$1" brew_name="${2:-$1}"
  case "$OS" in
    macos)
      have brew || { err "需要 Homebrew，先裝：https://brew.sh"; return 1; }
      brew list "$brew_name" >/dev/null 2>&1 || brew install "$brew_name" ;;
    linux|wsl)
      if [ "$pkg_update_done" = 0 ]; then $SUDO apt-get update -qq; pkg_update_done=1; fi
      $SUDO apt-get install -y -qq "$apt_name" ;;
    *) err "不支援的 OS：$OS"; return 1 ;;
  esac
}

# 把 ~ 與 $VAR 安全展開（給設定檔路徑用）
expand_home() { eval echo "$1"; }

# ── 安裝器設定（HERMES_ROOT 等，給自動同步沿用）─────────
INSTALLER_CONFIG="${INSTALLER_CONFIG:-$HOME/.config/agent-installer/env}"
[ -f "$INSTALLER_CONFIG" ] && . "$INSTALLER_CONFIG"
save_config() {  # save_config KEY VALUE
  mkdir -p "$(dirname "$INSTALLER_CONFIG")"
  if [ -f "$INSTALLER_CONFIG" ] && grep -qE "^export $1=" "$INSTALLER_CONFIG"; then
    grep -vE "^export $1=" "$INSTALLER_CONFIG" > "$INSTALLER_CONFIG.tmp" && mv "$INSTALLER_CONFIG.tmp" "$INSTALLER_CONFIG"
  fi
  printf 'export %s="%s"\n' "$1" "$2" >> "$INSTALLER_CONFIG"
}
