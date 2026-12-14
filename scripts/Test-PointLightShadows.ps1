[CmdletBinding()]
param(
    [ValidateSet('Combined', 'Point', 'Off', 'Directional')]
    [string] $Mode = 'Combined',
    [switch] $Diagnostics,
    [string] $TestRoot
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$workspace = Split-Path -Parent $repo
$fixture = Join-Path $workspace 'fetcher-simulator/test-server/procedural-synth'
$build = Join-Path $repo 'MSVC2022_64/RelWithDebInfo'
if (!$TestRoot) { $TestRoot = Join-Path $workspace 'fetcher_giza/build/point-light-shadows' }
$prototype = Join-Path $TestRoot 'prototype'
$client = Join-Path $prototype 'openmw-point-shadow-test.exe'
$profiles = Join-Path $prototype 'profiles'
$account = '127.0.0.1_25567-724b1ccd1861\ass'
$keys = Join-Path (Join-Path (Join-Path $fixture 'profiles') $account) 'mp-keys'
$settings = Join-Path (Join-Path $profiles $account) 'characters\Synth_A-37669e2014a7\config\settings.cfg'
if (Get-Process -Name openmw-test,openmw-point-shadow-test,openmw-sky-trace -ErrorAction SilentlyContinue) {
    throw 'Close the other local multiplayer client before capturing this run.'
}
$pendingShadowFocus = Join-Path $prototype 'regional-shadow-focus.next.txt'

# Refresh the client and its matching settings UI while keeping the prototype's map and profile setup.
$buildFiles = [ordered]@{
    'defaults.bin' = 'defaults.bin'
    'resources/vfs/mygui/openmw_settings_window.layout' = 'resources/vfs/mygui/openmw_settings_window.layout'
    'resources/vfs/l10n/OMWEngine/en.yaml' = 'resources/vfs/l10n/OMWEngine/en.yaml'
    'resources/shaders/compatibility/shadows_fragment.glsl' = 'resources/shaders/compatibility/shadows_fragment.glsl'
    'resources/shaders/compatibility/lighting_mode.glsl' = 'resources/shaders/compatibility/lighting_mode.glsl'
    'resources/shaders/compatibility/objects.vert' = 'resources/shaders/compatibility/objects.vert'
    'resources/shaders/compatibility/objects.frag' = 'resources/shaders/compatibility/objects.frag'
    'resources/shaders/compatibility/terrain.vert' = 'resources/shaders/compatibility/terrain.vert'
    'resources/shaders/compatibility/terrain.frag' = 'resources/shaders/compatibility/terrain.frag'
    'openmw.exe' = 'openmw-point-shadow-test.exe'
}
foreach ($path in @($settings, $keys) + @($buildFiles.Keys | ForEach-Object { Join-Path $build $_ })) {
    if (!(Test-Path -LiteralPath $path)) { throw "Test setup is missing $path" }
}
foreach ($file in $buildFiles.GetEnumerator()) {
    $source = Join-Path $build $file.Key
    $target = Join-Path $prototype $file.Value
    if (!(Test-Path -LiteralPath $target -PathType Leaf) -or
        (Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $target).Hash) {
        Copy-Item -LiteralPath $source -Destination $target -Force
    }
}

function Set-Setting([string] $Section, [string] $Key, [string] $Value) {
    $script:config = [regex]::Replace(
        $script:config, '(?m)^\[' + [regex]::Escape($Section) + '\][^\r\n]*(?:\r?\n|$)(?:(?!^\[)[\s\S])*',
        [System.Text.RegularExpressions.MatchEvaluator] {
            param($match)
            $existing = '(?m)^[ \t]*' + [regex]::Escape($Key) + '[ \t]*=[^\r\n]*\r?\n?'
            $text = [regex]::Replace($match.Value, $existing, '')
            return $text.Insert($text.IndexOf("`n") + 1, "$Key = $Value`r`n")
        })
}

$config = [IO.File]::ReadAllText($settings)
foreach ($section in @('Shaders','Shadows')) {
    if ($config -notmatch ('(?m)^\[' + $section + '\]')) { $config += "`r`n[$section]`r`n" }
}
if (Test-Path -LiteralPath $pendingShadowFocus -PathType Leaf) {
    Set-Setting 'Shadows' 'regional shadow focus' ([IO.File]::ReadAllText($pendingShadowFocus).Trim())
}
Set-Setting 'Shaders' 'clustered lighting' 'true'
foreach ($cellType in 'interiors', 'exteriors', 'quasi exteriors') {
    Set-Setting 'Shaders' "per pixel lighting in $cellType" 'true'
}
$directional = $Mode -in 'Combined', 'Directional'
$point = $Mode -in 'Combined', 'Point'
Set-Setting 'Shadows' 'enable shadows' ($directional.ToString().ToLowerInvariant())
Set-Setting 'Shadows' 'enable point light shadows' ($point.ToString().ToLowerInvariant())
# Keep the directional pass out of true interiors like Surf Giza in combined mode.
Set-Setting 'Shadows' 'enable indoor shadows' (($Mode -eq 'Directional').ToString().ToLowerInvariant())
if ($directional) {
    foreach ($casters in 'object shadows', 'actor shadows', 'player shadows') {
        Set-Setting 'Shadows' $casters 'true'
    }
}
[IO.File]::WriteAllText($settings, $config)
if (Test-Path -LiteralPath $pendingShadowFocus -PathType Leaf) {
    Remove-Item -LiteralPath $pendingShadowFocus
}

$run = Join-Path $TestRoot ('{0}-{1}' -f $Mode.ToLowerInvariant(), (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $run | Out-Null
(Get-FileHash -LiteralPath $client).Hash | Set-Content -LiteralPath (Join-Path $run 'client-sha256.txt')
$before = @{
    Path = $env:Path
    OSG_LIBRARY_PATH = $env:OSG_LIBRARY_PATH
    OPENMW_OSG_STATS_FILE = $env:OPENMW_OSG_STATS_FILE
    OPENMW_OSG_STATS_LIST = $env:OPENMW_OSG_STATS_LIST
}
$gpuProcess = $null
try {
    $env:Path = "$fixture;$($before.Path)"
    $env:OSG_LIBRARY_PATH = Join-Path $fixture 'osgPlugins-3.6.5'
    $env:OPENMW_OSG_STATS_FILE = Join-Path $run 'osg-stats.txt'
    $env:OPENMW_OSG_STATS_LIST = 'times;cameraobjects'
    $nvidia = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
    if ($nvidia) {
        $gpuProcess = Start-Process -FilePath $nvidia.Source -ArgumentList @(
            '--query-gpu=timestamp,name,driver_version,memory.used,utilization.gpu',
            '--format=csv,noheader,nounits','-l','1') -WindowStyle Hidden -PassThru `
            -RedirectStandardOutput (Join-Path $run 'gpu.csv') -RedirectStandardError (Join-Path $run 'gpu-errors.txt')
    }
    Write-Host "Running the $Mode shadow test on the local multiplayer server. Capture directory $run"
    $args = @('--connect=127.0.0.1:25567','--mp-account=ass','--mp-character="Synth A"','--mp-auto-enter=1',
        ('--mp-profile-root="{0}"' -f $profiles), ('--mp-keys-dir="{0}"' -f $keys))
    if ($Diagnostics) {
        $debugger = 'C:\Program Files (x86)\Windows Kits\10\Debuggers\x64\cdb.exe'
        $symbols = $build
        $commands = Join-Path $run 'startup-debugger.txt'
        @('sxe -c ".echo FETCHER_CPP_EXCEPTION; .exr -1; kp 25; gn" eh', 'g') |
            Set-Content -LiteralPath $commands -Encoding Ascii
        $debugArgs = @('-G', '-y', ('"{0}"' -f $symbols), '-logo', ('"{0}"' -f (Join-Path $run 'debugger.log')),
            '-cf', ('"{0}"' -f $commands), ('"{0}"' -f $client)) + $args
        $game = Start-Process -FilePath $debugger -ArgumentList $debugArgs -WorkingDirectory $prototype -Wait -PassThru
    } else {
        $game = Start-Process -FilePath $client -ArgumentList $args -WorkingDirectory $prototype -Wait -PassThru
    }
    if ($game.ExitCode -ne 0) { throw "Test client exited with code $($game.ExitCode)." }
}
finally {
    if ($gpuProcess -and !$gpuProcess.HasExited) { Stop-Process -InputObject $gpuProcess }
    foreach ($entry in $before.GetEnumerator()) {
        [Environment]::SetEnvironmentVariable($entry.Key, $entry.Value, 'Process')
    }
}
Write-Host "Capture saved in $run"
