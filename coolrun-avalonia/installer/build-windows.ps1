# CoolRun for Windows —— 一键出安装包
#
# 在 Windows 上跑（需要 .NET SDK 10 和 NSIS）：
#   winget install NSIS.NSIS        # 或 choco install nsis
#   pwsh installer\build-windows.ps1 -Version 0.1.0
#
# 产物：dist\CoolRun-Setup-<版本>.exe

param(
    [string]$Version = "0.1.0",
    [switch]$SkipPublish
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root "CoolRun.Avalonia.csproj"
$dist = Join-Path $root "dist"
$publishDir = Join-Path $dist "win-x64"

Write-Host "==> CoolRun $Version" -ForegroundColor Cyan

if (-not $SkipPublish) {
    Write-Host "==> dotnet publish (win-x64, self-contained, single file)" -ForegroundColor Cyan

    if (Test-Path $publishDir) {
        Remove-Item $publishDir -Recurse -Force
    }

    dotnet publish $project `
        -c Release `
        -r win-x64 `
        --self-contained true `
        -p:PublishSingleFile=true `
        -p:DebugType=none `
        -p:Version=$Version `
        -o $publishDir

    if ($LASTEXITCODE -ne 0) {
        throw "dotnet publish 失败"
    }
}

$exe = Join-Path $publishDir "CoolRun.exe"
if (-not (Test-Path $exe)) {
    throw "找不到 $exe，发布步骤没产出可执行文件"
}

# 打包前先跑一遍页面自检：XAML 写错要在这里拦住，而不是装到别人机器上才发现
# 注意 CoolRun.exe 是 GUI 子系统程序，直接 & 调用不会等待，必须 Start-Process -Wait
Write-Host "==> 冒烟自检（构造全部页面）" -ForegroundColor Cyan
$env:COOLRUN_SMOKE = "1"
$smokeLog = Join-Path $dist "smoke.log"
$proc = Start-Process -FilePath $exe -Wait -PassThru -RedirectStandardOutput $smokeLog
Remove-Item Env:\COOLRUN_SMOKE

if (Test-Path $smokeLog) {
    Get-Content $smokeLog | Write-Host
}

if ($proc.ExitCode -ne 0) {
    throw "冒烟自检失败（exit=$($proc.ExitCode)），先修页面再打包。日志：$smokeLog"
}

$makensis = Get-Command makensis -ErrorAction SilentlyContinue
if (-not $makensis) {
    Write-Warning "没找到 makensis，跳过安装包，只保留绿色版：$publishDir"
    Write-Warning "装一下再跑：winget install NSIS.NSIS"
    exit 0
}

Write-Host "==> makensis" -ForegroundColor Cyan
# 装在盘上的体积，写进控制面板「应用和功能」的大小列
$sizeKb = [math]::Round(((Get-ChildItem $publishDir -Recurse -File | Measure-Object -Property Length -Sum).Sum) / 1KB)
Push-Location (Join-Path $root "installer")
try {
    makensis /DVERSION=$Version /DDIST_SIZE_KB=$sizeKb CoolRun.nsi
    if ($LASTEXITCODE -ne 0) {
        throw "makensis 失败"
    }
}
finally {
    Pop-Location
}

$setup = Join-Path $dist "CoolRun-Setup-$Version.exe"
if (Test-Path $setup) {
    $size = [math]::Round((Get-Item $setup).Length / 1MB, 1)
    Write-Host "==> 完成：$setup ($size MB)" -ForegroundColor Green
}
else {
    throw "makensis 跑完了但没看到 $setup"
}
