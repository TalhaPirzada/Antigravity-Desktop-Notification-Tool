# PowerShell Uninstaller for Antigravity Desktop Notifier (Windows)
[CmdletBinding()]
param(
    [switch]$KeepConfig,
    [string]$Workspace
)

$ErrorActionPreference = "Stop"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "Uninstalling Antigravity Desktop Notifier (Windows)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$cliBin = Join-Path $scriptDir "bin\agy-notify"
$packagedExe = Join-Path $scriptDir "agy-notify.exe"
$globalHooksFile = Join-Path $env:USERPROFILE ".gemini\config\hooks.json"
$configDir = Join-Path $env:USERPROFILE ".config\antigravity-notifier"
$fallbackConfigDir = Join-Path $scriptDir ".config"
$localBinDir = Join-Path $env:USERPROFILE ".local\bin"

function Remove-HookFallback {
    param(
        [string]$HooksFile
    )
    if (-not (Test-Path $HooksFile)) {
        Write-Host "$HooksFile does not exist. Nothing to uninstall."
        return
    }
    try {
        $raw = Get-Content -Path $HooksFile -Raw -Encoding UTF8
        if ([string]::IsNullOrWhiteSpace($raw)) {
            Write-Host "antigravity-notifier was not found in $HooksFile."
            return
        }
        $data = $raw | ConvertFrom-Json
        if ($null -ne $data -and ($data.PSObject.Properties.Name -contains "antigravity-notifier")) {
            $data.PSObject.Properties.Remove("antigravity-notifier")
            $json = $data | ConvertTo-Json -Depth 10
            Set-Content -Path $HooksFile -Value $json -Encoding UTF8
            Write-Host "Successfully removed antigravity-notifier from $HooksFile." -ForegroundColor Green
        } else {
            Write-Host "antigravity-notifier was not found in $HooksFile."
        }
    } catch {
        Write-Warning "Failed to update ${HooksFile}: $_"
    }
}

function Invoke-CliUninstall {
    param(
        [switch]$WorkspaceScope
    )
    $argsList = @("uninstall")
    if ($WorkspaceScope) {
        $argsList += "--workspace"
    }

    if (Test-Path $packagedExe) {
        & $packagedExe @argsList
        return $true
    }
    if ((Test-Path $cliBin) -and (Get-Command python -ErrorAction SilentlyContinue)) {
        python "$cliBin" @argsList
        return $true
    }
    return $false
}

# 1. Remove global lifecycle hooks
Write-Host "`n[INFO] Removing Antigravity global lifecycle hooks..." -ForegroundColor Yellow
if (-not (Invoke-CliUninstall)) {
    Remove-HookFallback -HooksFile $globalHooksFile
}

# 2. Remove workspace-local hooks if requested or present
$targetWorkspace = if ($Workspace) { $Workspace } else { (Get-Location).Path }
$wsHooksFile = Join-Path $targetWorkspace ".agents\hooks.json"
if ($Workspace -or (Test-Path $wsHooksFile)) {
    Write-Host "`n[INFO] Checking workspace hooks at $wsHooksFile..." -ForegroundColor Yellow
    if (Test-Path $targetWorkspace) {
        Push-Location $targetWorkspace
        try {
            if (-not (Invoke-CliUninstall -WorkspaceScope)) {
                Remove-HookFallback -HooksFile $wsHooksFile
            }
        } finally {
            Pop-Location
        }
    } else {
        Write-Warning "Workspace directory not found: $targetWorkspace"
    }
}

# 3. Remove any CLI launcher in ~/.local/bin if present
Write-Host "`n[INFO] Checking user bin directory..." -ForegroundColor Yellow
$removedBin = $false
foreach ($name in @("agy-notify", "agy-notify.bat", "agy-notify.exe")) {
    $candidate = Join-Path $localBinDir $name
    if (Test-Path $candidate) {
        Remove-Item -Path $candidate -Force
        Write-Host "[OK] Removed $candidate" -ForegroundColor Green
        $removedBin = $true
    }
}
if (-not $removedBin) {
    Write-Host "[INFO] No launcher found in $localBinDir."
}

# 4. Remove configuration, logs, and history unless -KeepConfig is specified
Write-Host ""
if ($KeepConfig) {
    Write-Host "[INFO] Preserving configuration and logs in $configDir (-KeepConfig)." -ForegroundColor Yellow
} else {
    Write-Host "[INFO] Removing configuration, logs, and audit history..." -ForegroundColor Yellow
    $removedCfg = $false
    foreach ($dir in @($configDir, $fallbackConfigDir)) {
        if (Test-Path $dir) {
            Remove-Item -Path $dir -Recurse -Force
            Write-Host "[OK] Removed $dir" -ForegroundColor Green
            $removedCfg = $true
        }
    }
    if (-not $removedCfg) {
        Write-Host "[INFO] No configuration directory found (already removed)."
    }
}

# 5. Clean up temporary cooldown cache and payload files
Write-Host "`n[INFO] Cleaning up temporary runtime files..." -ForegroundColor Yellow
$removedTmp = 0
$tempDirs = @($env:TEMP, "C:\Temp") | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique
foreach ($tmpDir in $tempDirs) {
    foreach ($pattern in @(".agy_notifier_last_notification", "agy_notify_payload.txt", "agy_payload_*.txt")) {
        $matchedFiles = Get-ChildItem -Path $tmpDir -Filter $pattern -Force -ErrorAction SilentlyContinue
        foreach ($file in $matchedFiles) {
            Remove-Item -Path $file.FullName -Force -ErrorAction SilentlyContinue
            $removedTmp++
        }
    }
}
Write-Host "[OK] Removed $removedTmp temporary file(s)." -ForegroundColor Green

$backupHooks = "$globalHooksFile.bak"
if (Test-Path $backupHooks) {
    Write-Host "`n[INFO] Backup hooks file preserved at $backupHooks" -ForegroundColor Yellow
}

Write-Host "`n==========================================================" -ForegroundColor Green
Write-Host "Uninstallation complete. Antigravity lifecycle" -ForegroundColor Green
Write-Host "notifications have been removed." -ForegroundColor Green
Write-Host "You may delete '$scriptDir' if you no longer need the source." -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
