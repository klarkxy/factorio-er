<#
.SYNOPSIS
  Opt-in helper to deploy Engineering Revolution (`mod/`) into your local Windows
  Factorio mods folder (`%APPDATA%\Factorio\mods\engineering-revolution`).

.DESCRIPTION
  Does NOT run automatically during tests or CI. Run this script manually when
  you want to play the mod in your local desktop Factorio 2.1.28+ installation.

  By default, creates a Windows directory junction pointing directly at `mod/`
  so edits take effect immediately. Use `-Copy` to make a standalone copy instead,
  or `-Remove` to cleanly unlink/remove the local deployment.

.EXAMPLE
  pwsh -File .\tools\deploy_local.ps1
  pwsh -File .\tools\deploy_local.ps1 -Copy
  pwsh -File .\tools\deploy_local.ps1 -Remove
#>
param(
  [switch]$Copy,
  [switch]$Remove,
  [string]$FactorioModsDir = (Join-Path $env:APPDATA "Factorio\mods"),
  [string]$ModFolderName = "engineering-revolution"
)

$ErrorActionPreference = "Stop"

$RepoRoot  = Split-Path -Parent $PSScriptRoot
$SourceDir = Join-Path $RepoRoot "mod"
$TargetDir = Join-Path $FactorioModsDir $ModFolderName

if (-not (Test-Path (Join-Path $SourceDir "info.json"))) {
  throw "Could not find mod/info.json at '$SourceDir'. Run from the factorio-er repository."
}

if ($Remove) {
  if (Test-Path $TargetDir) {
    $item = Get-Item -LiteralPath $TargetDir -Force
    if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
      cmd /c rmdir "$TargetDir" | Out-Null
      Write-Host "[deploy_local] Removed junction: $TargetDir"
    } else {
      Remove-Item -LiteralPath $TargetDir -Recurse -Force
      Write-Host "[deploy_local] Removed directory: $TargetDir"
    }
  } else {
    Write-Host "[deploy_local] Nothing to remove at $TargetDir"
  }
  exit 0
}

if (-not (Test-Path $FactorioModsDir)) {
  New-Item -ItemType Directory -Force -Path $FactorioModsDir | Out-Null
}

if (Test-Path $TargetDir) {
  $existing = Get-Item -LiteralPath $TargetDir -Force
  if ($existing.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
    cmd /c rmdir "$TargetDir" | Out-Null
  } else {
    Remove-Item -LiteralPath $TargetDir -Recurse -Force
  }
}

if ($Copy) {
  Copy-Item -Path $SourceDir -Destination $TargetDir -Recurse -Force
  Write-Host "[deploy_local] Copied '$SourceDir' -> '$TargetDir'"
} else {
  New-Item -ItemType Junction -Path $TargetDir -Target $SourceDir | Out-Null
  Write-Host "[deploy_local] Created junction '$TargetDir' -> '$SourceDir'"
}

Write-Host "[deploy_local] Done! Launch Factorio 2.1.28+ and enable 'Engineering Revolution' in Mods."
