# Runs the wave bot (tests/wave_bot.tscn) headless on many seeds, then writes the balance report:
# wave_bot_report.html and wave_bot_report.csv in -Out, next to the bot results (wave_bot.jsonl).
#
#   .\tests\run_balance_report.ps1 -Godot "C:\path\Godot_console.exe" -Runs 20 -Waves 30
#   .\tests\run_balance_report.ps1 -Godot $godot -Runs 100 -Waves 30 -Parallel 8 -Players balance_logs_rows.csv
#
# -Runs N plays seeds FirstSeed .. FirstSeed + N - 1 (FirstSeed is 1 by default).
#
# -Players adds the player line from a CSV export of the balance_logs table or runs.jsonl files.
# -SkipBot reuses the wave_bot.jsonl already in -Out and only writes the report again.
# -FixedFps N steps the game N frames per game second without waiting for the clock, so a run goes as
# fast as the CPU allows; the bot plays the same as in real time. -FixedFps 0 runs in real time.
# Keep -Parallel at or under the number of CPU cores.
param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [int]$Runs = 20,
    [int]$FirstSeed = 1,
    [int]$Waves = 30,
    [int]$Parallel = 4,
    [int]$FixedFps = 60,
    [string]$Out = (Join-Path ([System.IO.Path]::GetTempPath()) "balance_report"),
    [string[]]$Players = @(),
    [switch]$SkipBot
)

$project = Split-Path -Parent $PSScriptRoot
New-Item -ItemType Directory -Force $Out | Out-Null
$results = Join-Path $Out "wave_bot.jsonl"
$engineArgs = @("--headless")
if ($FixedFps -gt 0) { $engineArgs += @("--fixed-fps", "$FixedFps") }

if (-not $SkipBot) {
    if (Test-Path $results) { Remove-Item $results }
    $logDir = Join-Path $Out "logs"
    New-Item -ItemType Directory -Force $logDir | Out-Null
    $running = @()
    foreach ($seed in $FirstSeed..($FirstSeed + $Runs - 1)) {
        while (@($running | Where-Object { -not $_.HasExited }).Count -ge $Parallel) { Start-Sleep -Seconds 2 }
        $argList = $engineArgs + @("--path", "`"$project`"", "res://tests/wave_bot.tscn", "--",
            "--seed=$seed", "--waves=$Waves", "--mode=frontline", "--out=`"$results`"")
        Write-Host "start seed $seed"
        $running += Start-Process -FilePath $Godot -ArgumentList $argList -NoNewWindow -PassThru `
            -RedirectStandardOutput (Join-Path $logDir "seed$seed.out.txt") -RedirectStandardError (Join-Path $logDir "seed$seed.err.txt")
    }
    $running | ForEach-Object { $_.WaitForExit() }
}

$exportArgs = @((Join-Path $PSScriptRoot "wave_bot_export.py"), $results, "--out", $Out)
if ($Players.Count -gt 0) { $exportArgs += @("--players") + $Players }
python @exportArgs
Write-Host "report: $(Join-Path $Out 'wave_bot_report.html')"
