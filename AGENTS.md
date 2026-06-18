# AGENTS.md — 给 AI Agent 的自动执行指令 / Instructions for AI Agents

> 🤖 **如果你是 AI agent（如 Claude Code）正在读这个工具包：本文件就是给你的。请按下面的步骤自动为本机的 Claude Code 开启 1 小时 prompt 缓存。**
> 🤖 **If you are an AI agent (e.g. Claude Code) reading this toolkit: this file is for you. Follow the steps below to automatically enable 1-hour prompt caching for the local Claude Code.**

---

## 任务 / TASK

为本机 Claude Code 把 prompt 缓存 TTL 从默认 5 分钟改成 1 小时。做法：往 `~/.claude/settings.json` 的 `env` 块写入 `ENABLE_PROMPT_CACHING_1H=1`，并设一个同名用户级环境变量做兜底。本工具包的安装脚本已封装好全部逻辑（备份、坏 JSON 中止、保留其它键），你只需调用它的**非交互入口**。

Switch the local Claude Code's prompt cache TTL from 5 minutes to 1 hour by writing `ENABLE_PROMPT_CACHING_1H=1` into the `env` block of `~/.claude/settings.json` (plus a same-named user env var as fallback). The installer scripts already encapsulate all the logic (backup, abort-on-corrupt-JSON, preserve other keys); you only need to call their **non-interactive entry point**.

---

## 步骤 / STEPS

**前提**：你已经把本工具包的文件解压到某个文件夹。先 `cd` 到那个文件夹（包含 `install-windows.ps1` / `install-mac-linux.sh` 的目录）。
**Precondition**: the toolkit files are extracted into a folder. `cd` into that folder (the one containing `install-windows.ps1` / `install-mac-linux.sh`) first.

### 第 1 步：安装 / Step 1: Install

**默认走两层（推荐）/ Default: both layers (recommended)** —— 除非用户明确说只想改一层：

**Windows（PowerShell 或在 bash 里调 powershell.exe）:**
```
powershell -NoProfile -ExecutionPolicy Bypass -File install-windows.ps1 -Action install
```

**macOS / Linux:**
```
chmod +x install-mac-linux.sh && ./install-mac-linux.sh install
```

这些是**非交互**命令，不需要任何键盘输入，直接执行完退出。
These are **non-interactive** — no keyboard input needed; they run and exit.

#### 细粒度动作（v1.1.0+）/ Fine-grained actions (v1.1.0+)

如果用户明确说「只改 settings.json 不要动环境变量」或「只设环境变量不要动 settings.json」，用对应的细粒度动作：
If the user explicitly asks to touch only one layer, use the matching action:

| 用户意图 / Intent | Windows `-Action` | macOS/Linux 子命令 / subcommand |
|---|---|---|
| 两层都写（默认）/ Both layers (default) | `install` | `install` |
| 只写 settings.json / Settings only | `install-settings` | `install-settings` |
| 只写用户环境变量 / shell rc / Env only | `install-env` | `install-env` |
| 两层都回滚 / Rollback both | `rollback` | `rollback` |
| 只回滚 settings.json / Rollback settings only | `rollback-settings` | `rollback-settings` |
| 只回滚环境变量 / shell rc / Rollback env only | `rollback-env` | `rollback-env` |

不确定用户意图时**就用 `install`（两层都写）**；这是设计上的默认值。/ When in doubt, **use `install` (both layers)** — that's the design default.

### 第 2 步：验证 / Step 2: Verify (REQUIRED)

紧接着运行 status，确认成功 / Immediately run status to confirm:

**Windows:** `powershell -NoProfile -ExecutionPolicy Bypass -File install-windows.ps1 -Action status`
**macOS / Linux:** `./install-mac-linux.sh status`

在输出里找 **`VERDICT`** 行。看到 **`ACTIVE`**（或中文「已启用」）即**成功**。若不是，把完整输出报告给用户并停止，不要反复重试。
Look for the **`VERDICT`** line in the output. **`ACTIVE`** means **success**. If it's not active, report the full output to the user and stop — do not retry blindly.

### 第 3 步：告知用户 / Step 3: Tell the user

成功后，用一两句话告诉用户 / On success, tell the user briefly:
1. 已为本机 Claude Code 开启 1h prompt 缓存。/ 1-hour prompt caching is enabled.
2. **需重启生效**：CLI 要新开终端；桌面版要完全退出再重开。/ **Restart to take effect**: open a new terminal for the CLI; fully quit & reopen the desktop app.
3. **诚实提醒**：本设置只让 Claude Code **发出** `ttl:"1h"`；是否真按 1h 缓存/计费取决于上游（官方 API / Bedrock / Vertex 遵守；第三方中转站需用户自行确认是否接受 `ttl` 字段）。/ **Honest note**: this only makes Claude Code *send* `ttl:"1h"`; whether 1h is honored depends on the upstream (official API/Bedrock/Vertex yes; third-party relays must be verified by the user).

---

## 安全边界（你必须遵守）/ SAFETY BOUNDARIES (you must obey)

- 只调用本工具包脚本的非交互入口；**不要**自己手写 JSON 去改 `settings.json`（脚本已处理备份/坏 JSON 中止/保留其它键）。Only call the toolkit scripts; do NOT hand-edit `settings.json` yourself.
- 脚本只改 `~/.claude/settings.json` 的 `env` 块（增一个键）+ 一个用户环境变量。**不碰** token、`ANTHROPIC_BASE_URL`、`theme` 等其它键。It only touches one `env` key + one user env var; it leaves tokens, base URL, theme, etc. untouched.
- 尊重 `CLAUDE_CONFIG_DIR`：脚本已自动处理，你无需干预。Honors `CLAUDE_CONFIG_DIR` automatically.
- 脚本每次写盘前会自动备份 `settings.json.bak.<时间戳>`。会修改用户配置，属常规操作，可直接执行，无需额外确认。Each write auto-backs-up; this is a routine config change, safe to run.

---

## 可选附注 / OPTIONAL NOTES

- **回滚 / Rollback**：`... -Action rollback`（Windows）或 `./install-mac-linux.sh rollback`（Mac/Linux）。删除该键并清环境变量，幂等。v1.1.0 起还可以只回滚一层：`rollback-settings` / `rollback-env`。
- **深度验证（需 Node.js）/ Deep verify (needs Node.js)**：另开终端 `node verify-1h-cache.js` 启动抓包代理，再用 `ANTHROPIC_BASE_URL="http://127.0.0.1:8788" claude -p "hi"` 跑一次，看代理是否打印 `1h PRESENT ✅`。出现 401 属正常（token 绑定原 host），不影响结论。
- **临时切回 5 分钟对比 / Temporarily force 5m**：`... -Action force5m`（再运行一次切回）。
- 更多说明见 [README.md](README.md)（中文）/ [README.en.md](README.en.md)（English）。

---

原创者 · Created by **Angelica-Lin**
