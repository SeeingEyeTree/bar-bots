param([string]$Bot = "candidates\CORE_v5", [string]$Dest = "")

$src = "$PSScriptRoot"

# Repo layout (2026-12-09, bar-bots; repo_layout.py has the same table): the game sees LuaUI/Widgets/<deployed>, the repo keeps the
# bot-specific folders under bots\fmp\.  Every deployed path stays as it was; only where a file comes FROM moved.
$deployMap = @{
    "stances"    = "bots\fmp\stances"
    "machines"   = "bots\fmp\machines"
    "tools"      = "bots\fmp\tools"
    "blueprints" = "bots\fmp\blueprints"
    "frozen"     = "bots\fmp\frozen"
}
function RepoPath([string]$rel) {     # "blueprints\general\x.lua" -> "<repo>\bots\fmp\blueprints\general\x.lua"
    $parts = $rel -split '\\', 2
    if ($deployMap.ContainsKey($parts[0])) {
        $rel = if ($parts.Count -gt 1) { Join-Path $deployMap[$parts[0]] $parts[1] } else { $deployMap[$parts[0]] }
    }
    return Join-Path $src $rel
}

# Locate the BAR data directory, checking common install locations.
$barCandidates = @(
    "$env:LOCALAPPDATA\Programs\Beyond-All-Reason",
    "$env:ProgramFiles\Beyond-All-Reason",
    "${env:ProgramFiles(x86)}\Beyond-All-Reason"
)
$barBase = $barCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1

if (-not $Dest -and -not $barBase) {
    Write-Error "Beyond All Reason install not found. Set `$barBase manually or install BAR to a standard location."
    exit 1
}

# -Dest <folder>: deploy somewhere else (a dry run, or another install)
$dst = if ($Dest) { $Dest } else { "$barBase\data\LuaUI\Widgets" }
Write-Host "Deploying to: $dst"
$files = @(
    "blueprint_placer.lua",
    "blueprints_data.lua",
    "blueprints\general\com_starter.lua",
    "blueprints\general\bot_starter.lua",
    "blueprints\general\mex_grid_aa_corner.lua",
    "blueprints\general\empty_grid.lua",
    "blueprints\general\VechT1_and_BotT2.lua",
    "blueprints\general\energy_grid_t1.lua",
    "blueprints\general\4AirT2.lua",
    "blueprints\general\fussion_grid_60x60.lua",
    "blueprints\general\mex_grid_t2.lua",
    "blueprints\general\prod_grid_vp.lua",
    "blueprints\general\build_order_blueprint.lua",
    "blueprints\general\mex_grid_alab.lua",
    "blueprints\general\upgrade.lua",
    "blueprints\general\energy_cell.lua",
    "blueprints\general\raider_blueprint.lua",
    "blueprints\general\ground_raider_blueprint.lua",
    "blueprints\general\bad_com_start.lua",
    "blueprints\general\line_com.lua",
    "blueprints\general\con_bot_grid.lua",
    "blueprints\general\con_bot_grid_v2.lua",
    "blueprints\general\T1Spine.lua",
    "blueprints\general\T2Spine.lua",
    "blueprints\general\T3Spine.lua",
    "metalbot_stats_tracker.lua",
    "human_control_logger.lua",
    "stance_panel.lua",
    "human_panel.lua",
    "ledger_logger.lua"
    # (bar_framework\ is copied whole below, so its modules are not listed here -- 2026-11-30)
    # (stances\ is copied whole below; the old per-file list named T1_defense / T2_defense / Late_game, which no longer exist -- 2026-11-22)
)

# The three controllers come from the bot folder (default candidates\CORE_v5 -- 2026-11-26; pass -Bot OK_BOT etc.).
# -Bot takes the repo path (bots\fmp\candidates\CORE_v5), the old MetalBot path (candidates\CORE_v5, frozen\X, OK_BOT) or a bare
# name (CORE_v5): the same lookup as repo_layout.resolve_bot.  An absolute path also works.
$botDir = $null
if ([System.IO.Path]::IsPathRooted($Bot)) { $botDir = $Bot }
else {
    foreach ($root in @("", "bots\fmp", "bots\fixtures")) {
        $c = if ($root) { Join-Path (Join-Path $src $root) $Bot } else { Join-Path $src $Bot }
        if (Test-Path $c -PathType Container) { $botDir = $c; break }
    }
    if (-not $botDir -and $Bot -notmatch '[\\/]') {
        foreach ($fam in Get-ChildItem (Join-Path $src "bots") -Directory) {
            foreach ($sub in @("candidates", "frozen")) {
                $c = Join-Path (Join-Path $fam.FullName $sub) $Bot
                if (-not $botDir -and (Test-Path $c -PathType Container)) { $botDir = $c }
            }
        }
    }
}
if (-not $botDir -or -not (Test-Path $botDir)) {
    Write-Error "Bot folder not found: $Bot (looked in the repo root, bots\fmp\, bots\fixtures\)"
    exit 1
}
$botDir = (Resolve-Path $botDir).Path
Write-Host "Bot: $botDir"

foreach ($f in $files) {
    $target = Join-Path $dst $f
    New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
    Copy-Item (RepoPath $f) $target -Force
    Write-Host "Copied $f"
}

# Everything under bar_framework\ (including behaviors\), stances\, machines\, tools\ and blueprints\general\ is copied too, so a new
# module or behavior needs no entry in the list above.  Each lands at its deployed name (LuaUI/Widgets/stances/...).
foreach ($dir in @("bar_framework", "stances", "machines", "tools", "blueprints\general")) {
    $root = Resolve-Path (RepoPath $dir) -ErrorAction SilentlyContinue
    if (-not $root) { continue }
    $root = $root.Path
    Get-ChildItem $root -Recurse -Filter *.lua | ForEach-Object {
        $rel = $_.FullName.Substring($root.Length).TrimStart('\')
        $target = Join-Path (Join-Path $dst $dir) $rel
        New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
        Copy-Item $_.FullName $target -Force
    }
    Write-Host "Copied $dir\ (all .lua)"
}

# A frozen bot (freeze_bot.py, bots\fmp\frozen\<NAME>\) brings its own framework / stances / machines / tools / blueprints: its paths
# name LuaUI/Widgets/frozen/<NAME>/..., so its folder goes there too.
if ((Split-Path (Split-Path $botDir -Parent) -Leaf) -eq "frozen") {
    $fname = Split-Path $botDir -Leaf
    $broot = $botDir
    Get-ChildItem $broot -Recurse -Filter *.lua | Where-Object { $_.DirectoryName -ne $broot } | ForEach-Object {
        $rel = $_.FullName.Substring($broot.Length).TrimStart('\')
        $target = Join-Path $dst (Join-Path "frozen\$fname" $rel)
        New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
        Copy-Item $_.FullName $target -Force
    }
    Write-Host "Copied frozen\$fname\ (its own framework)"
}

foreach ($f in @("macro_controller.lua", "lab_controller.lua", "unit_controller.lua")) {
    Copy-Item (Join-Path $botDir $f) (Join-Path $dst $f) -Force
    Write-Host "Copied $Bot\$f"
}

Write-Host "`nDone."
