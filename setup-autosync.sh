#!/usr/bin/env bash
# 設定 agent 自動同步：① 定時排程（macOS launchd / Linux cron，每小時）② 開終端時節流拉一次。
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib/common.sh"
SYNC="$HERE/sync-agents.sh"
chmod +x "$SYNC"

# ── ① 定時排程 ────────────────────────────────────────
case "$OS" in
  macos)
    PLIST="$HOME/Library/LaunchAgents/com.leo.agent-sync.plist"
    mkdir -p "$(dirname "$PLIST")"
    cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.leo.agent-sync</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$SYNC</string></array>
  <key>StartInterval</key><integer>3600</integer>
  <key>RunAtLoad</key><true/>
  <key>StandardOutPath</key><string>$HOME/.cache/agent-sync.out.log</string>
  <key>StandardErrorPath</key><string>$HOME/.cache/agent-sync.err.log</string>
</dict></plist>
EOF
    launchctl bootout "gui/$(id -u)/com.leo.agent-sync" 2>/dev/null || true
    launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null || launchctl load "$PLIST" 2>/dev/null || true
    ok "已設定 launchd 每小時自動同步" ;;
  linux|wsl)
    LINE="0 * * * * /bin/bash $SYNC >/dev/null 2>&1"
    ( crontab -l 2>/dev/null | grep -vF "$SYNC"; echo "$LINE" ) | crontab - \
      && ok "已設定 cron 每小時自動同步" || warn "cron 設定失敗（可手動加：$LINE）" ;;
esac

# ── ② 開終端時節流拉一次（hook 進 shell rc）─────────────
HOOK_MARK="# >>> agent-autosync >>>"
read -r -d '' HOOK <<EOF || true
$HOOK_MARK
if [ -f "$SYNC" ]; then
  _as_stamp="\$HOME/.cache/agent-sync.stamp"; _as_now=\$(date +%s); _as_last=\$(cat "\$_as_stamp" 2>/dev/null || echo 0)
  if [ \$((_as_now - _as_last)) -gt 3600 ]; then echo "\$_as_now" > "\$_as_stamp"; ( /bin/bash "$SYNC" >/dev/null 2>&1 & ); fi
fi
# <<< agent-autosync <<<
EOF
for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
  [ -e "$rc" ] || continue
  if grep -qF "$HOOK_MARK" "$rc"; then continue; fi
  printf '\n%s\n' "$HOOK" >> "$rc"; ok "已掛上 $(basename "$rc") 開終端自動同步"
done

ok "自動同步設定完成（log：~/.cache/agent-sync.log）"
