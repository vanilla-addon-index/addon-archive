# Writes tools\spell_table.tsv from the game client's Spell.dbc and SpellRadius.dbc
# (newest patch first): id, name, rank, and the radius in yards of each of the
# spell's three effects (empty when an effect has none). chronicle_areas.py reads
# it to name the spells in Chronicle logs (which only carry ids) and to show the
# radius the server uses next to the one measured and the one BigWigs draws.
#
# Read-only on the game folder. Needs the MPQ / DBC reader of OctoSim
# (D:\Octosim\tools\mpq.ps1, or -Mpq <path>). Run again after a game patch:
#   powershell -ExecutionPolicy Bypass -File tools\spell_table.ps1
param(
	[string]$Game = 'D:\OctoWoW',
	[string]$Mpq = 'D:\Octosim\tools\mpq.ps1'
)
$ErrorActionPreference = 'Stop'
. $Mpq
$arch = [MpqData]::Open((Join-Path $Game 'Data'))

function Open-Dbc([string]$name) {
	$from = ''
	$b = [MpqData]::Read($arch, "DBFilesClient\$name", [ref]$from)
	return New-Object Dbc -ArgumentList (, $b)
}

# SpellRadius.dbc: id, radius, radius per level, max radius
$radius = @{}
$rad = Open-Dbc 'SpellRadius.dbc'
for ($r = 0; $r -lt $rad.Records; $r++) { $radius[$rad.Int($r, 0)] = $rad.Float($r, 1) }

# Spell.dbc (1.12): name 120, rank 129, EffectRadiusIndex 88-90
$spell = Open-Dbc 'Spell.dbc'
function Get-Text($r, $f) { try { return ($spell.Str($r, $f) -replace "[`t`r`n]", ' ') } catch { return '' } }

$out = New-Object System.Text.StringBuilder
[void]$out.Append("# Spell.dbc + SpellRadius.dbc of $Game, written by tools/spell_table.ps1 on $(Get-Date -Format s)`n")
[void]$out.Append("# id`tname`trank`tradius1`tradius2`tradius3`n")
for ($r = 0; $r -lt $spell.Records; $r++) {
	$id = $spell.Int($r, 0)
	$name = Get-Text $r 120
	if (-not $name) { continue }
	$radii = @()
	for ($k = 0; $k -lt 3; $k++) {
		$ri = $spell.Int($r, 88 + $k)
		if ($ri -and $radius.ContainsKey($ri)) { $radii += [string]$radius[$ri] } else { $radii += '' }
	}
	[void]$out.Append("$id`t$name`t$(Get-Text $r 129)`t$($radii -join "`t")`n")
}
$path = Join-Path $PSScriptRoot 'spell_table.tsv'
[System.IO.File]::WriteAllText($path, $out.ToString(), (New-Object System.Text.UTF8Encoding $false))
Write-Host "$($spell.Records) spells read, written to $path"
