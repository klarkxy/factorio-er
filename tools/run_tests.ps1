param(
  [string]$Scenario = "engineering-revolution/er-tests",
  [string]$TestArg = "",
  [int]$TestTicks = 3600,
  [switch]$SkipUnusedCheck,
  [switch]$QualityOnly,
  [switch]$EnableOptionalMods,
  [switch]$Benchmark,
  [int]$BenchmarkTicks = 1000,
  [switch]$Heavy,
  [switch]$VersionOnly,
  [string]$WorkTag = "default",
  [string]$WslDistro = "Ubuntu"
)

$ErrorActionPreference = "Stop"

if ($QualityOnly -and $EnableOptionalMods) {
  throw "[run_tests] -QualityOnly and -EnableOptionalMods are mutually exclusive; pick one preset."
}
if ($WorkTag -notmatch '^[A-Za-z0-9._-]+$') {
  throw "[run_tests] Invalid -WorkTag '$WorkTag' (allowed: A-Z, a-z, 0-9, '.', '_', '-')."
}

if (-not $PSBoundParameters.ContainsKey("TestTicks")) {
  if ($TestArg -eq "startup") { $TestTicks = 43600 }
  if ($TestArg -eq "perf_baseline") { $TestTicks = 7200 }
}

$RepoRoot  = Split-Path -Parent $PSScriptRoot
$ModSource = Join-Path $RepoRoot "mod"
$WslModSrc = ($ModSource -replace '\\', '/') -replace '^([A-Za-z]):', { "/mnt/" + $_.Groups[1].Value.ToLower() }

$TempRoot   = "H:\Temp\factorio-er"
$LogsDir    = Join-Path $TempRoot "logs"
$LogFile    = Join-Path $LogsDir "test-run-$WorkTag.log"
$LegacyLog  = Join-Path $LogsDir "test-run.log"
$WslScript  = Join-Path $TempRoot "run-wsl-$WorkTag.sh"
$WslScriptLinux = "/mnt/h/Temp/factorio-er/run-wsl-$WorkTag.sh"
New-Item -ItemType Directory -Force -Path $LogsDir | Out-Null

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

if ($VersionOnly) {
  $bashScript = @'
#!/usr/bin/env bash
set -euo pipefail
BIN="$HOME/.cache/factorio-headless-2.1.28/factorio/bin/x64/factorio"
if [ ! -x "$BIN" ]; then
  echo "[run_tests] ERROR: WSL2 headless binary not found at $BIN" >&2
  exit 2
fi
"$BIN" --version
'@ -replace "`r`n", "`n"
  [System.IO.File]::WriteAllText($WslScript, $bashScript, $utf8NoBom)
  & wsl -d $WslDistro -- bash $WslScriptLinux
  exit $LASTEXITCODE
}

function Escape-BashSingleQuoted([string]$s) {
  return "'" + ($s -replace "'", "'\''") + "'"
}

$qualityBool   = if ($QualityOnly -or $EnableOptionalMods) { "true" } else { "false" }
$spaceAgeBool  = if ($EnableOptionalMods) { "true" } else { "false" }
$presetLabel   = if ($EnableOptionalMods) { "space-age" } elseif ($QualityOnly) { "quality-only" } else { "base" }
$unusedFlag    = if ($SkipUnusedCheck) { "" } else { "--check-unused-prototype-data" }
$heavyFlag     = if ($Heavy) { "--benchmark-consistency" } else { "" }
$mode          = if ($Benchmark) { "benchmark" } else { "test-scenario" }
$wslLogPath    = "/mnt/h/Temp/factorio-er/logs/test-run-$WorkTag.log"

$preamble = @(
  "#!/usr/bin/env bash"
  "set -euo pipefail"
  "QUALITY_BOOL=$(Escape-BashSingleQuoted $qualityBool)"
  "SPACE_AGE_BOOL=$(Escape-BashSingleQuoted $spaceAgeBool)"
  "UNUSED_FLAG=$(Escape-BashSingleQuoted $unusedFlag)"
  "HEAVY_FLAG=$(Escape-BashSingleQuoted $heavyFlag)"
  "MODE=$(Escape-BashSingleQuoted $mode)"
  "SCENARIO=$(Escape-BashSingleQuoted $Scenario)"
  "TEST_ARG=$(Escape-BashSingleQuoted $TestArg)"
  "TEST_TICKS=$(Escape-BashSingleQuoted "$TestTicks")"
  "BENCH_TICKS=$(Escape-BashSingleQuoted "$BenchmarkTicks")"
  "WSL_MOD_SRC=$(Escape-BashSingleQuoted $WslModSrc)"
  "WORK_TAG=$(Escape-BashSingleQuoted $WorkTag)"
  "LOG_WIN=$(Escape-BashSingleQuoted $wslLogPath)"
) -join "`n"

$body = @'

BIN="$HOME/.cache/factorio-headless-2.1.28/factorio/bin/x64/factorio"
if [ ! -x "$BIN" ]; then
  echo "[run_tests] ERROR: WSL2 Factorio 2.1.28 headless binary missing at $BIN" >&2
  exit 2
fi

RUN_DIR="/tmp/factorio-er-run-$WORK_TAG"
MODS_DIR="$RUN_DIR/mods"
DATA_DIR="$RUN_DIR/data"
CFG="$RUN_DIR/config.ini"

mkdir -p "$MODS_DIR" "$DATA_DIR" "$(dirname "$LOG_WIN")"
ln -sfn "$WSL_MOD_SRC" "$MODS_DIR/engineering-revolution"

cat > "$MODS_DIR/mod-list.json" <<JSON
{
  "mods": [
    { "name": "base", "enabled": true },
    { "name": "elevated-rails", "enabled": $SPACE_AGE_BOOL },
    { "name": "recycler", "enabled": $QUALITY_BOOL },
    { "name": "quality", "enabled": $QUALITY_BOOL },
    { "name": "space-age", "enabled": $SPACE_AGE_BOOL },
    { "name": "engineering-revolution", "enabled": true }
  ]
}
JSON

cat > "$CFG" <<INI
[path]
read-data=__PATH__executable__/../../data
write-data=$DATA_DIR
INI

set +e
if [ "$MODE" = "benchmark" ]; then
  SAVE="$RUN_DIR/bench-save.zip"
  rm -f "$SAVE"
  CREATE_ARGS=()
  if [ -n "$UNUSED_FLAG" ]; then CREATE_ARGS+=("$UNUSED_FLAG"); fi
  "$BIN" -c "$CFG" --mod-directory "$MODS_DIR" "${CREATE_ARGS[@]}" --create "$SAVE" > "$LOG_WIN" 2>&1
  RC=$?
  if [ $RC -eq 0 ]; then
    BENCH_ARGS=("--benchmark" "$SAVE" "--benchmark-ticks" "$BENCH_TICKS")
    if [ -n "$HEAVY_FLAG" ]; then BENCH_ARGS+=("$HEAVY_FLAG"); fi
    "$BIN" -c "$CFG" --mod-directory "$MODS_DIR" "${BENCH_ARGS[@]}" >> "$LOG_WIN" 2>&1
    RC=$?
  fi
else
  EXTRA_ARGS=()
  if [ -n "$UNUSED_FLAG" ]; then EXTRA_ARGS+=("$UNUSED_FLAG"); fi
  if [ -n "$TEST_ARG" ]; then EXTRA_ARGS+=("--test-arg" "$TEST_ARG"); fi
  "$BIN" -c "$CFG" --mod-directory "$MODS_DIR" --test-scenario "$SCENARIO" --test-ticks "$TEST_TICKS" "${EXTRA_ARGS[@]}" > "$LOG_WIN" 2>&1
  RC=$?
fi
exit $RC
'@ -replace "`r`n", "`n"

[System.IO.File]::WriteAllText($WslScript, $preamble + $body, $utf8NoBom)

Write-Host "[run_tests] Executing silent WSL2 Factorio 2.1.28 headless ($mode, preset=$presetLabel, tag=$WorkTag): $Scenario"
Write-Host "[run_tests] Log: $LogFile"

& wsl -d $WslDistro -- bash $WslScriptLinux
$exitCode = $LASTEXITCODE

if ($WorkTag -eq "default" -and (Test-Path -LiteralPath $LogFile)) {
  Copy-Item -LiteralPath $LogFile -Destination $LegacyLog -Force
}

$logLines = Get-Content $LogFile -ErrorAction SilentlyContinue
$interesting = $logLines | Where-Object {
  $_ -match "\[ER-TEST\]|\[FM-|Error|Warning|unused|Script @|finish_test|Performed|avg:|min:|Goodbye|Version:"
}
if ($interesting) {
  $interesting | ForEach-Object { Write-Host $_ }
} else {
  $logLines | Select-Object -Last 40 | ForEach-Object { Write-Host $_ }
}

# The engine can return zero when it reaches a tick limit without finishing.
# Require an explicit success for test suites, but allow sandbox startup runs.
if ($exitCode -eq 0 -and -not $Benchmark -and $Scenario -eq "engineering-revolution/er-tests" -and
    -not ($logLines -match "Test passed at tick")) {
  Write-Warning "The test did not reach its end. Check the tick budget and the game log."
  $exitCode = 1
}
Write-Host "[run_tests] Factorio WSL2 headless exit code: $exitCode"
exit $exitCode
