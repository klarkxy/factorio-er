<#
.SYNOPSIS
  Opt-in helper to deploy Engineering Revolution (`mod/`) into your local Windows
  Factorio mods folder (`%APPDATA%\Factorio\mods\engineering-revolution`).

.DESCRIPTION
  Does NOT run automatically during tests or CI. Run this script manually when
  you want to play the mod in your local desktop Factorio 2.1.28+ installation.

  By default, creates a Windows directory junction pointing directly at `mod/`
  so edits take effect immediately. Use `-Copy` to make a standalone staged copy
  instead, `-Remove` to cleanly unlink/remove a tool-managed deployment, and
  `-Force` to override ownership safety checks on pre-existing unmanaged targets.

.EXAMPLE
  pwsh -File .\tools\deploy_local.ps1
  pwsh -File .\tools\deploy_local.ps1 -Copy
  pwsh -File .\tools\deploy_local.ps1 -Remove
#>
param(
  [switch]$Copy,
  [switch]$Remove,
  [switch]$Force,
  [string]$FactorioModsDir = (Join-Path $env:APPDATA "Factorio\mods"),
  [string]$ModFolderName = "engineering-revolution"
)

$ErrorActionPreference = "Stop"
$MarkerName = ".er-deployed-by-tool"

function Normalize-FullPath([string]$PathValue) {
  if ([string]::IsNullOrWhiteSpace($PathValue)) {
    throw "Path argument cannot be empty."
  }
  $full = [System.IO.Path]::GetFullPath($PathValue)
  $root = [System.IO.Path]::GetPathRoot($full)
  if ($full.Length -gt $root.Length) {
    $full = $full.TrimEnd('\', '/')
  }
  return $full
}

function Resolve-LinkTargetPath([System.IO.FileSystemInfo]$Item) {
  $parentDir = Split-Path -Parent $Item.FullName
  if ([string]::IsNullOrWhiteSpace($parentDir)) {
    $parentDir = [System.IO.Path]::GetPathRoot($Item.FullName)
  }

  $rawTarget = $null
  if ($Item.PSObject.Methods.Name -contains "ResolveLinkTarget") {
    try {
      $resolved = $Item.ResolveLinkTarget($true)
      if ($null -ne $resolved) {
        $rawTarget = $resolved.FullName
      }
    } catch {
      $rawTarget = $null
    }
  }

  if ([string]::IsNullOrWhiteSpace($rawTarget) -and $Item.Target) {
    $rawTarget = if ($Item.Target -is [array]) { [string]$Item.Target[0] } else { [string]$Item.Target }
  }

  if ([string]::IsNullOrWhiteSpace($rawTarget)) {
    return $null
  }

  $clean = $rawTarget -replace '^\\\?\?\\', ''
  if ([System.IO.Path]::IsPathRooted($clean)) {
    return Normalize-FullPath $clean
  }
  return Normalize-FullPath ([System.IO.Path]::GetFullPath($clean, $parentDir))
}

function Resolve-CanonicalPath([string]$PathValue) {
  $current = Normalize-FullPath $PathValue
  $hops = 0

  while ($hops -lt 16) {
    $root = [System.IO.Path]::GetPathRoot($current)
    $rel  = $current.Substring($root.Length).Trim('\', '/')
    if ([string]::IsNullOrEmpty($rel)) {
      return $current
    }

    $parts = $rel -split '[\\/]+'
    $prefix = $root.TrimEnd('\')
    $expanded = $false

    for ($i = 0; $i -lt $parts.Length; $i++) {
      $prefix = Join-Path ($prefix + '\') $parts[$i]
      if (-not (Test-Path -LiteralPath $prefix)) {
        break
      }
      $info = Get-Item -LiteralPath $prefix -Force
      if ($info.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        $linkDest = Resolve-LinkTargetPath $info
        if (-not [string]::IsNullOrWhiteSpace($linkDest)) {
          $tail = if ($i + 1 -lt $parts.Length) { ($parts[($i + 1)..($parts.Length - 1)] -join '\') } else { "" }
          $current = if ([string]::IsNullOrEmpty($tail)) { $linkDest } else { Normalize-FullPath (Join-Path $linkDest $tail) }
          $hops++
          $expanded = $true
          break
        }
      }
    }

    if (-not $expanded) {
      return $current
    }
  }

  throw "Reparse point resolution exceeded 16 hops for '$PathValue'."
}

function Test-PathEqualOrInside([string]$Candidate, [string]$Ancestor) {
  $cmp = [System.StringComparison]::OrdinalIgnoreCase
  if ($Candidate.Equals($Ancestor, $cmp)) { return $true }
  $prefix = $Ancestor.TrimEnd('\') + '\'
  return $Candidate.StartsWith($prefix, $cmp)
}

function Remove-ReparsePointSafely([string]$PathValue) {
  $info = Get-Item -LiteralPath $PathValue -Force
  if (-not ($info.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
    throw "Refusing to unlink non-reparse path '$PathValue'."
  }
  if ($info.PSIsContainer) {
    [System.IO.Directory]::Delete($PathValue, $false)
  } else {
    [System.IO.File]::Delete($PathValue)
  }
}

# 1. Strict single-folder-name validation (reject path traversal, separators, empty, '.', '..')
if ([string]::IsNullOrWhiteSpace($ModFolderName) -or
    $ModFolderName -eq "." -or
    $ModFolderName -eq ".." -or
    $ModFolderName -notmatch '^[A-Za-z0-9._-]+$') {
  throw "Invalid -ModFolderName '$ModFolderName'. Must be a single folder name matching '^[A-Za-z0-9._-]+$'."
}

# 2. Resolve PowerShell-relative paths & canonical real paths (never bypassable, even with -Force!)
if ([string]::IsNullOrWhiteSpace($FactorioModsDir)) {
  throw "-FactorioModsDir cannot be empty."
}
$modsProviderPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($FactorioModsDir)

$RepoRoot  = Normalize-FullPath (Split-Path -Parent $PSScriptRoot)
$SourceDir = Normalize-FullPath (Join-Path $RepoRoot "mod")
$ModsDir   = Normalize-FullPath $modsProviderPath
$TargetDir = Normalize-FullPath (Join-Path $ModsDir $ModFolderName)

if (-not (Test-Path -LiteralPath (Join-Path $SourceDir "info.json"))) {
  throw "Could not find mod/info.json at '$SourceDir'. Run from the factorio-er repository."
}

$targetParent = Normalize-FullPath (Split-Path -Parent $TargetDir)
if (-not $targetParent.Equals($ModsDir, [System.StringComparison]::OrdinalIgnoreCase)) {
  throw "Refusing target '$TargetDir': must be a direct child of '$ModsDir'."
}

$CanonicalRepoRoot  = Resolve-CanonicalPath $RepoRoot
$CanonicalSourceDir = Resolve-CanonicalPath $SourceDir
$CanonicalModsDir   = Resolve-CanonicalPath $ModsDir
$CanonicalTargetDir = Normalize-FullPath (Join-Path $CanonicalModsDir $ModFolderName)

foreach ($cand in @($TargetDir, $CanonicalTargetDir)) {
  foreach ($protected in @($RepoRoot, $SourceDir, $CanonicalRepoRoot, $CanonicalSourceDir)) {
    if ((Test-PathEqualOrInside $cand $protected) -or (Test-PathEqualOrInside $protected $cand)) {
      throw "Refusing target '$TargetDir' (real '$CanonicalTargetDir'): overlaps with repository '$RepoRoot' (real '$CanonicalRepoRoot')."
    }
  }
}

function Assert-SafeToRemoveExisting([string]$ExistingPath) {
  $item = Get-Item -LiteralPath $ExistingPath -Force
  $isReparse = [bool]($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)

  if ($isReparse) {
    $resolvedLink = Resolve-LinkTargetPath $item
    $matchesSource = $false
    if (-not [string]::IsNullOrWhiteSpace($resolvedLink)) {
      try {
        $canonLink = Resolve-CanonicalPath $resolvedLink
        $matchesSource = $canonLink.Equals($CanonicalSourceDir, [System.StringComparison]::OrdinalIgnoreCase) -or
                         $resolvedLink.Equals($SourceDir, [System.StringComparison]::OrdinalIgnoreCase)
      } catch {
        $matchesSource = $false
      }
    }
    if (-not $matchesSource -and -not $Force) {
      throw "Refusing to remove existing junction/symlink '$ExistingPath' (points to '$resolvedLink', not '$CanonicalSourceDir'). Re-run with -Force to override."
    }
    return "reparse"
  }

  if (-not $item.PSIsContainer) {
    if (-not $Force) {
      throw "Refusing to remove existing file '$ExistingPath'. Re-run with -Force to override."
    }
    return "file"
  }

  $markerPath = Join-Path $ExistingPath $MarkerName
  if (-not (Test-Path -LiteralPath $markerPath) -and -not $Force) {
    throw "Refusing to remove unmanaged directory '$ExistingPath' (missing '$MarkerName'). Re-run with -Force to override."
  }
  return "dir"
}

function Remove-ExistingTarget([string]$ExistingPath, [string]$Kind) {
  if ($Kind -eq "reparse") {
    Remove-ReparsePointSafely $ExistingPath
  } elseif ($Kind -eq "file") {
    [System.IO.File]::Delete($ExistingPath)
  } else {
    Remove-Item -LiteralPath $ExistingPath -Recurse -Force
  }
}

# 3. Handle -Remove cleanly
if ($Remove) {
  if (Test-Path -LiteralPath $TargetDir) {
    $kind = Assert-SafeToRemoveExisting $TargetDir
    Remove-ExistingTarget $TargetDir $kind
    Write-Host "[deploy_local] Removed $kind deployment: $TargetDir"
  } else {
    Write-Host "[deploy_local] Nothing to remove at $TargetDir"
  }
  exit 0
}

if (-not (Test-Path -LiteralPath $ModsDir)) {
  New-Item -ItemType Directory -Force -Path $ModsDir | Out-Null
}

# 4. Deploy via staged -Copy or safe Junction
if ($Copy) {
  $existingKind = $null
  if (Test-Path -LiteralPath $TargetDir) {
    $existingKind = Assert-SafeToRemoveExisting $TargetDir
  }

  $stageDir  = Normalize-FullPath (Join-Path $ModsDir ("." + $ModFolderName + ".staging-" + [System.Guid]::NewGuid().ToString("N")))
  $backupDir = Normalize-FullPath (Join-Path $ModsDir ("." + $ModFolderName + ".backup-"  + [System.Guid]::NewGuid().ToString("N")))
  $movedOld  = $false

  try {
    Copy-Item -LiteralPath $SourceDir -Destination $stageDir -Recurse -Force
    Set-Content -LiteralPath (Join-Path $stageDir $MarkerName) -Value "Managed by factorio-er/tools/deploy_local.ps1" -Encoding utf8NoBOM

    if ($existingKind -eq "reparse") {
      Remove-ReparsePointSafely $TargetDir
    } elseif ($null -ne $existingKind) {
      Move-Item -LiteralPath $TargetDir -Destination $backupDir -Force
      $movedOld = $true
      # Re-verify ownership on the moved backup BEFORE swapping/deleting (closes TOCTOU window)
      $backupKind = Assert-SafeToRemoveExisting $backupDir
      if ($backupKind -eq "reparse") {
        throw "Refusing unexpected reparse point swapped into '$backupDir'."
      }
    }

    Move-Item -LiteralPath $stageDir -Destination $TargetDir -Force

    if ($movedOld -and (Test-Path -LiteralPath $backupDir)) {
      $finalBackupKind = Assert-SafeToRemoveExisting $backupDir
      Remove-ExistingTarget $backupDir $finalBackupKind
    }
  } catch {
    if (Test-Path -LiteralPath $stageDir) {
      Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ($movedOld -and -not (Test-Path -LiteralPath $TargetDir) -and (Test-Path -LiteralPath $backupDir)) {
      Move-Item -LiteralPath $backupDir -Destination $TargetDir -Force -ErrorAction SilentlyContinue
    }
    throw
  }

  Write-Host "[deploy_local] Staged and copied '$SourceDir' -> '$TargetDir'"
} else {
  if (Test-Path -LiteralPath $TargetDir) {
    $existingKind = Assert-SafeToRemoveExisting $TargetDir
    Remove-ExistingTarget $TargetDir $existingKind
  }
  New-Item -ItemType Junction -Path $TargetDir -Target $SourceDir | Out-Null
  Write-Host "[deploy_local] Created junction '$TargetDir' -> '$SourceDir'"
}

Write-Host "[deploy_local] Done! Launch Factorio 2.1.28+ and enable 'Engineering Revolution' in Mods."
