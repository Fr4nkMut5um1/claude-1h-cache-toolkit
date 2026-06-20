# Claude Code Cache Toolkit · one-click 1h cache + keep the cache from being invalidated

<p align="center">
  <img src="assets/banner.jpg" alt="Claude Code Cache Toolkit" width="180">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/Angelica-Lin/claude-1h-cache-toolkit?color=blue" alt="License"></a>
  <a href="https://github.com/Angelica-Lin/claude-1h-cache-toolkit/releases/latest"><img src="https://img.shields.io/github/v/release/Angelica-Lin/claude-1h-cache-toolkit" alt="Release"></a>
  <img src="https://img.shields.io/badge/platform-Windows%20%7C%20macOS%20%7C%20Linux-lightgrey" alt="Platform">
  <img src="https://img.shields.io/badge/deps-none-brightgreen" alt="No dependencies">
</p>

> 🌐 **Chinese version (中文): [README.md](README.md)**
>
<p align="center">
  <strong>🤖 Easiest way to install ↓</strong>
</p>

> ## 🤖 Install with AI / Claude Code (highly recommended)
> **Drag the whole zip into Claude Code and let it read [AGENTS.md](AGENTS.md) — it does everything automatically**: enable 1h cache + install protection + write the freeze block, in one step, no manual work.

> ## ⚠️ IMPORTANT NOTICE
>
> **This toolkit is a "Vibe Coding" product (casual AI-assisted coding).** It was generated with AI help and basically tested, but is **NOT guaranteed bug-free in your environment**. Before using:
> - **Back up your `~/.claude/settings.json` first.** (The tool auto-creates `settings.json.bak.<timestamp>`, but please ALSO keep your own copy elsewhere — belt and suspenders.)
> - **Understand what it does**: it edits `settings.json` and sets one user environment variable. If that's unclear, read the docs below first or ask someone who knows.
> - **Use at your own risk.** The author/distributor accepts **no liability** for any data loss, config corruption, billing changes, or other consequences. Keep independent backups of anything important.
> - This is **NOT** an official Anthropic tool, is unaffiliated with Anthropic, and comes with **NO warranty**.

> **TL;DR** — Double-click (Windows) or run `./install-mac-linux.sh` (Mac/Linux), choose `1) Install`, relaunch Claude Code. Done.

---

## What is this?

By default Claude Code's prompt cache lives only **5 minutes**. In long sessions the cache keeps expiring and getting rewritten, wasting tokens (a cache *write* costs ~10× a cache *read*). This tool does two complementary things, **in one click**:

1. **Enable 1-hour caching** — switch the TTL from 5m to 1h (extend cache lifetime).
2. **Keep the cache from being invalidated (A-class prefix-invalidation hardening)** — stop the self-caused actions that silently rebuild the cache mid-session.

### What is "cache invalidation" (A-class prefix invalidation)?

Prompt caching is a **prefix match**: the cache key is the exact bytes of the rendered prompt up to a breakpoint, in render order `tools → system → messages`. **A single byte change in the prefix invalidates everything after it — the whole thing is re-billed at full price.** Tools render at position 0, so **changing the tool list is the most destructive** (all three tiers rebuild).

> ⚠️ **Key point**: a cache rebuilt mid-session = **prefix invalidation, independent of TTL**. 1h only controls how long the cache lives; once the prefix changes, the cache is gone. So 1h alone isn't enough — you also need to **freeze the prefix**.

The most common self-caused (A-class) invalidators this tool guards against:
- **Toggling / switching MCP mid-session** (tool list changes → tools prefix changes → full rebuild). This tool installs a **non-blocking reminder hook** that warns you on "MCP toggle-style skills" or the "first mcp__* tool use in a session."
- **Switching model mid-session / editing CLAUDE.md·memory·settings mid-session / too many tool calls in one turn.** `Install ALL` **automatically writes a freeze block into the global `~/.claude/CLAUDE.md`** (marker-wrapped, idempotent, applies to all projects) to discipline these — no manual step. If you'd rather have it *project-level*, paste `example-CLAUDE-block.md` into a specific project's CLAUDE.md instead.

> Note: this guards against *self-caused* (A-class) invalidation. If you use a third-party relay that rewrites the upstream request at the **pass-through layer** (B-class), this tool can't help — that needs wire capture + switching relays.

### How 1h works (two layers, belt-and-suspenders)

1. Writes `ENABLE_PROMPT_CACHING_1H=1` into the `env` block of `~/.claude/settings.json` — merged into the process env at startup; **works for both CLI and desktop.**
2. Also sets a user-level env var (Windows) / appends an export to your shell rc (Mac/Linux) as a second fallback layer.

✅ No admin/root · no Node.js · no binary patching · survives Claude Code updates.
> On Windows the protection hook needs bash (Git Bash) to fire; the installer detects and warns.

---

## 🚀 Quick start (lazy path — don't care how it works, just do this)

**Just want it done? Three steps:**

1. **Extract**: unzip **all files** into one folder (don't extract a single file).
2. **Run**:
   - **Windows** → double-click **`install-windows.bat`** → type `1` and Enter.
   - **macOS / Linux** → in a terminal, `cd` into that folder, run `chmod +x install-mac-linux.sh && ./install-mac-linux.sh` → type `1` and Enter.
3. **Relaunch Claude Code**: open a new terminal for the CLI; fully quit & reopen the desktop app. **Done.**

> Want to confirm it worked? Run the installer again, choose `2` (Status); seeing `VERDICT ... ACTIVE` means you're good.
>
> Even easier with AI: drag the zip into Claude Code and let it read [AGENTS.md](AGENTS.md) — it runs all of the above for you.

---

## ⚠️ One honest caveat

This tool **only guarantees that Claude Code SENDS `"ttl":"1h"`** in its requests. Whether 1h is actually honored and billed **depends on your upstream**:

| Upstream | Honors 1h? |
|---|---|
| Official `api.anthropic.com` / Amazon Bedrock / Google Vertex | ✅ Yes |
| Third-party relay | ❓ Depends — check whether the relay accepts and passes the `ttl` field through |

If your relay ignores `ttl`, you fall back to 5 minutes. Setting it is harmless either way (ignored if unsupported).

---

## Install

### Windows

1. Extract **all files** from the zip into one folder.
2. Double-click **`install-windows.bat`**.
3. In the window, type `1` and Enter (Install).
4. Follow the prompt to relaunch your terminal / fully quit & reopen the desktop app.

> No admin elevation, no execution-policy change needed — the `.bat` handles it with `-ExecutionPolicy Bypass`.

### macOS / Linux

```bash
chmod +x install-mac-linux.sh
./install-mac-linux.sh
```
Then type `1`. JSON is edited with the system `python3` (falls back to `perl` if absent).

> The desktop (GUI) app does not read shell rc files; it relies on the `settings.json` layer, which this tool writes.

---

## Menu structure (v1.2.0)

The top level has just 6 items; fine-grained options live in two submenus:

```
[1] Install ALL            1h cache + A-class protection (recommended)
[2] Rollback ALL           revert everything (back to 5m + remove protection)
[3] Status                 1h + protection (two verdicts)
[4] Customized Install >   submenu: 1h only / protect only / settings only / env only
[5] Customized Rollback >  submenu: 1h / unprotect / settings / env / Force-5m
[Q] Quit
```

Don't want to touch both 1h layers (avoid polluting user env, synced `settings.json`, corporate policy)? Use `Customized Install`:

| Submenu item | Touches | Affects |
|---|---|---|
| 1h only | settings.json **+** user env / shell rc 1h | Desktop + terminal |
| Protect only | full A-class protection (hook + full freeze block) | Guards tool-list-changing actions |
| settings.json 1h only | settings.json 1h only | Desktop (CLI usually too) |
| user env / shell rc 1h only | env / shell rc 1h only | Terminal-launched Claude only |
| **Protect (no MCP freeze)** | protection but **leaves MCP alone**: freeze block omits the MCP section, **no reminder hook** (removes it if present), no 1h | Advanced users who need to toggle MCP mid-session |

Non-interactive (for agents, flat — all kept): `-Action install` / `install-1h` / `protect` / `protect-keep-mcp` / `unprotect` / `install-settings` / `install-env` / `rollback` / `rollback-1h` / `rollback-settings` / `rollback-env` / `force5m` (Windows), or the same names as subcommands (Mac/Linux).

**`[1] Install ALL` is recommended** (1h + protection in one click) unless you have a specific reason to pick another.

---

## Verify

**Option A (recommended, zero deps):**
Run the installer again, choose `[3] Status`, check both **VERDICT** lines (`VERDICT(1h)` and `VERDICT(protect)`) say `ACTIVE`.

**Option B (optional, needs Node.js):**
Capture the wire request and check for `ttl:"1h"`.
```bash
# terminal 1 — start the proxy (default upstream api.anthropic.com; override via env var for your relay)
node verify-1h-cache.js
# terminal 2 — route one request through the proxy
ANTHROPIC_BASE_URL="http://127.0.0.1:8788" claude -p "hi"
```
If the proxy prints `1h PRESENT ✅`, you're confirmed. A `401` is normal (token is host-bound) and does not affect the verdict.

---

## Rollback

Run the installer → choose `[2] Rollback ALL`: removes the 1h key from `settings.json` + env var / shell rc line, **and removes A-class protection** (drops the PreToolUse matcher + deletes the hook file). Every write is preceded by an automatic backup `settings.json.bak.<timestamp>`.

Want to undo only part? Use `[5] Customized Rollback`: 1h only / unprotect / settings.json only / env only / Force-5m. Unprotect only drops the matcher this tool added — **your other hooks are untouched**.

---

## FAQ

**Q: Double-clicking the `.bat` flashes and closes / says "running scripts is disabled on this system"?**
In most cases the `-ExecutionPolicy Bypass` inside the `.bat` already gets around this. If your machine has the execution policy locked by **enterprise Group Policy**, `Bypass` won't override it. Workarounds:
- Run it directly in PowerShell (feeds the script as a command, bypassing per-file policy):
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -Command "& { . 'FULL\PATH\install-windows.ps1' -Action install }"
  ```
- Or: this tool just adds one line `"ENABLE_PROMPT_CACHING_1H": "1"` to the `env` block of `~/.claude/settings.json` — you can add it **by hand** in a text editor (see `example-settings.json`).
- If a corporate machine is fully locked down, ask your IT or use a personal machine.

**Q: No effect after running?**
`setx` / env vars only apply to **newly started** processes. For the CLI, open a **new terminal**; for the desktop app, **fully quit and reopen** (not just close the window).

**Q: Status says "bash not found" / the protection hook doesn't fire? (Windows)**
The reminder hook's command is `bash ~/.claude/hooks/...`, which needs **Git Bash** on Windows to fire (1h caching and the freeze block don't depend on it and work regardless). Since v1.2.1, if `Install ALL` detects bash is missing it **asks whether to download & install it now** — type `y` and it installs Git via winget automatically. Or do it manually: `winget install --id Git.Git -e` or https://git-scm.com/download/win . Then open a **new terminal** and reopen Claude Code.

**Q: `node verify-1h-cache.js` says the port is in use?**
Use another port: `CACHE_TEST_PORT=8799 node verify-1h-cache.js`, and change `127.0.0.1:8799` in the request accordingly.

**Q: Set it but still getting 5 minutes?**
Check whether `FORCE_PROMPT_CACHING_5M` is also set (it has top priority and overrides 1h) — turn it off via `[5] Customized Rollback → Force-5m`. Also confirm your upstream actually honors `ttl` (see "One honest caveat" above).

---

## Other related variables

This tool only touches `ENABLE_PROMPT_CACHING_1H` by default. For reference:

| Variable | Effect |
|---|---|
| `FORCE_PROMPT_CACHING_5M` | Forces 5m, **overrides** 1h (highest priority). Toggle via `[5] Customized Rollback → Force-5m` for A/B testing. |
| `DISABLE_PROMPT_CACHING` | Disable caching entirely |
| `DISABLE_PROMPT_CACHING_HAIKU` / `_SONNET` / `_OPUS` / `_FABLE` | Disable caching for that model only |

Truthy values (lowercased, trimmed): `1` / `true` / `yes` / `on`. This tool writes `1`.

---

## Files

| File | Purpose |
|---|---|
| `install-windows.bat` | Windows double-click entry |
| `install-windows.ps1` | The real installer (PowerShell 5.1+) |
| `install-mac-linux.sh` | macOS / Linux installer |
| `verify-1h-cache.js` | Optional Node verify proxy |
| `example-settings.json` | Sanitized example (don't use as-is) |
| `cache-stability-guard.sh` | A-class protection hook source (installer copies it into `~/.claude/hooks/`) |
| `example-CLAUDE-block.md` | Freeze-block text (installer auto-writes it into the global `~/.claude/CLAUDE.md`; use this file to paste a project-level copy instead) |
| `AGENTS.md` | Auto-execution instructions for AI agents |
| `README.en.md` | This file (English) |
| `README.md` | Chinese version |
| `CHANGELOG.md` | Version history |
| `assets/banner.jpg` | Banner image |

---

## Safety notes

- **Never overwrites a corrupt `settings.json`** — it aborts on parse failure, leaving the original untouched.
- **Always backs up before writing**: `settings.json.bak.<timestamp>`.
- **Creates a minimal valid file if absent**: no `settings.json` → a clean one is created.
- **Preserves all your other keys**: in settings.json it only adds/removes that one env key + one hook matcher; `theme`, `ANTHROPIC_BASE_URL`, token, your other hooks, etc. are kept as-is.
- **CLAUDE.md: only the marker section is touched**: the freeze block is wrapped in `<!-- CACHE-STABILITY-GUARD START/END -->`; install/rollback only add/remove that section, leaving anything you wrote outside the markers untouched; an automatic `CLAUDE.md.bak.<timestamp>` is made before writing.
- **Honors `CLAUDE_CONFIG_DIR`**: uses it if set, otherwise the default `~/.claude`.

---

## Changelog

- **v1.2.1** (2026-06-21) — On Windows, if Git Bash is missing the installer now **interactively asks whether to auto-download & install it** (via winget if you agree; non-interactive / no-winget just prints the link and never blocks). See [CHANGELOG](CHANGELOG.md).
- **v1.2.2** (2026-06-21) — New advanced Customized Install option **Protect (no MCP freeze)** / `protect-keep-mcp`: protection without freezing MCP (omits MCP section + no hook). Freeze block gains a variant tag + content-comparison idempotency. See [CHANGELOG](CHANGELOG.md).
- **v1.2.0** (2026-06-20) — From "1h only" to "**one-click 1h + keep the cache from being invalidated**". Adds A-class prefix-invalidation hardening (non-blocking hook `cache-stability-guard.sh` + global CLAUDE.md freeze block), `protect`/`unprotect`/`install-1h`/`rollback-1h` actions, two-level menu (Customized Install / Customized Rollback). See [CHANGELOG](CHANGELOG.md).
- **v1.1.0** (2026-06-18) — Fine-grained install/rollback (settings-only / env-only), plain-English sub-lines on every menu item, Status verdicts now include a "what this means" follow-up, unified restart guidance. Force-5m moves to `[8]`. See [CHANGELOG](CHANGELOG.md).
- **v1.0.0** (2026-06-16) — Initial release. Windows (`.bat`+`.ps1`), macOS/Linux (`.sh`, python3 primary + perl fallback), optional Node verify proxy, separate CN/EN READMEs.

References:
- Official docs: https://code.claude.com/docs/en/prompt-caching

---

## Author

Created by **Angelica-Lin**
