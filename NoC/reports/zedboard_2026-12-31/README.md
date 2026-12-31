# ZedBoard physical validation — December 31, 2026

## Build and deployment

- Board: Digilent/Avnet ZedBoard, XC7Z020-CLG484-1
- Tool: Vivado 2025.1, top `zed_noc`; 100 MHz input clock, 50 MHz mesh clock
- Implementation: fully routed; all specified timing constraints met
- Programming: `zed_noc.bit` downloaded to `xc7z020_1` over USB-JTAG
- On-board self-test: PASS (observed LED pattern on the physical board)

The board-wrapper RTL, constraints and self-test supplied with the lab run match the repository copies of [demo.sv](../../demo.sv), [zed_noc.sv](../../fpga/zed_noc.sv) and [zedboard.xdc](../../fpga/zedboard.xdc).

## Hardware Manager evidence

Relevant lines from the lab console (USB JTAG serial number and local paths omitted):

```text
get_hw_devices
arm_dap_0 xc7z020_1
program_hw_devices [current_hw_device]
INFO: [Labtools 27-3164] End of startup status: HIGH
refresh_hw_device [current_hw_device]
INFO: [Labtools 27-1434] Device xc7z020 (JTAG device index = 1) is programmed with a design that has no supported debug core
```

Observed physical LEDs, mapped against `assign led={ready[2],heartbeat,fail,pass};`:

| Indicator | Observed | Interpretation |
|---|---|---|
| Blue DONE | ON | Device configured |
| LD0 | ON | Self-test PASS |
| LD1 | OFF | No failure indicated |
| LD2 | Blinking | Heartbeat active |
| LD3 | ON | Synchronized clock ready |

The uploaded lab photographs and the reported blinking heartbeat corroborate these observations. The photographs are not published here because they contain lab asset identifiers.

## Test scope

The self-test maps 20 sources to a permutation of destinations in each round and rotates the injection VC over four values. Each source sends three consecutive flits per round; completion requires all three expected flits at each destination and all outstanding injection credits returned. 80 completed rounds imply 1,600 three-flit packets and 4,800 received full-word comparisons. The design checks ordering and data, detects unexpected credits, and has a watchdog. This is finite hardware verification, not proof of deadlock freedom or exhaustive routing coverage.

## Reports

| File | Evidence |
|---|---|
| [timing.rpt](timing.rpt) | WNS +3.577 ns; WHS +0.024 ns; TNS/THS zero |
| [slacks.txt](slacks.txt) | Setup and hold slack |
| [utilization.rpt](utilization.rpt) | 39,314 LUTs, 14,715 registers, 10,568 slices |
| [synthesis.rpt](synthesis.rpt) | Pre-implementation resources |
| [hierarchy.rpt](hierarchy.rpt) | All 20 router instances |
| [clocks.rpt](clocks.rpt) | 100 MHz external and 50 MHz generated clock |
| [check_timing.rpt](check_timing.rpt) | Internal timing constraints; four intentional asynchronous LED false paths |
| [route.rpt](route.rpt) | 53,042 fully routed nets, zero routing errors |
| [drc.rpt](drc.rpt) | One ZPS7-1 warning; no errors reported |
| [methodology.rpt](methodology.rpt) | Control-set advisory ULMTCS-1 |
| [power_estimate.rpt](power_estimate.rpt) | 342 mW estimated on-chip power, medium confidence |

These are the lab-supplied reports from the same run. Only local host names, absolute paths and line endings were normalized for publication. The bitstream and large routed checkpoint are not included; use the repository [build procedure](../../docs/ZEDBOARD.md) to regenerate them. ILA/VIO and interactive flit injection are planned enhancements, not demonstrated in this run.
