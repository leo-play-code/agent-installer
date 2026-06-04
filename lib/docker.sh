#!/usr/bin/env bash
# 確保 Docker 可用；沒有就自動安裝（Linux 全自動 / macOS 裝 Desktop 後等啟動）。
# 需先 source lib/common.sh。

docker_ready() { have docker && docker info >/dev/null 2>&1; }

ensure_docker() {
  if docker_ready; then ok "Docker 已就緒"; return 0; fi

  case "$OS" in
    linux|wsl)
      say "自動安裝 Docker（官方腳本，需 sudo）"
      curl -fsSL https://get.docker.com | $SUDO sh || { err "Docker 安裝失敗"; return 1; }
      [ "$(id -u)" -ne 0 ] && $SUDO usermod -aG docker "$USER" 2>/dev/null || true
      $SUDO systemctl enable --now docker 2>/dev/null || $SUDO service docker start 2>/dev/null || true
      if docker_ready; then ok "Docker 安裝完成"; else
        warn "Docker 裝好了，但目前 shell 還沒有 docker 群組權限。請登出再登入（或 newgrp docker）後重跑。"
        return 1
      fi ;;
    macos)
      if ! have docker; then
        say "安裝 Docker Desktop（brew cask）"
        brew install --cask docker || { err "Docker Desktop 安裝失敗"; return 1; }
      fi
      say "啟動 Docker Desktop，等待就緒…"
      open -a Docker 2>/dev/null || true
      local i=0
      while ! docker_ready; do
        i=$((i+1)); [ "$i" -gt 60 ] && { warn "等 Docker 啟動逾時。請手動開啟 Docker Desktop 後重跑這步。"; return 1; }
        sleep 3
      done
      ok "Docker 已就緒" ;;
    *) err "不支援的 OS：$OS"; return 1 ;;
  esac
}
