# Claude Code 1h Prompt Cache Toolkit

<p align="center">
  <img src="assets/banner.jpg" alt="Claude Code 1h Cache Toolkit" width="180">
</p>

> 🌐 **Chinese version (中文): [README.md](README.md)**
>
> 🤖 **Installing with AI / Claude Code?** Drag the whole zip into Claude Code and let it read [AGENTS.md](AGENTS.md) — it will do everything automatically.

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

By default Claude Code's prompt cache lives only **5 minutes**. In long sessions the cache keeps expiring and getting rewritten, wasting tokens (a cache *write* costs ~10× a cache *read*). This tool switches the TTL to **1 hour**, cutting cost on long coding/chat sessions.

How it works (two layers, belt-and-suspenders):
1. Writes `ENABLE_PROMPT_CACHING_1H=1` into the `env` block of your `~/.claude/settings.json`. Claude Code merges that into its process env at startup — **the reliable layer; works for both the CLI and the desktop app.**
2. Also sets a user-level env var (Windows) / appends an export to your shell rc (Mac/Linux) as a second fallback layer (covers processes launched from a terminal).

✅ No admin/root · no Node.js · no binary patching · survives Claude Code updates.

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

## Verify

**Option A (recommended, zero deps):**
Run the installer again, choose `2) Status`, check the **VERDICT** line says `ACTIVE`.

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

Run the installer → choose `3) Rollback`. It removes the key from `settings.json` and clears the env var / shell rc line. Every write is preceded by an automatic backup `settings.json.bak.<timestamp>`.

---

## Other related variables

This tool only touches `ENABLE_PROMPT_CACHING_1H` by default. For reference:

| Variable | Effect |
|---|---|
| `FORCE_PROMPT_CACHING_5M` | Forces 5m, **overrides** 1h (highest priority). Toggle via menu `4) Force-5m` for A/B testing. |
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
| `AGENTS.md` | Auto-execution instructions for AI agents |
| `README.en.md` | This file (English) |
| `README.md` | Chinese version |

---

## Safety notes

- **Never overwrites a corrupt `settings.json`** — it aborts on parse failure, leaving the original untouched.
- **Always backs up before writing**: `settings.json.bak.<timestamp>`.
- **Creates a minimal valid file if absent**: no `settings.json` → a clean one is created.
- **Preserves all your other keys**: only adds/removes that one key; `theme`, `ANTHROPIC_BASE_URL`, token, etc. are kept as-is.
- **Honors `CLAUDE_CONFIG_DIR`**: uses it if set, otherwise the default `~/.claude`.

---

## Changelog

- **v1.0.0** (2026-06-16) — Initial release. Windows (`.bat`+`.ps1`), macOS/Linux (`.sh`, python3 primary + perl fallback), optional Node verify proxy, separate CN/EN READMEs.

References:
- Official docs: https://code.claude.com/docs/en/prompt-caching

---

## Author

Created by **Angelica-Lin**
