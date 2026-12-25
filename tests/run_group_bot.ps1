# Runs the group bot (tests/group_bot.tscn) headless for every group, block and seed, then prints
# the death rate of each group in each block next to its target.
#
#   .\tests\run_group_bot.ps1 -Godot "C:\path\Godot_console.exe"
#
# Groups: c3 (3 C units), b5 (1 B unit and 4 C), x10 (10 units of the block's roster).
# Blocks 1..6 are the blocks of three waves; block 1 has no B unit, so it has no b5 fight.
# One JSON line per fight goes to -Out.
# -FixedFps N runs each fight as fast as the CPU allows (0 runs in real time).
param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [int[]]$Seeds = (1..20),
    [string[]]$Groups = @("c3", "b5", "x10"),
    [int[]]$Blocks = (1..6),
    [int]$Parallel = 4,
    [int]$FixedFps = 60,
    [double]$DamageMult = 1.0,
    [double]$StrongDamageMult = 1.0,
    [string]$Out = "group_bot_results.jsonl"
)

$project = Split-Path -Parent $PSScriptRoot
if (Test-Path $Out) { Remove-Item $Out }
$outPath = (Resolve-Path -LiteralPath (New-Item -ItemType File -Force $Out)).Path

$engineArgs = @("--headless")
if ($FixedFps -gt 0) { $engineArgs += @("--fixed-fps", "$FixedFps") }

$jobs = @()
foreach ($g in $Groups) {
    foreach ($b in $Blocks) {
        if ($g -eq "b5" -and $b -eq 1) { continue }
        foreach ($s in $Seeds) { $jobs += , @("--group=$g", "--block=$b", "--seed=$s", "--damage-mult=$DamageMult", "--strong-damage-mult=$StrongDamageMult") }
    }
}

# One log folder per call, so several calls can run at the same time without overwriting each other.
$logDir = Join-Path ([System.IO.Path]::GetTempPath()) ("group_bot_logs_" + (Get-Date -Format "yyyyMMdd_HHmmss_fff"))
New-Item -ItemType Directory -Force $logDir | Out-Null
$running = @()
$index = 0
foreach ($job in $jobs) {
    while (@($running | Where-Object { -not $_.HasExited }).Count -ge $Parallel) { Start-Sleep -Milliseconds 500 }
    $argList = $engineArgs + @("--path", "`"$project`"", "res://tests/group_bot.tscn", "--") + $job + @("--out=`"$outPath`"")
    $index += 1
    $running += Start-Process -FilePath $Godot -ArgumentList $argList -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $logDir "run$index.out.txt") -RedirectStandardError (Join-Path $logDir "run$index.err.txt")
}
$running | ForEach-Object { $_.WaitForExit() }

# Death rate per group and block against the targets.
$targets = @{ "c3" = "0-5%"; "b5" = "0-30%"; "x10" = "55-85%" }
$rows = Get-Content $outPath | ForEach-Object { $_ | ConvertFrom-Json }
"{0,-5} {1,-6} {2,6} {3,8} {4,10} {5,8}" -f "group", "block", "fights", "deaths", "death %", "target"
foreach ($g in $Groups) {
    foreach ($b in $Blocks) {
        $set = @($rows | Where-Object { $_.group -eq $g -and $_.block -eq $b })
        if ($set.Count -eq 0) { continue }
        $deaths = @($set | Where-Object { $_.died }).Count
        "{0,-5} {1,-6} {2,6} {3,8} {4,9:N0}% {5,8}" -f $g, $b, $set.Count, $deaths, (100.0 * $deaths / $set.Count), $targets[$g]
    }
}
