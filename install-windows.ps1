<#
================================================================================
 Claude Code 1h Prompt Cache Toolkit  -  Windows installer (PowerShell 5.1+)
 v1.2.2

 一键开启 1 小时 prompt 缓存 + 保护缓存不脱靶 (A 类 prefix 失配防护)。
 One-click: enable 1-hour prompt caching AND protect the cache from being
 silently invalidated mid-session (A-class prefix-invalidation hardening).

 机制 / Mechanism:
   [1h 缓存 / 1h cache]
     1) 在 ~/.claude/settings.json 的 env 块写 ENABLE_PROMPT_CACHING_1H=1
        (Claude Code 启动时把它合并进 process.env, CLI 和桌面版都生效)
     2) 同时设一个用户级环境变量做兜底 (覆盖 shell 启动的进程)
   [A 类防护 / A-class protect]
     3) 复制 cache-stability-guard.sh 到 ~/.claude/hooks/
     4) 在 ~/.claude/settings.json 的 hooks.PreToolUse 加一个 Skill matcher
        (非阻断提醒: 中途切 MCP / 首次 mcp__ 会改工具列表 = 整缓存重建)

   缓存被中途重写 = prefix 失配, 与 TTL 无关。先做 A 类止血, 再用 1h 延长存活。
   Cache rebuilt mid-session = prefix invalidation, independent of TTL. Stop the
   bleeding with A-class hardening first, then extend lifetime with 1h.

 用法 / Usage:
   双击 install-windows.bat            (推荐 / recommended)
   或 / or:  powershell -ExecutionPolicy Bypass -File install-windows.ps1
   非交互 / non-interactive (for AI agents):
     powershell -NoProfile -ExecutionPolicy Bypass -File install-windows.ps1 -Action install
     (Action 可选 / one of:
        install              1h + 防护 全套 / 1h + protect (recommended)
        install-1h           只开 1h 两层 / 1h only (both layers)
        protect              只装全部 A 类防护 / A-class protect only
        protect-keep-mcp     进阶: 装防护但不冻结 MCP (不装 hook, 冻结块去 MCP 节)
        install-settings     只写 settings.json 的 1h
        install-env          只写用户环境变量的 1h
        status
        rollback             全撤 (1h + 防护) / roll back everything
        rollback-1h          只回滚 1h 两层
        unprotect            只卸 A 类防护
        rollback-settings    只回滚 settings.json 的 1h
        rollback-env         只回滚用户环境变量的 1h
        force5m              开关强制 5 分钟 (对比测试用) / toggle force-5m
     )
   测试 / testing:  ... install-windows.ps1 -DryRun   (只打印, 不写盘)

 不需要管理员权限, 不需要 Node.js。
 注意: A 类防护的 hook 在 Windows 上需要 bash (Git Bash) 才会触发。
 No admin rights, no Node.js required. The protect hook needs bash (Git Bash) on Windows to fire.
================================================================================
#>

param(
    [switch]$DryRun,
    [ValidateSet("install","install-1h","protect","protect-keep-mcp","install-settings","install-env","status","rollback","rollback-1h","unprotect","rollback-settings","rollback-env","force5m","")]
    [string]$Action = ""
)

$VERSION   = "v1.2.2"
$VAR_1H    = "ENABLE_PROMPT_CACHING_1H"
$VAR_5M    = "FORCE_PROMPT_CACHING_5M"
$HOOK_NAME = "cache-stability-guard.sh"
$HOOK_CMD  = "bash ~/.claude/hooks/cache-stability-guard.sh"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# --- 配置路径 (尊重 CLAUDE_CONFIG_DIR) / Config path (honors CLAUDE_CONFIG_DIR) ---
function Get-ConfigDir {
    if ($env:CLAUDE_CONFIG_DIR) { return $env:CLAUDE_CONFIG_DIR }
    return (Join-Path $env:USERPROFILE ".claude")
}
$ConfigDir      = Get-ConfigDir
$SettingsPath   = Join-Path $ConfigDir "settings.json"
$HooksDir       = Join-Path $ConfigDir "hooks"
$HookDest       = Join-Path $HooksDir $HOOK_NAME
$GlobalClaudeMd  = Join-Path $ConfigDir "CLAUDE.md"
# marker: START 行带 variant 标识 (full | no-mcp); END 不变。两变体共用同一对 marker。
$FREEZE_START_PREFIX = "<!-- CACHE-STABILITY-GUARD START"   # 后接 ' variant=xxx -->'
$FREEZE_END          = "<!-- CACHE-STABILITY-GUARD END -->"
function Get-FreezeStart { param([string]$Variant="full"); return "$FREEZE_START_PREFIX variant=$Variant -->" }

# 缓存稳定冻结块「全量」正文（与 example-CLAUDE-block.md / install-mac-linux.sh 逐字一致）
$FreezeBlockBodyFull = @'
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
'@

# 按 variant 返回正文: full=全量; no-mcp=裁掉「## 冻结 MCP」那一节(到下一个 '## ' 标题前)
function Get-FreezeBlockBody {
    param([string]$Variant = "full")
    if ($Variant -ne "no-mcp") { return $FreezeBlockBodyFull }
    # 用换行拆, 跳过从 '## 冻结 MCP' 到下一个 '## ' 之间的所有行
    $lines = $FreezeBlockBodyFull -split "`n"
    $out = New-Object System.Collections.Generic.List[string]
    $skip = $false
    foreach ($ln in $lines) {
        if ($ln -match '^##\s*冻结 MCP') { $skip = $true; continue }
        if ($skip -and $ln -match '^##\s') { $skip = $false }   # 到下一节, 停止跳过
        if (-not $skip) { $out.Add($ln) }
    }
    # 收尾: 去掉因裁剪可能产生的连续多空行 → 折叠成单空行, 并 trim 末尾
    ($out -join "`n") -replace "(`n){3,}", "`n`n"
}

# --- UTF-8 无 BOM 写盘 / Write UTF-8 without BOM ---
function Write-JsonFile {
    param([string]$Path, [string]$Content)
    if ($DryRun) {
        Write-Host "[DRY-RUN] 将写入 / would write: $Path" -ForegroundColor Magenta
        return
    }
    $enc = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

# --- 读取并解析 settings.json; 坏 JSON 则中止 / Read+parse; abort on bad JSON ---
function Read-Settings {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return $null }
    $raw = Get-Content -Raw -Encoding UTF8 -Path $Path
    if ([string]::IsNullOrWhiteSpace($raw)) {
        Write-Host "[ERROR] $Path 存在但为空/全空白。已中止以免破坏。" -ForegroundColor Red
        Write-Host "        File exists but is empty/whitespace. Aborting to avoid damage." -ForegroundColor Red
        Write-Host "        请手动删除或修复该文件后重试。" -ForegroundColor Yellow
        exit 1
    }
    try {
        return ($raw | ConvertFrom-Json)
    } catch {
        Write-Host "[ERROR] $Path 不是合法 JSON, 已中止 (绝不覆盖)。" -ForegroundColor Red
        Write-Host "        Not valid JSON. Aborting (never overwrites a corrupt file)." -ForegroundColor Red
        Write-Host "        细节 / detail: $_" -ForegroundColor DarkGray
        exit 1
    }
}

# --- 备份 / Backup ---
function Backup-Settings {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return }
    $ts  = Get-Date -Format "yyyyMMdd_HHmmss"
    $bak = "$Path.bak.$ts"
    if ($DryRun) {
        Write-Host "[DRY-RUN] 将备份 / would back up -> $bak" -ForegroundColor Magenta
        return
    }
    Copy-Item -Path $Path -Destination $bak -Force
    Write-Host "[BAK] 已备份 / backed up -> $bak" -ForegroundColor DarkGray
}

# --- 工具: env 子对象存在性与读写 ---
function Has-Prop {
    param($Obj, [string]$Name)
    if ($null -eq $Obj) { return $false }
    return [bool]($Obj.PSObject.Properties.Name -contains $Name)
}
function Ensure-EnvBlock {
    param($Obj)
    if (-not (Has-Prop $Obj "env")) {
        Add-Member -InputObject $Obj -MemberType NoteProperty -Name "env" -Value ([PSCustomObject]@{})
    }
    return $Obj.env
}

# --- 确保 settings.json 与目录存在 ---
function Ensure-SettingsObject {
    if (-not (Test-Path $ConfigDir)) {
        if ($DryRun) { Write-Host "[DRY-RUN] 将创建目录 / would create dir: $ConfigDir" -ForegroundColor Magenta }
        else {
            New-Item -ItemType Directory -Path $ConfigDir -Force | Out-Null
            Write-Host "[NEW] 已创建目录 / created dir: $ConfigDir" -ForegroundColor DarkGray
        }
    }
    if (-not (Test-Path $SettingsPath)) {
        Write-JsonFile -Path $SettingsPath -Content "{}"
        Write-Host "[NEW] 已创建 / created: $SettingsPath" -ForegroundColor DarkGray
        if ($DryRun) { return ([PSCustomObject]@{}) }
    }
    $obj = Read-Settings $SettingsPath
    if ($null -eq $obj) { $obj = [PSCustomObject]@{} }
    return $obj
}

# --- 设/删 用户环境变量 ---
function Set-UserEnv {
    param([string]$Name, $Value)
    if ($DryRun) {
        if ($null -eq $Value) { Write-Host "[DRY-RUN] 将删除用户环境变量 / would remove User env: $Name" -ForegroundColor Magenta }
        else { Write-Host "[DRY-RUN] 将设用户环境变量 / would set User env: $Name=$Value" -ForegroundColor Magenta }
        return
    }
    [Environment]::SetEnvironmentVariable($Name, $Value, "User")
}
function Get-UserEnv {
    param([string]$Name)
    return [Environment]::GetEnvironmentVariable($Name, "User")
}

# ============================ 原子操作 / ATOMIC HELPERS ============================

# 写 1h 到 settings.json; 顺便清掉它 env 块里的 5m 压制项 (备份在外面做)
function Write-SettingsKeys {
    $obj = Ensure-SettingsObject
    $env = Ensure-EnvBlock $obj
    Add-Member -InputObject $env -MemberType NoteProperty -Name $VAR_1H -Value "1" -Force
    if (Has-Prop $env $VAR_5M) {
        $env.PSObject.Properties.Remove($VAR_5M)
        Write-Host "[INFO] 已从 settings.json 移除 $VAR_5M (它会压制 1h)。" -ForegroundColor DarkYellow
    }
    $json = $obj | ConvertTo-Json -Depth 10
    Write-JsonFile -Path $SettingsPath -Content $json
    Write-Host "[OK] settings.json 已更新 / updated ($VAR_1H = 1)。" -ForegroundColor Green
}

# 删 settings.json 里的 1h
function Remove-SettingsKeys {
    if (-not (Test-Path $SettingsPath)) {
        Write-Host "[--] settings.json 不存在, 无需处理。" -ForegroundColor DarkGray
        return $false
    }
    $obj = Read-Settings $SettingsPath
    if (-not (Has-Prop $obj "env")) {
        Write-Host "[--] settings.json 无 env 块, 无需处理。" -ForegroundColor DarkGray
        return $false
    }
    if (Has-Prop $obj.env $VAR_1H) {
        $obj.env.PSObject.Properties.Remove($VAR_1H)
        $json = $obj | ConvertTo-Json -Depth 10
        Write-JsonFile -Path $SettingsPath -Content $json
        Write-Host "[OK] 已从 settings.json 删除 $VAR_1H。" -ForegroundColor Green
        return $true
    } else {
        Write-Host "[--] settings.json 里本就没有 $VAR_1H。" -ForegroundColor DarkGray
        return $false
    }
}

function Write-UserEnvKeys {
    Set-UserEnv $VAR_1H "1"
    Write-Host "[OK] 用户环境变量 $VAR_1H=1 已设 / User env var set." -ForegroundColor Green
    if (Get-UserEnv $VAR_5M) {
        Set-UserEnv $VAR_5M $null
        Write-Host "[INFO] 已清除用户环境变量 $VAR_5M (它会压制 1h)。" -ForegroundColor DarkYellow
    }
}

function Remove-UserEnvKeys {
    if (Get-UserEnv $VAR_1H) {
        Set-UserEnv $VAR_1H $null
        Write-Host "[OK] 已删除用户环境变量 $VAR_1H。" -ForegroundColor Green
    } else {
        Write-Host "[--] 用户环境变量 $VAR_1H 本就没设。" -ForegroundColor DarkGray
    }
}

# --- A 类防护: 装/卸 cache-stability-guard hook ---
# 在 hooks.PreToolUse 里查/加/删 一个 command 含本 hook 的 matcher 项 (只动自己加的, 幂等)
function Test-GuardMatcher {
    param($Obj)
    if (-not (Has-Prop $Obj "hooks")) { return $false }
    if (-not (Has-Prop $Obj.hooks "PreToolUse")) { return $false }
    foreach ($entry in @($Obj.hooks.PreToolUse)) {
        if ($null -eq $entry) { continue }
        if (Has-Prop $entry "hooks") {
            foreach ($h in @($entry.hooks)) {
                if ((Has-Prop $h "command") -and ($h.command -like "*$HOOK_NAME*")) { return $true }
            }
        }
    }
    return $false
}

function Install-CacheGuard {
    Write-Host ""
    Write-Host ">>> 安装 A 类防护 / Installing A-class protection ..." -ForegroundColor Cyan

    # 1) 复制 hook 脚本
    $src = Join-Path $ScriptDir $HOOK_NAME
    if (-not (Test-Path $src)) {
        Write-Host "[ERROR] 找不到 $HOOK_NAME (应与本脚本同目录)。请确认解压了全部文件。" -ForegroundColor Red
        Write-Host "        $HOOK_NAME not found next to this script; extract ALL files from the zip." -ForegroundColor Red
        return
    }
    if ($DryRun) {
        Write-Host "[DRY-RUN] 将复制 / would copy: $src -> $HookDest" -ForegroundColor Magenta
    } else {
        if (-not (Test-Path $HooksDir)) { New-Item -ItemType Directory -Path $HooksDir -Force | Out-Null }
        Copy-Item -Path $src -Destination $HookDest -Force
        Write-Host "[OK] hook 已复制 / copied -> $HookDest" -ForegroundColor Green
    }

    # 2) 在 settings.json 的 hooks.PreToolUse 加 matcher (幂等)
    $obj = Ensure-SettingsObject
    if (Test-GuardMatcher $obj) {
        Write-Host "[--] PreToolUse 已含本防护 matcher, 跳过 (幂等)。" -ForegroundColor DarkGray
    } else {
        Backup-Settings $SettingsPath
        if (-not (Has-Prop $obj "hooks")) {
            Add-Member -InputObject $obj -MemberType NoteProperty -Name "hooks" -Value ([PSCustomObject]@{})
        }
        if (-not (Has-Prop $obj.hooks "PreToolUse")) {
            Add-Member -InputObject $obj.hooks -MemberType NoteProperty -Name "PreToolUse" -Value @()
        }
        $newEntry = [PSCustomObject]@{
            matcher = "Skill"
            hooks   = @([PSCustomObject]@{ type = "command"; command = $HOOK_CMD })
        }
        $obj.hooks.PreToolUse = @($obj.hooks.PreToolUse) + $newEntry
        $json = $obj | ConvertTo-Json -Depth 10
        Write-JsonFile -Path $SettingsPath -Content $json
        Write-Host "[OK] 已在 settings.json 的 hooks.PreToolUse 加入 Skill matcher。" -ForegroundColor Green
    }

    # 3) 写全局 CLAUDE.md 冻结块 (第2层防护; install 与 protect 都走这里, 全量版)
    Install-FreezeBlock -Variant full

    # 4) Windows 上 hook 需要 bash (Git Bash); 缺则交互式引导下载
    if (-not (Get-Command bash -ErrorAction SilentlyContinue)) {
        Write-Host ""
        Write-Host "[WARN] 未检测到 bash (Git Bash)。" -ForegroundColor Yellow
        Write-Host "       提醒 hook (第1层) 需要 bash 才会触发; 冻结块(第2层) + 1h 不依赖 bash, 已生效。" -ForegroundColor Yellow
        Write-Host "       The reminder hook (layer 1) needs bash; the freeze block (layer 2) + 1h already work without it." -ForegroundColor Yellow
        Show-GitBashGuide
    }
}

# --- 缺 bash 时: 引导/自动安装 Git Bash ---
function Show-GitBashGuide {
    $hasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)

    # 非交互 (agent, $Action 非空) 或 无 winget: 只打印引导, 绝不 Read-Host 卡住
    if ($Action -ne "" -or -not $hasWinget) {
        Write-Host ""
        if (-not $hasWinget) {
            Write-Host "  未检测到 winget。请手动安装 Git Bash / winget not found, install Git Bash manually:" -ForegroundColor Cyan
        } else {
            Write-Host "  安装 Git Bash / install Git Bash:" -ForegroundColor Cyan
            Write-Host "    winget install --id Git.Git -e --source winget" -ForegroundColor Cyan
        }
        Write-Host "    https://git-scm.com/download/win" -ForegroundColor Cyan
        Write-Host "  装完新开终端 (让 PATH 生效), 再重开 Claude Code 即生效。" -ForegroundColor DarkGray
        return
    }

    # 交互 + 有 winget: 问一句, 同意就自动装
    Write-Host ""
    $ans = (Read-Host "  是否现在下载安装 Git Bash? / Download & install Git Bash now? [y/N]").Trim().ToLower()
    if ($ans -ne "y" -and $ans -ne "yes") {
        Write-Host "  跳过。需要时手动装 / skipped. To install later:" -ForegroundColor DarkGray
        Write-Host "    winget install --id Git.Git -e --source winget   或 / or" -ForegroundColor Cyan
        Write-Host "    https://git-scm.com/download/win" -ForegroundColor Cyan
        return
    }

    if ($DryRun) {
        Write-Host "  [DRY-RUN] 将运行 / would run: winget install --id Git.Git -e --source winget" -ForegroundColor Magenta
        return
    }

    Write-Host "  正在通过 winget 安装 Git / installing Git via winget ..." -ForegroundColor Cyan
    try {
        & winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
        $code = $LASTEXITCODE
    } catch {
        $code = -1
    }
    if ($code -eq 0) {
        Write-Host "[OK] Git 安装完成。新开终端 (让 PATH 生效), 再重开 Claude Code, hook 即生效。" -ForegroundColor Green
        Write-Host "     Git installed. Open a NEW terminal (for PATH), then reopen Claude Code." -ForegroundColor Green
    } else {
        Write-Host "[WARN] 自动安装未成功 (exit $code)。请手动安装 / auto-install failed, install manually:" -ForegroundColor Yellow
        Write-Host "    winget install --id Git.Git -e --source winget   或 / or" -ForegroundColor Cyan
        Write-Host "    https://git-scm.com/download/win" -ForegroundColor Cyan
    }
}

function Remove-CacheGuard {
    Write-Host ""
    Write-Host ">>> 卸载 A 类防护 / Removing A-class protection ..." -ForegroundColor Cyan
    Remove-GuardHook
    Remove-FreezeBlock
}

# --- A 类防护(第2层): 全局 CLAUDE.md 冻结块 装/查/删 ---
# 删除/匹配正则: START 行允许带 variant=...（放宽到 GUARD START 前缀 + 行内任意 + -->）
$FREEZE_BLOCK_REGEX = "(?s)\s*" + [regex]::Escape($FREEZE_START_PREFIX) + "[^>]*-->.*?" + [regex]::Escape($FREEZE_END) + "\r?\n?"

function Test-FreezeBlock {
    if (-not (Test-Path $GlobalClaudeMd)) { return $false }
    $raw = Get-Content -Raw -Encoding UTF8 -Path $GlobalClaudeMd
    return ($raw -like "*$FREEZE_START_PREFIX*")
}

# 返回当前已装变体: 'full' / 'no-mcp' / $null(未装)
function Get-FreezeVariant {
    if (-not (Test-Path $GlobalClaudeMd)) { return $null }
    $raw = Get-Content -Raw -Encoding UTF8 -Path $GlobalClaudeMd
    $m = [regex]::Match($raw, [regex]::Escape($FREEZE_START_PREFIX) + "\s+variant=([\w-]+)\s*-->")
    if ($m.Success) { return $m.Groups[1].Value }
    if ($raw -like "*$FREEZE_START_PREFIX*") { return "full" }   # 兼容旧版无 variant 的块
    return $null
}

# 提取当前文件里冻结块的完整文本(含 marker), 用于内容比对; 无则返回 ''
function Get-CurrentFreezeBlock {
    if (-not (Test-Path $GlobalClaudeMd)) { return "" }
    $raw = Get-Content -Raw -Encoding UTF8 -Path $GlobalClaudeMd
    $m = [regex]::Match($raw, "(?s)" + [regex]::Escape($FREEZE_START_PREFIX) + "[^>]*-->.*?" + [regex]::Escape($FREEZE_END))
    if ($m.Success) { return $m.Value } else { return "" }
}

# 装冻结块(variant=full|no-mcp)。幂等升级为"内容比对": 目标块=现有块则整体跳过(不备份不写);
# 否则 Remove 旧块 + 追加新块。保证落盘永远=最后一次选择, 且文件内至多一对 marker。
function Install-FreezeBlock {
    param([string]$Variant = "full")
    $body  = Get-FreezeBlockBody -Variant $Variant
    $start = Get-FreezeStart -Variant $Variant
    $targetBlock = "$start`r`n$body`r`n$FREEZE_END"   # 不含尾随换行, 与 Get-CurrentFreezeBlock 对齐比对

    # 内容比对: 已是目标态 → 跳过(纯幂等, 不堆 bak)
    $current = (Get-CurrentFreezeBlock) -replace "`r`n", "`n"
    if ($current -eq ($targetBlock -replace "`r`n", "`n") -and $current -ne "") {
        Write-Host "[--] 全局 CLAUDE.md 已是目标冻结块 (variant=$Variant), 跳过 (幂等)。" -ForegroundColor DarkGray
        return
    }
    if ($DryRun) {
        Write-Host "[DRY-RUN] 将写入冻结块 (variant=$Variant) / would write freeze block -> $GlobalClaudeMd" -ForegroundColor Magenta
        return
    }
    # 有旧块(任意变体)先删, 保证至多一对 marker
    if (Test-Path $GlobalClaudeMd) {
        Backup-Settings $GlobalClaudeMd
        $raw = Get-Content -Raw -Encoding UTF8 -Path $GlobalClaudeMd
        $raw = [regex]::Replace($raw, $FREEZE_BLOCK_REGEX, "")
        if ($raw -and -not $raw.EndsWith("`n")) { $raw += "`r`n" }
        $content = if ($raw) { $raw + "`r`n" + $targetBlock + "`r`n" } else { $targetBlock + "`r`n" }
    } else {
        if (-not (Test-Path $ConfigDir)) { New-Item -ItemType Directory -Path $ConfigDir -Force | Out-Null }
        $content = $targetBlock + "`r`n"
    }
    $enc = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($GlobalClaudeMd, $content, $enc)
    Write-Host "[OK] 已写入全局 CLAUDE.md 冻结块 (variant=$Variant, 对所有项目生效) -> $GlobalClaudeMd" -ForegroundColor Green
}

function Remove-FreezeBlock {
    if (-not (Test-Path $GlobalClaudeMd)) { return }
    if (-not (Test-FreezeBlock)) {
        Write-Host "[--] 全局 CLAUDE.md 无冻结块, 无需删除。" -ForegroundColor DarkGray
        return
    }
    if ($DryRun) {
        Write-Host "[DRY-RUN] 将从全局 CLAUDE.md 删除冻结块 / would remove freeze block from $GlobalClaudeMd" -ForegroundColor Magenta
        return
    }
    Backup-Settings $GlobalClaudeMd
    $raw = Get-Content -Raw -Encoding UTF8 -Path $GlobalClaudeMd
    $new = [regex]::Replace($raw, $FREEZE_BLOCK_REGEX, "")
    $enc = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($GlobalClaudeMd, $new, $enc)
    Write-Host "[OK] 已从全局 CLAUDE.md 移除冻结块 (用户其它内容保留)。" -ForegroundColor Green
}

# 只移除提醒 hook(文件 + PreToolUse matcher), 不碰冻结块。供 protect-keep-mcp 复用。
function Remove-GuardHook {
    if (Test-Path $SettingsPath) {
        $obj = Read-Settings $SettingsPath
        if (Test-GuardMatcher $obj) {
            Backup-Settings $SettingsPath
            $kept = @()
            foreach ($entry in @($obj.hooks.PreToolUse)) {
                $isOurs = $false
                if (($null -ne $entry) -and (Has-Prop $entry "hooks")) {
                    foreach ($h in @($entry.hooks)) {
                        if ((Has-Prop $h "command") -and ($h.command -like "*$HOOK_NAME*")) { $isOurs = $true }
                    }
                }
                if (-not $isOurs) { $kept += $entry }
            }
            $obj.hooks.PreToolUse = @($kept)
            Write-JsonFile -Path $SettingsPath -Content ($obj | ConvertTo-Json -Depth 10)
            Write-Host "[OK] 已从 PreToolUse 移除本防护 matcher (其它 hook 保留)。" -ForegroundColor Green
        } else {
            Write-Host "[--] PreToolUse 里没有本防护 matcher。" -ForegroundColor DarkGray
        }
    }
    if (Test-Path $HookDest) {
        if ($DryRun) { Write-Host "[DRY-RUN] 将删除 / would remove: $HookDest" -ForegroundColor Magenta }
        else { Remove-Item -Path $HookDest -Force; Write-Host "[OK] 已删除 hook 文件 / removed: $HookDest" -ForegroundColor Green }
    } else {
        Write-Host "[--] hook 文件不存在, 无需删除。" -ForegroundColor DarkGray
    }
}

# ============================ 动作 / ACTIONS ============================

function Action-Install {
    Write-Host ""
    Write-Host ">>> 一键全套: 1h 缓存 + A 类防护 / All-in-one: 1h cache + A-class protection ..." -ForegroundColor Cyan
    Backup-Settings $SettingsPath
    Write-SettingsKeys
    Write-UserEnvKeys
    Install-CacheGuard
    Show-NextSteps
    Show-Caveat
}

function Action-Install1h {
    Write-Host ""
    Write-Host ">>> 只开 1 小时缓存 (两层都写) / 1h cache only (both layers) ..." -ForegroundColor Cyan
    Backup-Settings $SettingsPath
    Write-SettingsKeys
    Write-UserEnvKeys
    Show-NextSteps
    Show-Caveat
}

function Action-Protect {
    Install-CacheGuard
    Show-NextSteps
}

# 进阶: MCP 不冻结。写 no-mcp 冻结块 + 卸掉提醒 hook(若有) + 不开 1h。
function Action-ProtectKeepMcp {
    Write-Host ""
    Write-Host ">>> 进阶: 装防护但不冻结 MCP / Protect WITHOUT freezing MCP ..." -ForegroundColor Cyan
    Install-FreezeBlock -Variant no-mcp
    Write-Host "[i] MCP 不冻结: 卸掉提醒 hook(若有), 冻结块也不含 MCP 章节。" -ForegroundColor DarkGray
    Write-Host "    No MCP freeze: removing the reminder hook (if any); the block omits the MCP section." -ForegroundColor DarkGray
    Remove-GuardHook
    Show-NextSteps
}

function Action-InstallSettings {
    Write-Host ""
    Write-Host ">>> 仅写 settings.json 的 1h / Writing settings.json 1h only ..." -ForegroundColor Cyan
    Backup-Settings $SettingsPath
    Write-SettingsKeys
    Write-Host "[--] 跳过用户环境变量与防护 (本次只改 settings.json 的 1h)。" -ForegroundColor DarkGray
    Show-NextSteps
    Show-Caveat
}

function Action-InstallEnv {
    Write-Host ""
    Write-Host ">>> 仅写用户环境变量的 1h / Writing user env 1h only ..." -ForegroundColor Cyan
    Write-Host "[--] 跳过 settings.json 与防护 (本次只改用户环境变量的 1h)。" -ForegroundColor DarkGray
    Write-UserEnvKeys
    Show-NextSteps
    Show-Caveat
}

function Action-Rollback {
    Write-Host ""
    Write-Host ">>> 全撤: 1h + 防护 / Rolling back everything (1h + protection) ..." -ForegroundColor Cyan
    if (Test-Path $SettingsPath) { Backup-Settings $SettingsPath }
    [void](Remove-SettingsKeys)
    Remove-UserEnvKeys
    Remove-CacheGuard
    Show-RollbackTail
}

function Action-Rollback1h {
    Write-Host ""
    Write-Host ">>> 只回滚 1h (两层) / Rolling back 1h (both layers) ..." -ForegroundColor Cyan
    if (Test-Path $SettingsPath) { Backup-Settings $SettingsPath }
    [void](Remove-SettingsKeys)
    Remove-UserEnvKeys
    Write-Host "[--] 防护保留 (本次只回滚 1h)。" -ForegroundColor DarkGray
    Show-RollbackTail
}

function Action-Unprotect {
    Remove-CacheGuard
    Show-RollbackTail
}

function Action-RollbackSettings {
    Write-Host ""
    Write-Host ">>> 回滚 settings.json 的 1h / Rolling back settings.json 1h ..." -ForegroundColor Cyan
    if (Test-Path $SettingsPath) { Backup-Settings $SettingsPath }
    [void](Remove-SettingsKeys)
    Write-Host "[--] 用户环境变量与防护保留 (本次只回滚 settings.json 的 1h)。" -ForegroundColor DarkGray
    Show-RollbackTail
}

function Action-RollbackEnv {
    Write-Host ""
    Write-Host ">>> 回滚用户环境变量的 1h / Rolling back user env 1h ..." -ForegroundColor Cyan
    Write-Host "[--] settings.json 与防护保留 (本次只回滚用户环境变量的 1h)。" -ForegroundColor DarkGray
    Remove-UserEnvKeys
    Show-RollbackTail
}

function Action-Status {
    Write-Host ""
    Write-Host "--- settings.json ($SettingsPath) ---" -ForegroundColor Cyan
    $settingsHas1h = $false
    $settingsHas5m = $false
    $guardOn = $false
    if (Test-Path $SettingsPath) {
        $obj = Read-Settings $SettingsPath
        if (Has-Prop $obj "env") {
            $e = $obj.env
            $v1 = if (Has-Prop $e $VAR_1H) { "'" + $e.$VAR_1H + "'" } else { "(未设/not set)" }
            $v5 = if (Has-Prop $e $VAR_5M) { "'" + $e.$VAR_5M + "'" } else { "(未设/not set)" }
            Write-Host "  $VAR_1H = $v1"
            Write-Host "  $VAR_5M  = $v5"
            $settingsHas1h = (Has-Prop $e $VAR_1H) -and ($e.$VAR_1H -eq "1")
            $settingsHas5m = (Has-Prop $e $VAR_5M) -and ($e.$VAR_5M -eq "1")
        } else {
            Write-Host "  (无 env 块 / no env block)"
        }
        $guardOn = (Test-GuardMatcher $obj)
    } else {
        Write-Host "  (文件不存在 / file does not exist)"
    }

    Write-Host ""
    Write-Host "--- 用户环境变量 / User environment variables ---" -ForegroundColor Cyan
    $ue1 = Get-UserEnv $VAR_1H
    $ue5 = Get-UserEnv $VAR_5M
    $d1 = if ($ue1) { "'" + $ue1 + "'" } else { "(未设/not set)" }
    $d5 = if ($ue5) { "'" + $ue5 + "'" } else { "(未设/not set)" }
    Write-Host "  $VAR_1H = $d1"
    Write-Host "  $VAR_5M  = $d5"
    $envHas1h = ($ue1 -eq "1")
    $envHas5m = ($ue5 -eq "1")

    Write-Host ""
    Write-Host "--- A 类防护 / A-class protection ---" -ForegroundColor Cyan
    $hookFile = (Test-Path $HookDest)
    $freezeVar = (Get-FreezeVariant)   # full / no-mcp / $null
    $freezeOn  = ($null -ne $freezeVar)
    $freezeDesc = switch ($freezeVar) {
        "full"   { "已写入(全量,含冻结 MCP) / present (full)" }
        "no-mcp" { "已写入(进阶:MCP 不冻结) / present (no-mcp)" }
        default  { "(未写入/not present)" }
    }
    Write-Host ("  hook 文件 / file:      " + $(if ($hookFile) { "存在 / present ($HookDest)" } else { "(未安装/not installed)" }))
    Write-Host ("  PreToolUse matcher:   " + $(if ($guardOn) { "已接入 / wired" } else { "(未接入/not wired)" }))
    Write-Host ("  全局 CLAUDE.md 冻结块: " + $freezeDesc)

    Write-Host ""
    # 1h 判定
    if ($settingsHas1h -and $envHas1h) {
        Write-Host "判定(1h) / VERDICT(1h): 已启用 (两层都设) / ACTIVE (both layers)。" -ForegroundColor Green
    } elseif ($settingsHas1h) {
        Write-Host "判定(1h) / VERDICT(1h): settings.json 已启用 (桌面版+CLI 通常足够) / ACTIVE (settings.json)。" -ForegroundColor Green
    } elseif ($envHas1h) {
        Write-Host "判定(1h) / VERDICT(1h): 仅用户环境变量 / PARTIAL (env only)。桌面版可能仍 5min。" -ForegroundColor Yellow
    } else {
        Write-Host "判定(1h) / VERDICT(1h): 未启用 / NOT enabled。TTL 仍是默认 5 分钟。" -ForegroundColor Red
    }
    # 防护判定 (no-mcp 变体按设计不装 hook, 不应报 PARTIAL)
    if ($freezeVar -eq "no-mcp") {
        Write-Host "判定(防护) / VERDICT(protect): 已启用(进阶:MCP 不冻结) / ACTIVE (no-mcp)。" -ForegroundColor Green
        Write-Host "    按设计不装提醒 hook、冻结块不含 MCP 章节; 其余防护(tool_search/prefix/fan-out)生效。" -ForegroundColor DarkGray
    } elseif ($hookFile -and $guardOn) {
        Write-Host "判定(防护) / VERDICT(protect): 已启用 / ACTIVE。中途切 MCP / 首次 mcp__ 会收到非阻断提醒。" -ForegroundColor Green
        if (-not (Get-Command bash -ErrorAction SilentlyContinue)) {
            Write-Host "    注意: 未检测到 bash, Windows 上 hook 需 Git Bash 才会真正触发。" -ForegroundColor Yellow
        }
    } elseif ($hookFile -or $guardOn -or $freezeOn) {
        Write-Host "判定(防护) / VERDICT(protect): 不完整 / PARTIAL (文件/matcher/冻结块 缺一)。重跑 install 或 protect 修复。" -ForegroundColor Yellow
    } else {
        Write-Host "判定(防护) / VERDICT(protect): 未启用 / NOT enabled。运行 Install ALL 或 Protect only。" -ForegroundColor Red
    }

    if ($settingsHas5m -or $envHas5m) {
        Write-Host ""
        Write-Host "注意 / NOTE: $VAR_5M 已设 (settings=$settingsHas5m, env=$envHas5m), 会强制回退到 5 分钟!" -ForegroundColor Red
        Write-Host "    用 Customized Rollback -> Force-5m 关闭。/ Use Customized Rollback -> Force-5m." -ForegroundColor Red
    }
}

function Action-Toggle5m {
    Write-Host ""
    $ue5 = Get-UserEnv $VAR_5M
    $settingsHas5m = $false
    if (Test-Path $SettingsPath) {
        $obj = Read-Settings $SettingsPath
        if ((Has-Prop $obj "env") -and (Has-Prop $obj.env $VAR_5M)) {
            $settingsHas5m = ($obj.env.$VAR_5M -eq "1")
        }
    }
    $isOn = ($ue5 -eq "1") -or $settingsHas5m

    if ($isOn) {
        Set-UserEnv $VAR_5M $null
        if (Test-Path $SettingsPath) {
            $obj = Read-Settings $SettingsPath
            if ((Has-Prop $obj "env") -and (Has-Prop $obj.env $VAR_5M)) {
                Backup-Settings $SettingsPath
                $obj.env.PSObject.Properties.Remove($VAR_5M)
                Write-JsonFile -Path $SettingsPath -Content ($obj | ConvertTo-Json -Depth 10)
            }
        }
        Write-Host "[OFF] $VAR_5M 已关闭, 恢复 1h (若已安装)。" -ForegroundColor Green
    } else {
        Set-UserEnv $VAR_5M "1"
        if (Test-Path $SettingsPath) {
            $obj = Read-Settings $SettingsPath
            Backup-Settings $SettingsPath
            $e = Ensure-EnvBlock $obj
            Add-Member -InputObject $e -MemberType NoteProperty -Name $VAR_5M -Value "1" -Force
            Write-JsonFile -Path $SettingsPath -Content ($obj | ConvertTo-Json -Depth 10)
        }
        Write-Host "[ON] $VAR_5M 已开启 = 强制 5 分钟 (覆盖 1h, 仅用于对比测试)。" -ForegroundColor Yellow
        Write-Host "     再运行一次 Force-5m 即可关闭。" -ForegroundColor Yellow
    }
    Write-Host "重开终端 / 重启桌面版 后生效。" -ForegroundColor DarkGray
}

function Show-NextSteps {
    Write-Host ""
    Write-Host "下一步 / NEXT STEPS:" -ForegroundColor Yellow
    Write-Host "  CLI:     关掉当前终端, 新开一个再用 claude (所有终端最好都关一遍)。" -ForegroundColor Yellow
    Write-Host "           Close this terminal (ideally close ALL), open a NEW one." -ForegroundColor Yellow
    Write-Host "  桌面版:  托盘图标右键 -> 完全退出 (不是只关窗口), 再重新打开。" -ForegroundColor Yellow
    Write-Host "  Desktop: Tray icon -> Quit completely (not just close window), then reopen." -ForegroundColor Yellow
}

function Show-Caveat {
    Write-Host ""
    Write-Host "免责 / CAVEAT:" -ForegroundColor DarkYellow
    Write-Host "  1h 部分只保证 Claude Code 发出 ttl:`"1h`"。是否真按 1h 缓存/计费取决于上游:" -ForegroundColor DarkYellow
    Write-Host "  官方 API / Bedrock / Vertex 遵守; 第三方中转站需自行确认是否接受 ttl 字段。" -ForegroundColor DarkYellow
    Write-Host "  A 类防护解决的是「自致」prefix 失配; 若中转站在透传层改请求(B类), 本工具管不了。" -ForegroundColor DarkYellow
    Write-Host "  1h only makes Claude Code SEND ttl:`"1h`" (honored depends on upstream). A-class" -ForegroundColor DarkYellow
    Write-Host "  hardening fixes self-caused invalidation; relay-side (B-class) rewrites are out of scope." -ForegroundColor DarkYellow
}

function Show-RollbackTail {
    Write-Host ""
    Write-Host "完成。重开终端 / 完全退出并重开桌面版 后生效。" -ForegroundColor Yellow
    Write-Host "Done. Relaunch terminal / fully quit+reopen the desktop app to take effect." -ForegroundColor Yellow
}

# ============================ 菜单 / MENU ============================

function Show-Menu {
    Write-Host ""
    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host " Claude Code Cache Toolkit  $VERSION" -ForegroundColor Cyan
    Write-Host " 一键 1h 缓存 + 防 cache 脱靶 / 1h cache + anti-invalidation" -ForegroundColor Cyan
    if ($DryRun) { Write-Host " [DRY-RUN 模式: 不会真正写盘 / no changes written]" -ForegroundColor Magenta }
    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host " 配置文件 / config: $SettingsPath"
    Write-Host ""
    Write-Host "  [1] Install ALL                   1h 缓存 + A 类防护 (推荐)"
    Write-Host "      `-> 一键搞定: 开 1 小时缓存, 并防止缓存被中途重写"
    Write-Host "      `-> One-click: 1h cache + protect it from mid-session invalidation."
    Write-Host ""
    Write-Host "  [2] Rollback ALL                  全撤 (回到默认 5 分钟, 卸防护)"
    Write-Host "      `-> 一键还原所有改动"
    Write-Host "      `-> One-click revert of everything."
    Write-Host ""
    Write-Host "  [3] Status                        查看当前状态 (1h + 防护)"
    Write-Host "      `-> 看 1h 和防护各自启用了没"
    Write-Host "      `-> Check whether 1h and protection are each active."
    Write-Host ""
    Write-Host "  [4] Customized Install >          自定义安装 (进二级菜单)"
    Write-Host "      `-> 只开 1h / 只装防护 / 只改某一层"
    Write-Host "      `-> Pick one: 1h only / protect only / one layer only."
    Write-Host ""
    Write-Host "  [5] Customized Rollback >         自定义回滚 (进二级菜单)"
    Write-Host "      `-> 只回 1h / 只卸防护 / 只撤某一层 / Force-5m"
    Write-Host "      `-> Pick one: 1h / protect / one layer / Force-5m."
    Write-Host ""
    Write-Host "  [Q] Quit                          退出"
    Write-Host ""
}

function Show-CustomInstallMenu {
    Write-Host ""
    Write-Host "----- Customized Install / 自定义安装 -----" -ForegroundColor Cyan
    Write-Host "  [a] 1h only                  只开 1 小时缓存 (两层)"
    Write-Host "  [b] Protect only             只装全部 A 类防护 (hook + 全量冻结块)"
    Write-Host "  [c] settings.json 1h only    只写 settings.json 的 1h"
    Write-Host "  [d] user env 1h only         只写用户环境变量的 1h"
    Write-Host "  [e] Protect (no MCP freeze)  装防护但不冻结 MCP (不装 hook, 冻结块去 MCP 节)"
    Write-Host "  [x] Back                     返回上级"
    Write-Host ""
}

function Show-CustomRollbackMenu {
    Write-Host ""
    Write-Host "----- Customized Rollback / 自定义回滚 -----" -ForegroundColor Cyan
    Write-Host "  [a] Rollback 1h only         只回滚 1h (两层)"
    Write-Host "  [b] Unprotect only           只卸 A 类防护"
    Write-Host "  [c] Rollback settings 1h     只回滚 settings.json 的 1h"
    Write-Host "  [d] Rollback env 1h          只回滚用户环境变量的 1h"
    Write-Host "  [e] Force-5m (toggle)        开关强制 5 分钟 (对比测试)"
    Write-Host "  [x] Back                     返回上级"
    Write-Host ""
}

# 非交互模式 / Non-interactive (AI agent) dispatch
if ($Action -ne "") {
    switch ($Action.ToLower()) {
        "install"           { Action-Install }
        "install-1h"        { Action-Install1h }
        "protect"           { Action-Protect }
        "protect-keep-mcp"  { Action-ProtectKeepMcp }
        "install-settings"  { Action-InstallSettings }
        "install-env"       { Action-InstallEnv }
        "status"            { Action-Status }
        "rollback"          { Action-Rollback }
        "rollback-1h"       { Action-Rollback1h }
        "unprotect"         { Action-Unprotect }
        "rollback-settings" { Action-RollbackSettings }
        "rollback-env"      { Action-RollbackEnv }
        "force5m"           { Action-Toggle5m }
    }
    exit 0
}

# 主循环 / main loop
while ($true) {
    Show-Menu
    $choice = (Read-Host "请选择 / Choose").Trim().ToUpper()
    switch ($choice) {
        "1" { Action-Install }
        "2" { Action-Rollback }
        "3" { Action-Status }
        "4" {
            $sub = $true
            while ($sub) {
                Clear-Host
                Show-CustomInstallMenu
                $c2 = (Read-Host "请选择 / Choose").Trim().ToLower()
                switch ($c2) {
                    "a" { Action-Install1h }
                    "b" { Action-Protect }
                    "c" { Action-InstallSettings }
                    "d" { Action-InstallEnv }
                    "e" { Action-ProtectKeepMcp }
                    "x" { $sub = $false }
                    default { Write-Host "无效选择 / invalid: $c2" -ForegroundColor Red }
                }
            }
        }
        "5" {
            $sub = $true
            while ($sub) {
                Clear-Host
                Show-CustomRollbackMenu
                $c2 = (Read-Host "请选择 / Choose").Trim().ToLower()
                switch ($c2) {
                    "a" { Action-Rollback1h }
                    "b" { Action-Unprotect }
                    "c" { Action-RollbackSettings }
                    "d" { Action-RollbackEnv }
                    "e" { Action-Toggle5m }
                    "x" { $sub = $false }
                    default { Write-Host "无效选择 / invalid: $c2" -ForegroundColor Red }
                }
            }
        }
        "Q" { Write-Host "再见 / Bye."; break }
        default { Write-Host "无效选择 / invalid choice: $choice" -ForegroundColor Red }
    }
    if ($choice -eq "Q") { break }
}
