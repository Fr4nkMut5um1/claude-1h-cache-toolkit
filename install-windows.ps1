<#
================================================================================
 Claude Code 1h Prompt Cache Toolkit  -  Windows installer (PowerShell 5.1+)
 v1.1.0

 让 Claude Code 把 prompt 缓存 TTL 从默认 5 分钟改成 1 小时。
 Enable 1-hour prompt cache TTL for Claude Code (default is 5 minutes).

 机制 / Mechanism:
   1) 在 ~/.claude/settings.json 的 env 块写 ENABLE_PROMPT_CACHING_1H=1
      (Claude Code 启动时把它合并进 process.env, CLI 和桌面版都生效)
   2) 同时设一个用户级环境变量做兜底 (覆盖 shell 启动的进程)

   v1.1.0 新增: 细粒度选项, 你可以只写 settings.json (只让桌面版 1h), 或只写
   用户环境变量 (只让终端 1h). 仍推荐两层都写, 互为兜底.

   v1.1.0 adds fine-grained options: settings-only or env-only installs.

 用法 / Usage:
   双击 install-windows.bat            (推荐 / recommended)
   或 / or:  powershell -ExecutionPolicy Bypass -File install-windows.ps1
   非交互 / non-interactive (for AI agents):
     powershell -NoProfile -ExecutionPolicy Bypass -File install-windows.ps1 -Action install
     (Action 可选 / one of:
        install              两层都写 / both layers (recommended)
        install-settings     只写 settings.json
        install-env          只写用户环境变量
        status
        rollback             两层都回滚
        rollback-settings    只回滚 settings.json
        rollback-env         只回滚用户环境变量
        force5m              开关强制 5 分钟 (对比测试用) / toggle force-5m
     )
   测试 / testing:  ... install-windows.ps1 -DryRun   (只打印, 不写盘)

 不需要管理员权限, 不需要 Node.js。
 No admin rights, no Node.js required.
================================================================================
#>

param(
    [switch]$DryRun,
    [ValidateSet("install","install-settings","install-env","status","rollback","rollback-settings","rollback-env","force5m","")]
    [string]$Action = ""
)

$VERSION = "v1.1.0"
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

# ============================ 动作 / ACTIONS ============================

function Action-Install {
    Write-Host ""
    Write-Host ">>> 开启 1 小时缓存 (两层都写) / Enabling 1-hour cache (both layers) ..." -ForegroundColor Cyan
    Backup-Settings $SettingsPath
    Write-SettingsKeys
    Write-UserEnvKeys
    Show-NextSteps
    Show-Caveat
}

function Action-InstallSettings {
    Write-Host ""
    Write-Host ">>> 仅写 settings.json / Writing settings.json only ..." -ForegroundColor Cyan
    Backup-Settings $SettingsPath
    Write-SettingsKeys
    Write-Host "[--] 跳过用户环境变量 (本次只改 settings.json)。" -ForegroundColor DarkGray
    Write-Host "     User env vars skipped (settings.json only this run)." -ForegroundColor DarkGray
    Show-NextSteps
    Show-Caveat
}

function Action-InstallEnv {
    Write-Host ""
    Write-Host ">>> 仅写用户环境变量 / Writing user env vars only ..." -ForegroundColor Cyan
    Write-Host "[--] 跳过 settings.json (本次只改用户环境变量)。" -ForegroundColor DarkGray
    Write-Host "     settings.json skipped (user env vars only this run)." -ForegroundColor DarkGray
    Write-UserEnvKeys
    Show-NextSteps
    Show-Caveat
}

function Action-Rollback {
    Write-Host ""
    Write-Host ">>> 回滚 (两层都撤) / Rolling back (both layers) ..." -ForegroundColor Cyan
    if (Test-Path $SettingsPath) { Backup-Settings $SettingsPath }
    [void](Remove-SettingsKeys)
    Remove-UserEnvKeys
    Show-RollbackTail
}

function Action-RollbackSettings {
    Write-Host ""
    Write-Host ">>> 回滚 settings.json / Rolling back settings.json ..." -ForegroundColor Cyan
    if (Test-Path $SettingsPath) { Backup-Settings $SettingsPath }
    [void](Remove-SettingsKeys)
    Write-Host "[--] 跳过用户环境变量 (本次只回滚 settings.json)。" -ForegroundColor DarkGray
    Write-Host "     User env vars left as-is (settings.json only this run)." -ForegroundColor DarkGray
    Show-RollbackTail
}

function Action-RollbackEnv {
    Write-Host ""
    Write-Host ">>> 回滚用户环境变量 / Rolling back user env vars ..." -ForegroundColor Cyan
    Write-Host "[--] 跳过 settings.json (本次只回滚用户环境变量)。" -ForegroundColor DarkGray
    Write-Host "     settings.json left as-is (user env vars only this run)." -ForegroundColor DarkGray
    Remove-UserEnvKeys
    Show-RollbackTail
}

function Action-Status {
    Write-Host ""
    Write-Host "--- settings.json ($SettingsPath) ---" -ForegroundColor Cyan
    $settingsHas1h = $false
    $settingsHas5m = $false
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
    # 判定 + 后果说明
    if ($settingsHas1h -and $envHas1h) {
        Write-Host "判定 / VERDICT: 1h 缓存已启用 (两层都设) / ACTIVE (both layers)。" -ForegroundColor Green
        Write-Host "    含义: 桌面版和从终端启动的 Claude Code 都会发出 ttl:`"1h`"。重启后生效。" -ForegroundColor DarkGray
        Write-Host "    Meaning: both desktop and terminal-launched Claude Code will send ttl:`"1h`". Takes effect after restart." -ForegroundColor DarkGray
    } elseif ($settingsHas1h) {
        Write-Host "判定 / VERDICT: settings.json 已启用 1h (对桌面版 + CLI 通常足够) / ACTIVE (settings.json)。" -ForegroundColor Green
        Write-Host "    含义: 桌面版应已 1h; CLI 也会读 settings.json, 通常照样 1h。" -ForegroundColor DarkGray
        Write-Host "    Meaning: desktop should be 1h; CLI also reads settings.json, so it likely is 1h too." -ForegroundColor DarkGray
    } elseif ($envHas1h) {
        Write-Host "判定 / VERDICT: 仅用户环境变量启用 / PARTIAL (env only)。" -ForegroundColor Yellow
        Write-Host "    含义: 从终端启动的 Claude Code 应已 1h; 桌面版可能不读用户环境变量, 仍是 5 分钟。" -ForegroundColor DarkGray
        Write-Host "    Meaning: terminal-launched Claude Code should be 1h; the desktop app likely won't read user env vars, so it may still be 5min." -ForegroundColor DarkGray
    } else {
        Write-Host "判定 / VERDICT: 未启用 / NOT enabled。" -ForegroundColor Red
        Write-Host "    含义: 两层都没设, 缓存 TTL 仍是默认 5 分钟。运行 Install 即可。" -ForegroundColor DarkGray
        Write-Host "    Meaning: neither layer is set; cache TTL stays at the default 5 minutes. Run Install to fix." -ForegroundColor DarkGray
    }
    if ($settingsHas5m -or $envHas5m) {
        Write-Host ""
        Write-Host "注意 / NOTE: $VAR_5M 已设 (settings=$settingsHas5m, env=$envHas5m), 会强制回退到 5 分钟!" -ForegroundColor Red
        Write-Host "    用菜单 [8] Force-5m 关闭。/ Use menu [8] Force-5m to turn it off." -ForegroundColor Red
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
        Write-Host "     再点一次菜单 [8] 即可关闭。" -ForegroundColor Yellow
    }
    Write-Host "重开终端 / 重启桌面版 后生效。" -ForegroundColor DarkGray
}

function Show-NextSteps {
    Write-Host ""
    Write-Host "下一步 / NEXT STEPS:" -ForegroundColor Yellow
    Write-Host "  即便本次只改了一层, 也建议两边都重启一次, 避免遗留进程读到旧值。" -ForegroundColor Yellow
    Write-Host "  Even if you only touched one layer this run, restart BOTH to avoid stale processes." -ForegroundColor Yellow
    Write-Host "  CLI:     关掉当前终端, 新开一个再用 claude (所有终端最好都关一遍)。" -ForegroundColor Yellow
    Write-Host "           Close this terminal (ideally close ALL of them), open a NEW one." -ForegroundColor Yellow
    Write-Host "  桌面版:  托盘图标右键 -> 完全退出 (不是只关窗口), 再重新打开。" -ForegroundColor Yellow
    Write-Host "  Desktop: Tray icon -> Quit completely (not just close window), then reopen." -ForegroundColor Yellow
}

function Show-Caveat {
    Write-Host ""
    Write-Host "免责 / CAVEAT:" -ForegroundColor DarkYellow
    Write-Host "  本工具只保证 Claude Code 发出 ttl:`"1h`"。是否真按 1h 缓存/计费取决于上游:" -ForegroundColor DarkYellow
    Write-Host "  官方 API / Bedrock / Vertex 遵守; 第三方中转站需自行确认是否接受 ttl 字段。" -ForegroundColor DarkYellow
    Write-Host "  This only makes Claude Code SEND ttl:`"1h`". Whether 1h is honored depends on" -ForegroundColor DarkYellow
    Write-Host "  your upstream (official API yes; third-party relays: check their docs)." -ForegroundColor DarkYellow
}

function Show-RollbackTail {
    Write-Host ""
    Write-Host "回滚完成。重开终端 / 完全退出并重开桌面版 后生效。" -ForegroundColor Yellow
    Write-Host "Rollback done. Relaunch terminal / fully quit+reopen the desktop app to take effect." -ForegroundColor Yellow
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
    Write-Host "  [1] Install (both)                两层都写 (推荐)"
    Write-Host "      `-> 一键搞定, 桌面版和终端两边都用 1h 缓存"
    Write-Host "      `-> One-click: enable 1h cache for both desktop and terminal."
    Write-Host ""
    Write-Host "  [2] Install settings.json only    只写 settings.json"
    Write-Host "      `-> 只让桌面版的 Claude Code 用 1h 缓存, 不动系统环境变量"
    Write-Host "      `-> Enable 1h for desktop Claude only; leave system env vars alone."
    Write-Host ""
    Write-Host "  [3] Install user env vars only    只写用户环境变量"
    Write-Host "      `-> 只让从终端启动的 Claude Code 用 1h, 不改配置文件"
    Write-Host "      `-> Enable 1h for terminal-launched Claude only; don't touch the config."
    Write-Host ""
    Write-Host "  [4] Status                        查看当前状态"
    Write-Host "      `-> 看现在是不是 1h, 哪一层启用了"
    Write-Host "      `-> Check whether 1h is on and which layer enabled it."
    Write-Host ""
    Write-Host "  [5] Rollback (both)               两层都回滚 (回到默认 5 分钟)"
    Write-Host "      `-> 一键还原, 把所有改动撤掉, 回到默认 5 分钟"
    Write-Host "      `-> One-click revert: undo everything, back to the default 5 minutes."
    Write-Host ""
    Write-Host "  [6] Rollback settings.json only   只回滚 settings.json"
    Write-Host "      `-> 只撤掉对桌面版的 1h, 用户环境变量保留"
    Write-Host "      `-> Undo the desktop 1h only; keep user env vars as they are."
    Write-Host ""
    Write-Host "  [7] Rollback user env vars only   只回滚用户环境变量"
    Write-Host "      `-> 只撤掉对终端的 1h, 配置文件保留"
    Write-Host "      `-> Undo the terminal 1h only; keep the config file as it is."
    Write-Host ""
    Write-Host "  [8] Force-5m                      开关强制 5 分钟 (对比测试)"
    Write-Host "      `-> 进阶: 强行把 TTL 拉回 5 分钟做对比, 不影响 1h 配置本身"
    Write-Host "      `-> Advanced: force TTL back to 5min for A/B testing; doesn't undo your 1h config."
    Write-Host ""
    Write-Host "  [Q] Quit                          退出"
    Write-Host ""
}

# 非交互模式 / Non-interactive (AI agent) dispatch
if ($Action -ne "") {
    switch ($Action.ToLower()) {
        "install"           { Action-Install }
        "install-settings"  { Action-InstallSettings }
        "install-env"       { Action-InstallEnv }
        "status"            { Action-Status }
        "rollback"          { Action-Rollback }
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
        "2" { Action-InstallSettings }
        "3" { Action-InstallEnv }
        "4" { Action-Status }
        "5" { Action-Rollback }
        "6" { Action-RollbackSettings }
        "7" { Action-RollbackEnv }
        "8" { Action-Toggle5m }
        "Q" { Write-Host "再见 / Bye."; break }
        default { Write-Host "无效选择 / invalid choice: $choice" -ForegroundColor Red }
    }
    if ($choice -eq "Q") { break }
}
