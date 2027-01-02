#requires -Version 7.2
<#
Build a self-contained Windows play profile outside AppData. The launcher uses
the existing Steam installation. No changes to Steam, existing saves or mods.
The initial save is kept outside saves/ so that Continue always uses the
player's own saves. Build into a fresh directory for each new profile.
#>
param(
  [Parameter(Mandatory)][string]$Destination,
  [Parameter(Mandatory)][string]$FactorioExe,
  [uint32]$Seed = 427520,
  [switch]$QualityOnly,
  [switch]$SpaceAge,
  [switch]$PackageOnly
)
$ErrorActionPreference = 'Stop'
if ($QualityOnly -and $SpaceAge) {
  throw 'Choose at most one preset switch: -QualityOnly or -SpaceAge.'
}
$src = Join-Path (Split-Path -Parent $PSScriptRoot) 'mod'
$meta = Get-Content -LiteralPath (Join-Path $src 'info.json') -Raw | ConvertFrom-Json
if ($meta.name -ne 'engineering-revolution' -or $meta.version -notmatch '^\d+\.\d+\.\d+$') {
  throw 'Unexpected mod metadata.'
}
$exe = (Resolve-Path -LiteralPath $FactorioExe).Path
if ([IO.Path]::GetFileName($exe) -ne 'factorio.exe') { throw 'Select the Factorio executable.' }
$dest = [IO.Path]::GetFullPath($Destination)
if (Test-Path -LiteralPath $dest) {
  throw "Use a new destination. Leaving $dest unchanged."
}
if ($dest.StartsWith($src, [StringComparison]::OrdinalIgnoreCase) -or
    $dest -match '[%\r\n"]' -or $exe -match '[%\r\n"]') { throw 'Invalid profile location.' }
$mods = Join-Path $dest 'mods'
$profile = Join-Path $dest 'profile'
$install = Join-Path $dest 'start'
$slug = "$($meta.name)_$($meta.version)"
$package = Join-Path $mods "$slug.zip"
[void][IO.Directory]::CreateDirectory($mods)

# Use forward slashes in every entry, including on Windows. No developer
# scenarios, absolute paths, or intermediate assets enter the player package.
$archive = [IO.Compression.ZipFile]::Open($package, [IO.Compression.ZipArchiveMode]::Create)
$files = 0
try {
  foreach ($file in (Get-ChildItem -LiteralPath $src -Recurse -File | Sort-Object FullName)) {
    $path = [IO.Path]::GetRelativePath($src, $file.FullName).Replace('\', '/')
    if ($path.StartsWith('scenarios/er-tests/') -or $path.StartsWith('graphics/pilot/') -or $path.StartsWith('.') -or
        $path -notmatch '\.(lua|json|png|cfg|ogg|txt|jpg)$') { continue }
    if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Link in source: $path" }
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
      $archive, $file.FullName, "$slug/$path", [IO.Compression.CompressionLevel]::Optimal)
    $files++
  }
} finally {
  $archive.Dispose()
}
$archive = [IO.Compression.ZipFile]::OpenRead($package)
try {
  foreach ($key in @('info.json','control.lua','data.lua','scenarios/er-sandbox/control.lua','locale/zh-CN/engineering-revolution.cfg')) {
    if (-not $archive.GetEntry("$slug/$key")) { throw "Incomplete archive: $key" }
  }
  if ($archive.Entries.Count -ne $files) { throw 'Archive count mismatch.' }
} finally { $archive.Dispose() }
Write-Output "Package $package ($files files)"
if ($PackageOnly) { return }

[void][IO.Directory]::CreateDirectory($profile)
[void][IO.Directory]::CreateDirectory($install)
$active = @('base', $meta.name)
if ($QualityOnly) { $active += @('recycler', 'quality') }
if ($SpaceAge) { $active += @('recycler', 'elevated-rails', 'quality', 'space-age') }
$all = @('base', 'recycler', 'quality', 'elevated-rails', 'space-age', $meta.name)
@{ mods=@($all | ForEach-Object { @{name=$_;enabled=($_ -in $active)} }) } |
  ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $mods 'mod-list.json') -Encoding utf8NoBOM
$cfg = Join-Path $install 'config.ini'
@('[path]', 'read-data=__PATH__executable__/../../data', "write-data=$profile",
  '[general]', 'locale=zh-CN', '[other]', 'check-updates=false') |
  Set-Content -LiteralPath $cfg -Encoding utf8NoBOM
$save = Join-Path $install 'Riverside.zip'
function Invoke-FactorioCheck([string[]]$Arguments, [string]$LogName) {
  $stdout = Join-Path $install "$LogName.log"
  $stderr = Join-Path $install "$LogName.err"
  $quoted = @('-c', ('"' + $cfg + '"'), '--mod-directory', ('"' + $mods + '"')) + $Arguments
  $proc = Start-Process -FilePath $exe -ArgumentList $quoted -WorkingDirectory $dest -WindowStyle Hidden -PassThru -Wait -RedirectStandardOutput $stdout -RedirectStandardError $stderr
  if ($proc.ExitCode -ne 0 -or (Select-String -LiteralPath $stdout -Pattern 'Error |FAIL:' -Quiet)) {
    throw "Factorio check $LogName failed. See $stdout"
  }
}
Invoke-FactorioCheck -Arguments @('--create', ('"' + $save + '"'), '--map-gen-seed', "$Seed", '--check-unused-prototype-data') -LogName 'create'
if (-not (Test-Path -LiteralPath $save)) { throw 'Missing starter save.' }
Invoke-FactorioCheck -Arguments @('--test-save', ('"' + $save + '"'), '--test-ticks','240') -LogName 'load'
Invoke-FactorioCheck -Arguments @('--test-scenario','engineering-revolution/er-sandbox','--test-ticks','720') -LogName 'sandbox'

$gameCommand = Join-Path $install 'play.cmd'
$run = @(
  '@echo off',
  'setlocal',
  'set "SteamAppId=427520"',
  'set "SteamGameId=427520"',
  ('set "game=' + $exe + '"'),
  'set "args="',
  'if /I "%~1"=="new" set args=--load-game "%~dp0Riverside.zip"',
  'if /I "%~1"=="sandbox" set args=--load-scenario engineering-revolution/er-sandbox',
  'start "" /D "%~dp0" "%game%" -c "%~dp0config.ini" --mod-directory "%~dp0..\mods" %args%',
  'endlocal'
)
if ($exe -match '[^\x20-\x7e]') { $run = @('@chcp 65001 >nul') + $run }
$run | Set-Content -LiteralPath $gameCommand -Encoding utf8NoBOM
$shell = New-Object -ComObject WScript.Shell
foreach ($entry in @(
    @('异星工厂：巨构 · 继续游戏','menu','进入主菜单，从个人存档继续。'),
    @('异星工厂：巨构 · 标准开局','new','新开一局，标准地图与虫群。请另存自己的进度。'),
    @('异星工厂：巨构 · 互动沙盒','sandbox','直接前往六个工区，观察风力生产线和火箭发射。')
)) {
  $path = Join-Path $dest ($entry[0] + '.lnk')
  $link = $shell.CreateShortcut($path)
  $link.TargetPath = $gameCommand
  $link.Arguments = $entry[1]
  $link.Description = $entry[2]
  $link.WorkingDirectory = $install
  $link.WindowStyle = 7
  $link.IconLocation = "$exe,0"
  $link.Save()
  $check = $shell.CreateShortcut($path)
  if ($check.TargetPath -ne $gameCommand -or $check.Arguments -ne $entry[1]) {
    throw "Shortcut failed verification: $path"
  }
}
Write-Output "Ready: $dest (seed $Seed, Space Age $SpaceAge)"
