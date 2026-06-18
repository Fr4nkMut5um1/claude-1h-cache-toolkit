# Claude Code 1h 缓存工具包 · 一键开启 1 小时缓存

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
> 🤖 **用 AI / Claude Code 自动安装？** 把整个 zip 拖进 Claude Code，让它读 [AGENTS.md](AGENTS.md) 即可全自动完成。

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

Claude Code 默认的 prompt 缓存只活 **5 分钟**。长会话里缓存反复过期、反复重写，浪费 token（缓存重写比缓存读取贵约 10 倍）。本工具把 TTL 改成 **1 小时**，长时间编码/对话能显著省钱。

它怎么做到的（两层，互为兜底）：
1. 在你的 `~/.claude/settings.json` 的 `env` 块写入 `ENABLE_PROMPT_CACHING_1H=1`。Claude Code 启动时会把它合并进进程环境——**这是最可靠的一层，CLI 和桌面版都生效**。
2. 同时设一个用户级环境变量（Windows）/ 往 shell rc 追加 export（Mac/Linux）作为第二层兜底（覆盖从终端启动的进程）。

✅ 不需要管理员/root · 不需要 Node.js · 不打补丁、不动 Claude Code 二进制 · 升级 Claude Code 后依然有效。

---

## 🚀 懒人流程（不想看原理，照做就行）

**只想搞定、不关心怎么实现？三步：**

1. **解压**：把 zip 里的**所有文件**解压到同一个文件夹（别只解压单个文件）。
2. **运行**：
   - **Windows** → 双击 **`install-windows.bat`** → 输入 `1` 回车。
   - **macOS / Linux** → 终端里 `cd` 到该文件夹，运行 `chmod +x install-mac-linux.sh && ./install-mac-linux.sh` → 输入 `1` 回车。
3. **重开 Claude Code**：CLI 新开一个终端；桌面版完全退出再打开。**完成。**

> 想确认成功？再运行一次安装器，选 `2`（Status），看到 `VERDICT ... ACTIVE` 就对了。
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

## 细粒度安装（v1.1.0+，进阶选项）

如果你**不想两层都改**——比如担心污染用户环境变量、`settings.json` 在同步盘上、或公司策略禁止改用户环境——v1.1.0 起菜单里多了细粒度选项：

| 选项 | 改什么 | 影响范围 | 典型场景 |
|---|---|---|---|
| `1) Install (both)` | settings.json **+** 用户环境变量 / shell rc | 桌面版 + 终端 | **默认推荐**，互为兜底 |
| `2) Install settings.json only` | 只改 settings.json | 桌面版（CLI 通常也会读到） | 不想动用户环境变量 |
| `3) Install user env vars only`（Windows）<br>`3) Install shell rc only`（Mac/Linux）| 只写用户环境变量 / 追加 shell rc | 只对终端启动的 Claude Code 生效 | 不想动 settings.json |

回滚同理（`5/6/7`）；Force-5m 顺移到 `8`。非交互调用：`-Action install-settings` / `install-env` / `rollback-settings` / `rollback-env`（Windows），或同名子命令（Mac/Linux）。

**仍然推荐 1（两层都写）**——除非你明确知道为什么要选别的。

---

## 验证是否生效

**方法一（推荐，零依赖）：**
再次运行安装器，选 `2) Status`，看 **VERDICT** 行是否为 `ACTIVE`。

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

运行安装器 → 选 `5) Rollback (both)`（v1.0.0 时是 `3`）。它会从 `settings.json` 删掉那行键，并清掉环境变量 / shell rc 里的对应行。每次写入前都会自动备份 `settings.json.bak.<时间戳>`。

只想撤掉其中一层？选 `6) Rollback settings.json only` 或 `7) Rollback user env vars only`（Mac/Linux 是 `Rollback shell rc only`）。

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

**Q: 运行 `node verify-1h-cache.js` 报端口被占用？**
换个端口：`CACHE_TEST_PORT=8799 node verify-1h-cache.js`，对应请求里的 `127.0.0.1:8799` 也跟着改。

**Q: 设了却还是 5 分钟？**
检查是否同时设了 `FORCE_PROMPT_CACHING_5M`（它优先级最高、会压制 1h）——用菜单 `8) Force-5m` 关掉（v1.0.0 时是 `4`）。另外确认你的上游是否真的遵守 `ttl`（见下方「诚实的话」）。

---

## 其他相关变量

本工具默认只动 `ENABLE_PROMPT_CACHING_1H`。以下供了解：

| 变量 | 作用 |
|---|---|
| `FORCE_PROMPT_CACHING_5M` | 强制回退 5 分钟，**覆盖** 1h（优先级最高）。菜单 `8) Force-5m` 可切换，用于对比测试。 |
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
- **保留你的其它设置**：只增/删那一个键，`theme`、`ANTHROPIC_BASE_URL`、token 等原样保留。
- **尊重 `CLAUDE_CONFIG_DIR`**：设了就用它，不碰默认 `~/.claude`。

---

## 版本

- **v1.1.0**（2026-06-18）—— 细粒度安装/回滚（settings-only / env-only），菜单增加白话副文案，Status 判定附"含义"行，重启提示统一加强。Force-5m 顺移到 [8]。详见 [CHANGELOG](CHANGELOG.md)。
- **v1.0.0**（2026-06-16）—— 首发。Windows（`.bat`+`.ps1`）、macOS/Linux（`.sh`，python3 主、perl 兜底）、可选 Node 验证代理、中英双版 README。

参考：
- 官方文档：https://code.claude.com/docs/en/prompt-caching

---

## 作者 / Author

原创者 · Created by **Angelica-Lin**
