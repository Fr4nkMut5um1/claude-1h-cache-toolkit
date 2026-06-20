# Changelog

本项目所有显著变更都记录在此。/ All notable changes to this project are documented here.

格式参考 [Keep a Changelog](https://keepachangelog.com/)，版本遵循 [SemVer](https://semver.org/)。

## [1.2.2] - 2026-06-21

### Added
- **进阶选项「Protect (no MCP freeze)」**：Customized Install 二级菜单新增 `e)` 项 / 非交互动作 `protect-keep-mcp`。它与"仅开启全部防护"几乎一样,但**完全不碰 MCP**——冻结块去掉「## 冻结 MCP」那一节、且**不装提醒 hook**(若已有也会卸掉)、不开 1h。适合确实需要中途切 MCP、不想被提醒也不想被文档约束 MCP 的用户。/ New advanced option "Protect (no MCP freeze)" (`protect-keep-mcp`): like full protect but leaves MCP alone — omits the MCP section of the freeze block AND installs no reminder hook (removes it if present).
- 冻结块引入 **variant 标识**:START 行写成 `<!-- CACHE-STABILITY-GUARD START variant=full|no-mcp -->`,`status` 据此三态显示(未写入 / 全量 / 进阶:MCP 不冻结)。/ Freeze block now carries a `variant=` tag on the START marker; `status` shows three states.

### Changed
- 冻结块幂等从"有没有 marker"升级为**内容比对**:目标块=现有块则整体跳过(不备份不写);不同则先删旧块再写,保证落盘永远=最后一次选择、且文件内至多一对 marker。两变体可互相覆盖。/ Freeze-block idempotency upgraded to content comparison; the two variants can overwrite each other cleanly, always leaving at most one marker pair.
- 删除正则放宽到 `GUARD START` 前缀(允许 `variant=...`),使任一变体都能被 rollback/unprotect 删干净。/ Removal regex widened to the START prefix so either variant is removable.
- `status` 防护判定:no-mcp 变体**按设计不装 hook**,判**绿(ACTIVE)而非 PARTIAL**。/ For the no-mcp variant, missing hook is by design — status reports ACTIVE, not PARTIAL.

[1.2.2]: https://github.com/Angelica-Lin/claude-1h-cache-toolkit/releases/tag/v1.2.2

## [1.2.1] - 2026-06-21

### Added
- **缺 Git Bash 时交互式引导下载（Windows）**：`Install ALL` / `protect` 装完若检测到没有 bash，安装器会**问一句**「是否现在下载安装 Git Bash? [y/N]」，同意就自动跑 `winget install --id Git.Git -e` 装好；拒绝则打印手动下载链接。/ When bash is missing on Windows, the installer now asks whether to download & install Git Bash via winget, instead of only printing a static hint.
- 安全设计：**仅交互模式问 y/N**；非交互 `-Action`（AI agent 用）或无 winget 时**绝不 `Read-Host` 卡住**，只打印引导链接。winget 失败有兜底提示，`-DryRun` 不真跑。/ Only the interactive menu prompts y/N; non-interactive `-Action` (for agents) or a missing winget never blocks on input — it just prints guidance.

### Notes
- macOS/Linux 自带 bash, 不涉及本改动。/ macOS/Linux ship bash; unaffected.

[1.2.1]: https://github.com/Angelica-Lin/claude-1h-cache-toolkit/releases/tag/v1.2.1

## [1.2.0] - 2026-06-20

从「只开 1h 缓存」升级为「**一键 1h 缓存 + 保护缓存不脱靶**」。核心认知：缓存被中途重写 = prefix 失配，与 TTL 无关；本版把「A 类（自致）prefix 失配防护」打包进同一个安装器。/ Upgraded from "1h cache only" to "**one-click 1h cache + protect the cache from invalidation**". Key insight: cache rebuilt mid-session = prefix invalidation, independent of TTL; this release bundles A-class (self-caused) prefix-invalidation hardening into the same installer.

### Added
- **A 类 prefix 失配防护**：新增通用非阻断 hook `cache-stability-guard.sh`（PreToolUse），检测「MCP 开关类 skill」与「会话内首次 mcp__* 调用」并给出提醒——这两类动作会改变工具列表（tools 在 prefix 位置 0）从而触发整缓存重建。/ A-class prefix-invalidation hardening: a generic non-blocking PreToolUse hook that warns on MCP toggle-style skills and the first mcp__* tool use per session (both mutate the tool list and rebuild the whole cache).
- **冻结块自动写入全局 CLAUDE.md（真·一键）**：`Install ALL` / `protect` 现在会把「缓存稳定冻结块」自动写进全局 `~/.claude/CLAUDE.md`，用 `<!-- CACHE-STABILITY-GUARD START/END -->` marker 包裹、幂等（重复装不重复加）、对所有项目生效；`Rollback ALL` / `unprotect` 按 marker 精准移除整段，**保留用户其它 CLAUDE.md 内容**。用户不再需要手动贴冻结块。/ Freeze block auto-written to the global `~/.claude/CLAUDE.md` by `Install ALL` / `protect` (marker-wrapped, idempotent, all-projects); `Rollback ALL` / `unprotect` removes exactly that marker section while preserving the rest. No more manual paste.
- 新动作：`protect`（只装防护）、`unprotect`（只卸防护）、`install-1h`（只开 1h 两层）、`rollback-1h`（只回 1h）。菜单与非交互 `-Action` / 子命令同时支持。/ New actions `protect` / `unprotect` / `install-1h` / `rollback-1h`, in both the menu and non-interactive dispatch.
- `example-CLAUDE-block.md`：项目级 CLAUDE.md「缓存稳定冻结块」，供 AI agent 在目标项目里追加或用户手动贴（安装器不知道用户的目标项目目录，故不自动写）。/ A project-level CLAUDE.md freeze block, to be appended by an AI agent in the target project or pasted manually.
- `cache-stability-guard.sh`：被安装器复制到 `~/.claude/hooks/` 的 hook 源文件。/ The hook source copied by the installer into `~/.claude/hooks/`.

### Changed
- **主推 `Install ALL` = 1h + 防护**（一键全套）；旧的「只开 1h」保留为 `install-1h` / Customized Install 里的「1h only」。Rollback ALL 同步撤销 1h + 防护。/ The headline `Install ALL` now does 1h + protection; the old 1h-only path remains as `install-1h`. Rollback ALL reverts both.
- **菜单重排为二级结构**：一级精简为 Install ALL / Customized Install▸ / Status / Rollback ALL / Customized Rollback▸ / Quit；细粒度项（只 1h、只防护、只 settings、只 env、Force-5m）收进两个二级菜单。/ Menu restructured into two levels: top level is Install ALL / Customized Install / Status / Rollback ALL / Customized Rollback / Quit; fine-grained items live in two submenus.
- Status 增加「A 类防护」段与独立判定行（1h 与防护各自一条 VERDICT）。/ Status now has an A-class protection section with its own VERDICT line.
- 版本号 v1.1.0 → v1.2.0。/ Version bump.

### Notes
- Windows 上防护 hook 需要 bash（Git Bash）才会触发；安装器会检测并提示。/ On Windows the protection hook needs bash (Git Bash) to fire; the installer detects and warns.
- 防护功能在 macOS/Linux 需要 python3（编辑 hooks 数组）；仅有 perl 兜底时防护会降级为「提示手动装」，1h 不受影响。/ Protection needs python3 on macOS/Linux; with only the perl fallback it degrades to a manual-setup hint (1h is unaffected).
- 防护解决的是「自致」(A 类) prefix 失配；中转站在透传层改请求 (B 类) 本工具仍管不了。/ Protection covers self-caused (A-class) invalidation; relay-side (B-class) rewrites remain out of scope.

[1.2.0]: https://github.com/Angelica-Lin/claude-1h-cache-toolkit/releases/tag/v1.2.0

## [1.1.0] - 2026-06-18

### Added
- 细粒度安装/回滚：新增 4 个动作 —— `install-settings`（只写 settings.json）、`install-env`（只写用户环境变量 / 只追加 shell rc）、`rollback-settings`、`rollback-env`。菜单（1-7）与非交互 `-Action` / 子命令同时支持。Force-5m 顺移到菜单 [8]。/ Fine-grained install/rollback: added `install-settings` / `install-env` / `rollback-settings` / `rollback-env`. Available both in the menu (1-7) and as non-interactive actions/subcommands. Force-5m moves to menu item [8].
- 菜单条目增加白话副文案：每个动作下方多一行"普通话"解释，告诉用户这一项实际会让"桌面版 Claude" / "终端 Claude" 发生什么。/ Each menu item now has a plain-English sub-line explaining what it actually does to "desktop Claude" or "terminal Claude".
- Status 判定增加"含义"行：在原有 VERDICT 之后再说一句话讲清楚"现在这个状态意味着什么 / 接下来应该做什么"。/ Status verdicts now include a follow-up line describing what the current state means and what to do next.

### Changed
- 重启提示统一加强：无论本次只改了哪一层，都会建议你把桌面版和终端两边都重启一次，避免遗留进程读到旧值。/ Restart guidance is now unified: regardless of which layer was touched, the tool tells you to restart BOTH desktop and terminals so no stale process holds the old values.
- 版本号 v1.0.0 → v1.1.0。/ Version bump v1.0.0 → v1.1.0.

### Fixed
- README 文件清单补上 `assets/banner.jpg`。/ Added `assets/banner.jpg` to the README file list. (carried over from Unreleased)
- `verify-1h-cache.js`：端口被占用时给出友好提示（提示用 `CACHE_TEST_PORT` 换端口），不再抛原始堆栈。/ `verify-1h-cache.js` now prints a friendly hint on `EADDRINUSE` instead of a raw stack trace. (carried over from Unreleased)

[1.1.0]: https://github.com/Angelica-Lin/claude-1h-cache-toolkit/releases/tag/v1.1.0

## [1.0.0] - 2026-06-16

### Added
- 首发。一键把 Claude Code 的 prompt 缓存 TTL 从 5 分钟改成 1 小时。/ Initial release: one-click switch of Claude Code's prompt cache TTL from 5m to 1h.
- Windows 安装器：`install-windows.bat`（双击入口）+ `install-windows.ps1`（PowerShell 5.1+，菜单 install/status/rollback/force5m，支持 `-DryRun` 与非交互 `-Action`）。
- macOS / Linux 安装器：`install-mac-linux.sh`（python3 改 JSON，perl 兜底；菜单 + 非交互子命令）。
- 安全改写 `settings.json`：先备份、缺则建、坏 JSON 中止、保留其它键、尊重 `CLAUDE_CONFIG_DIR`。
- 中英双版 README（`README.md` / `README.en.md`）。
- `AGENTS.md`：AI agent 自动安装指令。
- `verify-1h-cache.js`：可选 Node 抓包验证代理。
- `example-settings.json`：脱敏示例。
- MIT License。

[1.0.0]: https://github.com/Angelica-Lin/claude-1h-cache-toolkit/releases/tag/v1.0.0
