param(
    [switch]$KeepStage,
    [switch]$Release
)

$ErrorActionPreference = 'Stop'

$MobileDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$StageDir = Join-Path $env:LOCALAPPDATA 'rg_apk'
$OutDir = Join-Path $MobileDir 'build\app\outputs\flutter-apk'

function Remove-TreeSafe([string]$TargetPath) {
    if (-not (Test-Path -LiteralPath $TargetPath)) {
        return
    }
    $longPath = "\\?\$TargetPath"
    & cmd.exe /c "rmdir /s /q `"$longPath`"" 2>&1 | Out-Null
    if (Test-Path -LiteralPath $TargetPath) {
        Remove-Item -LiteralPath $TargetPath -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "==> Source workspace : $MobileDir"
Write-Host "==> Staging workspace: $StageDir (non-OneDrive local disk)"

Remove-TreeSafe $StageDir
New-Item -ItemType Directory -Force $StageDir | Out-Null

# Mirror source files cleanly, excluding generated caches and any accidental "* - Copy*" duplicates.
& robocopy $MobileDir $StageDir /E /NFL /NDL /NJH /NJS /NC /NS `
    /XD build .dart_tool .gradle ephemeral 'android\.gradle' 'android\build' 'android\app\build' `
    /XF '* - Copy*' '*.iml' | Out-Null
$RoboCode = $LASTEXITCODE
if ($RoboCode -ge 8) {
    throw "robocopy failed with exit code $RoboCode"
}

# Safety check: ensure zero OneDrive ReparsePoint files exist in staging.
$ReparseFiles = Get-ChildItem -Recurse -File $StageDir | Where-Object {
    ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
}
foreach ($f in $ReparseFiles) {
    $bytes = [IO.File]::ReadAllBytes($f.FullName)
    Remove-Item -Force $f.FullName
    [IO.File]::WriteAllBytes($f.FullName, $bytes)
}

Push-Location $StageDir
try {
    Write-Host '==> Running flutter pub get in clean staging directory...'
    & flutter pub get
    if ($LASTEXITCODE -ne 0) {
        throw "flutter pub get failed with exit code $LASTEXITCODE"
    }

    $BuildModeFlag = if ($Release) { '--release' } else { '--debug' }
    Write-Host "==> Running flutter build apk $BuildModeFlag --no-tree-shake-icons..."
    & flutter build apk $BuildModeFlag --no-tree-shake-icons
    if ($LASTEXITCODE -ne 0) {
        throw "flutter build apk $BuildModeFlag failed with exit code $LASTEXITCODE"
    }

    $ApkName = if ($Release) { 'app-release.apk' } else { 'app-debug.apk' }
    $BuiltApk = Join-Path $StageDir "build\app\outputs\flutter-apk\$ApkName"
    if (-not (Test-Path $BuiltApk)) {
        throw "Expected APK not found at $BuiltApk"
    }

    New-Item -ItemType Directory -Force $OutDir | Out-Null
    $TargetApk = Join-Path $OutDir $ApkName
    Copy-Item -Force $BuiltApk $TargetApk
    $ApkInfo = Get-Item $TargetApk
    Write-Host "==> APK verified: $($ApkInfo.FullName) ($([Math]::Round($ApkInfo.Length / 1MB, 2)) MB)"
}
finally {
    Pop-Location
    if (-not $KeepStage) {
        Remove-TreeSafe $StageDir
    }
}
