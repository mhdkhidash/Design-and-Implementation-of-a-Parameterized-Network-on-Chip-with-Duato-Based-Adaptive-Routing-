param([string]$Test = 'all')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$tests = @(Get-ChildItem -Path $PSScriptRoot -Filter 'tb_*.sv' -File | Sort-Object Name | ForEach-Object { $_.BaseName })
if (!$tests.Count) { throw 'No unit test files found beside this script.' }
if ($Test -ne 'all') {
    if ($Test -notin $tests) { throw "Choose one of $($tests -join ', ')" }
    $tests = @($tests | Where-Object { $_ -eq $Test })
}
foreach ($tool in 'vlib','vlog','vsim') { Get-Command $tool -ErrorAction Stop | Out-Null }
$out = Join-Path $root ('results_units_' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Path $out | Out-Null
Write-Host "Unit logs in $out"
Push-Location $out
try {
    vlib work
    if ($LASTEXITCODE -ne 0) { throw 'vlib failed' }
    $rtl = @(Get-Content ../rtl_only.f | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^(#|//)' } | ForEach-Object { "../$_" })
    vlog -sv @rtl
    if ($LASTEXITCODE -ne 0) { throw 'RTL compilation failed' }
    foreach ($t in $tests) {
        vlog -sv "../verification/unit/$t.sv"
        if ($LASTEXITCODE -ne 0) { throw "Compilation failed for $t" }
        vsim -c -coverage -onfinish stop -l "$t.log" "work.$t" -do "run -all; quit -f"
        if ($LASTEXITCODE -ne 0) { throw "Simulation failed for $t" }
        $log = Get-Content -Raw "$t.log"
        if ($log -match '\*\* (Error|Fatal)(:|\s)' -or $log -cnotmatch "(?m)^\s*(?:# )?PASS $t\b") {
            throw "Check $out\$t.log for errors or a missing PASS line"
        }
    }
    Write-Host "Passed $($tests.Count) testbenches"
} finally {
    Pop-Location
}
