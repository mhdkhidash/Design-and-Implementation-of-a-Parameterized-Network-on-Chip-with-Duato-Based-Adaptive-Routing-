param([int]$Seed=5020, [switch]$WithDemo)
$ErrorActionPreference = 'Stop'
function Invoke-Checked {
    param([string]$Tool, [string[]]$Arguments)
    & $Tool @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Tool failed ($LASTEXITCODE)" }
}
$root=$PSScriptRoot
$dir=Join-Path $root ("results_" + (Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Path $dir | Out-Null
Push-Location $dir
try {
    $rtl=Get-Content ../rtl_only.f | ForEach-Object { "../$_" }
    Invoke-Checked vlib @('work')
    Invoke-Checked vlog (@('-sv','+cover=bcesft') + $rtl)
    $tests=@('tb_alloc','tb_edges','tb_smoke','tb_escape_cov','tb_mesh_cov')
    if ($WithDemo) {
        if (!(Test-Path ../demo.sv)) { throw 'Place the original demo.sv beside run_questa.ps1' }
        Invoke-Checked vlog @('-sv','../demo.sv')
        $tests+='tb_scoreboard'
    }
    $db=@()
    foreach ($t in $tests) {
        $folder=if ($t -like '*_cov') {'verification'} else {'sim'}
        Invoke-Checked vlog @('-sv',"../$folder/$t.sv")
        $cmd="onerror {quit -code 1 -f}; onbreak {quit -code 1 -f}; run -all; coverage save $t.ucdb; quit -f"
        Invoke-Checked vsim @('-c','-coverage','-onfinish','stop','-l',"$t.log","work.$t","+SEED=$Seed",'-do',$cmd)
        if (!(Select-String -Path "$t.log" -Pattern '^\s*#?\s*PASS\s') -or
            (Select-String -Path "$t.log" -Pattern '\*\* (Error|Fatal):') -or !(Test-Path "$t.ucdb")) {
            throw "Check $dir\$t.log"
        }
        $db+="$t.ucdb"
    }
    Invoke-Checked vcover (@('merge','enhanced.ucdb') + $db)
    Invoke-Checked vcover @('report','-cvg','-details','-output','functional.txt','enhanced.ucdb')
    Invoke-Checked vcover @('report','-codeAll','-output','rtl.txt','enhanced.ucdb')
    Invoke-Checked vcover @('report','-html','-output','html','enhanced.ucdb')
    foreach ($name in @('traffic','recovery')) {
        if (!(Select-String -Path functional.txt -Pattern $name)) { throw "Missing $name cross. Inspect functional.txt and the simulation logs." }
    }
    Write-Host "Reports saved in $dir"
    Select-String -Path rtl.txt,functional.txt -Pattern 'Total Coverage By Instance|TOTAL COVERGROUP COVERAGE'
} finally { Pop-Location }
