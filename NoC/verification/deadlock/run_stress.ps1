param(
    [string]$RtlRoot="",
    [int]$Seed=5020, [int]$Runs=5, [int]$Batches=8,
    [int]$HoldCycles=64, [int]$GapCycles=4096, [int]$QuietCycles=256
)
$ErrorActionPreference='Stop'
if ($Runs -lt 1 -or $Seed -lt 1 -or $Batches -lt 1 -or $Batches -gt 170 -or $HoldCycles -lt 0 -or $QuietCycles -lt 1 -or $GapCycles -le $HoldCycles) { throw 'Check runner arguments. GapCycles must exceed HoldCycles.' }
if (!$RtlRoot) {
    foreach ($candidate in @($PSScriptRoot, "$PSScriptRoot\..", "$PSScriptRoot\..\..", "$HOME\Downloads\NoC_Unit_Test")) {
        if (Test-Path (Join-Path $candidate 'rtl_only.f')) { $RtlRoot=$candidate; break }
    }
}
if (!$RtlRoot) { throw 'Use -RtlRoot pointing to the folder containing rtl_only.f and rtl.' }
$RtlRoot=(Resolve-Path -LiteralPath $RtlRoot).Path
$list=Join-Path $RtlRoot 'rtl_only.f'
$rtl=@(Get-Content -LiteralPath $list | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^(//|#)' } | ForEach-Object { (Resolve-Path -LiteralPath (Join-Path $RtlRoot $_)).Path })
Write-Host "Using RTL from $RtlRoot"
foreach ($cmd in 'vlib','vlog','vsim') { Get-Command $cmd -ErrorAction Stop | Out-Null }
$out=Join-Path $PSScriptRoot ('results_' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Path $out | Out-Null
Write-Host "Logs saved in $out"
Push-Location $out
try {
    vlib work
    if ($LASTEXITCODE -ne 0) { throw 'vlib failed' }
    vlog -sv @rtl ../tb_deadlock_stress.sv
    if ($LASTEXITCODE -ne 0) { throw 'Compilation failed' }
    for ($i=0; $i -lt $Runs; $i++) {
        $s=$Seed+$i
        $log="stress_$s.log"
        vsim -c -onfinish stop -l $log work.tb_deadlock_stress "+SEED=$s" "+HOLD=$HoldCycles" "+BATCHES=$Batches" "+GAP=$GapCycles" "+QUIET=$QuietCycles" -do 'run -all; quit -f'
        if ($LASTEXITCODE -ne 0) { throw "Simulation failed, see $out\$log" }
        $raw=Get-Content -Raw $log
        if ($raw -match '\*\* (Fatal|Error)' -or $raw -notmatch "PASS tb_deadlock_stress seed=$s ") { throw "Missing clean PASS, see $out\$log" }
        Select-String -Path $log -Pattern 'PASS tb_deadlock_stress' | ForEach-Object { $_.Line } | Add-Content summary.txt
    }
    Write-Host "PASS all $Runs stress runs. See $out\summary.txt"
} finally { Pop-Location }
