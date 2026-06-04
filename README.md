# agent-installer

一鍵把整套 agent 工具裝到任何機器（macOS / WSL / Linux VPS），並讓多台機器的 agent **自動同步更新**。

這是**公開**的安裝器（只有腳本、零秘鑰）。個人設定與記憶放在另一個**私有** repo `claude-dotfiles`。

---

## 一、全新機器一鍵安裝

```bash
curl -fsSL https://raw.githubusercontent.com/leo-play-code/agent-installer/main/bootstrap.sh | bash
```

它會自動:
1. 裝基礎工具鏈（git / gh / node / python / bun / pnpm）
2. 引導你 **登入 GitHub**（才能 clone 你的私有 repo）
3. clone 私有 `claude-dotfiles` 並接上個人設定（CLAUDE.md / settings / hooks / memory）
4. 裝 Claude 工具層（Claude Code / gstack / gbrain）
5. 讓你 **選要裝哪些 agent**，逐個:clone → 裝依賴 → **缺 key 就問你並自動寫進 .env** → 需要 Docker 就**自動裝**並起容器 → 健康檢查
6. 設定 **自動同步**（定時排程 + 開終端時拉）

> 全程互動;同一把 key（如 `OPENAI_API_KEY`）整個過程**只問一次**，自動沿用到所有需要的 agent。

只更新個人設定、不重裝工具:`~/.claude-dotfiles/install.sh`。
只挑 agent 裝/更新:`~/agent-installer/install-agents.sh [all|<名稱>...]`。

---

## 二、架構

```
公開 agent-installer（本 repo）          私有 claude-dotfiles
  bootstrap.sh  一鍵入口                   claude/CLAUDE.md
  install.sh    主流程                     claude/settings.json
  install-agents.sh  選 + 裝 agent         claude/hooks/
  sync-agents.sh     自動同步              claude/memory/
  setup-autosync.sh  排程                  install.sh（symlink 個人設定）
  lib/  common/tools/docker/keys
  agents.registry    agent 清單

每台機器各自:
  - 工具（gstack/gbrain/claude/docker）→ 各自安裝、各自升級（上游一致即同步）
  - agent 程式碼 → 自動同步（git pull）
  - projects → 不自動同步，你自己 pull
  - 秘鑰 .env → 永不進 GitHub，每台各自輸入一次
```

### agent vs project
- **agent**（`agents.registry` 裡的）= 會被安裝且**自動同步**的工具。新增 agent 見下。
- **project**（`coding-agent/projects/*`）= 獨立、**不自動同步**。要更新自己 `git pull`。

---

## 三、自動同步

設定後有兩個觸發點（兩者都有）:
- **定時**:macOS 用 launchd、Linux/WSL 用 cron，每小時 `pull --ff-only`。
- **開終端時**:節流每小時一次，背景拉。

**安全規則**:有本機未提交改動的 repo 會**跳過**（不覆蓋你的工作）;`projects` 不在註冊表，**永不碰**。
同步的是「拉下別人/另一台 push 的更新」;你自己的改動仍要 `git commit && git push` 才會傳出去（不自動 push 半成品）。

紀錄:`~/.cache/agent-sync.log`。手動跑一次:`~/agent-installer/sync-agents.sh`。

---

## 四、新增一個 agent

```bash
# 1) 該 agent 推上 GitHub（私有）
cd <agent目錄> && git init && git add -A && git commit -m init
gh repo create <repo名> --private --source=. --remote=origin --push
# 2) 在 agents.registry 加一列：顯示名|repo名|相對HERMES_ROOT的路徑
# 3) push 本安裝器
cd ~/agent-installer && git add -A && git commit -m "register <repo名>" && git push
```
之後任何機器自動同步就會拉到這列;要裝就 `install-agents.sh <名稱>`。

---

## 五、秘鑰怎麼處理

- 每個 agent 用 `.env.example` 宣告需要哪些變數。
- 安裝時自動 `cp .env.example .env`，逐個檢查「還沒填」的值（空 / `your-...` / `sk-your...` 等佔位）。
- 已填好的跳過;**同一把 key 在別的 agent 已填過**就自動沿用;真的沒有才問你。
- 你輸入的值**只寫進本機 `.env`**（已 gitignore），不進 repo、不被同步。

---

## 六、Docker

agent 目錄有 `docker-compose.yml` 時，安裝會**自動確保 Docker**:
- Linux/VPS:官方腳本全自動裝（需 sudo;裝完可能要重登拿到 docker 群組）。
- macOS:`brew install --cask docker` 後自動開 Docker Desktop 並等待就緒。

然後 `docker compose up -d`。秘鑰由該 agent 的 `.env` 帶入。

---

## 七、每台機器的本機設定

- `HERMES_ROOT`:agent 安裝根目錄（安裝時選，存在 `~/.config/agent-installer/env`，自動同步沿用）。
- port 衝突:像 erp-agent 可用 `API_PORT` / `FRONTEND_PORT` / `PRESENTON_PORT` 覆蓋（寫進該 agent 的 .env 或 shell rc）。

---

## 八、支援平台
- **macOS**（brew / launchd / zsh）
- **WSL2 與 Linux VPS**（Debian/Ubuntu apt / cron / bash）

其他發行版需自行調整套件名。所有腳本 bash 3.2 相容（macOS 預設）。
