#!/usr/bin/env bash
# ============================================================================
#  Claude Code 1h Prompt Cache Toolkit  -  macOS / Linux installer
#  v1.0.0
#
#  让 Claude Code 把 prompt 缓存 TTL 从默认 5 分钟改成 1 小时。
#  Enable 1-hour prompt cache TTL for Claude Code (default is 5 minutes).
#
#  机制 / Mechanism:
#    1) 在 ~/.claude/settings.json 的 env 块写 ENABLE_PROMPT_CACHING_1H=1
#       (Claude Code 启动时把它合并进 process.env, CLI 和桌面版都生效)
#    2) 同时往 shell rc 追加 export 做兜底 (仅覆盖终端启动的进程)
#
#  用法 / Usage:
#    chmod +x install-mac-linux.sh
#    ./install-mac-linux.sh
#    非交互 / non-interactive (for AI agents):
#      ./install-mac-linux.sh install      (or: status | rollback | force5m)
#    测试 / testing:  CLAUDE_CONFIG_DIR=$(mktemp -d) ./install-mac-linux.sh
#
#  不需要 root, 不需要 Node.js。改 JSON 用 python3 (perl 兜底)。
#  No root, no Node.js. Edits JSON with python3 (perl fallback).
# ============================================================================

set -u

VERSION="v1.0.0"
VAR_1H="ENABLE_PROMPT_CACHING_1H"
VAR_5M="FORCE_PROMPT_CACHING_5M"
MARKER="# claude-1h-cache-toolkit"

# --- 配置路径 (尊重 CLAUDE_CONFIG_DIR) ---
if [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
    CONFIG_DIR="$CLAUDE_CONFIG_DIR"
else
    CONFIG_DIR="$HOME/.claude"
fi
SETTINGS="$CONFIG_DIR/settings.json"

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

# --- 用 python3 设置/删除 env 键 (原子写, 坏 JSON 中止) ---
py_set() {  # path key value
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
py_del() {  # path key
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
py_get() {  # path key  -> prints value or nothing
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

# --- perl 兜底 (受限, 会警告) / perl fallback (limited, warns) ---
perl_set() {  # path key value
    echo "[WARN] 未装 python3, 使用 perl 兜底 (较不稳)。强烈建议装 python3 后重跑。" >&2
    echo "       python3 not found; using perl fallback. Install python3 and re-run." >&2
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
perl_del() {  # path key
    local path="$1" key="$2" tmp
    [ -f "$path" ] || return 0
    tmp="${path}.tmp.$$"
    KEY="$key" perl -0777 -pe '
        my $key=$ENV{KEY};
        s/\n?\s*"\Q$key\E"\s*:\s*"[^"]*"\s*,?//s;
        s/,(\s*\})/$1/s;
    ' "$path" > "$tmp" && mv "$tmp" "$path" || { rm -f "$tmp"; echo "[ERROR] perl 删除失败。" >&2; exit 1; }
}

# --- 校验 JSON / validate ---
validate_json() {  # path  -> exit 1 if invalid
    [ -f "$SETTINGS" ] || return 0
    if [ ! -s "$SETTINGS" ]; then
        echo "[ERROR] $SETTINGS 存在但为空, 已中止。" >&2
        echo "        File exists but is empty. Aborting." >&2
        exit 1
    fi
    if [ "$JSON_TOOL" = "python3" ]; then
        if ! python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$SETTINGS" 2>/dev/null; then
            echo "[ERROR] $SETTINGS 不是合法 JSON, 已中止 (绝不覆盖)。" >&2
            echo "        Not valid JSON. Aborting (never overwrites a corrupt file)." >&2
            exit 1
        fi
    fi
}

# --- 备份 / backup ---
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

# --- shell rc 追加/清理 / append/remove export in shell rc ---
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
        # 一个 rc 都没有: 创建 ~/.profile
        printf '%s\n%s\n' "$MARKER" "export $VAR_1H=\"1\"" >> "$HOME/.profile"
        echo "[OK] 已创建并写入 / created: $HOME/.profile"
    fi
}
remove_rc() {
    while IFS= read -r rc; do
        [ -z "$rc" ] && continue
        if grep -q "$VAR_1H" "$rc" 2>/dev/null; then
            # 删 marker 行 + 紧随的 export 行
            local tmp="${rc}.tmp.$$"
            grep -v "$MARKER" "$rc" | grep -v "export $VAR_1H=" > "$tmp" && mv "$tmp" "$rc"
            echo "[OK] 已从 $rc 清除。"
        fi
    done <<EOF
$(rc_files)
EOF
}

show_next_steps() {
    echo ""
    echo "下一步 / NEXT STEPS:"
    echo "  CLI:     source ~/.zshrc (或 ~/.bashrc), 或新开一个终端。"
    echo "           source your rc file, or open a NEW terminal."
    echo "  桌面版:  完全退出 Claude 桌面版再重开 (它不读 shell rc, 靠 settings.json)。"
    echo "  Desktop: Fully quit & reopen the app (it reads settings.json, not shell rc)."
}
show_caveat() {
    echo ""
    echo "免责 / CAVEAT:"
    echo "  本工具只保证 Claude Code 发出 ttl:\"1h\"。是否真按 1h 缓存/计费取决于上游:"
    echo "  官方 API / Bedrock / Vertex 遵守; 第三方中转站需自行确认是否接受 ttl 字段。"
    echo "  This only makes Claude Code SEND ttl:\"1h\"; whether it's honored depends on"
    echo "  your upstream (official API yes; third-party relays: check their docs)."
}

# ============================ 动作 / ACTIONS ============================

do_install() {
    echo ""
    echo ">>> 开启 1 小时缓存 / Enabling 1-hour cache ..."
    detect_json_tool
    ensure_file
    validate_json
    backup_settings
    set_key "$VAR_1H" "1"
    # 移除会压制 1h 的 5m 项
    if [ -n "$(get_key "$VAR_5M")" ]; then
        del_key "$VAR_5M"
        echo "[INFO] 已从 settings.json 移除 $VAR_5M (它会压制 1h)。"
    fi
    echo "[OK] settings.json 已更新 / updated."
    append_rc
    show_next_steps
    show_caveat
}

do_rollback() {
    echo ""
    echo ">>> 回滚 / Rolling back ..."
    detect_json_tool
    if [ -f "$SETTINGS" ]; then
        validate_json
        if [ -n "$(get_key "$VAR_1H")" ]; then
            backup_settings
            del_key "$VAR_1H"
            echo "[OK] 已从 settings.json 删除 $VAR_1H。"
        else
            echo "[--] settings.json 里本就没有 $VAR_1H。"
        fi
    else
        echo "[--] settings.json 不存在。"
    fi
    remove_rc
    echo ""
    echo "回滚完成。source rc 或新开终端 / 重启桌面版 后生效。"
    echo "Rollback done. Re-source your rc or open a new terminal / restart the app."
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
    fi
    echo ""
    echo "--- 当前 shell 环境 / current shell env ---"
    echo "  $VAR_1H = ${ENABLE_PROMPT_CACHING_1H:-(未设/not set)}"
    echo "  $VAR_5M  = ${FORCE_PROMPT_CACHING_5M:-(未设/not set)}"
    echo "  (注: 这只反映当前终端; 桌面版以 settings.json 为准)"
    echo ""
    if [ "${s1:-}" = "1" ]; then
        echo "判定 / VERDICT: settings.json 已启用 1h / 1h enabled in settings.json (ACTIVE)。"
    else
        echo "判定 / VERDICT: settings.json 未启用 1h / NOT enabled。"
    fi
    if [ -n "${s5:-}" ]; then
        echo "注意 / NOTE: $VAR_5M 已设, 会强制回退 5 分钟! 用菜单 4 关闭。"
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
# 传了参数就直接执行对应动作后退出, 不进菜单 (供 AGENTS.md / 自动化调用)
# 用法 / usage: ./install-mac-linux.sh [install|status|rollback|force5m]
if [ $# -gt 0 ]; then
    case "$1" in
        install)  do_install  ;;
        status)   do_status   ;;
        rollback) do_rollback ;;
        force5m)  do_toggle5m ;;
        *) echo "[ERROR] 未知动作 / Unknown action: $1" >&2
           echo "Usage: $0 [install|status|rollback|force5m]" >&2
           exit 1 ;;
    esac
    exit 0
fi

# ============================ 菜单 / MENU ============================
menu() {
    echo ""
    echo "=================================================="
    echo " Claude Code 1h Prompt Cache Toolkit  $VERSION"
    echo "=================================================="
    echo " 配置文件 / config: $SETTINGS"
    echo ""
    echo "  1) Install   开启 1h 缓存 / enable 1-hour caching"
    echo "  2) Status    查看状态 / show current state"
    echo "  3) Rollback  撤销 / remove the 1h setting"
    echo "  4) Force-5m  开关强制5分钟 / toggle FORCE_PROMPT_CACHING_5M"
    echo "  q) Quit      退出"
    echo ""
}

while true; do
    menu
    printf "请选择 / Choose: "
    read -r choice || break
    case "$(printf '%s' "$choice" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')" in
        1) do_install ;;
        2) do_status ;;
        3) do_rollback ;;
        4) do_toggle5m ;;
        q) echo "再见 / Bye."; break ;;
        *) echo "无效选择 / invalid choice: $choice" ;;
    esac
done
