# Installs the Spectator HUD copy with the Phi row into BAR's user widgets (replaces the game's Spectator HUD).
#   .\spectator_phi\install.ps1            install / update
#   .\spectator_phi\install.ps1 -Remove    remove it (BAR's own Spectator HUD comes back)
param([switch]$Remove)

$barCandidates = @(
    "$env:LOCALAPPDATA\Programs\Beyond-All-Reason",
    "$env:ProgramFiles\Beyond-All-Reason",
    "${env:ProgramFiles(x86)}\Beyond-All-Reason"
)
$barBase = $barCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $barBase) { Write-Error "Beyond All Reason install not found."; exit 1 }
$dst = "$barBase\data\LuaUI\Widgets"

if ($Remove) {
    Remove-Item "$dst\gui_spectator_hud_phi.lua" -ErrorAction SilentlyContinue
    Remove-Item "$dst\gui_ecostats_phi.lua" -ErrorAction SilentlyContinue
    Remove-Item "$dst\spectator_phi" -Recurse -ErrorAction SilentlyContinue
    Write-Host "Removed the phi Spectator HUD from $dst"
    exit 0
}

New-Item -ItemType Directory -Force "$dst\spectator_phi" | Out-Null
Copy-Item "$PSScriptRoot\phi_model.lua" "$dst\spectator_phi\phi_model.lua" -Force
Copy-Item "$PSScriptRoot\meq_model.lua" "$dst\spectator_phi\meq_model.lua" -Force
Copy-Item "$PSScriptRoot\gui_spectator_hud.lua" "$dst\gui_spectator_hud_phi.lua" -Force
Copy-Item "$PSScriptRoot\gui_ecostats_wrap.lua" "$dst\gui_ecostats_phi.lua" -Force
Write-Host "Installed to $dst (gui_spectator_hud_phi.lua, gui_ecostats_phi.lua, spectator_phi\phi_model.lua, meq_model.lua)"
Write-Host "In a replay: F11 -> enable 'Spectator HUD' (the Phi row is the top one; infolog says 'Using user copy')."
