# Unattended test run for the bg5etb mod.
#
# Starts the game through InfinityLoader with the autopilot flag set. The mod
# then presses Continue, walks the party to the nearest enemies, runs its
# self-test and quits the game. This script waits for the game to exit, removes
# the flag and prints the results.
#
# Usage:  powershell -ExecutionPolicy Bypass -File run-selftest.ps1 [-GameDir <path>] [-TimeoutSeconds 480]
#
# Continue loads the most recent save, so make sure that is the test save.
# The script never closes the game itself. If the run stalls, close the game by hand.

param(
    [string]$GameDir = "E:\SteamLibrary\steamapps\common\Baldur's Gate Enhanced Edition",
    [string]$SettingsFile = "$([Environment]::GetFolderPath('MyDocuments'))\Baldur's Gate - Enhanced Edition\Baldur.lua",
    [int]$TimeoutSeconds = 480
)

$ErrorActionPreference = 'Stop'
$flagSource = Join-Path $PSScriptRoot 'M_bg5eau.lua'
$flagTarget = Join-Path $GameDir 'override\M_bg5eau.lua'
$logFile    = Join-Path $GameDir 'bg5etb-selftest.log'
$gameExe    = Join-Path $GameDir 'Baldur.exe'

function Get-Game {
    Get-Process -Name Baldur -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and ($_.Path -ieq $gameExe) }
}

if (Get-Game) { Write-Output 'RESULT: the game is already running; close it first.'; exit 2 }

if (Test-Path $logFile) { Remove-Item $logFile }
Copy-Item $flagSource $flagTarget -Force
try {
    Start-Process -FilePath (Join-Path $GameDir 'InfinityLoader.exe') -WorkingDirectory $GameDir
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    Start-Sleep -Seconds 15
    while ((Get-Game) -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 3 }
    $stillRunning = [bool](Get-Game)
}
finally {
    Remove-Item $flagTarget -ErrorAction SilentlyContinue
}

if ($stillRunning) { Write-Output "RESULT: timed out after $TimeoutSeconds s; the game is still open." }
else { Write-Output 'RESULT: the game exited.' }

if (Test-Path $logFile) {
    Write-Output '--- bg5etb-selftest.log ---'
    Get-Content $logFile
}
if (Test-Path $SettingsFile) {
    Write-Output '--- BG5E Test section of Baldur.lua ---'
    Select-String -Path $SettingsFile -Pattern "'BG5E Test'" | ForEach-Object { $_.Line }
}
