# Claude Code 缓存工具包 · 一键开 1h 缓存 + 保护缓存不脱靶

<p align="center">
  <img src="assets/banner.jpg" alt="Claude Code 1h Cache Toolkit" width="180">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/Angelica-Lin/claude-1h-cache-toolkit?color=blue" alt="License"></a>
  <a href="https://github.com/Angelica-Lin/claude-1h-cache-toolkit/releases/latest"><img src="https://img.shields.io/github/v/release/Angelica-Lin/claude-1h-cache-toolkit" alt="Release"></a>
  <img src="https://img.shields.io/badge/platform-Windows%20%7C%20macOS%20%7C%20Linux-lightgrey" alt="Platform">
  <img src="https://img.shields.io/badge/deps-none-brightgreen" alt="No dependencies">
</p>

> 🌐 **English version: [README.en.md](README.en.md)**
>
<p align="center">
  <strong>🤖 最省事的安装方式 ↓</strong>
</p>

> ## 🤖 用 AI / Claude Code 自动安装（强烈推荐）
> **把整个 zip 拖进 Claude Code，让它读 [AGENTS.md](AGENTS.md) 即可全自动完成**——开 1h 缓存 + 装防护 + 写冻结块，一步到位，你什么都不用手动操作。

> ## ⚠️ 重要声明
>
> **本工具包是 "Vibe Coding"（AI 辅助随手编码）的产物**，由 AI 协助生成、经基本测试，但**不保证在你的环境中绝对无误**。使用前请务必：
> - **先备份你的 `~/.claude/settings.json`**（工具会自动备份成 `settings.json.bak.<时间戳>`，但请你自己也另存一份到别处，双保险）。
> - **理解你在做什么**：它会修改 `settings.json` 和一个用户环境变量。看不懂就先读完下面的说明，或找懂的人确认。
> - **自担风险使用**：作者/分发者对任何数据丢失、配置损坏、账单变化或其它后果**不承担责任**。重要数据请确保有独立备份。
> - 这不是 Anthropic 官方工具，与 Anthropic 无关，不附带任何担保。

> **一句话上手** — 双击运行（Windows）或 `./install-mac-linux.sh`（Mac/Linux），选 `1) Install`，重开 Claude Code。完成。

---

## 这是什么？

Claude Code 默认的 prompt 缓存只活 **5 分钟**。长会话里缓存反复过期、反复重写，浪费 token（缓存重写比缓存读取贵约 10 倍）。本工具做两件互补的事，**一键搞定**：

1. **开 1 小时缓存**：把 TTL 从 5 分钟改成 1 小时，延长缓存存活。
2. **保护缓存不脱靶（A 类 prefix 失配防护）**：拦住会让缓存「中途被重写」的自致动作。

### 什么是「cache 脱靶」（A 类 prefix 失配）？

prompt 缓存是**前缀匹配**：缓存键 = 渲染后 prompt 从头到断点的精确字节，渲染顺序 `tools → system → messages`。**前缀里任何一字节变了，断点之后全部失效、整包按全价重算。** tools 在最前面（位置 0），所以**改动工具列表破坏力最大**（三层全废）。

> ⚠️ **关键**：缓存被「中途重写」= **prefix 失配，与 TTL 无关**。1h 只决定缓存能活多久；prefix 一变缓存直接作废。所以光开 1h 不够，还要**冻结 prefix**。

最常见的自致失配（A 类，本工具防的就是这些）：
- **中途启停 / 切换 MCP**（工具列表变 → tools 前缀变 → 整缓存重建）——本工具装一个**非阻断提醒 hook**，你中途触发「MCP 开关类 skill」或「会话内首次 mcp__* 调用」时提醒你一句。
- **中途切模型 / 中途改 CLAUDE.md·memory·settings / 单 turn 工具调用过多**——`Install ALL` 会**自动把一段「冻结块」写进全局 `~/.claude/CLAUDE.md`**（marker 包裹、幂等、对所有项目生效）约束这些行为，无需手动。若你想要**项目级**而非全局，可用 `example-CLAUDE-block.md` 手动贴到某项目的 CLAUDE.md。

> 注意：本工具防的是「自致」(A 类) 失配。如果你走第三方中转站、且中转站在**透传层**改了上游请求（B 类），本工具管不了——那需要抓包确诊 + 换站。

### 1h 怎么实现（两层，互为兜底）

1. 在 `~/.claude/settings.json` 的 `env` 块写入 `ENABLE_PROMPT_CACHING_1H=1`。Claude Code 启动时合并进进程环境——**最可靠的一层，CLI 和桌面版都生效**。
2. 同时设一个用户级环境变量（Windows）/ 往 shell rc 追加 export（Mac/Linux）作为第二层兜底。

✅ 不需要管理员/root · 不需要 Node.js · 不打补丁、不动 Claude Code 二进制 · 升级 Claude Code 后依然有效。
> 防护 hook 在 Windows 上需要 bash（Git Bash）才会触发；安装器会检测并提示。

---

## 🚀 懒人流程（不想看原理，照做就行）

**只想搞定、不关心怎么实现？三步：**

1. **解压**：把 zip 里的**所有文件**解压到同一个文件夹（别只解压单个文件）。
2. **运行**：
   - **Windows** → 双击 **`install-windows.bat`** → 输入 `1` 回车。
   - **macOS / Linux** → 终端里 `cd` 到该文件夹，运行 `chmod +x install-mac-linux.sh && ./install-mac-linux.sh` → 输入 `1` 回车。
3. **重开 Claude Code**：CLI 新开一个终端；桌面版完全退出再打开。**完成。**

> 想确认成功？再运行一次安装器，选 `3`（Status），看到两条 `VERDICT ... ACTIVE`（1h 与防护）就对了。
>
> 用 AI 更省事：把 zip 拖进 Claude Code，让它读 [AGENTS.md](AGENTS.md)，它会自动跑完上面这些。

---

## ⚠️ 一句诚实的话

本工具**只保证 Claude Code 在请求里发出 `"ttl":"1h"`**。是否真的按 1 小时缓存、按 1 小时计费，**取决于你的上游接口**：

| 上游 | 是否遵守 1h |
|---|---|
| 官方 `api.anthropic.com` / Amazon Bedrock / Google Vertex | ✅ 遵守 |
| 第三方中转站 | ❓ 取决于中转站是否接受并传递 `ttl` 字段，需自行确认 |

如果你的中转站忽略 `ttl`，仍会退回 5 分钟。设置本身无害（不支持就被忽略）。

---

## 安装

### Windows

1. 把 zip **全部文件**解压到同一个文件夹。
2. 双击 **`install-windows.bat`**。
3. 在弹出的窗口里输入 `1` 回车（Install）。
4. 按提示重开终端 / 完全退出并重开桌面版。

> 不会弹"是否以管理员运行"，也不需要改 PowerShell 执行策略——`.bat` 已用 `-ExecutionPolicy Bypass` 处理好。

### macOS / Linux

```bash
chmod +x install-mac-linux.sh
./install-mac-linux.sh
```
然后输入 `1` 回车。改 JSON 用系统自带的 `python3`（缺失时用 `perl` 兜底）。

> 桌面版（GUI）不读 shell 配置文件，所以它靠 `settings.json` 那一层生效——本工具已经帮你写好。

---

## 菜单结构（v1.2.0）

一级菜单只有 6 项，细粒度收进两个二级菜单：

```
[1] Install ALL            1h 缓存 + A 类防护（推荐）
[2] Rollback ALL           全撤（回 5 分钟 + 卸防护）
[3] Status                 1h + 防护 双状态
[4] Customized Install ▸   进二级：只1h / 只防护 / 只settings.json / 只env
[5] Customized Rollback ▸  进二级：只回1h / 只卸防护 / 只回settings / 只回env / Force-5m
[Q] Quit
```

**不想两层都改 1h**（担心污染用户环境变量、`settings.json` 在同步盘、公司策略禁改用户环境）？进 `Customized Install`：

| 二级项 | 改什么 | 影响范围 |
|---|---|---|
| 1h only | settings.json **+** 用户环境变量 / shell rc 的 1h | 桌面版 + 终端 |
| Protect only | 只装全部 A 类防护（hook + 全量冻结块） | 拦中途改工具列表的动作 |
| settings.json 1h only | 只改 settings.json 的 1h | 桌面版（CLI 通常也读到） |
| user env / shell rc 1h only | 只写环境变量 / shell rc 的 1h | 只对终端启动的 Claude Code |
| **Protect (no MCP freeze)** | 装防护但**不冻结 MCP**：冻结块去掉 MCP 章节、**不装提醒 hook**（有则卸掉）、不开 1h | 适合需要中途切 MCP 的进阶用户 |

非交互调用（Agent 用，扁平全保留）：`-Action install` / `install-1h` / `protect` / `protect-keep-mcp` / `unprotect` / `install-settings` / `install-env` / `rollback` / `rollback-1h` / `rollback-settings` / `rollback-env` / `force5m`（Windows），或同名子命令（Mac/Linux）。

**推荐直接 `[1] Install ALL`**（1h + 防护一键全套）——除非你明确知道为什么要选别的。

---

## 验证是否生效

**方法一（推荐，零依赖）：**
再次运行安装器，选 `[3] Status`，看两条 **VERDICT** 行（`VERDICT(1h)` 与 `VERDICT(protect)`）是否都为 `ACTIVE`。

**方法二（可选，需 Node.js）：**
抓包看真实请求里有没有 `ttl:"1h"`。
```bash
# 终端 1 —— 启动代理（默认上游 api.anthropic.com，可用环境变量改成你的中转站）
node verify-1h-cache.js
# 终端 2 —— 走代理跑一次请求
ANTHROPIC_BASE_URL="http://127.0.0.1:8788" claude -p "hi"
```
代理终端打印 `1h PRESENT ✅` 即确认。出现 `401` 是正常的（token 绑了原始 host），不影响结论。

---

## 回滚

运行安装器 → 选 `[2] Rollback ALL`：撤掉 1h（settings.json 键 + 环境变量/shell rc）**并卸掉 A 类防护**（移除 PreToolUse matcher + 删 hook 文件）。每次写入前都会自动备份 `settings.json.bak.<时间戳>`。

只想撤一部分？进 `[5] Customized Rollback`：只回 1h / 只卸防护 / 只回 settings.json / 只回 env / Force-5m。卸防护只删本工具加的那一项 matcher，**不动你其它的 hook**。

---

## 常见问题

**Q: 双击 `.bat` 闪一下就关 / 提示"无法加载，因为在此系统上禁止运行脚本"？**
多数情况下 `.bat` 里的 `-ExecutionPolicy Bypass` 已绕过限制。如果你的电脑被**企业组策略（Group Policy）**强制锁定了执行策略，`Bypass` 也会失效。应对：
- 在 PowerShell 里直接跑（把脚本内容当命令喂进去，绕过文件执行策略）：
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -Command "& { . '完整路径\install-windows.ps1' -Action install }"
  ```
- 或：本工具只是往 `~/.claude/settings.json` 的 `env` 块加一行 `"ENABLE_PROMPT_CACHING_1H": "1"`，你也可以**手动**用记事本加这一行（参考 `example-settings.json`）。
- 公司电脑若彻底锁死，联系 IT 或换台个人电脑。

**Q: 改完没生效？**
`setx` / 环境变量只对**之后新启动**的进程生效。CLI 要**新开终端**；桌面版要**完全退出再重开**（不是只关窗口）。

**Q: Status 提示「未检测到 bash」/ 防护 hook 不触发？（Windows）**
防护的提醒 hook 命令是 `bash ~/.claude/hooks/...`，Windows 需要 **Git Bash** 才会触发（1h 缓存和冻结块不依赖它、照常生效）。v1.2.1 起，`Install ALL` 装完若检测到缺 bash，会**直接问你是否现在下载安装**——输 `y` 就自动用 winget 装好。也可手动：`winget install --id Git.Git -e` 或 https://git-scm.com/download/win 。装完**新开终端**再重开 Claude Code。

**Q: 运行 `node verify-1h-cache.js` 报端口被占用？**
换个端口：`CACHE_TEST_PORT=8799 node verify-1h-cache.js`，对应请求里的 `127.0.0.1:8799` 也跟着改。

**Q: 设了却还是 5 分钟？**
检查是否同时设了 `FORCE_PROMPT_CACHING_5M`（它优先级最高、会压制 1h）——进 `[5] Customized Rollback → Force-5m` 关掉。另外确认你的上游是否真的遵守 `ttl`（见下方「诚实的话」）。

---

## 其他相关变量

本工具默认只动 `ENABLE_PROMPT_CACHING_1H`。以下供了解：

| 变量 | 作用 |
|---|---|
| `FORCE_PROMPT_CACHING_5M` | 强制回退 5 分钟，**覆盖** 1h（优先级最高）。`[5] Customized Rollback → Force-5m` 可切换，用于对比测试。 |
| `DISABLE_PROMPT_CACHING` | 完全关闭缓存 |
| `DISABLE_PROMPT_CACHING_HAIKU` / `_SONNET` / `_OPUS` / `_FABLE` | 仅对某个模型关闭缓存 |

只认这些真值（小写去空格后）：`1` / `true` / `yes` / `on`。本工具统一写 `1`。

---

## 文件清单

| 文件 | 说明 |
|---|---|
| `install-windows.bat` | Windows 双击入口 |
| `install-windows.ps1` | Windows 实际逻辑（PowerShell 5.1+） |
| `install-mac-linux.sh` | macOS / Linux 安装器 |
| `verify-1h-cache.js` | 可选 Node 抓包验证 |
| `example-settings.json` | 脱敏示例（勿直接用） |
| `cache-stability-guard.sh` | A 类防护 hook 源（安装器复制到 `~/.claude/hooks/`） |
| `example-CLAUDE-block.md` | 冻结块原文（安装器自动写进全局 `~/.claude/CLAUDE.md`；本文件用于想改成项目级时手动贴） |
| `AGENTS.md` | 给 AI agent 看的自动执行指令 |
| `README.md` | 本文件（中文） |
| `README.en.md` | 英文版 |
| `CHANGELOG.md` | 版本变更记录 |
| `assets/banner.jpg` | 展示图 |

---

## 安全说明

- **绝不覆盖坏 JSON**：解析失败立即中止，原文件不动。
- **写前必备份**：`settings.json.bak.<时间戳>`。
- **缺失则新建**：没有 `settings.json` 会建一个最小合法文件。
- **保留你的其它设置**：settings.json 只增/删那一个 env 键 + 一个 hook matcher，`theme`、`ANTHROPIC_BASE_URL`、token、你其它的 hook 等原样保留。
- **CLAUDE.md 只动 marker 区间**：冻结块用 `<!-- CACHE-STABILITY-GUARD START/END -->` 包裹，安装/回滚只增删这段，marker 以外你自己写的内容一字不动；写前同样自动备份 `CLAUDE.md.bak.<时间戳>`。
- **尊重 `CLAUDE_CONFIG_DIR`**：设了就用它，不碰默认 `~/.claude`。

---

## 版本

- **v1.2.1**（2026-06-21）—— Windows 缺 Git Bash 时，安装器会**交互式询问是否自动下载安装**（同意则用 winget 装；非交互/无 winget 只打印链接、不卡）。详见 [CHANGELOG](CHANGELOG.md)。
- **v1.2.2**（2026-06-21）—— Customized Install 新增进阶选项 **Protect (no MCP freeze)** / `protect-keep-mcp`：装防护但不冻结 MCP（去 MCP 章节 + 不装 hook）。冻结块引入 variant 标识 + 内容比对幂等。详见 [CHANGELOG](CHANGELOG.md)。
- **v1.2.0**（2026-06-20）—— 从「只开 1h」升级为「**一键 1h + 保护缓存不脱靶**」。新增 A 类 prefix 失配防护（非阻断 hook `cache-stability-guard.sh` + 全局 CLAUDE.md 冻结块）、`protect`/`unprotect`/`install-1h`/`rollback-1h` 动作、二级菜单（Customized Install / Customized Rollback）。详见 [CHANGELOG](CHANGELOG.md)。
- **v1.1.0**（2026-06-18）—— 细粒度安装/回滚（settings-only / env-only），菜单增加白话副文案，Status 判定附"含义"行，重启提示统一加强。Force-5m 顺移到 [8]。详见 [CHANGELOG](CHANGELOG.md)。
- **v1.0.0**（2026-06-16）—— 首发。Windows（`.bat`+`.ps1`）、macOS/Linux（`.sh`，python3 主、perl 兜底）、可选 Node 验证代理、中英双版 README。

参考：
- 官方文档：https://code.claude.com/docs/en/prompt-caching

---

## 作者 / Author

原创者 · Created by **Angelica-Lin**
