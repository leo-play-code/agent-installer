#!/usr/bin/env bash
# 主安裝流程：基礎工具 → GitHub 登入 → 個人設定 → Claude 工具層 → 選 agent 安裝 → 自動同步。
# 互動式；可重複執行（冪等）。
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib/common.sh"
. "$HERE/lib/tools.sh"
export SECRETS_CACHE; SECRETS_CACHE="$(mktemp)"

ask() { printf "\033[1;35m%s\033[0m " "$1"; local a; IFS= read -r a </dev/tty || a=""; echo "$a"; }

say "Agent 安裝器（OS: $OS）"

# 1) 基礎工具鏈
ensure_base_tools

# 2) GitHub 登入（clone private repo 需要）
if ! gh auth status >/dev/null 2>&1; then
  say "登入 GitHub（會開瀏覽器 / 給你一組碼）"
  gh auth login </dev/tty
fi

# 3) 個人設定 dotfiles（私有）
say "個人設定 dotfiles"
DOTDIR="$HOME/.claude-dotfiles"
if [ -d "$DOTDIR/.git" ]; then ( cd "$DOTDIR" && git pull --ff-only ) || true
else gh repo clone leo-play-code/claude-dotfiles "$DOTDIR"; fi
[ -x "$DOTDIR/install.sh" ] && ( cd "$DOTDIR" && ./install.sh ) || warn "dotfiles 無 install.sh"

# 4) Claude 工具層
ensure_claude
a="$(ask '要安裝 gstack / gbrain 嗎？(Y/n)')"
case "$a" in n|N) : ;; *) ensure_gstack; ensure_gbrain ;; esac

# 5) agent 安裝根目錄（持久化，給自動同步沿用）
DEF="${HERMES_ROOT:-$HOME/hermes}"
a="$(ask "agent 安裝目錄（Enter 用預設 $DEF）：")"
export HERMES_ROOT="${a:-$DEF}"
save_config HERMES_ROOT "$HERMES_ROOT"
ok "agent 將安裝在 $HERMES_ROOT"

# 6) 選 agent 安裝（含依賴、秘鑰、Docker、健康檢查）
HERMES_ROOT="$HERMES_ROOT" "$HERE/install-agents.sh"

# 7) 自動同步
a="$(ask '要設定自動同步嗎？(排程 + 開終端時拉)(Y/n)')"
case "$a" in n|N) : ;; *) "$HERE/setup-autosync.sh" ;; esac

say "全部完成 🎉  小抄：$HERE/README.md"
