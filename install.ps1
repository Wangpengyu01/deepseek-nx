<#
.SYNOPSIS
  DeepSeek Harness (DSH) 插件通用一键安装脚本 (Windows 10/11)
  支持安装：
    1) dsh-purge (已内置 DSH 0.2 {{cwd}} 兼容修复)
    2) dsh-connect-workbuddy (自动同步 npm 最新版本)
#>

[CmdletBinding()]
param(
    [ValidateSet('all', 'purge', 'workbuddy')]
    [string]$Mode = '',
    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

trap {
    Write-Host "`n    [X] 发生错误：$($_.Exception.Message)" -ForegroundColor Red
    if (-not $NonInteractive) {
        try { Read-Host "按回车键退出" } catch {}
    }
    exit 1
}

function Write-Step { param([string]$Msg) Write-Host "`n==> $Msg" -ForegroundColor Cyan }
function Write-Ok   { param([string]$Msg) Write-Host "    [OK] $Msg" -ForegroundColor Green }
function Write-Warn { param([string]$Msg) Write-Host "    [!] $Msg" -ForegroundColor Yellow }
function Write-Err  { param([string]$Msg) Write-Host "    [X] $Msg" -ForegroundColor Red }

# ---------- 1. 选择安装内容 ----------
Clear-Host
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   DeepSeek Harness (DSH) 插件通用一键安装程序 (Windows)" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  本安装器会自动探测当前电脑上的 DeepSeek Harness 环境，" -ForegroundColor Gray
Write-Host "  支持桌面端 (desktop) 与 Web 端 (web) Profile，不依赖全局 Node.js。" -ForegroundColor Gray
Write-Host ""

if (-not $Mode) {
    if ($NonInteractive) {
        $Mode = 'all'
    } else {
        Write-Host "请选择要安装的插件：" -ForegroundColor White
        Write-Host "  [1] 全部安装：dsh-purge + dsh-connect-workbuddy (推荐，默认)" -ForegroundColor Green
        Write-Host "  [2] 仅安装 dsh-purge (含 DSH 0.2 兼容修复)" -ForegroundColor White
        Write-Host "  [3] 仅安装 dsh-connect-workbuddy (接入本机 WorkBuddy 模型)" -ForegroundColor White
        $choice = Read-Host "`n请输入序号 [1/2/3，直接回车默认 1]"
        switch ($choice.Trim()) {
            '2' { $Mode = 'purge' }
            '3' { $Mode = 'workbuddy' }
            default { $Mode = 'all' }
        }
    }
}

$installPurge = ($Mode -eq 'all' -or $Mode -eq 'purge')
$installWorkbuddy = ($Mode -eq 'all' -or $Mode -eq 'workbuddy')

# ---------- 2. 探测 DSH_HOME 与 dsh.cmd / pnpm ----------
Write-Step "正在探测 DeepSeek Harness 环境..."

function Find-DshCmd {
    # A. PATH 中的 dsh / dsh.cmd
    $cmd = Get-Command dsh.cmd -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $cmd = Get-Command dsh -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source -match '\.(cmd|bat|exe)$') { return $cmd.Source }

    # B. 开始菜单与桌面快捷方式
    $lnkDirs = @(
        (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"),
        (Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs"),
        [Environment]::GetFolderPath("Desktop")
    )
    $wsh = $null
    try { $wsh = New-Object -ComObject WScript.Shell } catch {}
    foreach ($dir in $lnkDirs) {
        if (-not (Test-Path $dir)) { continue }
        $lnks = Get-ChildItem -Path $dir -Filter "*DeepSeek*.lnk" -Recurse -ErrorAction SilentlyContinue
        foreach ($lnk in $lnks) {
            if ($wsh) {
                try {
                    $target = $wsh.CreateShortcut($lnk.FullName).TargetPath
                    if ($target -and (Test-Path $target)) {
                        $installRoot = Split-Path $target -Parent
                        $candidate = Join-Path $installRoot "resources\runtime\cli\bin\dsh.cmd"
                        if (Test-Path $candidate) { return $candidate }
                    }
                } catch {}
            }
        }
    }

    # C. 注册表卸载项
    $regPaths = @(
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    foreach ($rp in $regPaths) {
        $items = Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like "*DeepSeek Harness*" }
        foreach ($item in $items) {
            $loc = $item.InstallLocation
            if (-not $loc -and $item.UninstallString) {
                if ($item.UninstallString -match '"([^"]+)"') { $loc = Split-Path $Matches[1] -Parent }
            }
            if ($loc) {
                $candidate = Join-Path $loc "resources\runtime\cli\bin\dsh.cmd"
                if (Test-Path $candidate) { return $candidate }
            }
        }
    }

    # D. 常见盘符与目录扫描
    $commonDirs = @(
        (Join-Path $env:LOCALAPPDATA "Programs\DeepSeek Harness"),
        (Join-Path $env:LOCALAPPDATA "Programs\dsh"),
        (Join-Path $env:ProgramFiles "DeepSeek Harness"),
        "C:\dsh", "D:\dsh", "E:\dsh", "F:\dsh", "G:\dsh",
        "C:\DeepSeek Harness", "D:\DeepSeek Harness", "G:\DeepSeek Harness"
    )
    foreach ($d in $commonDirs) {
        $candidate = Join-Path $d "resources\runtime\cli\bin\dsh.cmd"
        if (Test-Path $candidate) { return $candidate }
    }

    return $null
}

$dshCmd = Find-DshCmd
if (-not $dshCmd -and -not $NonInteractive) {
    Write-Warn "未自动检测到 DeepSeek Harness 安装路径。"
    $manualPath = Read-Host "请拖入或输入 DeepSeek Harness.exe（或安装目录）路径，直接回车跳过"
    if ($manualPath) {
        $manualPath = $manualPath.Trim().Trim('"')
        if (Test-Path $manualPath -PathType Leaf) { $manualPath = Split-Path $manualPath -Parent }
        $candidate = Join-Path $manualPath "resources\runtime\cli\bin\dsh.cmd"
        if (Test-Path $candidate) { $dshCmd = $candidate }
    }
}

$pnpmCmd = $null
$p = Get-Command pnpm -ErrorAction SilentlyContinue
if ($p) { $pnpmCmd = $p.Source }

if ($dshCmd) {
    Write-Ok "检测到 DSH CLI：$dshCmd"
    $dshRootDir = Split-Path (Split-Path (Split-Path (Split-Path $dshCmd -Parent) -Parent) -Parent) -Parent
    $nodeBin = Join-Path $dshRootDir "resources\runtime\bin\node.cmd"
} elseif ($pnpmCmd) {
    Write-Warn "未找到 dsh.cmd，将使用系统 pnpm：$pnpmCmd"
} else {
    Write-Err "未检测到 DeepSeek Harness (dsh.cmd) 或全局 pnpm！"
    Write-Host "  请先安装并至少启动过一次 DeepSeek Harness 桌面端或 Web 端。" -ForegroundColor Yellow
    exit 1
}

# 定位 DSH_HOME
$dshHome = $env:DSH_HOME
if (-not $dshHome) {
    $dshHome = Join-Path $env:USERPROFILE ".dsh"
}
if (-not (Test-Path $dshHome)) {
    New-Item -ItemType Directory -Path $dshHome -Force | Out-Null
}
Write-Ok "DSH_HOME 目录：$dshHome"

# 探测 Profiles
$profilesDir = Join-Path $dshHome "profiles"
if (-not (Test-Path $profilesDir)) {
    New-Item -ItemType Directory -Path $profilesDir -Force | Out-Null
}

$targetProfiles = @(Get-ChildItem -Path $profilesDir -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path (Join-Path $_.FullName "package.json") })

if ($targetProfiles.Count -eq 0) {
    Write-Warn "未在 $profilesDir 下检测到已初始化的 profile，正在自动创建 desktop profile..."
    $desktopDir = Join-Path $profilesDir "desktop"
    New-Item -ItemType Directory -Path $desktopDir -Force | Out-Null
    $initPkg = @{
        name = "dsh-profile-desktop"
        private = $true
        dependencies = @{}
        dsh = @{
            profile = @{
                bundles = @("@deepseek-ai/dsh-base", "@deepseek-ai/dsh-web-app")
            }
        }
    } | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText((Join-Path $desktopDir "package.json"), $initPkg, (New-Object System.Text.UTF8Encoding($false)))
    $targetProfiles = @(Get-Item $desktopDir)
}

Write-Ok ("目标 Profile：" + (($targetProfiles | ForEach-Object { $_.Name }) -join ", "))

# 检查运行中的 DeepSeek Harness 进程
$runningProcs = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match "DeepSeek Harness" }
if ($runningProcs) {
    Write-Warn "检测到 DeepSeek Harness 正在运行，建议先关闭以避免文件占用。"
    if (-not $NonInteractive) {
        $killAns = Read-Host "是否立即自动关闭 DeepSeek Harness？[Y/n，直接回车默认关闭]"
        if ($killAns -eq '' -or $killAns -match '^[Yy]') {
            $runningProcs | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            Write-Ok "已关闭 DeepSeek Harness 进程"
        }
    }
}

# ---------- 辅助函数：更新 profile package.json & 执行 pnpm/dsh ----------
function Update-ProfilePackageJson {
    param(
        [string]$PkgPath,
        [string]$PluginName,
        [string]$DepVersion
    )
    $bakPath = "$PkgPath.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Copy-Item -LiteralPath $PkgPath -Destination $bakPath -Force

    $pkg = Get-Content -LiteralPath $PkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $pkg.dependencies) { $pkg | Add-Member -NotePropertyName 'dependencies' -NotePropertyValue ([PSCustomObject]@{}) }
    $pkg.dependencies | Add-Member -NotePropertyName $PluginName -NotePropertyValue $DepVersion -Force

    if (-not $pkg.dsh) { $pkg | Add-Member -NotePropertyName 'dsh' -NotePropertyValue ([PSCustomObject]@{}) }
    if (-not $pkg.dsh.profile) { $pkg.dsh | Add-Member -NotePropertyName 'profile' -NotePropertyValue ([PSCustomObject]@{}) }
    if (-not $pkg.dsh.profile.bundles) { $pkg.dsh.profile | Add-Member -NotePropertyName 'bundles' -NotePropertyValue @() }

    if ($pkg.dsh.profile.bundles -notcontains $PluginName) {
        $pkg.dsh.profile.bundles += $PluginName
    }

    $json = ($pkg | ConvertTo-Json -Depth 10) + "`n"
    [System.IO.File]::WriteAllText($PkgPath, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Invoke-ProfilePnpm {
    param(
        [System.IO.DirectoryInfo]$ProfileDir,
        [string[]]$PnpmArgs
    )
    $profileName = $ProfileDir.Name
    $nmDir = Join-Path $ProfileDir.FullName "node_modules"

    $runOnce = {
        if ($dshCmd) {
            $out = & $dshCmd plugin --profile $profileName @PnpmArgs 2>&1
        } else {
            Push-Location $ProfileDir.FullName
            try { $out = & $pnpmCmd @PnpmArgs 2>&1 } finally { Pop-Location }
        }
        return ,@($LASTEXITCODE, ($out | Out-String))
    }

    $res = & $runOnce
    $code = $res[0]
    $text = $res[1]

    # 处理 pnpm store v10/v11 冲突
    if ($code -ne 0 -and $text -match 'ERR_PNPM_UNEXPECTED_STORE') {
        Write-Warn "[$profileName] 检测到旧版 pnpm store 缓存冲突，正在自动重建 node_modules..."
        if (Test-Path $nmDir) { Remove-Item -LiteralPath $nmDir -Recurse -Force }
        $res = & $runOnce
        $code = $res[0]
        $text = $res[1]
    }

    if ($code -ne 0) {
        Write-Host $text -ForegroundColor DarkGray
        throw "[$profileName] 执行依赖安装失败 (退出码 $code)"
    }
}

# ---------- 3. 准备离线 Payload（如打包为 payload.zip） ----------
$scriptRoot = $PSScriptRoot
$payloadPurgeDir = Join-Path $scriptRoot "payload\dsh-purge"
$payloadZip = Join-Path $scriptRoot "payload.zip"
$tempExtractDir = $null

if ($installPurge -and -not (Test-Path $payloadPurgeDir) -and (Test-Path $payloadZip)) {
    Write-Step "正在解压离线插件包..."
    $tempExtractDir = Join-Path $env:TEMP ("dsh-installer-" + [guid]::NewGuid().ToString("N"))
    Expand-Archive -Path $payloadZip -DestinationPath $tempExtractDir -Force
    $payloadPurgeDir = Join-Path $tempExtractDir "dsh-purge"
    if (-not (Test-Path $payloadPurgeDir)) {
        $payloadPurgeDir = $tempExtractDir
    }
}

try {
    # ---------- 4. 安装 dsh-purge ----------
    if ($installPurge) {
        Write-Step "正在安装 dsh-purge (含 DSH 0.2 兼容修复)..."
        if (-not (Test-Path (Join-Path $payloadPurgeDir "package.json"))) {
            throw "未找到离线插件文件：$payloadPurgeDir"
        }

        $pluginsDir = Join-Path $dshHome "plugins"
        $destPurgeDir = Join-Path $pluginsDir "dsh-purge"
        if (-not (Test-Path $pluginsDir)) { New-Item -ItemType Directory -Path $pluginsDir -Force | Out-Null }
        if (Test-Path $destPurgeDir) { Remove-Item -LiteralPath $destPurgeDir -Recurse -Force }

        robocopy $payloadPurgeDir $destPurgeDir /E /NFL /NDL /NJH /NJS /NC /NS /XD .git node_modules | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "复制 dsh-purge 失败 (robocopy 退出码 $LASTEXITCODE)" }
        Write-Ok "插件文件已部署至：$destPurgeDir"

        foreach ($prof in $targetProfiles) {
            $pkgPath = Join-Path $prof.FullName "package.json"
            Update-ProfilePackageJson -PkgPath $pkgPath -PluginName "dsh-purge" -DepVersion "file:../../plugins/dsh-purge"
            $oldNm = Join-Path $prof.FullName "node_modules\dsh-purge"
            if (Test-Path $oldNm) { Remove-Item -LiteralPath $oldNm -Recurse -Force }
            Invoke-ProfilePnpm -ProfileDir $prof -PnpmArgs @("install")
            Write-Ok "[$($prof.Name)] dsh-purge 安装并链接完成"
        }
    }

    # ---------- 5. 安装 dsh-connect-workbuddy ----------
    if ($installWorkbuddy) {
        Write-Step "正在安装 dsh-connect-workbuddy..."
        $wbTarget = "dsh-connect-workbuddy"
        try {
            $latestJson = Invoke-RestMethod -Uri "https://registry.npmmirror.com/dsh-connect-workbuddy/latest" -TimeoutSec 6 -ErrorAction Stop
            if ($latestJson.version) {
                $wbTarget = "dsh-connect-workbuddy@$($latestJson.version)"
                Write-Ok "获取到最新稳定版：$wbTarget"
            }
        } catch {
            try {
                $latestJson = Invoke-RestMethod -Uri "https://registry.npmjs.org/dsh-connect-workbuddy/latest" -TimeoutSec 6 -ErrorAction Stop
                if ($latestJson.version) {
                    $wbTarget = "dsh-connect-workbuddy@$($latestJson.version)"
                    Write-Ok "获取到最新稳定版：$wbTarget"
                }
            } catch {
                Write-Warn "查询最新版本超时，将直接使用默认标签安装：$wbTarget"
            }
        }

        $payloadWbDir = Join-Path $scriptRoot "payload\dsh-connect-workbuddy"
        if (-not (Test-Path $payloadWbDir) -and $tempExtractDir) {
            $candWb = Join-Path $tempExtractDir "dsh-connect-workbuddy"
            if (Test-Path $candWb) { $payloadWbDir = $candWb }
        }

        foreach ($prof in $targetProfiles) {
            $pkgPath = Join-Path $prof.FullName "package.json"
            Copy-Item -LiteralPath $pkgPath -Destination "$pkgPath.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')" -Force
            try {
                Invoke-ProfilePnpm -ProfileDir $prof -PnpmArgs @("add", $wbTarget)
                # 确保写入 bundles（防止 pnpm 直接安装未进 bundles）
                $pkg = Get-Content -LiteralPath $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($pkg.dsh -and $pkg.dsh.profile -and ($pkg.dsh.profile.bundles -notcontains "dsh-connect-workbuddy")) {
                    $pkg.dsh.profile.bundles += "dsh-connect-workbuddy"
                    [System.IO.File]::WriteAllText($pkgPath, (($pkg | ConvertTo-Json -Depth 10) + "`n"), (New-Object System.Text.UTF8Encoding($false)))
                }
                Write-Ok "[$($prof.Name)] $wbTarget 安装完成"
            } catch {
                if (Test-Path (Join-Path $payloadWbDir "package.json")) {
                    Write-Warn "[$($prof.Name)] 在线安装失败，正在切换为本地离线包安装 dsh-connect-workbuddy..."
                    $pluginsDir = Join-Path $dshHome "plugins"
                    $destWbDir = Join-Path $pluginsDir "dsh-connect-workbuddy"
                    if (-not (Test-Path $pluginsDir)) { New-Item -ItemType Directory -Path $pluginsDir -Force | Out-Null }
                    if (Test-Path $destWbDir) { Remove-Item -LiteralPath $destWbDir -Recurse -Force }
                    robocopy $payloadWbDir $destWbDir /E /NFL /NDL /NJH /NJS /NC /NS /XD .git node_modules | Out-Null
                    Update-ProfilePackageJson -PkgPath $pkgPath -PluginName "dsh-connect-workbuddy" -DepVersion "file:../../plugins/dsh-connect-workbuddy"
                    $oldNmWb = Join-Path $prof.FullName "node_modules\dsh-connect-workbuddy"
                    if (Test-Path $oldNmWb) { Remove-Item -LiteralPath $oldNmWb -Recurse -Force }
                    Invoke-ProfilePnpm -ProfileDir $prof -PnpmArgs @("install")
                    Write-Ok "[$($prof.Name)] dsh-connect-workbuddy (离线包) 安装完成"
                } else {
                    throw
                }
            }
        }
    }

    # ---------- 6. 安装后快速自检 ----------
    Write-Step "正在进行安装后自检..."
    if ($installPurge) {
        $patchYml = Get-Content -LiteralPath (Join-Path $dshHome "plugins\dsh-purge\cordis.patch.yml") -Raw -Encoding UTF8
        if ($patchYml -match '\{\{cwd\}\}') {
            Write-Warn "检测到 cordis.patch.yml 仍含 {{cwd}}，正在清理..."
            $patchYml = $patchYml -replace 'personaSuffix:.*', "personaSuffix: ''"
            [System.IO.File]::WriteAllText((Join-Path $dshHome "plugins\dsh-purge\cordis.patch.yml"), $patchYml, (New-Object System.Text.UTF8Encoding($false)))
        }
        Write-Ok "dsh-purge 配置校验通过 (无 DSH 0.2 变量冲突)"
    }

    if ($installWorkbuddy) {
        $firstProf = $targetProfiles[0]
        $wbBin = Join-Path $firstProf.FullName "node_modules\dsh-connect-workbuddy\lib\bin.js"
        if (Test-Path $wbBin) {
            Write-Ok "dsh-connect-workbuddy 入口文件就绪：$wbBin"
        }
    }

    Write-Step "安装全部完成！"
    Write-Host ""
    Write-Host "  接下来的生效步骤：" -ForegroundColor White
    Write-Host "  1. 重新打开 DeepSeek Harness 客户端（或重启 dsh web）。" -ForegroundColor Yellow
    if ($installPurge) {
        Write-Host "  2. 如需启用 dsh-purge 补丁，进入会话后点击标题旁的「dsh-purge」->「清洗」->「应用」。" -ForegroundColor Yellow
    }
    if ($installWorkbuddy) {
        Write-Host "  3. 若本机已登录 WorkBuddy，模型选择器中将自动出现 WorkBuddy 模型列表。" -ForegroundColor Yellow
    }
    Write-Host ""

    if (-not $NonInteractive) {
        try { Read-Host "按回车键退出" } catch {}
    }
}
finally {
    if ($tempExtractDir -and (Test-Path $tempExtractDir)) {
        Remove-Item -LiteralPath $tempExtractDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
