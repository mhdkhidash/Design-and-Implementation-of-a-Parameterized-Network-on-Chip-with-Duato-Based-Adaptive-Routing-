onerror {quit -code 1}
if {![file exists work]} {vlib work}
vlog -sv -f sources.f
vsim -c -onfinish stop work.tb_units
run -all
quit -sim
vsim -c -onfinish stop work.tb_smoke
run -all
quit -f
