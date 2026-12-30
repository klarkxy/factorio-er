param(
  [string]$SourceSave = "",
  [ValidateSet("Base", "QualityOnly", "SpaceAge")]
  [string]$Preset = "Base",
  [int]$Ticks = 360,
  [string]$WorkTag = "mig",
  [string]$WslDistro = "Ubuntu"
)

$ErrorActionPreference = "Stop"

if ($Ticks -lt 300) {
  throw "[migration_check] -Ticks must be >= 300 (got $Ticks)."
}
if ($WorkTag -notmatch '^[A-Za-z0-9._-]+$') {
  throw "[migration_check] Invalid -WorkTag '$WorkTag'."
}

$RepoRoot   = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$ModSource  = Join-Path $RepoRoot "mod"
$WslModSrc  = ($ModSource -replace '\\', '/') -replace '^([A-Za-z]):', { "/mnt/" + $_.Groups[1].Value.ToLower() }

$TempRoot   = "H:\Temp\factorio-er"
$CopiesDir  = Join-Path $TempRoot "save-copies\$WorkTag-$($Preset.ToLower())"
$LogsDir    = Join-Path $TempRoot "logs"
$WslScript  = Join-Path $TempRoot "run-migration-$WorkTag-$($Preset.ToLower()).sh"
$WslScriptLinux = "/mnt/h/Temp/factorio-er/run-migration-$WorkTag-$($Preset.ToLower()).sh"

New-Item -ItemType Directory -Force -Path $CopiesDir | Out-Null
New-Item -ItemType Directory -Force -Path $LogsDir | Out-Null

$qualityBool  = if ($Preset -in @("QualityOnly", "SpaceAge")) { "true" } else { "false" }
$spaceAgeBool = if ($Preset -eq "SpaceAge") { "true" } else { "false" }
$utf8NoBom    = [System.Text.UTF8Encoding]::new($false)

function ConvertTo-WslPath([string]$winPath) {
  return (($winPath -replace '\\', '/') -replace '^([A-Za-z]):', { "/mnt/" + $_.Groups[1].Value.ToLower() })
}

function Escape-BashSingleQuoted([string]$s) {
  return "'" + ($s -replace "'", "'\''") + "'"
}

if ($SourceSave -ne "") {
  $resolvedSource = (Resolve-Path -LiteralPath $SourceSave).Path
  $beforeHash  = (Get-FileHash -LiteralPath $resolvedSource -Algorithm SHA256).Hash
  $beforeMtime = (Get-Item -LiteralPath $resolvedSource).LastWriteTimeUtc

  $copyName = "copy-" + [IO.Path]::GetFileName($resolvedSource)
  $copyWin  = Join-Path $CopiesDir $copyName
  if ($resolvedSource -ieq $copyWin) {
    throw "[migration_check] Refusing to test a save in-place; -SourceSave must be outside $CopiesDir."
  }
  Copy-Item -LiteralPath $resolvedSource -Destination $copyWin -Force

  $wslCopy = ConvertTo-WslPath $copyWin
  $logWin  = Join-Path $LogsDir "migration-external-$WorkTag-$($Preset.ToLower()).log"
  $wslLog  = ConvertTo-WslPath $logWin

  $scriptText = @(
    "#!/usr/bin/env bash"
    "set -euo pipefail"
    "BIN=`"`$HOME/.cache/factorio-headless-2.1.28/factorio/bin/x64/factorio`""
    "RUN_DIR=`"/tmp/factorio-er-mig-ext-$WorkTag-$($Preset.ToLower())`""
    "rm -rf `"`$RUN_DIR`""
    "mkdir -p `"`$RUN_DIR/mods`" `"`$RUN_DIR/data/saves`""
    "ln -sfn $(Escape-BashSingleQuoted $WslModSrc) `"`$RUN_DIR/mods/engineering-revolution`""
    "cat > `"`$RUN_DIR/mods/mod-list.json`" <<JSON"
    "{"
    "  `"mods`": ["
    "    { `"name`": `"base`", `"enabled`": true },"
    "    { `"name`": `"elevated-rails`", `"enabled`": $spaceAgeBool },"
    "    { `"name`": `"quality`", `"enabled`": $qualityBool },"
    "    { `"name`": `"space-age`", `"enabled`": $spaceAgeBool },"
    "    { `"name`": `"engineering-revolution`", `"enabled`": true }"
    "  ]"
    "}"
    "JSON"
    "cat > `"`$RUN_DIR/config.ini`" <<INI"
    "[path]"
    "read-data=__PATH__executable__/../../data"
    "write-data=`$RUN_DIR/data"
    "INI"
    "`"`$BIN`" -c `"`$RUN_DIR/config.ini`" --mod-directory `"`$RUN_DIR/mods`" --test-save $(Escape-BashSingleQuoted $wslCopy) --test-ticks $Ticks > $(Escape-BashSingleQuoted $wslLog) 2>&1"
  ) -join "`n"

  [System.IO.File]::WriteAllText($WslScript, $scriptText, $utf8NoBom)
  & wsl -d $WslDistro -- bash $WslScriptLinux
  $rc = $LASTEXITCODE

  $afterHash  = (Get-FileHash -LiteralPath $resolvedSource -Algorithm SHA256).Hash
  $afterMtime = (Get-Item -LiteralPath $resolvedSource).LastWriteTimeUtc
  if ($beforeHash -ne $afterHash -or $beforeMtime -ne $afterMtime) {
    throw "[migration_check] CRITICAL: Source save metadata/hash changed!"
  }

  $lines = Get-Content -LiteralPath $logWin
  if ($rc -ne 0 -or ($lines -match "(?i)\bError\b|Script @.*Error")) {
    $lines | Select-Object -Last 40 | ForEach-Object { Write-Host $_ }
    throw "[migration_check] Save copy load failed (exit=$rc). Log: $logWin"
  }
  Write-Host "[migration_check] PASS (external copy-only): $copyWin ($Ticks ticks, preset=$Preset, source SHA256 unchanged=$afterHash)"
  exit 0
}

$wslCopiesDir = ConvertTo-WslPath $CopiesDir
$logWin       = Join-Path $LogsDir "migration-check-$WorkTag-$($Preset.ToLower()).log"
$wslLog       = ConvertTo-WslPath $logWin

$bash = @"
#!/usr/bin/env bash
set -euo pipefail

BIN="`$HOME/.cache/factorio-headless-2.1.28/factorio/bin/x64/factorio"
if [ ! -x "`$BIN" ]; then
  echo "[migration_check] ERROR: Factorio headless binary missing at `$BIN" >&2
  exit 2
fi

WORK="/tmp/factorio-er-mig-$WorkTag-$($Preset.ToLower())"
V1_DIR="`$WORK/v1"
V2_DIR="`$WORK/v2"
COPIES_DIR=$(Escape-BashSingleQuoted $wslCopiesDir)
LOG_FILE=$(Escape-BashSingleQuoted $wslLog)
WSL_MOD_SRC=$(Escape-BashSingleQuoted $WslModSrc)

rm -rf "`$WORK"
mkdir -p "`$V1_DIR/mods/engineering-revolution" "`$V1_DIR/data/saves" "`$V1_DIR/data/scenarios/er-mig-fixture"
mkdir -p "`$V2_DIR/mods" "`$V2_DIR/data/saves" "`$V2_DIR/data/scenarios/er-mig-fixture" "`$COPIES_DIR"
: > "`$LOG_FILE"

# 1. Build authentic v0.1.0 mod snapshot (SCHEMA_VERSION = 1, no mod/migrations/)
cp -a "`$WSL_MOD_SRC/." "`$V1_DIR/mods/engineering-revolution/"
rm -rf "`$V1_DIR/mods/engineering-revolution/migrations"
cat > "`$V1_DIR/mods/engineering-revolution/scripts/util/storage.lua" <<'LUA_V1'
local M = {}
M.SCHEMA_VERSION = 1
local function ensure_table(parent, key)
  if type(parent[key]) ~= "table" then parent[key] = {} end
  return parent[key]
end
function M.ensure()
  local er = ensure_table(storage, "er")
  er.version = er.version or M.SCHEMA_VERSION
  ensure_table(er, "entities"); ensure_table(er, "grid")
  local thermal = ensure_table(er, "thermal")
  ensure_table(thermal, "chambers"); ensure_table(thermal, "smelters"); ensure_table(thermal, "recoverers"); ensure_table(thermal, "accumulators"); ensure_table(thermal, "stone_furnaces")
  local mech = ensure_table(er, "mechanical")
  ensure_table(mech, "networks"); ensure_table(mech, "node_to_net"); ensure_table(mech, "machine_state"); ensure_table(mech, "nodes")
  if mech.next_net_id == nil then mech.next_net_id = 1 end
  if mech.dirty == nil then mech.dirty = true end
  local pneu = ensure_table(er, "pneumatic")
  ensure_table(pneu, "blowers"); ensure_table(pneu, "ducts"); ensure_table(pneu, "fins"); ensure_table(pneu, "tile_airflow")
  if pneu.dirty == nil then pneu.dirty = true end
  local met = ensure_table(er, "metallurgy")
  ensure_table(met, "furnaces"); ensure_table(met, "pools"); ensure_table(met, "casters"); ensure_table(met, "mills")
  local pwr = ensure_table(er, "power")
  ensure_table(pwr, "generators"); ensure_table(pwr, "motors"); ensure_table(pwr, "heaters")
  local chem = ensure_table(er, "chemistry")
  ensure_table(chem, "stages"); ensure_table(chem, "condensers")
  local cryo = ensure_table(er, "cryogenics")
  ensure_table(cryo, "exchangers"); ensure_table(cryo, "pumps"); ensure_table(cryo, "towers")
  local opt = ensure_table(er, "optics")
  ensure_table(opt, "emitters"); ensure_table(opt, "nodes"); ensure_table(opt, "receivers"); ensure_table(opt, "render_ids")
  if opt.dirty == nil then opt.dirty = true end
  local em = ensure_table(er, "em")
  ensure_table(em, "poles"); ensure_table(em, "machines"); ensure_table(em, "tile_field")
  if em.dirty == nil then em.dirty = true end
  local he = ensure_table(er, "highenergy")
  ensure_table(he, "injectors"); ensure_table(he, "cavities"); ensure_table(he, "magnets"); ensure_table(he, "extractors"); ensure_table(he, "targets"); ensure_table(he, "rings"); ensure_table(he, "render_ids")
  if he.next_ring_id == nil then he.next_ring_id = 1 end
  if he.dirty == nil then he.dirty = true end
  local eg = ensure_table(er, "endgame")
  ensure_table(eg, "hubs")
  if eg.trials_completed == nil then eg.trials_completed = 0 end
  ensure_table(er, "milestones"); ensure_table(er, "ui")
  return er
end
function M.init() return M.ensure() end
function M.migrate() local er = M.ensure(); er.version = M.SCHEMA_VERSION; return er end
function M.get() return storage.er or M.ensure() end
return M
LUA_V1

for DIR in "`$V1_DIR" "`$V2_DIR"; do
  cat > "`$DIR/mods/mod-list.json" <<JSON
{
  "mods": [
    { "name": "base", "enabled": true },
    { "name": "elevated-rails", "enabled": $spaceAgeBool },
    { "name": "quality", "enabled": $qualityBool },
    { "name": "space-age", "enabled": $spaceAgeBool },
    { "name": "engineering-revolution", "enabled": true }
  ]
}
JSON
  cat > "`$DIR/config.ini" <<INI
[path]
read-data=__PATH__executable__/../../data
write-data=`$DIR/data
INI
done

ln -sfn "`$WSL_MOD_SRC" "`$V2_DIR/mods/engineering-revolution"

# 2. Populated factory scenario converted to a real .zip save via --scenario2map
cat > "`$V1_DIR/data/scenarios/er-mig-fixture/control.lua" <<'LUA_SCEN'
script.on_init(function()
  local s = game.surfaces[1]
  s.request_to_generate_chunks({ 0, 0 }, 3)
  s.force_generate_chunk_requests()
  local tiles = {}
  for x = -32, 32 do
    for y = -26, 26 do
      tiles[#tiles + 1] = { name = (y >= -25 and y <= -20) and "water" or "grass-1", position = { x, y } }
    end
  end
  s.set_tiles(tiles)
  for _, e in ipairs(s.find_entities({ { -32, -26 }, { 32, 26 } })) do
    if e.type ~= "character" then e.destroy() end
  end
  game.forces.player.research_all_technologies()

  local ww = assert(s.create_entity({ name = "er-waterwheel", position = { -14.5, -18.5 }, direction = defines.direction.north, force = "player", raise_built = true }))
  local a1 = assert(s.create_entity({ name = "er-mechanical-assembler", position = { -11.5, -18.5 }, direction = defines.direction.north, force = "player", raise_built = true }))
  a1.set_recipe("iron-gear-wheel"); a1.insert({ name = "iron-plate", count = 400 })
  local a2 = assert(s.create_entity({ name = "er-mechanical-assembler", position = { -8.5, -18.5 }, direction = defines.direction.north, force = "player", raise_built = true }))
  a2.set_recipe("pipe"); a2.insert({ name = "iron-plate", count = 400 })

  local cl_ww = assert(s.create_entity({ name = "er-waterwheel", position = { 0.5, -18.5 }, direction = defines.direction.north, force = "player", raise_built = true }))
  local cl = assert(s.create_entity({ name = "er-clutch", position = { 2.5, -18.5 }, direction = defines.direction.north, force = "player", raise_built = true }))
  local comb = assert(s.create_entity({ name = "constant-combinator", position = { 2.5, -16.5 }, direction = defines.direction.north, force = "player" }))
  comb.get_wire_connector(defines.wire_connector_id.circuit_red, true).connect_to(
    cl.get_wire_connector(defines.wire_connector_id.circuit_red, true), false
  )
  local cb = cl.get_or_create_control_behavior()
  cb.circuit_enable_disable = true
  cb.circuit_condition = { first_signal = { type = "virtual", name = "signal-A" }, comparator = ">", constant = 0 }
  local cl_asm = assert(s.create_entity({ name = "er-mechanical-assembler", position = { 4.5, -18.5 }, direction = defines.direction.north, force = "player", raise_built = true }))
  cl_asm.set_recipe("iron-gear-wheel"); cl_asm.insert({ name = "iron-plate", count = 200 })

  local cc = assert(s.create_entity({ name = "er-combustion-chamber", position = { -14.5, -6.5 }, force = "player", raise_built = true }))
  cc.insert({ name = "coal", count = 80 }); cc.temperature = 350
  local hp1 = assert(s.create_entity({ name = "er-heat-pipe", position = { -12.5, -6.5 }, force = "player", raise_built = true }))
  local hp2 = assert(s.create_entity({ name = "er-heat-pipe", position = { -11.5, -6.5 }, force = "player", raise_built = true }))
  hp1.temperature = 300; hp2.temperature = 260
  local sm = assert(s.create_entity({ name = "er-central-smelter", position = { -9.5, -6.5 }, force = "player", raise_built = true }))
  sm.insert({ name = "iron-ore", count = 200 }); sm.temperature = 220

  local eei = assert(s.create_entity({ name = "electric-energy-interface", position = { 10, 8 }, force = "player" }))
  eei.electric_buffer_size = 1e9; eei.power_production = 5e7 / 60; eei.energy = 1e9
  assert(s.create_entity({ name = "substation", position = { 7, 8 }, force = "player" }))
  assert(s.create_entity({ name = "er-laser-emitter", position = { 2.5, 4.5 }, direction = defines.direction.east, force = "player", raise_built = true }))
  assert(s.create_entity({ name = "er-optical-mirror", position = { 7.5, 4.5 }, direction = defines.direction.east, force = "player", raise_built = true }))
  local pr = assert(s.create_entity({ name = "er-optical-processor", position = { 7.5, 9.5 }, force = "player", raise_built = true }))
  pr.set_recipe("er-optical-precision-frame")
  pr.insert({ name = "steel-plate", count = 80 }); pr.insert({ name = "copper-plate", count = 80 }); pr.insert({ name = "advanced-circuit", count = 80 })
  assert(s.create_entity({ name = "er-joint-trial-hub", position = { -10.5, 10.5 }, force = "player", raise_built = true }))

  storage.fixture = { ww = ww, a1 = a1, a2 = a2, cl_ww = cl_ww, cl = cl, comb = comb, cl_asm = cl_asm, sm = sm, pr = pr }
end)

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  local mode = script.test_arg or "verify_v2"
  if not storage.start_tick then storage.start_tick = tick end
  local elapsed = tick - storage.start_tick

  if mode == "verify_v2" then
    if elapsed == 1 then
      local sum = remote.call("engineering_revolution", "get_storage_summary")
      assert(sum.version == 2, "Expected migrated storage.er.version == 2, got " .. tostring(sum.version))
      assert(sum.migration_count == 1, "Expected 1 migration_history entry (idempotent across guard + config_changed), got " .. tostring(sum.migration_count))
      assert(sum.entity_count == 14, "Expected all 14 placed ER entities preserved across v1->v2 migration, got " .. tostring(sum.entity_count))
      local rec = sum.migration_history[1]
      assert(rec and rec.from_version == 1 and rec.to_version == 2 and rec.source == "0.1.0_baseline_guard",
        "Unexpected migration_history entry")
    elseif elapsed == 90 then
      assert(storage.fixture.cl_asm.products_finished == 0, "Circuit-disengaged clutch leaked power after migration")
      local sec = storage.fixture.comb.get_or_create_control_behavior().sections[1]
      sec.set_slot(1, { value = { type = "virtual", name = "signal-A", quality = "normal" }, min = 1 })
    elseif elapsed >= $Ticks then
      assert(storage.fixture.a1.products_finished >= 5, "Mechanical line did not craft after migration")
      assert(storage.fixture.cl_asm.products_finished >= 2, "Circuit clutch did not engage and drive assembler after migration")
      assert(storage.fixture.sm.products_finished >= 1, "Thermal smelter did not produce after migration")
      assert(not storage.fixture.pr.disabled_by_script and (storage.fixture.pr.products_finished >= 1 or storage.fixture.pr.crafting_progress > 0.2),
        "Optical processor did not receive beam and craft after migration")
      local sum = remote.call("engineering_revolution", "get_storage_summary")
      assert(sum.version == 2 and sum.migration_count == 1, "Migration history mutated unexpectedly during runtime")
      log(string.format("[MIG-CHECK] PASS factory copy migrated v1->v2: elapsed=%d, entities=%d, mech_nets=%d, gears=%d, clutch_gears=%d, smelted=%d, optical=%d",
        elapsed, sum.entity_count, sum.mech_networks, storage.fixture.a1.products_finished, storage.fixture.cl_asm.products_finished, storage.fixture.sm.products_finished, storage.fixture.pr.products_finished))
      script.finish_test(true)
    end
  elseif mode == "verify_idempotent_v2" then
    if elapsed >= 60 then
      local sum = remote.call("engineering_revolution", "get_storage_summary")
      assert(sum.version == 2 and sum.migration_count == 0 and sum.entity_count == 14,
        "Loading native v2 save unexpectedly ran v1->v2 migration")
      log("[MIG-CHECK] PASS idempotent v2 save load verified (version=2, migration_count=0, entities=14)")
      script.finish_test(true)
    end
  end
end)
LUA_SCEN
cp -f "`$V1_DIR/data/scenarios/er-mig-fixture/control.lua" "`$V2_DIR/data/scenarios/er-mig-fixture/control.lua"

echo "=== [1/4] Generating authentic v0.1.0 Freeplay & Populated Factory source saves ===" >> "`$LOG_FILE"
"`$BIN" -c "`$V1_DIR/config.ini" --mod-directory "`$V1_DIR/mods" --create "`$WORK/source-freeplay-v010.zip" --map-gen-seed 427520 >> "`$LOG_FILE" 2>&1
"`$BIN" -c "`$V1_DIR/config.ini" --mod-directory "`$V1_DIR/mods" --scenario2map er-mig-fixture >> "`$LOG_FILE" 2>&1
"`$BIN" -c "`$V2_DIR/config.ini" --mod-directory "`$V2_DIR/mods" --scenario2map er-mig-fixture >> "`$LOG_FILE" 2>&1

SRC_FREEPLAY="`$WORK/source-freeplay-v010.zip"
SRC_FACTORY="`$V1_DIR/data/saves/er-mig-fixture.zip"
SRC_V2="`$V2_DIR/data/saves/er-mig-fixture.zip"

SHA_FP_BEFORE=`$(sha256sum "`$SRC_FREEPLAY" | awk '{print `$1}')
SHA_FAC_BEFORE=`$(sha256sum "`$SRC_FACTORY" | awk '{print `$1}')
SHA_V2_BEFORE=`$(sha256sum "`$SRC_V2" | awk '{print `$1}')

# Copy exclusively into H:\Temp\factorio-er\save-copies\...
COPY_FREEPLAY="`$COPIES_DIR/copy-freeplay-v010.zip"
COPY_FACTORY="`$COPIES_DIR/copy-factory-v010.zip"
COPY_V2="`$COPIES_DIR/copy-factory-v020.zip"
cp -f "`$SRC_FREEPLAY" "`$COPY_FREEPLAY"
cp -f "`$SRC_FACTORY" "`$COPY_FACTORY"
cp -f "`$SRC_V2" "`$COPY_V2"

echo "=== [2/4] Migrating & running Freeplay v0.1.0 copy ($Ticks ticks) ===" >> "`$LOG_FILE"
"`$BIN" -c "`$V2_DIR/config.ini" --mod-directory "`$V2_DIR/mods" --test-save "`$COPY_FREEPLAY" --test-ticks $Ticks >> "`$LOG_FILE" 2>&1

echo "=== [3/4] Migrating & running Populated Factory v0.1.0 copy ($Ticks ticks) ===" >> "`$LOG_FILE"
"`$BIN" -c "`$V2_DIR/config.ini" --mod-directory "`$V2_DIR/mods" --test-save "`$COPY_FACTORY" --test-arg verify_v2 --test-ticks $(($Ticks + 60)) >> "`$LOG_FILE" 2>&1

echo "=== [4/4] Verifying idempotent load on v2 save copy ===" >> "`$LOG_FILE"
"`$BIN" -c "`$V2_DIR/config.ini" --mod-directory "`$V2_DIR/mods" --test-save "`$COPY_V2" --test-arg verify_idempotent_v2 --test-ticks 120 >> "`$LOG_FILE" 2>&1

SHA_FP_AFTER=`$(sha256sum "`$SRC_FREEPLAY" | awk '{print `$1}')
SHA_FAC_AFTER=`$(sha256sum "`$SRC_FACTORY" | awk '{print `$1}')
SHA_V2_AFTER=`$(sha256sum "`$SRC_V2" | awk '{print `$1}')
if [ "`$SHA_FP_BEFORE" != "`$SHA_FP_AFTER" ] || [ "`$SHA_FAC_BEFORE" != "`$SHA_FAC_AFTER" ] || [ "`$SHA_V2_BEFORE" != "`$SHA_V2_AFTER" ]; then
  echo "[MIG-CHECK] ERROR: Source save hash mutated!" >> "`$LOG_FILE"
  exit 3
fi
echo "[MIG-CHECK] SOURCE_HASHES_UNCHANGED freeplay=`$SHA_FP_AFTER factory=`$SHA_FAC_AFTER" >> "`$LOG_FILE"
"@ -replace "`r`n", "`n"

[System.IO.File]::WriteAllText($WslScript, $bash, $utf8NoBom)

Write-Host "[migration_check] Running copy-only v0.1.0 -> v2 migration harness (preset=$Preset, ticks=$Ticks, copies=$CopiesDir)"
& wsl -d $WslDistro -- bash $WslScriptLinux
$rc = $LASTEXITCODE

$logLines = Get-Content -LiteralPath $logWin -ErrorAction SilentlyContinue
$summaryLines = $logLines | Where-Object {
  $_ -match "Applying migration|\[FM-STORAGE\]|\[MIG-|Error|Test passed"
}
$summaryLines | ForEach-Object { Write-Host $_ }

if ($rc -ne 0) {
  $logLines | Select-Object -Last 40 | ForEach-Object { Write-Host $_ }
  throw "[migration_check] Migration harness failed with exit code $rc (log: $logWin)"
}
if (-not ($logLines -match "0\.1\.0_baseline_guard\.lua") -or
    -not ($logLines -match "\[FM-STORAGE\] migrated schema v1 -> v2") -or
    -not ($logLines -match "\[MIG-CHECK\] PASS factory copy migrated v1->v2") -or
    -not ($logLines -match "\[MIG-CHECK\] PASS idempotent v2 save load verified") -or
    -not ($logLines -match "SOURCE_HASHES_UNCHANGED")) {
  throw "[migration_check] Missing expected migration verification markers in $logWin"
}

Write-Host "[migration_check] ALL CHECKS PASSED (preset=$Preset, log=$logWin)"
exit 0
