<#
================================================================================
 Claude Code 1h Prompt Cache Toolkit  -  Windows installer (PowerShell 5.1+)
 v1.0.0

 让 Claude Code 把 prompt 缓存 TTL 从默认 5 分钟改成 1 小时。
 Enable 1-hour prompt cache TTL for Claude Code (default is 5 minutes).

 机制 / Mechanism:
   1) 在 ~/.claude/settings.json 的 env 块写 ENABLE_PROMPT_CACHING_1H=1
      (Claude Code 启动时把它合并进 process.env，CLI 和桌面版都生效)
   2) 同时设一个用户级环境变量做兜底 (覆盖 shell 启动的进程)

 用法 / Usage:
   双击 install-windows.bat            (推荐 / recommended)
   或 / or:  powershell -ExecutionPolicy Bypass -File install-windows.ps1
   非交互 / non-interactive (for AI agents):
     powershell -NoProfile -ExecutionPolicy Bypass -File install-windows.ps1 -Action install
     (Action 可选 / one of: install | status | rollback | force5m)
   测试 / testing:  ... install-windows.ps1 -DryRun   (只打印, 不写盘)

 不需要管理员权限, 不需要 Node.js。
 No admin rights, no Node.js required.
================================================================================
#>

param(
    [switch]$DryRun,
    [ValidateSet("install","status","rollback","force5m","")]
    [string]$Action = ""
)

$VERSION = "v1.0.0"
$VAR_1H  = "ENABLE_PROMPT_CACHING_1H"
$VAR_5M  = "FORCE_PROMPT_CACHING_5M"

# --- 配置路径 (尊重 CLAUDE_CONFIG_DIR) / Config path (honors CLAUDE_CONFIG_DIR) ---
function Get-ConfigDir {
    if ($env:CLAUDE_CONFIG_DIR) { return $env:CLAUDE_CONFIG_DIR }
    return (Join-Path $env:USERPROFILE ".claude")
}
$ConfigDir    = Get-ConfigDir
$SettingsPath = Join-Path $ConfigDir "settings.json"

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
# 返回 PSCustomObject; 文件不存在返回 $null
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

# --- 工具: env 子对象存在性与读写 / helpers for the env sub-object ---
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

# --- 确保 settings.json 与目录存在 (返回解析后的对象) ---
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

# --- 设/删 用户环境变量 / set/remove User env var ---
function Set-UserEnv {
    param([string]$Name, $Value)   # $Value=$null 表示删除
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

# ============================ 动作 / ACTIONS ============================

function Action-Install {
    Write-Host ""
    Write-Host ">>> 开启 1 小时缓存 / Enabling 1-hour cache ..." -ForegroundColor Cyan

    $obj = Ensure-SettingsObject
    Backup-Settings $SettingsPath

    $env = Ensure-EnvBlock $obj
    # 写 1h
    Add-Member -InputObject $env -MemberType NoteProperty -Name $VAR_1H -Value "1" -Force
    # 若存在 5m 压制项, 从 settings.json 里移除
    if (Has-Prop $env $VAR_5M) {
        $env.PSObject.Properties.Remove($VAR_5M)
        Write-Host "[INFO] 已从 settings.json 移除 $VAR_5M (它会压制 1h)。" -ForegroundColor DarkYellow
    }

    $json = $obj | ConvertTo-Json -Depth 10
    Write-JsonFile -Path $SettingsPath -Content $json
    Write-Host "[OK] settings.json 已更新 / updated." -ForegroundColor Green

    # 第二层: 用户环境变量
    Set-UserEnv $VAR_1H "1"
    Write-Host "[OK] 用户环境变量 $VAR_1H=1 已设 / User env var set." -ForegroundColor Green
    if (Get-UserEnv $VAR_5M) {
        Set-UserEnv $VAR_5M $null
        Write-Host "[INFO] 已清除用户环境变量 $VAR_5M。" -ForegroundColor DarkYellow
    }

    Show-NextSteps
    Show-Caveat
}

function Action-Rollback {
    Write-Host ""
    Write-Host ">>> 回滚 / Rolling back ..." -ForegroundColor Cyan

    if (Test-Path $SettingsPath) {
        $obj = Read-Settings $SettingsPath
        if ((Has-Prop $obj "env") -and (Has-Prop $obj.env $VAR_1H)) {
            Backup-Settings $SettingsPath
            $obj.env.PSObject.Properties.Remove($VAR_1H)
            $json = $obj | ConvertTo-Json -Depth 10
            Write-JsonFile -Path $SettingsPath -Content $json
            Write-Host "[OK] 已从 settings.json 删除 $VAR_1H。" -ForegroundColor Green
        } else {
            Write-Host "[--] settings.json 里本就没有 $VAR_1H。" -ForegroundColor DarkGray
        }
    } else {
        Write-Host "[--] settings.json 不存在, 无需处理。" -ForegroundColor DarkGray
    }

    if (Get-UserEnv $VAR_1H) {
        Set-UserEnv $VAR_1H $null
        Write-Host "[OK] 已删除用户环境变量 $VAR_1H。" -ForegroundColor Green
    } else {
        Write-Host "[--] 用户环境变量 $VAR_1H 本就没设。" -ForegroundColor DarkGray
    }

    Write-Host ""
    Write-Host "回滚完成。重开终端 / 完全退出并重开桌面版 后生效。" -ForegroundColor Yellow
    Write-Host "Rollback done. Relaunch terminal / fully quit+reopen the desktop app." -ForegroundColor Yellow
}

function Action-Status {
    Write-Host ""
    Write-Host "--- settings.json ($SettingsPath) ---" -ForegroundColor Cyan
    $settingsHas1h = $false
    if (Test-Path $SettingsPath) {
        $obj = Read-Settings $SettingsPath
        if (Has-Prop $obj "env") {
            $e = $obj.env
            $v1 = if (Has-Prop $e $VAR_1H) { "'" + $e.$VAR_1H + "'" } else { "(未设/not set)" }
            $v5 = if (Has-Prop $e $VAR_5M) { "'" + $e.$VAR_5M + "'" } else { "(未设/not set)" }
            Write-Host "  $VAR_1H = $v1"
            Write-Host "  $VAR_5M  = $v5"
            $settingsHas1h = (Has-Prop $e $VAR_1H) -and ($e.$VAR_1H -eq "1")
        } else {
            Write-Host "  (无 env 块 / no env block)"
        }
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

    Write-Host ""
    if ($settingsHas1h -and $envHas1h) {
        Write-Host "判定 / VERDICT: 1h 缓存已启用 (两层都设) / ACTIVE (both layers)。" -ForegroundColor Green
    } elseif ($settingsHas1h -or $envHas1h) {
        Write-Host "判定 / VERDICT: 部分启用 (只设了一层, 仍可生效) / PARTIAL (one layer)。" -ForegroundColor Yellow
    } else {
        Write-Host "判定 / VERDICT: 未启用 / NOT enabled。" -ForegroundColor Red
    }
    if (Get-UserEnv $VAR_5M) {
        Write-Host "注意 / NOTE: $VAR_5M 已设, 会强制回退到 5 分钟! 用菜单 [4] 关闭。" -ForegroundColor Red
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
        # 关 / turn OFF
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
        # 开 / turn ON
        Set-UserEnv $VAR_5M "1"
        if (Test-Path $SettingsPath) {
            $obj = Read-Settings $SettingsPath
            Backup-Settings $SettingsPath
            $e = Ensure-EnvBlock $obj
            Add-Member -InputObject $e -MemberType NoteProperty -Name $VAR_5M -Value "1" -Force
            Write-JsonFile -Path $SettingsPath -Content ($obj | ConvertTo-Json -Depth 10)
        }
        Write-Host "[ON] $VAR_5M 已开启 = 强制 5 分钟 (覆盖 1h, 仅用于对比测试)。" -ForegroundColor Yellow
        Write-Host "     再点一次菜单 [4] 即可关闭。" -ForegroundColor Yellow
    }
    Write-Host "重开终端 / 重启桌面版 后生效。" -ForegroundColor DarkGray
}

function Show-NextSteps {
    Write-Host ""
    Write-Host "下一步 / NEXT STEPS:" -ForegroundColor Yellow
    Write-Host "  CLI:     关掉当前终端, 新开一个再用 claude。" -ForegroundColor Yellow
    Write-Host "           Close this terminal, open a NEW one, run claude." -ForegroundColor Yellow
    Write-Host "  桌面版:  托盘图标右键 -> 完全退出, 再重新打开。" -ForegroundColor Yellow
    Write-Host "  Desktop: Tray icon -> Quit completely, then reopen." -ForegroundColor Yellow
}

function Show-Caveat {
    Write-Host ""
    Write-Host "免责 / CAVEAT:" -ForegroundColor DarkYellow
    Write-Host "  本工具只保证 Claude Code 发出 ttl:\"1h\"。是否真按 1h 缓存/计费取决于上游:" -ForegroundColor DarkYellow
    Write-Host "  官方 API / Bedrock / Vertex 遵守; 第三方中转站需自行确认是否接受 ttl 字段。" -ForegroundColor DarkYellow
    Write-Host "  This only makes Claude Code SEND ttl:\"1h\". Whether 1h is honored depends on" -ForegroundColor DarkYellow
    Write-Host "  your upstream (official API yes; third-party relays: check their docs)." -ForegroundColor DarkYellow
}

# ============================ 菜单 / MENU ============================

function Show-Menu {
    Write-Host ""
    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host " Claude Code 1h Prompt Cache Toolkit  $VERSION" -ForegroundColor Cyan
    if ($DryRun) { Write-Host " [DRY-RUN 模式: 不会真正写盘 / no changes written]" -ForegroundColor Magenta }
    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host " 配置文件 / config: $SettingsPath"
    Write-Host ""
    Write-Host "  [1] Install   开启 1h 缓存 / enable 1-hour caching"
    Write-Host "  [2] Status    查看当前状态 / show current state"
    Write-Host "  [3] Rollback  撤销 / remove the 1h setting"
    Write-Host "  [4] Force-5m  开关强制5分钟 / toggle FORCE_PROMPT_CACHING_5M"
    Write-Host "  [Q] Quit      退出"
    Write-Host ""
}

# 非交互模式 / Non-interactive (AI agent) dispatch
# 传了 -Action 就直接执行对应动作后退出, 不进菜单 (供 AGENTS.md / 自动化调用)
if ($Action -ne "") {
    switch ($Action.ToLower()) {
        "install"  { Action-Install }
        "status"   { Action-Status }
        "rollback" { Action-Rollback }
        "force5m"  { Action-Toggle5m }
    }
    exit 0
}

# 主循环 / main loop
while ($true) {
    Show-Menu
    $choice = (Read-Host "请选择 / Choose").Trim().ToUpper()
    switch ($choice) {
        "1" { Action-Install }
        "2" { Action-Status }
        "3" { Action-Rollback }
        "4" { Action-Toggle5m }
        "Q" { Write-Host "再见 / Bye."; break }
        default { Write-Host "无效选择 / invalid choice: $choice" -ForegroundColor Red }
    }
    if ($choice -eq "Q") { break }
}
