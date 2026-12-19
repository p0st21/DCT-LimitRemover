param(
  [string]$GamePath = "C:\Program Files (x86)\Steam\steamapps\common\DataCenter Tycoon"
)
$ErrorActionPreference = "Stop"
$ModId = "LimitRemover"

$exe = Join-Path $GamePath "AITycoon\Binaries\Win64\AITycoon-Win64-Shipping.exe"
if (-not (Test-Path $exe)) { throw "DataCenter Tycoon not found at '$GamePath' (no $exe)" }

$src = Join-Path $PSScriptRoot $ModId
$dst = Join-Path $GamePath "DCTMods\$ModId"
New-Item -ItemType Directory -Force $dst | Out-Null

# Copy everything except the player's settings.
Get-ChildItem $src -Recurse -File | Where-Object { $_.Name -ne "config.json" } | ForEach-Object {
  $rel = $_.FullName.Substring($src.Length).TrimStart('\')
  $target = Join-Path $dst $rel
  New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
  Copy-Item $_.FullName $target -Force
}
Write-Host "Deployed $ModId to $dst. Restart the game to load it."
