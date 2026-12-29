# Installs the Ground Maps widget (gui_ground_maps.lua) into BAR's user widgets.   .\spectator_phi\install_ground_maps.ps1   (-Remove takes it out again)
param([switch]$Remove)
$dst = "$env:LOCALAPPDATA\Programs\Beyond-All-Reason\data\LuaUI\Widgets"
if (-not (Test-Path $dst)) { Write-Error "Beyond All Reason's widget folder not found: $dst"; exit 1 }
if ($Remove) {
    Remove-Item "$dst\gui_ground_maps.lua" -ErrorAction SilentlyContinue
    Remove-Item "$dst\ground_maps" -Recurse -ErrorAction SilentlyContinue
    Write-Host "Removed Ground Maps from $dst"; exit 0
}
New-Item -ItemType Directory -Force "$dst\ground_maps" | Out-Null
foreach ($f in "ground_math.lua", "ground_doubt.lua", "air_count.lua", "ground_picture.lua", "unit_strength.lua", "map_clock.lua", "unit_query.lua", "value_weights.lua") { Copy-Item "$PSScriptRoot\..\bar_framework\$f" "$dst\ground_maps\$f" -Force }
Copy-Item "$PSScriptRoot\gui_ground_maps.lua" "$dst\gui_ground_maps.lua" -Force
Write-Host "Installed Ground Maps to $dst"
