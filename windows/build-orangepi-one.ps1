param(
    [string]$Distro = "",
    [string]$RepoPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = "",
    [string]$Board = "orangepione",
    [string]$Branch = "current",
    [string]$Release = "jammy",
    [switch]$Server,
    [string]$BuildOpt = "image",
    [string]$IgnoreUpdates = "yes"
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    throw "未找到 wsl.exe，请先启用 WSL2 并安装 Ubuntu 22.04。"
}

if ([string]::IsNullOrWhiteSpace($Distro)) {
    $installed = @(& wsl.exe --list --quiet | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if (-not $installed) {
        throw "未找到 WSL 发行版，请先安装 Ubuntu 22.04。"
    }
    $Distro = $installed[0]
}

if (-not (Test-Path $RepoPath)) {
    throw "仓库路径不存在: $RepoPath"
}

if ([string]::IsNullOrWhiteSpace($OutputDir)) {
    $OutputDir = Join-Path (Resolve-Path (Join-Path $PSScriptRoot "..")).Path "output\windows"
}

$winRepo = ($RepoPath -replace '\\', '/')
$winOut = ($OutputDir -replace '\\', '/')

$wslRepo = (& wsl.exe -d $Distro --exec wslpath $winRepo).Trim()
if (-not $wslRepo) {
    $wslRepo = (& wsl.exe -d $Distro -u root -- wslpath $winRepo).Trim()
}
if (-not $wslRepo) {
    throw "无法将仓库路径转换为 WSL 路径: $RepoPath"
}

$wslOut = (& wsl.exe -d $Distro --exec wslpath $winOut).Trim()
if (-not $wslOut) {
    $wslOut = (& wsl.exe -d $Distro -u root -- wslpath $winOut).Trim()
}
if (-not $wslOut) {
    throw "无法将输出路径转换为 WSL 路径: $OutputDir"
}

$desktop = if ($Server) { "no" } else { "yes" }

$cmd = "BOARD='$Board' BRANCH='$Branch' BUILD_OPT='$BuildOpt' RELEASE='$Release' " +
       "BUILD_DESKTOP='$desktop' IGNORE_UPDATES='$IgnoreUpdates' OUTPUT_DIR='$wslOut' " +
       "bash '$wslRepo/windows/build-in-wsl.sh'"

Write-Host "在 WSL ($Distro) 中编译 $Board ..."
& wsl.exe -d $Distro -u root -- bash -lc $cmd

if ($LASTEXITCODE -ne 0) {
    throw "WSL 构建失败，退出码: $LASTEXITCODE"
}

Write-Host "完成，产物目录: $OutputDir"
