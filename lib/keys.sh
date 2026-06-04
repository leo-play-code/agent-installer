#!/usr/bin/env bash
# 互動式秘鑰處理：依各 agent 的 .env.example 建 .env，偵測「還沒填」的值就問使用者，
# 自動寫回 .env。同一把 key（如 OPENAI_API_KEY）整個安裝過程只問一次，並沿用既有 .env 的值。
# 需先 source lib/common.sh。

# 整個安裝期間的秘鑰快取（KEY<TAB>value 一行一筆）。
SECRETS_CACHE="${SECRETS_CACHE:-$(mktemp)}"

# 安全地寫入/更新 env 檔的某個 key（避開 sed 對特殊字元的轉義問題）。
set_env_var() {  # <file> <key> <value>
  local file="$1" key="$2" val="$3" tmp found=0
  tmp="$(mktemp)"
  if [ -f "$file" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in
        "$key="*) printf '%s=%s\n' "$key" "$val"; found=1 ;;
        *)        printf '%s\n' "$line" ;;
      esac
    done < "$file" > "$tmp"
  fi
  [ "$found" = 0 ] && printf '%s=%s\n' "$key" "$val" >> "$tmp"
  mv "$tmp" "$file"
}

get_env_var() {  # <file> <key>  → 印出值
  [ -f "$1" ] || return 1
  grep -E "^$2=" "$1" 2>/dev/null | head -1 | cut -d= -f2-
}

# 值看起來「還沒填」（空或佔位字串）就回 true。
is_placeholder() {
  case "$1" in
    ""|*your-*|*YOUR-*|*your_*|"<"*|*xxxx*|sk-your*|*CHANGE*|*changeme*|*replace-me*) return 0 ;;
    *) return 1 ;;
  esac
}

cache_get() { grep -E "^$1	" "$SECRETS_CACHE" 2>/dev/null | head -1 | cut -f2-; }
cache_put() { printf '%s\t%s\n' "$1" "$2" >> "$SECRETS_CACHE"; }

# 找一把 key 的既有真實值：先看快取，再掃所有已安裝 agent 的 .env。
find_known_value() {  # <key> <root>
  local key="$1" root="$2" v
  v="$(cache_get "$key")"; [ -n "$v" ] && { printf '%s' "$v"; return 0; }
  while IFS= read -r f; do
    v="$(get_env_var "$f" "$key")"
    if [ -n "$v" ] && ! is_placeholder "$v"; then printf '%s' "$v"; cache_put "$key" "$v"; return 0; fi
  done < <(find "$root" -maxdepth 3 -name '.env' -not -path '*/node_modules/*' 2>/dev/null)
  return 1
}

# 對一個 agent 目錄處理所有 .env.example → .env，並補齊缺的 key。
ensure_env_and_keys() {  # <agent_dir> <hermes_root>
  local dir="$1" root="${2:-$HOME}"
  while IFS= read -r example; do
    local target="${example%.example}"     # .env.example → .env
    [ -f "$target" ] || { cp "$example" "$target"; ok "建立 $(basename "$target")（從範本）"; }
    # 逐個 key 檢查
    while IFS= read -r line; do
      case "$line" in ''|\#*) continue ;; esac
      local key="${line%%=*}" cur
      cur="$(get_env_var "$target" "$key")"
      is_placeholder "$cur" || continue        # 已填好就跳過
      local known; known="$(find_known_value "$key" "$root" || true)"
      if [ -n "$known" ]; then
        set_env_var "$target" "$key" "$known"; ok "$key 沿用既有值"
        continue
      fi
      # 問使用者（可留空跳過選填項）
      printf "\033[1;35m  ? 請提供 %s\033[0m（在 %s；選填可直接 Enter 跳過）: " "$key" "$(basename "$dir")"
      local val; IFS= read -r val </dev/tty || val=""
      if [ -n "$val" ]; then
        set_env_var "$target" "$key" "$val"; cache_put "$key" "$val"; ok "$key 已寫入"
      else
        warn "$key 留空（之後可手動補 $target）"
      fi
    done < "$example"
  done < <(find "$dir" -maxdepth 2 -name '.env.example' -not -path '*/node_modules/*' 2>/dev/null)
}
