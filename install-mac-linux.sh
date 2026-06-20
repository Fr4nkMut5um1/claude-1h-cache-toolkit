#!/usr/bin/env bash
# ============================================================================
#  Claude Code Cache Toolkit  -  macOS / Linux installer
#  v1.2.2
#
#  一键开启 1 小时 prompt 缓存 + 保护缓存不脱靶 (A 类 prefix 失配防护)。
#  One-click: enable 1-hour prompt caching AND protect the cache from being
#  silently invalidated mid-session (A-class prefix-invalidation hardening).
#
#  机制 / Mechanism:
#    [1h 缓存]
#      1) 在 ~/.claude/settings.json 的 env 块写 ENABLE_PROMPT_CACHING_1H=1
#      2) 同时往 shell rc 追加 export 做兜底 (仅覆盖终端启动的进程)
#    [A 类防护]
#      3) 复制 cache-stability-guard.sh 到 ~/.claude/hooks/
#      4) 在 ~/.claude/settings.json 的 hooks.PreToolUse 加一个 Skill matcher
#         (非阻断提醒: 中途切 MCP / 首次 mcp__ 会改工具列表 = 整缓存重建)
#
#    缓存被中途重写 = prefix 失配, 与 TTL 无关。先 A 类止血, 再用 1h 延长存活。
#
#  用法 / Usage:
#    chmod +x install-mac-linux.sh
#    ./install-mac-linux.sh
#    非交互 / non-interactive:
#      ./install-mac-linux.sh install            (1h + 防护 全套 / recommended)
#      ./install-mac-linux.sh install-1h         (只开 1h 两层)
#      ./install-mac-linux.sh protect            (只装 A 类防护)
#      ./install-mac-linux.sh install-settings   (只 settings.json 的 1h)
#      ./install-mac-linux.sh install-env        (只 shell rc 的 1h)
#      ./install-mac-linux.sh status
#      ./install-mac-linux.sh rollback           (全撤: 1h + 防护)
#      ./install-mac-linux.sh rollback-1h        (只回 1h 两层)
#      ./install-mac-linux.sh unprotect          (只卸 A 类防护)
#      ./install-mac-linux.sh rollback-settings
#      ./install-mac-linux.sh rollback-env
#      ./install-mac-linux.sh force5m            (开关强制 5 分钟)
#    测试 / testing:  CLAUDE_CONFIG_DIR=$(mktemp -d) ./install-mac-linux.sh
#
#  不需要 root, 不需要 Node.js。改 JSON 用 python3 (perl 兜底, 但防护功能需 python3)。
# ============================================================================

set -u

VERSION="v1.2.2"
VAR_1H="ENABLE_PROMPT_CACHING_1H"
VAR_5M="FORCE_PROMPT_CACHING_5M"
MARKER="# claude-1h-cache-toolkit"
HOOK_NAME="cache-stability-guard.sh"
HOOK_CMD="bash ~/.claude/hooks/cache-stability-guard.sh"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# --- 配置路径 (尊重 CLAUDE_CONFIG_DIR) ---
if [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
    CONFIG_DIR="$CLAUDE_CONFIG_DIR"
else
    CONFIG_DIR="$HOME/.claude"
fi
SETTINGS="$CONFIG_DIR/settings.json"
HOOKS_DIR="$CONFIG_DIR/hooks"
HOOK_DEST="$HOOKS_DIR/$HOOK_NAME"
GLOBAL_CLAUDE_MD="$CONFIG_DIR/CLAUDE.md"
# marker: START 行带 variant 标识 (full | no-mcp); END 不变。两变体共用同一对 marker。
FREEZE_START_PREFIX="<!-- CACHE-STABILITY-GUARD START"   # 后接 ' variant=xxx -->'
FREEZE_END="<!-- CACHE-STABILITY-GUARD END -->"
freeze_start_line() { printf '%s variant=%s -->' "$FREEZE_START_PREFIX" "${1:-full}"; }

# 全量正文（与 example-CLAUDE-block.md / install-windows.ps1 逐字一致）
freeze_block_full() {
cat <<'FREEZE_EOF'
# 缓存稳定规则（A 类 prefix 失配防护 · 冻结区，勿中途改本文件）

> prefix 失配 = 缓存按全价重算（~10×），与 TTL 无关。以下规则冻结 prefix，降低任务中途的缓存重写。
> 渲染顺序 tools → system → messages；tools 在位置 0，动一下三层全废。
> 本文件本身是 system 前缀的一部分——一次写好、之后不再中途改。

## 冻结 MCP（最高优先级）
- 长会话**开局**一次性配好所有 MCP server，整段**绝不中途**启停 / 启用 / 禁用 / 切换任何 MCP。
- 任何「MCP 开关类」操作（启停服务、切换某个 MCP 的开关 skill）都会改变工具列表 → tools 前缀变 → 整缓存重建。要做就在两次会话之间做：先 /clear 或重启，再开局配好。
- （若装了本套件的提醒 hook，中途触发 MCP 开关类 skill / 首次 mcp__* 调用时会收到一条非阻断提醒。）

## 冻结 ENABLE_TOOL_SEARCH（若已开启）
- 保持当前状态，别为「省 token」中途开关它——开关它本身会改变 tools 装配方式。
- 说明：tool search 是把工具 schema **append 到 tools 尾部**（复用旧前缀做 read、只写增量），是 mid-session 工具变更的**解药**，不是病因。开着对缓存稳定有利。

## 冻结 prefix 内容
- 会话中途**不改** CLAUDE.md（本文件）/ 任何 memory 文件 / settings.json 的 env 块——它们都在 system 前部，改一字节后面全废。
- 要改：批量改完，再 /clear 开新会话让改动一次性进 prefix。
- **不中途 /model 切模型**：不同模型（Opus / Sonnet / Haiku）是分开的 cache prefix 池，切 = 整缓存 miss。一段任务锁一个模型到底。

## 限制单 turn fan-out
- 单个 turn 别堆 >15–20 个工具调用（tool_use/tool_result 对）。
- 原因：缓存断点只向前找 20 个 content block，单 turn 超了就够不着上一轮缓存 → 静默 miss。
- 多用子 agent / fork 复用父缓存，而非在主线程一轮内塞满工具调用，也别中途切模型路由。
FREEZE_EOF
}

# 按 variant 返回正文: full=全量; no-mcp=裁掉「## 冻结 MCP」那一节(到下一个 '## ' 标题前)
freeze_block_body() {
    local variant="${1:-full}"
    if [ "$variant" != "no-mcp" ]; then
        freeze_block_full
        return
    fi
    # awk: 遇到 '## 冻结 MCP' 开始跳过, 到下一个 '## ' 标题恢复; 末尾折叠多空行
    freeze_block_full | awk '
        /^##[ \t]*冻结 MCP/ { skip=1; next }
        skip && /^## / { skip=0 }
        !skip { print }
    ' | awk 'BEGIN{blank=0} /^$/{blank++; if(blank<=1)print; next} {blank=0; print}'
}

# --- 检测 JSON 工具 / detect JSON tool ---
JSON_TOOL=""
detect_json_tool() {
    if command -v python3 >/dev/null 2>&1; then
        JSON_TOOL="python3"
    elif command -v perl >/dev/null 2>&1; then
        JSON_TOOL="perl"
    else
        echo "[ERROR] 未找到 python3 或 perl, 无法安全编辑 JSON。" >&2
        echo "        Neither python3 nor perl found; cannot safely edit JSON." >&2
        echo "        macOS: 运行 xcode-select --install 安装 python3 后重试。" >&2
        exit 1
    fi
}

py_set() {
    python3 - "$1" "$2" "$3" <<'PYEOF'
import sys, json, os
path, key, value = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    with open(path, 'r', encoding='utf-8') as f:
        obj = json.load(f)
except FileNotFoundError:
    obj = {}
except json.JSONDecodeError as e:
    sys.stderr.write("INVALID_JSON: %s\n" % e); sys.exit(2)
if not isinstance(obj, dict):
    sys.stderr.write("NOT_OBJECT\n"); sys.exit(3)
env = obj.get('env')
if not isinstance(env, dict):
    env = {}; obj['env'] = env
env[key] = value
tmp = path + '.tmp'
with open(tmp, 'w', encoding='utf-8', newline='\n') as f:
    json.dump(obj, f, indent=2, ensure_ascii=False); f.write('\n')
os.replace(tmp, path)
PYEOF
}
py_del() {
    python3 - "$1" "$2" <<'PYEOF'
import sys, json, os
path, key = sys.argv[1], sys.argv[2]
try:
    with open(path, 'r', encoding='utf-8') as f:
        obj = json.load(f)
except FileNotFoundError:
    sys.exit(0)
except json.JSONDecodeError as e:
    sys.stderr.write("INVALID_JSON: %s\n" % e); sys.exit(2)
if isinstance(obj, dict) and isinstance(obj.get('env'), dict):
    obj['env'].pop(key, None)
tmp = path + '.tmp'
with open(tmp, 'w', encoding='utf-8', newline='\n') as f:
    json.dump(obj, f, indent=2, ensure_ascii=False); f.write('\n')
os.replace(tmp, path)
PYEOF
}
py_get() {
    python3 - "$1" "$2" <<'PYEOF' 2>/dev/null
import sys, json
path, key = sys.argv[1], sys.argv[2]
try:
    with open(path, 'r', encoding='utf-8') as f:
        obj = json.load(f)
    v = obj.get('env', {}).get(key)
    if v is not None: print(v)
except Exception:
    pass
PYEOF
}

# --- A 类防护: 在 hooks.PreToolUse 加/查/删 一个 command 含本 hook 的 Skill matcher ---
# py_hook_add: 幂等加; py_hook_del: 只删自己加的那项; py_hook_has: 返回 1/0
py_hook_add() {
    python3 - "$1" "$2" "$3" <<'PYEOF'
import sys, json, os
path, hook_name, cmd = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    with open(path, 'r', encoding='utf-8') as f:
        obj = json.load(f)
except FileNotFoundError:
    obj = {}
except json.JSONDecodeError as e:
    sys.stderr.write("INVALID_JSON: %s\n" % e); sys.exit(2)
if not isinstance(obj, dict):
    sys.stderr.write("NOT_OBJECT\n"); sys.exit(3)
hooks = obj.setdefault('hooks', {})
if not isinstance(hooks, dict):
    sys.stderr.write("HOOKS_NOT_OBJECT\n"); sys.exit(4)
pre = hooks.get('PreToolUse')
if not isinstance(pre, list):
    pre = []; hooks['PreToolUse'] = pre
# 已存在则不加 (幂等)
for e in pre:
    if isinstance(e, dict):
        for h in (e.get('hooks') or []):
            if isinstance(h, dict) and hook_name in str(h.get('command','')):
                sys.exit(0)
pre.append({"matcher": "Skill", "hooks": [{"type": "command", "command": cmd}]})
tmp = path + '.tmp'
with open(tmp, 'w', encoding='utf-8', newline='\n') as f:
    json.dump(obj, f, indent=2, ensure_ascii=False); f.write('\n')
os.replace(tmp, path)
PYEOF
}
py_hook_del() {
    python3 - "$1" "$2" <<'PYEOF'
import sys, json, os
path, hook_name = sys.argv[1], sys.argv[2]
try:
    with open(path, 'r', encoding='utf-8') as f:
        obj = json.load(f)
except FileNotFoundError:
    sys.exit(0)
except json.JSONDecodeError as e:
    sys.stderr.write("INVALID_JSON: %s\n" % e); sys.exit(2)
if isinstance(obj, dict) and isinstance(obj.get('hooks'), dict):
    pre = obj['hooks'].get('PreToolUse')
    if isinstance(pre, list):
        kept = []
        for e in pre:
            ours = False
            if isinstance(e, dict):
                for h in (e.get('hooks') or []):
                    if isinstance(h, dict) and hook_name in str(h.get('command','')):
                        ours = True
            if not ours:
                kept.append(e)
        obj['hooks']['PreToolUse'] = kept
tmp = path + '.tmp'
with open(tmp, 'w', encoding='utf-8', newline='\n') as f:
    json.dump(obj, f, indent=2, ensure_ascii=False); f.write('\n')
os.replace(tmp, path)
PYEOF
}
py_hook_has() {
    python3 - "$1" "$2" <<'PYEOF' 2>/dev/null
import sys, json
path, hook_name = sys.argv[1], sys.argv[2]
try:
    with open(path, 'r', encoding='utf-8') as f:
        obj = json.load(f)
    pre = obj.get('hooks', {}).get('PreToolUse', [])
    for e in pre:
        if isinstance(e, dict):
            for h in (e.get('hooks') or []):
                if isinstance(h, dict) and hook_name in str(h.get('command','')):
                    print("1"); sys.exit(0)
    print("0")
except Exception:
    print("0")
PYEOF
}

perl_set() {
    echo "[WARN] 未装 python3, 使用 perl 兜底 (较不稳)。强烈建议装 python3 后重跑。" >&2
    local path="$1" key="$2" val="$3" tmp
    tmp="${path}.tmp.$$"
    [ -s "$path" ] || echo '{}' > "$path"
    KEY="$key" VAL="$val" perl -0777 -pe '
        my $key=$ENV{KEY}; my $val=$ENV{VAL};
        if (/"env"\s*:\s*\{/s) {
            if (/"\Q$key\E"\s*:/s) { s/("\Q$key\E"\s*:\s*)"[^"]*"/$1"$val"/s; }
            else { s/("env"\s*:\s*\{)/$1\n    "$key": "$val",/s; }
        } else {
            s/\}\s*$/,\n  "env": {\n    "$key": "$val"\n  }\n}\n/s;
        }
    ' "$path" > "$tmp" && mv "$tmp" "$path" || { rm -f "$tmp"; echo "[ERROR] perl 编辑失败, 原文件未动。" >&2; exit 1; }
}
perl_del() {
    local path="$1" key="$2" tmp
    [ -f "$path" ] || return 0
    tmp="${path}.tmp.$$"
    KEY="$key" perl -0777 -pe '
        my $key=$ENV{KEY};
        s/\n?\s*"\Q$key\E"\s*:\s*"[^"]*"\s*,?//s;
        s/,(\s*\})/$1/s;
    ' "$path" > "$tmp" && mv "$tmp" "$path" || { rm -f "$tmp"; echo "[ERROR] perl 删除失败。" >&2; exit 1; }
}

validate_json() {
    [ -f "$SETTINGS" ] || return 0
    if [ ! -s "$SETTINGS" ]; then
        echo "[ERROR] $SETTINGS 存在但为空, 已中止。" >&2
        exit 1
    fi
    if [ "$JSON_TOOL" = "python3" ]; then
        if ! python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$SETTINGS" 2>/dev/null; then
            echo "[ERROR] $SETTINGS 不是合法 JSON, 已中止 (绝不覆盖)。" >&2
            exit 1
        fi
    fi
}

backup_settings() {
    [ -f "$SETTINGS" ] || return 0
    local bak="${SETTINGS}.bak.$(date +%Y%m%d_%H%M%S)"
    cp "$SETTINGS" "$bak"
    echo "[BAK] 已备份 / backed up -> $bak"
}

ensure_file() {
    mkdir -p "$CONFIG_DIR"
    [ -f "$SETTINGS" ] || { printf '{}' > "$SETTINGS"; echo "[NEW] 已创建 / created: $SETTINGS"; }
}

set_key()  { if [ "$JSON_TOOL" = "python3" ]; then py_set "$SETTINGS" "$1" "$2" || { echo "[ERROR] JSON 编辑失败 (可能坏 JSON), 已中止。" >&2; exit 1; }; else perl_set "$SETTINGS" "$1" "$2"; fi; }
del_key()  { if [ "$JSON_TOOL" = "python3" ]; then py_del "$SETTINGS" "$1" || { echo "[ERROR] JSON 删除失败, 已中止。" >&2; exit 1; }; else perl_del "$SETTINGS" "$1"; fi; }
get_key()  { if [ "$JSON_TOOL" = "python3" ]; then py_get "$SETTINGS" "$1"; fi; }

# --- shell rc 追加/清理 ---
rc_files() {
    for f in "$HOME/.zshrc" "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.profile"; do
        [ -f "$f" ] && echo "$f"
    done
}
append_rc() {
    local line="export $VAR_1H=\"1\""
    local touched=0
    while IFS= read -r rc; do
        [ -z "$rc" ] && continue
        if grep -q "$VAR_1H" "$rc" 2>/dev/null; then
            echo "[--] 已存在 / already in: $rc"
        else
            printf '\n%s\n%s\n' "$MARKER" "$line" >> "$rc"
            echo "[OK] 已追加 / appended to: $rc"
            touched=1
        fi
    done <<EOF
$(rc_files)
EOF
    if [ "$touched" = "0" ] && [ -z "$(rc_files)" ]; then
        printf '%s\n%s\n' "$MARKER" "export $VAR_1H=\"1\"" >> "$HOME/.profile"
        echo "[OK] 已创建并写入 / created: $HOME/.profile"
    fi
}
remove_rc() {
    local touched=0
    while IFS= read -r rc; do
        [ -z "$rc" ] && continue
        if grep -q "$VAR_1H" "$rc" 2>/dev/null; then
            local tmp="${rc}.tmp.$$"
            grep -v "$MARKER" "$rc" | grep -v "export $VAR_1H=" > "$tmp" && mv "$tmp" "$rc"
            echo "[OK] 已从 $rc 清除。"
            touched=1
        fi
    done <<EOF
$(rc_files)
EOF
    if [ "$touched" = "0" ]; then
        echo "[--] 没有在任何 shell rc 里找到本工具的内容, 无需处理。"
    fi
}

show_next_steps() {
    echo ""
    echo "下一步 / NEXT STEPS:"
    echo "  CLI:     source ~/.zshrc (或 ~/.bashrc), 或新开一个终端 (建议把开着的终端都关一遍)。"
    echo "           source your rc file, or open a NEW terminal."
    echo "  桌面版:  完全退出 Claude 桌面版再重开 (它不读 shell rc, 靠 settings.json)。"
    echo "  Desktop: Fully quit & reopen the app (reads settings.json, not shell rc)."
}
show_caveat() {
    echo ""
    echo "免责 / CAVEAT:"
    echo "  1h 只保证 Claude Code 发出 ttl:\"1h\"; 是否真按 1h 取决于上游 (官方/Bedrock/Vertex 遵守; 中转站自行确认)。"
    echo "  A 类防护解决「自致」prefix 失配; 中转站透传层改请求(B类) 本工具管不了。"
    echo "  1h only makes Claude SEND ttl:\"1h\". A-class hardening fixes self-caused invalidation;"
    echo "  relay-side (B-class) rewrites are out of scope."
}
show_rollback_tail() {
    echo ""
    echo "完成。source rc 或新开终端 / 重启桌面版 后生效。"
    echo "Done. Re-source your rc or open a new terminal / restart the app."
}

# ============================ 共用 / shared ============================
write_settings_keys() {
    detect_json_tool
    ensure_file
    validate_json
    set_key "$VAR_1H" "1"
    if [ -n "$(get_key "$VAR_5M")" ]; then
        del_key "$VAR_5M"
        echo "[INFO] 已从 settings.json 移除 $VAR_5M (它会压制 1h)。"
    fi
    echo "[OK] settings.json 已更新 / updated ($VAR_1H = 1)。"
}
remove_settings_keys() {
    detect_json_tool
    if [ -f "$SETTINGS" ]; then
        validate_json
        if [ -n "$(get_key "$VAR_1H")" ]; then
            del_key "$VAR_1H"
            echo "[OK] 已从 settings.json 删除 $VAR_1H。"
        else
            echo "[--] settings.json 里本就没有 $VAR_1H。"
        fi
    else
        echo "[--] settings.json 不存在。"
    fi
}

# --- A 类防护: 装/卸 ---
install_protect() {
    echo ""
    echo ">>> 安装 A 类防护 / Installing A-class protection ..."
    detect_json_tool
    if [ "$JSON_TOOL" != "python3" ]; then
        echo "[WARN] 防护功能需要 python3 来安全编辑 hooks 数组; 当前无 python3, 跳过。" >&2
        echo "       Protection needs python3 to edit the hooks array; skipping." >&2
        echo "       请手动: 复制 $HOOK_NAME 到 ~/.claude/hooks/, 并在 settings.json 的 hooks.PreToolUse 加 Skill matcher。" >&2
        return
    fi
    # 1) 复制 hook
    local src="$SCRIPT_DIR/$HOOK_NAME"
    if [ ! -f "$src" ]; then
        echo "[ERROR] 找不到 $HOOK_NAME (应与本脚本同目录)。请确认解压了全部文件。" >&2
        return
    fi
    mkdir -p "$HOOKS_DIR"
    cp "$src" "$HOOK_DEST"
    chmod +x "$HOOK_DEST" 2>/dev/null
    echo "[OK] hook 已复制 / copied -> $HOOK_DEST"
    # 2) 加 matcher (幂等)
    ensure_file
    validate_json
    if [ "$(py_hook_has "$SETTINGS" "$HOOK_NAME")" = "1" ]; then
        echo "[--] PreToolUse 已含本防护 matcher, 跳过 (幂等)。"
    else
        backup_settings
        py_hook_add "$SETTINGS" "$HOOK_NAME" "$HOOK_CMD" || { echo "[ERROR] 写 hooks 失败, 已中止。" >&2; exit 1; }
        echo "[OK] 已在 settings.json 的 hooks.PreToolUse 加入 Skill matcher。"
    fi
    # 写全局 CLAUDE.md 冻结块 (第2层防护, 全量版)
    install_freeze_block full
}
remove_protect() {
    echo ""
    echo ">>> 卸载 A 类防护 / Removing A-class protection ..."
    remove_guard_hook
    remove_freeze_block
}

# --- A 类防护(第2层): 全局 CLAUDE.md 冻结块 (支持 variant: full / no-mcp) ---
has_freeze_block() {
    [ -f "$GLOBAL_CLAUDE_MD" ] || return 1
    grep -qF "$FREEZE_START_PREFIX" "$GLOBAL_CLAUDE_MD" 2>/dev/null
}
# 返回当前已装变体: full / no-mcp / (空=未装)
get_freeze_variant() {
    [ -f "$GLOBAL_CLAUDE_MD" ] || return 0
    local v
    v=$(grep -o "$FREEZE_START_PREFIX variant=[A-Za-z-]*" "$GLOBAL_CLAUDE_MD" 2>/dev/null | head -1 | sed 's/.*variant=//')
    if [ -n "$v" ]; then printf '%s' "$v"; return 0; fi
    # 兼容旧版无 variant 的块
    if grep -qF "$FREEZE_START_PREFIX" "$GLOBAL_CLAUDE_MD" 2>/dev/null; then printf 'full'; fi
}
backup_claude_md() {
    [ -f "$GLOBAL_CLAUDE_MD" ] || return 0
    local bak="${GLOBAL_CLAUDE_MD}.bak.$(date +%Y%m%d_%H%M%S)"
    cp "$GLOBAL_CLAUDE_MD" "$bak"
    echo "[BAK] 已备份 / backed up -> $bak"
}
# 装冻结块(variant=full|no-mcp)。幂等: 目标块=现有块则跳过; 否则先删旧块再写, 保证至多一对 marker。
install_freeze_block() {
    local variant="${1:-full}"
    local startline; startline="$(freeze_start_line "$variant")"
    local target; target="$(printf '%s\n%s\n%s' "$startline" "$(freeze_block_body "$variant")" "$FREEZE_END")"

    # 内容比对: 已是目标态 → 跳过(不备份不写)
    if has_freeze_block; then
        local cur
        cur="$(awk -v s="$FREEZE_START_PREFIX" -v e="$FREEZE_END" '
            index($0,s){grab=1}
            grab{print}
            index($0,e){if(grab)exit}
        ' "$GLOBAL_CLAUDE_MD")"
        if [ "$cur" = "$target" ]; then
            echo "[--] 全局 CLAUDE.md 已是目标冻结块 (variant=$variant), 跳过 (幂等)。"
            return
        fi
        # 有旧块(任意变体)先删
        remove_freeze_block_silent
    fi

    mkdir -p "$CONFIG_DIR"
    if [ -f "$GLOBAL_CLAUDE_MD" ] && [ -s "$GLOBAL_CLAUDE_MD" ]; then
        printf '\n' >> "$GLOBAL_CLAUDE_MD"
    fi
    printf '%s\n' "$target" >> "$GLOBAL_CLAUDE_MD"
    echo "[OK] 已写入全局 CLAUDE.md 冻结块 (variant=$variant, 对所有项目生效) -> $GLOBAL_CLAUDE_MD"
}
# 删块核心(放宽匹配到 START 前缀, 命中带 variant= 的 START 行); 不打印, 不备份。供 install 复用。
_remove_freeze_core() {
    [ -f "$GLOBAL_CLAUDE_MD" ] || return 0
    if command -v python3 >/dev/null 2>&1; then
        START_PREFIX="$FREEZE_START_PREFIX" END="$FREEZE_END" python3 - "$GLOBAL_CLAUDE_MD" <<'PYEOF'
import sys, os, re
path = sys.argv[1]
sp = os.environ['START_PREFIX']; end = os.environ['END']
with open(path, 'r', encoding='utf-8') as f:
    s = f.read()
pat = r'\s*' + re.escape(sp) + r'[^>]*-->.*?' + re.escape(end) + r'\r?\n?'
s2 = re.sub(pat, '', s, flags=re.S)
tmp = path + '.tmp'
with open(tmp, 'w', encoding='utf-8', newline='\n') as f:
    f.write(s2)
os.replace(tmp, path)
PYEOF
    else
        # sed 兜底: 从含 START 前缀的行 到 END 行, 整段删
        local tmp="${GLOBAL_CLAUDE_MD}.tmp.$$"
        sed "/$(printf '%s' "$FREEZE_START_PREFIX" | sed 's/[][\/.*^$]/\\&/g')/,/$(printf '%s' "$FREEZE_END" | sed 's/[][\/.*^$]/\\&/g')/d" "$GLOBAL_CLAUDE_MD" > "$tmp" && mv "$tmp" "$GLOBAL_CLAUDE_MD"
    fi
}
remove_freeze_block_silent() { _remove_freeze_core; }
remove_freeze_block() {
    [ -f "$GLOBAL_CLAUDE_MD" ] || return 0
    if ! has_freeze_block; then
        echo "[--] 全局 CLAUDE.md 无冻结块, 无需删除。"
        return 0
    fi
    backup_claude_md
    _remove_freeze_core
    echo "[OK] 已从全局 CLAUDE.md 移除冻结块 (用户其它内容保留)。"
}
# 只移除提醒 hook(文件 + matcher), 不碰冻结块。供 protect-keep-mcp 复用。
remove_guard_hook() {
    detect_json_tool
    if [ "$JSON_TOOL" = "python3" ] && [ -f "$SETTINGS" ]; then
        if [ "$(py_hook_has "$SETTINGS" "$HOOK_NAME")" = "1" ]; then
            validate_json
            backup_settings
            py_hook_del "$SETTINGS" "$HOOK_NAME" || { echo "[ERROR] 移除 hooks 失败。" >&2; exit 1; }
            echo "[OK] 已从 PreToolUse 移除本防护 matcher (其它 hook 保留)。"
        else
            echo "[--] PreToolUse 里没有本防护 matcher。"
        fi
    fi
    if [ -f "$HOOK_DEST" ]; then
        rm -f "$HOOK_DEST"
        echo "[OK] 已删除 hook 文件 / removed: $HOOK_DEST"
    else
        echo "[--] hook 文件不存在, 无需删除。"
    fi
}

# ============================ 动作 / ACTIONS ============================

do_install() {
    echo ""
    echo ">>> 一键全套: 1h 缓存 + A 类防护 / All-in-one: 1h cache + A-class protection ..."
    backup_settings
    write_settings_keys
    append_rc
    install_protect
    show_next_steps
    show_caveat
}
do_install_1h() {
    echo ""
    echo ">>> 只开 1h 缓存 (两层) / 1h cache only (both layers) ..."
    backup_settings
    write_settings_keys
    append_rc
    show_next_steps
    show_caveat
}
do_protect() {
    install_protect
    show_next_steps
}
# 进阶: MCP 不冻结。写 no-mcp 冻结块 + 卸掉提醒 hook(若有) + 不开 1h。
do_protect_keep_mcp() {
    echo ""
    echo ">>> 进阶: 装防护但不冻结 MCP / Protect WITHOUT freezing MCP ..."
    install_freeze_block no-mcp
    echo "[i] MCP 不冻结: 卸掉提醒 hook(若有), 冻结块也不含 MCP 章节。"
    echo "    No MCP freeze: removing the reminder hook (if any); the block omits the MCP section."
    remove_guard_hook
    show_next_steps
}
do_install_settings() {
    echo ""
    echo ">>> 仅写 settings.json 的 1h / settings.json 1h only ..."
    backup_settings
    write_settings_keys
    echo "[--] 跳过 shell rc 与防护 (本次只改 settings.json 的 1h)。"
    show_next_steps
    show_caveat
}
do_install_env() {
    echo ""
    echo ">>> 仅追加 shell rc 的 1h / shell rc 1h only ..."
    echo "[--] 跳过 settings.json 与防护 (本次只改 shell rc 的 1h)。"
    append_rc
    show_next_steps
    show_caveat
}

do_rollback() {
    echo ""
    echo ">>> 全撤: 1h + 防护 / Rolling back everything ..."
    if [ -f "$SETTINGS" ]; then backup_settings; fi
    remove_settings_keys
    remove_rc
    remove_protect
    show_rollback_tail
}
do_rollback_1h() {
    echo ""
    echo ">>> 只回滚 1h (两层) / Rolling back 1h (both layers) ..."
    if [ -f "$SETTINGS" ]; then backup_settings; fi
    remove_settings_keys
    remove_rc
    echo "[--] 防护保留 (本次只回滚 1h)。"
    show_rollback_tail
}
do_unprotect() {
    remove_protect
    show_rollback_tail
}
do_rollback_settings() {
    echo ""
    echo ">>> 回滚 settings.json 的 1h / Rolling back settings.json 1h ..."
    if [ -f "$SETTINGS" ]; then backup_settings; fi
    remove_settings_keys
    echo "[--] shell rc 与防护保留 (本次只回滚 settings.json 的 1h)。"
    show_rollback_tail
}
do_rollback_env() {
    echo ""
    echo ">>> 回滚 shell rc 的 1h / Rolling back shell rc 1h ..."
    echo "[--] settings.json 与防护保留 (本次只回滚 shell rc 的 1h)。"
    remove_rc
    show_rollback_tail
}

do_status() {
    detect_json_tool
    echo ""
    echo "--- settings.json ($SETTINGS) ---"
    local s1 s5
    if [ -f "$SETTINGS" ]; then
        s1="$(get_key "$VAR_1H")"; s5="$(get_key "$VAR_5M")"
        echo "  $VAR_1H = ${s1:-(未设/not set)}"
        echo "  $VAR_5M  = ${s5:-(未设/not set)}"
    else
        echo "  (文件不存在 / file does not exist)"
        s1=""; s5=""
    fi
    echo ""
    echo "--- shell rc 是否含本工具 marker ---"
    local rc_hit=0
    while IFS= read -r rc; do
        [ -z "$rc" ] && continue
        if grep -q "$MARKER" "$rc" 2>/dev/null; then
            echo "  [Y] $rc"; rc_hit=1
        fi
    done <<EOF
$(rc_files)
EOF
    [ "$rc_hit" = "0" ] && echo "  (没找到 / not found in any rc)"

    echo ""
    echo "--- A 类防护 / A-class protection ---"
    local hookfile=0 guard=0
    [ -f "$HOOK_DEST" ] && hookfile=1
    if [ "$JSON_TOOL" = "python3" ] && [ -f "$SETTINGS" ]; then
        [ "$(py_hook_has "$SETTINGS" "$HOOK_NAME")" = "1" ] && guard=1
    fi
    local fvar; fvar="$(get_freeze_variant)"
    local freeze=0; [ -n "$fvar" ] && freeze=1
    local fdesc
    case "$fvar" in
        full)   fdesc="已写入(全量,含冻结 MCP) / present (full)" ;;
        no-mcp) fdesc="已写入(进阶:MCP 不冻结) / present (no-mcp)" ;;
        *)      fdesc="(未写入/not present)" ;;
    esac
    echo "  hook 文件 / file:      $([ "$hookfile" = 1 ] && echo "存在 / present ($HOOK_DEST)" || echo "(未安装/not installed)")"
    echo "  PreToolUse matcher:   $([ "$guard" = 1 ] && echo "已接入 / wired" || echo "(未接入/not wired)")"
    echo "  全局 CLAUDE.md 冻结块: $fdesc"

    echo ""
    local s1_on=0
    [ "${s1:-}" = "1" ] && s1_on=1
    if [ "$s1_on" = "1" ]; then
        echo "判定(1h) / VERDICT(1h): settings.json 已启用 / ACTIVE。"
    elif [ "$rc_hit" = "1" ]; then
        echo "判定(1h) / VERDICT(1h): 仅 shell rc / PARTIAL (终端 1h; 桌面版仍 5min, 建议补 settings.json)。"
    else
        echo "判定(1h) / VERDICT(1h): 未启用 / NOT enabled。TTL 仍是默认 5 分钟。"
    fi
    if [ "$fvar" = "no-mcp" ]; then
        echo "判定(防护) / VERDICT(protect): 已启用(进阶:MCP 不冻结) / ACTIVE (no-mcp)。"
        echo "    按设计不装提醒 hook、冻结块不含 MCP 章节; 其余防护(tool_search/prefix/fan-out)生效。"
    elif [ "$hookfile" = 1 ] && [ "$guard" = 1 ]; then
        echo "判定(防护) / VERDICT(protect): 已启用 / ACTIVE。中途切 MCP / 首次 mcp__ 会收到非阻断提醒。"
    elif [ "$hookfile" = 1 ] || [ "$guard" = 1 ] || [ "$freeze" = 1 ]; then
        echo "判定(防护) / VERDICT(protect): 不完整 / PARTIAL (文件/matcher/冻结块 缺一)。重跑 install 或 protect 修复。"
    else
        echo "判定(防护) / VERDICT(protect): 未启用 / NOT enabled。运行 Install ALL 或 Protect only。"
    fi
    if [ -n "${s5:-}" ]; then
        echo ""
        echo "注意 / NOTE: $VAR_5M 已设, 会强制回退到 5 分钟! 用 Customized Rollback -> Force-5m 关闭。"
    fi
}

do_toggle5m() {
    echo ""
    detect_json_tool
    ensure_file
    local cur; cur="$(get_key "$VAR_5M")"
    if [ "$cur" = "1" ]; then
        validate_json; backup_settings
        del_key "$VAR_5M"
        echo "[OFF] $VAR_5M 已关闭, 恢复 1h (若已安装)。"
    else
        validate_json; backup_settings
        set_key "$VAR_5M" "1"
        echo "[ON] $VAR_5M 已开启 = 强制 5 分钟 (覆盖 1h, 仅对比测试用)。再点一次关闭。"
    fi
    echo "重开终端 / 重启桌面版 后生效。"
}

# 非交互模式 / Non-interactive (AI agent) dispatch
if [ $# -gt 0 ]; then
    case "$1" in
        install)            do_install            ;;
        install-1h)         do_install_1h         ;;
        protect)            do_protect            ;;
        protect-keep-mcp)   do_protect_keep_mcp   ;;
        install-settings)   do_install_settings   ;;
        install-env)        do_install_env        ;;
        status)             do_status             ;;
        rollback)           do_rollback           ;;
        rollback-1h)        do_rollback_1h        ;;
        unprotect)          do_unprotect          ;;
        rollback-settings)  do_rollback_settings  ;;
        rollback-env)       do_rollback_env       ;;
        force5m)            do_toggle5m           ;;
        *) echo "[ERROR] 未知动作 / Unknown action: $1" >&2
           echo "Usage: $0 [install|install-1h|protect|protect-keep-mcp|install-settings|install-env|status|rollback|rollback-1h|unprotect|rollback-settings|rollback-env|force5m]" >&2
           exit 1 ;;
    esac
    exit 0
fi

# ============================ 菜单 / MENU ============================
menu() {
    echo ""
    echo "=================================================="
    echo " Claude Code Cache Toolkit  $VERSION"
    echo " 一键 1h 缓存 + 防 cache 脱靶 / 1h cache + anti-invalidation"
    echo "=================================================="
    echo " 配置文件 / config: $SETTINGS"
    echo ""
    echo "  1) Install ALL                   1h 缓存 + A 类防护 (推荐)"
    echo "     -> 一键搞定: 开 1 小时缓存, 并防止缓存被中途重写"
    echo "     -> One-click: 1h cache + protect it from mid-session invalidation."
    echo ""
    echo "  2) Rollback ALL                  全撤 (回到默认 5 分钟, 卸防护)"
    echo "     -> 一键还原所有改动"
    echo "     -> One-click revert of everything."
    echo ""
    echo "  3) Status                        查看当前状态 (1h + 防护)"
    echo "     -> 看 1h 和防护各自启用了没"
    echo "     -> Check whether 1h and protection are each active."
    echo ""
    echo "  4) Customized Install >          自定义安装 (进二级菜单)"
    echo "     -> 只开 1h / 只装防护 / 只改某一层"
    echo "     -> Pick one: 1h only / protect only / one layer only."
    echo ""
    echo "  5) Customized Rollback >         自定义回滚 (进二级菜单)"
    echo "     -> 只回 1h / 只卸防护 / 只撤某一层 / Force-5m"
    echo "     -> Pick one: 1h / protect / one layer / Force-5m."
    echo ""
    echo "  q) Quit                          退出"
    echo ""
}

custom_install_menu() {
    echo ""
    echo "----- Customized Install / 自定义安装 -----"
    echo "  a) 1h only                  只开 1 小时缓存 (两层)"
    echo "  b) Protect only             只装全部 A 类防护 (hook + 全量冻结块)"
    echo "  c) settings.json 1h only    只写 settings.json 的 1h"
    echo "  d) shell rc 1h only         只追加 shell rc 的 1h"
    echo "  e) Protect (no MCP freeze)  装防护但不冻结 MCP (不装 hook, 冻结块去 MCP 节)"
    echo "  x) Back                     返回上级"
    echo ""
}
custom_rollback_menu() {
    echo ""
    echo "----- Customized Rollback / 自定义回滚 -----"
    echo "  a) Rollback 1h only         只回滚 1h (两层)"
    echo "  b) Unprotect only           只卸 A 类防护"
    echo "  c) Rollback settings 1h     只回滚 settings.json 的 1h"
    echo "  d) Rollback shell rc 1h     只回滚 shell rc 的 1h"
    echo "  e) Force-5m (toggle)        开关强制 5 分钟 (对比测试)"
    echo "  x) Back                     返回上级"
    echo ""
}

norm() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]'; }

while true; do
    menu
    printf "请选择 / Choose: "
    read -r choice || break
    case "$(norm "$choice")" in
        1) do_install ;;
        2) do_rollback ;;
        3) do_status ;;
        4)
            while true; do
                clear 2>/dev/null
                custom_install_menu
                printf "请选择 / Choose: "
                read -r c2 || break
                case "$(norm "$c2")" in
                    a) do_install_1h ;;
                    b) do_protect ;;
                    c) do_install_settings ;;
                    d) do_install_env ;;
                    e) do_protect_keep_mcp ;;
                    x) break ;;
                    *) echo "无效选择 / invalid: $c2" ;;
                esac
            done
            ;;
        5)
            while true; do
                clear 2>/dev/null
                custom_rollback_menu
                printf "请选择 / Choose: "
                read -r c2 || break
                case "$(norm "$c2")" in
                    a) do_rollback_1h ;;
                    b) do_unprotect ;;
                    c) do_rollback_settings ;;
                    d) do_rollback_env ;;
                    e) do_toggle5m ;;
                    x) break ;;
                    *) echo "无效选择 / invalid: $c2" ;;
                esac
            done
            ;;
        q) echo "再见 / Bye."; break ;;
        *) echo "无效选择 / invalid choice: $choice" ;;
    esac
done
