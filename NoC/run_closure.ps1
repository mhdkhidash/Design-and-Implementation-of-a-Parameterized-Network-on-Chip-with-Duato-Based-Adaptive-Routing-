param([ValidateRange(1,100)][int]$Runs=5, [ValidateRange(0,2147483500)][int]$Seed=5020, [switch]$BodyProbe)
$ErrorActionPreference = 'Stop'
function Invoke-Checked {
    param([string]$Tool, [string[]]$Arguments)
    & $Tool @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Tool failed ($LASTEXITCODE)" }
}
$root=$PSScriptRoot
$mode=if($BodyProbe){'robustness'}else{'standard'}
$dir=Join-Path $root ("iteration6_" + $mode + "_"  + (Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Path $dir | Out-Null
Push-Location $dir
try {
    $rtl=Get-Content ../rtl_only.f | ForEach-Object { "../$_" }
    Invoke-Checked vlib @('work')
    Invoke-Checked vlog (@('-sv','+cover=bcesft') + $rtl)
    # Run the updated GitHub unit test separately from the five-top coverage score.
    Invoke-Checked vlog @('-sv','../sim/tb_units.sv')
    Invoke-Checked vsim @('-c','-l','units.log','work.tb_units','-do','run -all; quit -f')
    if (!(Select-String -Path units.log -SimpleMatch 'PASS tb_units') -or
        (Select-String -Path units.log -Pattern '\*\* (Error|Fatal):')) { throw "Check $dir/units.log" }
    # Keep the standalone invalid-coordinate tests out of the standard mesh metric.
    Invoke-Checked vlog @('-sv','../verification/tb_route_grid.sv')
    Invoke-Checked vsim @('-c','-l','grid.log','work.tb_route_grid','-do','run -all; quit -f')
    if (!(Select-String -Path grid.log -SimpleMatch 'PASS route grid') -or
        (Select-String -Path grid.log -Pattern '\*\* (Error|Fatal):')) { throw "Check $dir/grid.log" }
    $tests=@('tb_alloc','tb_edges','tb_smoke','tb_escape_cov','tb_mesh_cov')
    $db=@()
    foreach ($t in $tests) {
        $folder=if ($t -like '*_cov') {'verification'} else {'sim'}
        if ($t -in @('tb_mesh_cov','tb_smoke')) { $folder='closure' }
        Invoke-Checked vlog @('-sv','+incdir+../closure',"../$folder/$t.sv")
        $iterations=if ($t -eq 'tb_mesh_cov') {$Runs} else {1}
        for ($k=0; $k -lt $iterations; $k++) {
            $current=$Seed+$k
            $base="${t}_$current"
            $cmd="run -all; coverage save $base.ucdb; quit -f"
            $vsimArgs=@('-c','-coverage','-onfinish','stop','-l',"$base.log","work.$t","+SEED=$current")
            if ($BodyProbe -and $folder -eq 'closure') { $vsimArgs+='+BODY_PROBE' }
            Invoke-Checked vsim ($vsimArgs + @('-do',$cmd))
            if (!(Select-String -Path "$base.log" -Pattern '^\s*#?\s*PASS\s') -or
                (Select-String -Path "$base.log" -Pattern '\*\* (Error|Fatal):') -or !(Test-Path "$base.ucdb")) {
                throw "Check $dir/$base.log"
            }
            if (($folder -eq 'closure') -and !(Select-String -Path "$base.log" -SimpleMatch 'directional_link_VCs=248/248')) {
                throw "Missing directed link coverage in $base.log"
            }
            if (($folder -eq 'closure') -and !(Select-String -Path "$base.log" -SimpleMatch 'permutation_rectangle_flits=11904')) {
                throw "Missing turn stress phase in $base.log"
            }
            if ($folder -eq 'closure') {
                $marker=if($BodyProbe){'extra_flits=18008 body_probe=1'}else{'extra_flits=14400 body_probe=0'}
                if (!(Select-String -Path "$base.log" -SimpleMatch $marker)) {throw "Missing test phase in $base.log"}
            }
            if ($folder -eq 'closure' -and !(Select-String -Path "$base.log" -SimpleMatch 'split_destination_flits=20800')) {
                throw "Incomplete split traffic in $base.log"
            }
            if ($t -eq 'tb_escape_cov' -and !(Select-String -Path "$base.log" -SimpleMatch 'allocator choices=2000')) {
                throw "Incomplete choice sweep in $base.log"
            }
            if ($folder -eq 'closure' -and !(Select-String -Path "$base.log" -SimpleMatch 'single_link_VCs=248/248 reservation_flits=3968 diagonal_flits=3840')) {
                throw "Missing targeted sweep in $base.log"
            }
            $db+="$base.ucdb"
        }
    }
    Invoke-Checked vcover (@('merge','enhanced.ucdb') + $db)
    Invoke-Checked vcover @('report','-cvg','-details','-output','functional.txt','enhanced.ucdb')
    Invoke-Checked vcover @('report','-codeAll','-output','rtl.txt','enhanced.ucdb')
    Invoke-Checked vcover @('report','-codeAll','-details','-output','detailed_coverage.txt','enhanced.ucdb')
    Invoke-Checked vcover @('report','-html','-output','html','enhanced.ucdb')
    foreach ($name in @('traffic','recovery')) {
        if (!(Select-String -Path functional.txt -Pattern $name)) { throw "Missing $name cross. Inspect functional.txt and the simulation logs." }
    }
    $instances=(Select-String -Path rtl.txt -Pattern '^=== Instance:').Count
    $summary=Select-String -Path rtl.txt -Pattern 'Total Coverage By Instance'
    if ($instances -ne 2687) { Write-Warning "Hierarchy count changed from 2687 to $instances. Review before comparing." }
    if ($summary.Line -match '([0-9.]+)%') {
        $score=[double]::Parse($Matches[1],[Globalization.CultureInfo]::InvariantCulture)
        "Mode $mode. RTL $score%, baseline 76.95%, delta $([math]::Round($score-76.95,2)) points, target 80%, instances $instances" | Tee-Object progress.txt
    }
    # Emit a compact ranking from the original by-instance rows, no exclusions.
    $bins=@{}
    $unit=''
    foreach ($line in [System.IO.File]::ReadLines((Join-Path $dir 'rtl.txt'))) {
        if ($line -match '^=== Design Unit:\s+(\S+)') { $unit=$Matches[1] }
        if ($line -match '^\s+([A-Za-z ]+?)\s+(\d+)\s+(\d+)\s+(\d+)\s+[0-9.]+%') {
            $metric=$Matches[1].Trim()
            $key="$unit/$metric"
            if (!$bins.ContainsKey($key)) {
                $bins[$key]=[pscustomobject]@{Module=$unit; Metric=$metric; Total=0; Hit=0; Missed=0}
            }
            $bins[$key].Total+=[int]$Matches[2]
            $bins[$key].Hit+=[int]$Matches[3]
            $bins[$key].Missed+=[int]$Matches[4]
        }
    }
    if ($bins.Count -gt 0) {
        $bins.Values | Sort-Object -Property @('Metric', @{Expression='Missed';Descending=$true}) | Export-Csv -NoTypeInformation -Path gaps.csv
    }
    if (!$BodyProbe) {
        Compress-Archive -Path @('rtl.txt','functional.txt','progress.txt','gaps.csv','detailed_coverage.txt','grid.log','units.log') -DestinationPath 'Iteration6_Reports.zip'
    }
    if ($BodyProbe) {
        Write-Warning 'Separate robustness test. Do not substitute this result for normal protocol coverage.'
    }
    Write-Host "Reports saved in $dir"
    Select-String -Path @('rtl.txt','functional.txt') -Pattern 'Total Coverage By Instance|TOTAL COVERGROUP COVERAGE'
} finally { Pop-Location }
