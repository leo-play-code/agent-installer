#!/usr/bin/env bash
# 自動同步：ff-pull 個人設定 + 安裝器 + 所有 agent。
# 安全規則：有本機未提交改動的 repo 會「跳過」（不覆蓋你的東西）；projects 不在註冊表內，永不碰。
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib/common.sh"
ROOT="${HERMES_ROOT:-$HOME}"
LOG="$HOME/.cache/agent-sync.log"
mkdir -p "$(dirname "$LOG")"

pull_repo() {  # <dir> <label>
  [ -d "$1/.git" ] || { echo "miss  $2"; return 0; }
  if [ -n "$(git -C "$1" status --porcelain 2>/dev/null)" ]; then echo "dirty $2（跳過）"; return 0; fi
  if git -C "$1" pull --ff-only >/dev/null 2>&1; then echo "ok    $2"; else echo "fail  $2"; fi
}

{
  echo "===== sync $(date '+%Y-%m-%d %H:%M:%S') ====="
  pull_repo "$HOME/.claude-dotfiles" dotfiles
  pull_repo "$HERE" agent-installer
  while IFS='|' read -r name repo sub; do
    case "$name" in ''|\#*) continue ;; esac
    pull_repo "$ROOT/$sub" "$name"
  done < "$HERE/agents.registry"
} >> "$LOG" 2>&1

tail -n "$(($(grep -c '' "$HERE/agents.registry") + 4))" "$LOG"
