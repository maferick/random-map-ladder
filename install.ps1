$source = $PSScriptRoot
$openplanet = Join-Path $env:USERPROFILE 'OpenplanetNext'
$target = Join-Path $openplanet 'Plugins\RandomMapLadder'

if (-not (Test-Path $openplanet)) {
    Write-Host "no Openplanet folder at $openplanet; run Trackmania with Openplanet once first"
    exit 1
}

if (Test-Path $target) {
    Remove-Item -Recurse -Force $target
}

New-Item -ItemType Directory -Force $target | Out-Null
Copy-Item (Join-Path $source 'info.toml') $target
Copy-Item (Join-Path $source 'LICENSE') $target
Copy-Item -Recurse (Join-Path $source 'src') $target

Write-Host "copied to $target"
Write-Host "in game: F3 > Developer > Load plugin > Random Map Ladder (Reload plugin after changes), or restart"
