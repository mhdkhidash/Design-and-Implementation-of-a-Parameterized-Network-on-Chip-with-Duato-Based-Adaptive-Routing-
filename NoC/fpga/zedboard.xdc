# Digilent ZedBoard only. Fixed 3.3 V banks 13 and 33.
# https://github.com/Digilent/digilent-xdc/blob/master/Zedboard-Master.xdc
set_property PACKAGE_PIN Y9 [get_ports clk100]
set_property IOSTANDARD LVCMOS33 [get_ports clk100]
create_clock -name pl100 -period 10.000 [get_ports clk100]
set_property PACKAGE_PIN T22 [get_ports {led[0]}]
set_property PACKAGE_PIN T21 [get_ports {led[1]}]
set_property PACKAGE_PIN U22 [get_ports {led[2]}]
set_property PACKAGE_PIN U21 [get_ports {led[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[*]}]
# Human-visible indicators have no external synchronous capture clock.
set_false_path -to [get_ports {led[*]}]
