# Runs the wave bot (tests/wave_bot.tscn) headless on many seeds, then writes the balance report:
# wave_bot_report.html and wave_bot_report.csv in -Out, next to the bot results (wave_bot.jsonl) and the same
# runs as bot_balance_logs_rows.csv, with the columns of the players' balance_logs export.
#
#   .\tests\run_balance_report.ps1 -Godot "C:\path\Godot_console.exe" -Runs 20 -Waves 18
#   .\tests\run_balance_report.ps1 -Godot $godot -Runs 100 -Waves 18 -Parallel 8 -Players balance_logs_rows.csv
#
# -GameModes picks the modes to play: endless (default), campaign, nightmare, cave, inferno, dark_point, several
# with commas, or all. Every mode plays all the seeds. One mode writes to -Out, several to one folder each in -Out.
#
#   .\tests\run_balance_report.ps1 -Godot $godot -Runs 20 -GameModes all -Parallel 8
#
# -Runs N plays seeds FirstSeed .. FirstSeed + N - 1 (FirstSeed is 1 by default).
#
# -Players adds the player line (the runs of the same mode) from a CSV export of the balance_logs table or runs.jsonl files.
# -SkipBot reuses the wave_bot.jsonl already in -Out and only writes the report again.
# -FixedFps N steps the game N frames per game second without waiting for the clock, so a run goes as
# fast as the CPU allows; the bot plays the same as in real time. -FixedFps 0 runs in real time.
# Keep -Parallel at or under the number of CPU cores.
param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [int]$Runs = 20,
    [int]$FirstSeed = 1,
    [int]$Waves = 18,
    [int]$Parallel = 4,
    [int]$FixedFps = 60,
    [string[]]$GameModes = @("endless"),
    [string]$Out = (Join-Path ([System.IO.Path]::GetTempPath()) "balance_report"),
    [string[]]$Players = @(),
    [switch]$SkipBot
)

$project = Split-Path -Parent $PSScriptRoot
$known = @("campaign", "cave", "dark_point", "endless", "inferno", "nightmare")
# "a,b" comes in as one text when the script is started with powershell -File. The bot and the exporter
# only know the names in lower case.
$modes = @($GameModes | ForEach-Object { $_ -split "," } | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ } | Select-Object -Unique)
if ($modes -contains "all") { $modes = $known }
foreach ($mode in $modes) {
    if ($known -notcontains $mode) { throw "unknown game mode '$mode', use: $($known -join ', ') or all" }
}
$folders = @{}
foreach ($mode in $modes) {
    $folders[$mode] = if ($modes.Count -gt 1) { Join-Path $Out $mode } else { $Out }
    New-Item -ItemType Directory -Force (Join-Path $folders[$mode] "logs") | Out-Null
}
$engineArgs = @("--headless")
if ($FixedFps -gt 0) { $engineArgs += @("--fixed-fps", "$FixedFps") }

if (-not $SkipBot) {
    foreach ($mode in $modes) {
        $old = Join-Path $folders[$mode] "wave_bot.jsonl"
        if (Test-Path $old) { Remove-Item $old }
    }
    $running = @()
    foreach ($seed in $FirstSeed..($FirstSeed + $Runs - 1)) {
        foreach ($mode in $modes) {
            while (@($running | Where-Object { -not $_.HasExited }).Count -ge $Parallel) { Start-Sleep -Seconds 2 }
            $results = Join-Path $folders[$mode] "wave_bot.jsonl"
            $logDir = Join-Path $folders[$mode] "logs"
            $argList = $engineArgs + @("--path", "`"$project`"", "res://tests/wave_bot.tscn", "--",
                "--seed=$seed", "--waves=$Waves", "--mode=frontline", "--game-mode=$mode", "--out=`"$results`"")
            Write-Host "start $mode seed $seed"
            $running += Start-Process -FilePath $Godot -ArgumentList $argList -NoNewWindow -PassThru `
                -RedirectStandardOutput (Join-Path $logDir "seed$seed.out.txt") -RedirectStandardError (Join-Path $logDir "seed$seed.err.txt")
        }
    }
    $running | ForEach-Object { $_.WaitForExit() }
}

foreach ($mode in $modes) {
    $exportArgs = @((Join-Path $PSScriptRoot "wave_bot_export.py"), (Join-Path $folders[$mode] "wave_bot.jsonl"), "--out", $folders[$mode])
    if ($Players.Count -gt 0) { $exportArgs += @("--players") + $Players }
    python @exportArgs
    Write-Host "report: $(Join-Path $folders[$mode] 'wave_bot_report.html')"
}
