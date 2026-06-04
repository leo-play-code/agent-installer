#!/usr/bin/env bash
# 選擇並安裝 agent：clone/更新 → 裝依賴 → 補秘鑰 → 需要時起 Docker → 健康檢查。
# 用法：
#   ./install-agents.sh            互動選單
#   ./install-agents.sh all        全裝
#   ./install-agents.sh erp-agent  指定
# 變數：HERMES_ROOT（agent 安裝根目錄，預設 $HOME）、OWNER（GitHub 帳號）。
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib/common.sh"
. "$HERE/lib/keys.sh"
. "$HERE/lib/docker.sh"

OWNER="${OWNER:-leo-play-code}"
ROOT="${HERMES_ROOT:-$HOME}"
REGISTRY_FILE="$HERE/agents.registry"

# 讀註冊表（略過註解/空行）→ NAMES/REPOS/DESTS 三個平行陣列（bash3.2 相容）
NAMES=(); REPOS=(); DESTS=()
while IFS='|' read -r name repo sub; do
  case "$name" in ''|\#*) continue ;; esac
  NAMES+=("$name"); REPOS+=("$repo"); DESTS+=("$ROOT/$sub")
done < "$REGISTRY_FILE"

# 挑 >=3.10 的 Python（Mac 裸 python3 常是 3.9）
pick_python() {
  for p in python3.12 python3.11 python3.13 python3; do
    if have "$p"; then
      "$p" - <<'PY' >/dev/null 2>&1 && { echo "$p"; return 0; }
import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)
PY
    fi
  done
  return 1
}

setup_deps() {  # <dir>
  local dir="$1" d
  while IFS= read -r pkg; do
    d="$(dirname "$pkg")"; say "node 依賴：$d"
    if   [ -f "$d/pnpm-lock.yaml" ]; then ( cd "$d" && pnpm install )
    elif [ -f "$d/bun.lockb" ];     then ( cd "$d" && bun install )
    else                                  ( cd "$d" && npm install ); fi
  done < <(find "$dir" -maxdepth 2 -name package.json -not -path '*/node_modules/*' 2>/dev/null)
  if [ -f "$dir/requirements.txt" ]; then
    local py; py="$(pick_python)" || { err "找不到 Python >=3.10"; return 1; }
    say "Python venv（$py）：$dir"
    rm -rf "$dir/venv"
    ( cd "$dir" && "$py" -m venv venv && ./venv/bin/python -m pip install -q --upgrade pip \
        && ./venv/bin/pip install -q -r requirements.txt )
  fi
}

maybe_docker() {  # <dir>：有 compose 且 .env 設了相關服務就確保 Docker 並起來
  [ -f "$dir/docker-compose.yml" ] || return 0
  say "偵測到 docker-compose（$dir）"
  ensure_docker || { warn "Docker 未就緒，略過容器（可之後 docker compose up -d）"; return 0; }
  ( cd "$dir" && docker compose up -d >/dev/null 2>&1 ) && ok "容器已啟動" || warn "docker compose up 失敗（檢查 .env）"
}

health() {  # <dir>
  if [ -x "$dir/venv/bin/python" ]; then
    "$dir/venv/bin/python" --version >/dev/null 2>&1 && ok "venv OK（$("$dir/venv/bin/python" --version 2>&1)）" || warn "venv 異常"
  fi
  find "$dir" -maxdepth 2 -name package.json -not -path '*/node_modules/*' -print -quit 2>/dev/null | grep -q . \
    && { [ -d "$dir/node_modules" ] || find "$dir" -maxdepth 2 -name node_modules -print -quit | grep -q . ; } \
    && ok "node 依賴 OK" || true
}

install_one() {  # <name> <repo> <dest>
  local name="$1" repo="$2" dest="$3"
  if [ -d "$dest/.git" ]; then
    say "$name 已存在 → git pull"; ( cd "$dest" && git pull --ff-only ) || warn "pull 略過（可能有本機改動）"
  else
    say "Clone $name → $dest"; mkdir -p "$(dirname "$dest")"; gh repo clone "$OWNER/$repo" "$dest" || { err "clone 失敗：$repo"; return 1; }
  fi
  setup_deps "$dest"
  ensure_env_and_keys "$dest" "$ROOT"
  local dir="$dest"; maybe_docker "$dest"
  health "$dest"
  ok "$name 完成"
}

# ── 選擇 ──────────────────────────────────────────────
SELECTED=()
if [ "$#" -gt 0 ]; then
  if [ "$1" = all ]; then SELECTED=("${NAMES[@]}"); else SELECTED=("$@"); fi
else
  echo "可安裝的 agent："; i=1
  for n in "${NAMES[@]}"; do echo "  $i) $n"; i=$((i+1)); done
  echo "  a) 全部"
  printf "\n輸入編號(空格分隔)、名稱、或 a 全選: "; read -r reply
  if [ "$reply" = a ] || [ "$reply" = all ]; then SELECTED=("${NAMES[@]}"); else
    for tok in $reply; do
      if echo "$tok" | grep -qE '^[0-9]+$'; then SELECTED+=("${NAMES[$((tok-1))]}"); else SELECTED+=("$tok"); fi
    done
  fi
fi
[ "${#SELECTED[@]}" -eq 0 ] && { echo "沒選任何 agent。"; exit 0; }

# ── 安裝 ──────────────────────────────────────────────
for want in "${SELECTED[@]}"; do
  found=0
  for i in "${!NAMES[@]}"; do
    if [ "${NAMES[$i]}" = "$want" ]; then install_one "$want" "${REPOS[$i]}" "${DESTS[$i]}"; found=1; break; fi
  done
  [ "$found" = 0 ] && warn "未知 agent：$want（跳過）"
done
say "全部完成 ✅"
