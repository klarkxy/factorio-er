param(
  [ValidateSet("Base", "QualityOnly", "SpaceAge")]
  [string]$Preset = "Base",
  [int]$BenchmarkTicks = 1000,
  [int]$BenchmarkRuns = 2,
  [switch]$ParseOnly,
  [string]$WorkTag = "perf",
  [string]$WslDistro = "Ubuntu"
)

$ErrorActionPreference = "Stop"

if ($WorkTag -notmatch '^[A-Za-z0-9._-]+$') {
  throw "[perf_baseline] Invalid -WorkTag '$WorkTag'."
}

$RepoRoot  = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$ModSource = Join-Path $RepoRoot "mod"
$WslModSrc = ($ModSource -replace '\\', '/') -replace '^([A-Za-z]):', { "/mnt/" + $_.Groups[1].Value.ToLower() }

$TempRoot  = "H:\Temp\factorio-er"
$PerfDir   = Join-Path $TempRoot "perf"
$LogsDir   = Join-Path $TempRoot "logs"
New-Item -ItemType Directory -Force -Path $PerfDir | Out-Null
New-Item -ItemType Directory -Force -Path $LogsDir | Out-Null

$presetSlug   = $Preset.ToLower()
$qualityBool  = if ($Preset -in @("QualityOnly", "SpaceAge")) { "true" } else { "false" }
$spaceAgeBool = if ($Preset -eq "SpaceAge") { "true" } else { "false" }

$WslScript      = Join-Path $TempRoot "run-perf-$WorkTag-$presetSlug.sh"
$WslScriptLinux = "/mnt/h/Temp/factorio-er/run-perf-$WorkTag-$presetSlug.sh"
$BuildLogWin    = Join-Path $LogsDir "perf-build-$WorkTag-$presetSlug.log"
$BenchDirWin    = Join-Path $PerfDir "$WorkTag-$presetSlug"
$JsonOutWin     = Join-Path $PerfDir "perf-baseline-$presetSlug-$WorkTag.json"
New-Item -ItemType Directory -Force -Path $BenchDirWin | Out-Null

function ConvertTo-WslPath([string]$winPath) {
  return (($winPath -replace '\\', '/') -replace '^([A-Za-z]):', { "/mnt/" + $_.Groups[1].Value.ToLower() })
}
function Escape-BashSingleQuoted([string]$s) {
  return "'" + ($s -replace "'", "'\''") + "'"
}

$wslBuildLog = ConvertTo-WslPath $BuildLogWin
$wslBenchDir = ConvertTo-WslPath $BenchDirWin
$utf8NoBom   = [System.Text.UTF8Encoding]::new($false)

$cases = @(
  @{ id = "a0_empty_world";       category = "idle_baseline";        save = "perf_empty.zip";      ticks = $BenchmarkTicks;        desc = "Flat arena, 0 ER entities (engine floor)" },
  @{ id = "a1_idle_1000";         category = "idle_baseline";        save = "perf_idle.zip";       ticks = $BenchmarkTicks;        desc = "1,000 placed ER entities, 0 fuel/inputs/RPM (idle overhead)" },
  @{ id = "b1_steady_100";        category = "steady_full_load";     save = "perf_stress100.zip";  ticks = $BenchmarkTicks;        desc = "~105 active ER entities across all domains" },
  @{ id = "b2_steady_1000";       category = "steady_full_load";     save = "perf_stress1000.zip"; ticks = $BenchmarkTicks;        desc = "~1,005 active ER entities across all domains" },
  @{ id = "c_burst_build_delete"; category = "burst_build_delete";   save = "perf_burst.zip";      ticks = $BenchmarkTicks;        desc = "~1,005 active base + cyclic +210/-210 ER entity build & teardown" },
  @{ id = "d_disconnect_reconn";  category = "disconnect_reconnect"; save = "perf_reconnect.zip";  ticks = $BenchmarkTicks;        desc = "~1,005 active base + cyclic 39-link shaft/heat/optics tear & reconnect" },
  @{ id = "e1_sustained_1000t";   category = "sustained_run_trend";  save = "perf_sustained.zip";  ticks = 1000;                   desc = "~1,005 active ER entities sustained 1,000 ticks (0-16.7s)" },
  @{ id = "e2_sustained_3000t";   category = "sustained_run_trend";  save = "perf_sustained.zip";  ticks = 3000;                   desc = "~1,005 active ER entities sustained 3,000 ticks (0-50.0s)" },
  @{ id = "e3_sustained_6000t";   category = "sustained_run_trend";  save = "perf_sustained.zip";  ticks = 6000;                   desc = "~1,005 active ER entities sustained 6,000 ticks (0-100.0s)" }
)

$benchCommands = foreach ($c in $cases) {
  $cid = $c.id
  $sv  = $c.save
  $tk  = $c.ticks
  "`"`$BIN`" -c `"`$RUN_DIR/config.ini`" --mod-directory `"`$RUN_DIR/mods`" --benchmark `"`$RUN_DIR/data/saves/$sv`" --benchmark-ticks $tk --benchmark-runs $BenchmarkRuns > `"`$BENCH_OUT/$cid.log`" 2>&1"
}

$bash = @"
#!/usr/bin/env bash
set -euo pipefail

BIN="`$HOME/.cache/factorio-headless-2.1.28/factorio/bin/x64/factorio"
if [ ! -x "`$BIN" ]; then
  echo "[perf_baseline] ERROR: Factorio headless binary missing at `$BIN" >&2
  exit 2
fi

RUN_DIR="/tmp/factorio-er-perf-$WorkTag-$presetSlug"
BENCH_OUT=$(Escape-BashSingleQuoted $wslBenchDir)
WSL_MOD_SRC=$(Escape-BashSingleQuoted $WslModSrc)
BUILD_LOG=$(Escape-BashSingleQuoted $wslBuildLog)

rm -rf "`$RUN_DIR"
mkdir -p "`$RUN_DIR/mods" "`$RUN_DIR/data/saves" "`$RUN_DIR/data/scenarios" "`$BENCH_OUT"
ln -sfn "`$WSL_MOD_SRC" "`$RUN_DIR/mods/engineering-revolution"
: > "`$BUILD_LOG"

cat > "`$RUN_DIR/mods/mod-list.json" <<JSON
{
  "mods": [
    { "name": "base", "enabled": true },
    { "name": "elevated-rails", "enabled": $spaceAgeBool },
    { "name": "recycler", "enabled": $qualityBool },
    { "name": "quality", "enabled": $qualityBool },
    { "name": "space-age", "enabled": $spaceAgeBool },
    { "name": "engineering-revolution", "enabled": true }
  ]
}
JSON

cat > "`$RUN_DIR/config.ini" <<INI
[path]
read-data=__PATH__executable__/../../data
write-data=`$RUN_DIR/data
INI

# Generate 7 deterministic .zip benchmark saves via --scenario2map reusing scenarios/er-tests/perf.lua
mkdir -p "`$RUN_DIR/data/scenarios/perf_empty" "`$RUN_DIR/data/scenarios/perf_idle" \
         "`$RUN_DIR/data/scenarios/perf_stress100" "`$RUN_DIR/data/scenarios/perf_stress1000" \
         "`$RUN_DIR/data/scenarios/perf_burst" "`$RUN_DIR/data/scenarios/perf_reconnect" \
         "`$RUN_DIR/data/scenarios/perf_sustained"

cat > "`$RUN_DIR/data/scenarios/perf_empty/control.lua" <<'LUA'
local perf = require("__engineering-revolution__/scenarios/er-tests/perf")
script.on_init(function() perf.setup_empty(game.surfaces[1]) end)
LUA

cat > "`$RUN_DIR/data/scenarios/perf_idle/control.lua" <<'LUA'
local perf = require("__engineering-revolution__/scenarios/er-tests/perf")
script.on_init(function() perf.setup_idle_factory(game.surfaces[1], 1000) end)
LUA

cat > "`$RUN_DIR/data/scenarios/perf_stress100/control.lua" <<'LUA'
local perf = require("__engineering-revolution__/scenarios/er-tests/perf")
script.on_init(function() perf.setup_active_factory(game.surfaces[1], 100, false) end)
LUA

cat > "`$RUN_DIR/data/scenarios/perf_stress1000/control.lua" <<'LUA'
local perf = require("__engineering-revolution__/scenarios/er-tests/perf")
script.on_init(function() perf.setup_active_factory(game.surfaces[1], 1000, false) end)
LUA

cat > "`$RUN_DIR/data/scenarios/perf_burst/control.lua" <<'LUA'
local perf = require("__engineering-revolution__/scenarios/er-tests/perf")
script.on_init(function()
  perf.setup_active_factory(game.surfaces[1], 1000, true)
  storage.perf_burst_entities = {}
end)
script.on_event(defines.events.on_tick, function(e) perf.burst_step(e.tick) end)
LUA

cat > "`$RUN_DIR/data/scenarios/perf_reconnect/control.lua" <<'LUA'
local perf = require("__engineering-revolution__/scenarios/er-tests/perf")
script.on_init(function()
  perf.setup_active_factory(game.surfaces[1], 1000, false)
  storage.perf_link_specs = perf.collect_reconnect_links(game.surfaces[1])
  storage.perf_links_severed = false
end)
script.on_event(defines.events.on_tick, function(e) perf.reconnect_step(e.tick) end)
LUA

cat > "`$RUN_DIR/data/scenarios/perf_sustained/control.lua" <<'LUA'
local perf = require("__engineering-revolution__/scenarios/er-tests/perf")
script.on_init(function() perf.setup_active_factory(game.surfaces[1], 1000, false) end)
script.on_event(defines.events.on_tick, function(e) perf.topup_step(e.tick) end)
LUA

for SCEN in perf_empty perf_idle perf_stress100 perf_stress1000 perf_burst perf_reconnect perf_sustained; do
  "`$BIN" -c "`$RUN_DIR/config.ini" --mod-directory "`$RUN_DIR/mods" --scenario2map "`$SCEN" >> "`$BUILD_LOG" 2>&1
done

$($benchCommands -join "`n")
"@ -replace "`r`n", "`n"

if (-not $ParseOnly) {
  [System.IO.File]::WriteAllText($WslScript, $bash, $utf8NoBom)

  Write-Host "[perf_baseline] Building 7 deterministic saves & running 9 native --benchmark passes (preset=$Preset, runs=$BenchmarkRuns)..."
  & wsl -d $WslDistro -- bash $WslScriptLinux
  if ($LASTEXITCODE -ne 0) {
    Get-Content -LiteralPath $BuildLogWin -ErrorAction SilentlyContinue | Select-Object -Last 40 | ForEach-Object { Write-Host $_ }
    throw "[perf_baseline] Headless benchmark execution failed (exit=$LASTEXITCODE)"
  }
} else {
  Write-Host "[perf_baseline] Re-parsing existing benchmark logs in $BenchDirWin (expected runs=$BenchmarkRuns)..."
}

$versionLine = (Get-Content -LiteralPath $BuildLogWin | Where-Object { $_ -match "Factorio 2\." } | Select-Object -First 1)
$results = @()
$byId = @{}

foreach ($c in $cases) {
  $cid     = $c.id
  $caseLog = Join-Path $BenchDirWin "$cid.log"
  $text    = Get-Content -LiteralPath $caseLog

  $runAvg  = @()
  $runMin  = @()
  $runMax  = @()
  $totalMs = @()

  foreach ($line in $text) {
    if ($line -match "Performed\s+(\d+)\s+updates\s+in\s+(-?[0-9.]+)\s+ms") {
      $totalMs += [double]$Matches[2]
    }
    if ($line -match "avg:\s*(-?[0-9.]+)\s*ms,\s*min:\s*(-?[0-9.]+)\s*ms,\s*max:\s*(-?[0-9.]+)\s*ms") {
      $runAvg += [double]$Matches[1]
      $runMin += [double]$Matches[2]
      $runMax += [double]$Matches[3]
    }
  }
  if ($runAvg.Count -ne $BenchmarkRuns -or $totalMs.Count -ne $BenchmarkRuns) {
    throw "[perf_baseline] Expected $BenchmarkRuns parsed benchmark runs in $caseLog (got avg=$($runAvg.Count), total=$($totalMs.Count))"
  }

  $meanAvg   = [Math]::Round(($runAvg | Measure-Object -Average).Average, 4)
  $meanTotal = [Math]::Round(($totalMs | Measure-Object -Average).Average, 3)
  $bestAvg   = [Math]::Round(($runAvg | Measure-Object -Minimum).Minimum, 4)
  $minTick   = [Math]::Round(($runMin | Measure-Object -Minimum).Minimum, 4)
  $maxTick   = [Math]::Round(($runMax | Measure-Object -Maximum).Maximum, 4)
  $effUps    = if ($meanAvg -gt 0) { [Math]::Round(1000.0 / $meanAvg, 1) } else { 0.0 }

  $entry = [ordered]@{
    id              = $cid
    category        = $c.category
    description     = $c.desc
    benchmark_ticks = $c.ticks
    benchmark_runs  = $runAvg.Count
    mean_total_ms   = $meanTotal
    mean_avg_ms     = $meanAvg
    best_avg_ms     = $bestAvg
    min_ms          = $minTick
    max_ms          = $maxTick
    effective_ups   = $effUps
    per_run_avg_ms  = $runAvg
  }
  $results += $entry
  $byId[$cid] = $entry
}

$t1000 = $byId["e1_sustained_1000t"].mean_total_ms
$t3000 = $byId["e2_sustained_3000t"].mean_total_ms
$t6000 = $byId["e3_sustained_6000t"].mean_total_ms
$sustainedWindows = [ordered]@{
  ticks_1_to_1000_ms_per_tick    = [Math]::Round($t1000 / 1000.0, 4)
  ticks_1001_to_3000_ms_per_tick = [Math]::Round(($t3000 - $t1000) / 2000.0, 4)
  ticks_3001_to_6000_ms_per_tick = [Math]::Round(($t6000 - $t3000) / 3000.0, 4)
}

$payload = [ordered]@{
  factorio_header         = ($versionLine -as [string]).Trim()
  preset                  = $Preset
  default_benchmark_ticks = $BenchmarkTicks
  benchmark_runs          = $BenchmarkRuns
  work_tag                = $WorkTag
  cases                   = $results
  sustained_window_trend  = $sustainedWindows
}

$payload | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $JsonOutWin -Encoding utf8NoBOM

Write-Host ""
Write-Host ("{0,-24} {1,7} {2,10} {3,10} {4,10} {5,10} {6,12}" -f "Case", "Ticks", "MeanAvgMs", "BestAvgMs", "MinMs", "MaxMs", "EffectiveUPS")
Write-Host ("-" * 91)
foreach ($r in $results) {
  Write-Host ("{0,-24} {1,7} {2,10:F3} {3,10:F3} {4,10:F3} {5,10:F3} {6,12:F1}" -f $r.id, $r.benchmark_ticks, $r.mean_avg_ms, $r.best_avg_ms, $r.min_ms, $r.max_ms, $r.effective_ups)
}
Write-Host ""
Write-Host ("[perf_baseline] Sustained marginal trend (ms/tick): 1..1000={0:F3}, 1001..3000={1:F3}, 3001..6000={2:F3}" -f `
  $sustainedWindows.ticks_1_to_1000_ms_per_tick, `
  $sustainedWindows.ticks_1001_to_3000_ms_per_tick, `
  $sustainedWindows.ticks_3001_to_6000_ms_per_tick)
Write-Host "[perf_baseline] Structured JSON saved to: $JsonOutWin"
exit 0
