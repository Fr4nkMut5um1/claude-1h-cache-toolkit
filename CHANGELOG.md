# Changelog

本项目所有显著变更都记录在此。/ All notable changes to this project are documented here.

格式参考 [Keep a Changelog](https://keepachangelog.com/)，版本遵循 [SemVer](https://semver.org/)。

## [Unreleased]

### Fixed
- README 文件清单补上 `assets/banner.jpg`。/ Added `assets/banner.jpg` to the README file list.
- `verify-1h-cache.js`：端口被占用时给出友好提示（提示用 `CACHE_TEST_PORT` 换端口），不再抛原始堆栈。/ `verify-1h-cache.js` now prints a friendly hint on `EADDRINUSE` instead of a raw stack trace.

### Added
- README 两版新增「常见问题 / FAQ」：组策略锁死执行策略、改完未生效、端口占用、仍是 5 分钟等。/ Added an FAQ section (Group Policy lockout, no-effect-after-run, port in use, still-5m) to both READMEs.
- `CHANGELOG.md`、issue 报告模板、README 顶部状态徽章。/ Added `CHANGELOG.md`, an issue template, and status badges.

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

[Unreleased]: https://github.com/Angelica-Lin/claude-1h-cache-toolkit/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/Angelica-Lin/claude-1h-cache-toolkit/releases/tag/v1.0.0
