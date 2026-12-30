param(
  [string]$Scenario = "engineering-revolution/er-tests",
  [string]$TestArg = "",
  [int]$TestTicks = 3600,
  [switch]$SkipUnusedCheck,
  [switch]$EnableOptionalMods
)

$ErrorActionPreference = "Stop"

$RepoRoot    = Split-Path -Parent $PSScriptRoot
$ModSource   = Join-Path $RepoRoot "mod"
$FactorioExe = "H:\SteamLibrary\steamapps\common\Factorio\bin\x64\factorio.exe"
$TempRoot    = "H:\Temp\factorio-er"
$ModsDir     = Join-Path $TempRoot "mods"
$DataDir     = Join-Path $TempRoot "data"
$LogsDir     = Join-Path $TempRoot "logs"
$ConfigPath  = Join-Path $TempRoot "config.ini"
$ModLink     = Join-Path $ModsDir "engineering-revolution"
$LogFile     = Join-Path $LogsDir "test-run.log"

if (-not (Test-Path $FactorioExe)) {
  Write-Error "Factorio executable not found at $FactorioExe"
  exit 2
}

New-Item -ItemType Directory -Force -Path $ModsDir, $DataDir, $LogsDir | Out-Null

# Refresh junction to live mod/ directory
if (Test-Path $ModLink) {
  $item = Get-Item $ModLink -Force
  if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
    cmd /c rmdir "$ModLink" | Out-Null
  } else {
    Remove-Item -Recurse -Force $ModLink
  }
}
New-Item -ItemType Junction -Path $ModLink -Target $ModSource | Out-Null

# Isolated mod-list.json (base + engineering-revolution ONLY by default)
$optEnabled = [bool]$EnableOptionalMods
$modList = @{
  mods = @(
    @{ name = "base"; enabled = $true },
    @{ name = "elevated-rails"; enabled = $optEnabled },
    @{ name = "quality"; enabled = $optEnabled },
    @{ name = "space-age"; enabled = $optEnabled },
    @{ name = "engineering-revolution"; enabled = $true }
  )
} | ConvertTo-Json -Depth 4
Set-Content -Path (Join-Path $ModsDir "mod-list.json") -Value $modList -Encoding UTF8

# Isolated config.ini so Factorio NEVER writes to %APPDATA%\Factorio
$configContent = @"
[path]
read-data=__PATH__executable__\..\..\data
write-data=$DataDir
"@
Set-Content -Path $ConfigPath -Value $configContent -Encoding ASCII

$argsList = @(
  "-c", $ConfigPath,
  "--mod-directory", $ModsDir,
  "--test-scenario", $Scenario,
  "--test-ticks", "$TestTicks"
)
if (-not $SkipUnusedCheck) {
  $argsList += "--check-unused-prototype-data"
}
if ($TestArg -ne "") {
  $argsList += @("--test-arg", $TestArg)
}

Write-Host "[run_tests] Executing Factorio 2.1.28 headless test scenario: $Scenario"
Write-Host "[run_tests] Log: $LogFile"

$proc = Start-Process -FilePath $FactorioExe `
  -ArgumentList $argsList `
  -NoNewWindow `
  -Wait `
  -PassThru `
  -RedirectStandardOutput $LogFile `
  -RedirectStandardError (Join-Path $LogsDir "test-err.log")

$errText = Get-Content (Join-Path $LogsDir "test-err.log") -Raw -ErrorAction SilentlyContinue
if ($errText) {
  Add-Content -Path $LogFile -Value "`n--- STDERR ---`n$errText"
}

$logLines = Get-Content $LogFile -ErrorAction SilentlyContinue
$interesting = $logLines | Where-Object {
  $_ -match "\[ER-TEST\]|Error|Warning|unused|Script @|finish_test|Goodbye"
}
if ($interesting) {
  $interesting | ForEach-Object { Write-Host $_ }
} else {
  $logLines | Select-Object -Last 40 | ForEach-Object { Write-Host $_ }
}

Write-Host "[run_tests] Factorio exit code: $($proc.ExitCode)"
exit $proc.ExitCode
