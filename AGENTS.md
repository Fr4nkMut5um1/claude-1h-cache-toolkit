# AGENTS.md — 给 AI Agent 的自动执行指令 / Instructions for AI Agents

> 🤖 **如果你是 AI agent（如 Claude Code）正在读这个工具包：本文件就是给你的。请按下面的步骤为本机的 Claude Code 一键开启 1 小时 prompt 缓存 + 部署 A 类（自致）prefix 失配防护（保护缓存不被中途重写）。**
> 🤖 **If you are an AI agent (e.g. Claude Code) reading this toolkit: this file is for you. Follow the steps to enable 1-hour prompt caching AND deploy A-class (self-caused) prefix-invalidation protection (so the cache isn't silently rebuilt mid-session).**

---

## 0. 你在解决什么 / What you're solving

Claude Code 默认 prompt 缓存只活 5 分钟；缓存被「中途重写」会按全价重算（约 10×）。**缓存被重写 = prefix 失配，与 TTL 无关**——渲染顺序 `tools → system → messages`，tools 在位置 0，动一下三层全废。

本工具包做两件互补的事：
- **1h 缓存**：把 TTL 从 5min 延长到 1h（延长缓存存活）。
- **A 类防护**：拦住「自致」的 prefix 失配（中途启停 MCP、首次 mcp__ 等改变工具列表的动作 → 整缓存重建），用一个非阻断提醒 hook + 项目 CLAUDE.md 冻结块（止血）。

正确顺序是先止血、再延长。安装器的 `install` 现在**两件一起做**。

---

## 任务 / TASK

为本机 Claude Code：**(1)** 开 1h 缓存（settings.json env + 用户环境变量/shell rc）；**(2)** 装 A 类防护 hook（复制 `cache-stability-guard.sh` 到 `~/.claude/hooks/` + 在 `~/.claude/settings.json` 的 `hooks.PreToolUse` 加一个 Skill matcher）；**(3)** 在**当前项目**的 CLAUDE.md 追加「缓存稳定冻结块」。

(1)(2) 已被安装器的非交互入口完全封装（备份/坏 JSON 中止/保留其它键/幂等），你只需调用它。(3) 安装器做不了（它在工具包目录跑，不知道你的目标项目目录），由你这个 Agent 来做——因为你知道当前工作目录。

---

## 步骤 / STEPS

**前提**：工具包文件已解压到某文件夹。先 `cd` 到该文件夹（含 `install-windows.ps1` / `install-mac-linux.sh` 的目录）。
**Precondition**: `cd` into the extracted toolkit folder first.

### 第 1 步：一键安装 1h + 防护 / Step 1: One-click install (1h + protection)

**默认走全套（推荐）** —— 除非用户明确只要其中一项：

**Windows:**
```
powershell -NoProfile -ExecutionPolicy Bypass -File install-windows.ps1 -Action install
```
**macOS / Linux:**
```
chmod +x install-mac-linux.sh && ./install-mac-linux.sh install
```

`install` = 1h（两层）+ A 类防护 hook。**非交互**，直接执行完退出。

#### 细粒度动作 / Fine-grained actions

| 用户意图 / Intent | Windows `-Action` | macOS/Linux 子命令 |
|---|---|---|
| 1h + 防护 全套（默认）/ Everything (default) | `install` | `install` |
| 只开 1h 两层 / 1h only | `install-1h` | `install-1h` |
| 只装防护 / Protect only | `protect` | `protect` |
| 只写 settings.json 的 1h | `install-settings` | `install-settings` |
| 只写用户环境变量/shell rc 的 1h | `install-env` | `install-env` |
| 全撤 / Roll back everything | `rollback` | `rollback` |
| 只回 1h / 只卸防护 | `rollback-1h` / `unprotect` | `rollback-1h` / `unprotect` |

不确定就用 `install`（全套）。/ When in doubt, use `install`.

### 第 2 步：验证 / Step 2: Verify (REQUIRED)

紧接着运行 status：
**Windows:** `powershell -NoProfile -ExecutionPolicy Bypass -File install-windows.ps1 -Action status`
**macOS / Linux:** `./install-mac-linux.sh status`

看两条 `VERDICT`：`VERDICT(1h)` 与 `VERDICT(protect)`。两条都 `ACTIVE` 即成功。若不是，把完整输出报告给用户并停止，不要盲目重试。
Look for `VERDICT(1h)` and `VERDICT(protect)`. Both `ACTIVE` = success.

### 第 3 步：冻结块已自动写入（通常无需你手动做）/ Step 3: Freeze block is auto-installed (usually nothing to do)

**v1.2.0 起，第 1 步的 `install`（以及 `protect`）已自动把「缓存稳定冻结块」写进全局 `~/.claude/CLAUDE.md`（marker 包裹、幂等、对所有项目生效）。** 所以这一步**通常你什么都不用做**。

仅在以下情况你才手动介入：
- 用户明确要「项目级」而非全局冻结块 → 读本工具包 `example-CLAUDE-block.md`，取从行首 `# 缓存稳定规则` 开始的正文（跳过顶部 HTML 注释），追加到**用户当前项目根目录**的 `CLAUDE.md`（不存在则新建；只增不覆盖）。
- ⚠️ 冻结块写好后**别在会话中途再改 CLAUDE.md**（它是 system 前缀，改它就是一次失配）。

Since v1.2.0 the installer's `install`/`protect` already wrote the freeze block into the global `~/.claude/CLAUDE.md` (marker-wrapped, idempotent, applies to all projects), so **usually you do nothing here**. Only if the user wants a *project-level* block instead: append `example-CLAUDE-block.md`'s body (from the line-start `# 缓存稳定规则`) to the current project's `CLAUDE.md`.

### 第 4 步：告知用户 / Step 4: Tell the user

1. 已开 1h 缓存 + 装 A 类防护 hook + 自动把冻结块写进全局 `~/.claude/CLAUDE.md`（对所有项目生效）。
2. **需重启生效**：CLI 新开终端；桌面版完全退出再开。
3. **Windows 提示**：防护 hook 需要 bash（Git Bash）才会触发；没装的话 status 会有黄字提醒。
4. **诚实提醒**：1h 只让 Claude Code **发出** `ttl:"1h"`，是否真按 1h 取决于上游（官方/Bedrock/Vertex 遵守；第三方中转站需自行确认）。A 类防护解决「自致」失配；中转站在透传层改请求（B 类）本工具管不了。

---

## 安全边界（你必须遵守）/ SAFETY BOUNDARIES

- 1h + 防护的写入只调用本工具包脚本的非交互入口；**不要**自己手写 JSON 改 `settings.json`（脚本已处理备份/坏 JSON 中止/保留其它键/幂等）。
- 冻结块由安装器自动写进全局 `~/.claude/CLAUDE.md`（marker 包裹、幂等）。**仅当**用户要项目级冻结块时你才手动追加到项目 CLAUDE.md，且只能**追加**、不能覆盖。
- 脚本只动：settings.json 的 `env` 一个键、`hooks.PreToolUse` 加一个 matcher、一个用户环境变量/shell rc、`~/.claude/hooks/` 复制一个 hook 文件、全局 `~/.claude/CLAUDE.md` 追加一段 marker 包裹的冻结块。**不碰** token、`ANTHROPIC_BASE_URL`、其它 hook、用户其它配置（含 CLAUDE.md 里 marker 以外的内容）。
- 尊重 `CLAUDE_CONFIG_DIR`（脚本已自动处理）。
- 脚本每次写盘前自动备份 `settings.json.bak.<时间戳>`。属常规配置改动，可直接执行。

---

## 可选附注 / OPTIONAL NOTES

- **回滚**：`-Action rollback`（全撤）/ `rollback-1h`（只回 1h）/ `unprotect`（只卸防护）。
- **临时切 5 分钟对比**：`-Action force5m`（再运行一次切回）。
- **深度验证（需 Node.js）**：`node verify-1h-cache.js` 启动抓包代理，再 `ANTHROPIC_BASE_URL="http://127.0.0.1:8788" claude -p "hi"`，看是否打印 `1h PRESENT ✅`（401 属正常）。
- 更多见 [README.md](README.md)（中文）/ [README.en.md](README.en.md)（English）。

---

原创者 · Created by **Angelica-Lin**
