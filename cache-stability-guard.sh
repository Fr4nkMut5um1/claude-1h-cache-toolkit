#!/usr/bin/env bash
# cache-stability-guard.sh — 通用 A 类失配提醒（非阻断）
# Generic A-class prefix-invalidation reminder (non-blocking)
#
# PreToolUse hook。检测可能改变工具列表 = 触发整缓存重建的动作：
#   1) 调用任何「MCP 开关类」skill（名字含 mcp + toggle/enable/disable/switch/on/off）
#   2) 本会话内首次使用某个 MCP 工具（tool_name 以 mcp__ 开头）
# 命中只打印一条提醒到 stderr 并 exit 0——永远不阻断会话。
# 想改成硬阻断？把对应分支的 exit 0 改成 exit 2，并在文案里给用户一个放行办法。
# 错误一律静默 exit 0，hook 绝不弄坏会话。
#
# A PreToolUse hook that warns (never blocks) on actions which mutate the tool
# list and thus rebuild the whole prompt cache: MCP toggle-style skills, and the
# first mcp__* tool use in a session. To make it hard-block, change exit 0 to
# exit 2 in the matching branch. All errors exit 0 silently so it never breaks a session.

set +e
INPUT=$(cat)

SID=$(echo "$INPUT" | python -c "import sys,json; print(json.load(sys.stdin).get('session_id',''))" 2>/dev/null)
TOOL=$(echo "$INPUT" | python -c "import sys,json; print(json.load(sys.stdin).get('tool_name',''))" 2>/dev/null)

STATE_DIR="$HOME/.claude/session-state"
mkdir -p "$STATE_DIR" 2>/dev/null

# ── 分支 1：MCP 开关类 skill / Branch 1: MCP toggle-style skill ──
if [ "$TOOL" = "Skill" ]; then
  SKILL=$(echo "$INPUT" | python -c "
import sys,json
d=json.load(sys.stdin); ti=d.get('tool_input',{}) or {}
print(ti.get('skill') or ti.get('name') or ti.get('skill_name') or '')
" 2>/dev/null)
  LOWER=$(echo "$SKILL" | tr '[:upper:]' '[:lower:]')
  case "$LOWER" in
    *mcp*toggle*|*mcp*enable*|*mcp*disable*|*mcp*switch*|*toggle*mcp*|*enable*mcp*|*disable*mcp*|*mcp*on|*mcp*off)
      cat >&2 <<EOF
[cache-guard] 提醒 / Note: '$SKILL' 像是「MCP 开关类」动作 / looks like an MCP toggle action.
中途启停 MCP = 改变工具列表（tools 在 prefix 位置 0）= 整 prompt 缓存重建，下一次请求按全价重算。
Toggling MCP mid-session changes the tool list (tools render at prefix position 0) = full prompt-cache rebuild.
建议在两次会话之间做（先 /clear 或重启，再开局配好 MCP）。本提醒不阻断。
Do it between sessions (/clear or restart, then configure MCP at session start). This is advisory only.
EOF
      exit 0 ;;
  esac
  exit 0
fi

# ── 分支 2：会话内首次使用某 MCP 工具 / Branch 2: first mcp__* use this session ──
case "$TOOL" in
  mcp__*)
    FLAG="$STATE_DIR/mcp-firstuse-$SID"
    if [ -n "$SID" ] && [ ! -f "$FLAG" ]; then
      touch "$FLAG" 2>/dev/null
      cat >&2 <<EOF
[cache-guard] 提醒 / Note: 本会话首次使用 MCP 工具 / first MCP tool use this session ($TOOL)。
若该 MCP 是会话开局就已加载的，可忽略；若是你刚刚中途启用的，则工具列表已变、缓存已重建一次。
If this MCP was loaded at session start, ignore this. If you just enabled it mid-session, the tool list changed and the cache rebuilt once.
今后尽量在会话开局一次性配好 MCP，避免中途启停。本提醒不阻断。
Prefer configuring all MCP at session start. This is advisory only.
EOF
    fi
    exit 0 ;;
esac

exit 0
