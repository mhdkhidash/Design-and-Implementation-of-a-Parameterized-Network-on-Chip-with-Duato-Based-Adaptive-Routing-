# Group 5 • ZedBoard NoC self-test
The standalone programmable logic self-test uses the optimized mesh and a 50 MHz generated clock. The earlier out-of-context implementation used a different test wrapper. The December 31, 2026 board-wrapper build in Vivado 2025.1 completed with 73.90% LUT utilization, WNS +3.577 ns and WHS +0.024 ns. It was programmed onto a physical ZedBoard and its on-board self-test indicated PASS. See [implementation results](../reports/RESULTS.md#final-zedboard-implementation).

## Build with Vivado
1. Confirm the physical board is a Digilent/Avnet ZedBoard with xc7z020clg484-1. Other boards using the same chip may have different wiring. This is a standalone PL test. No DDR, CPU software or PS clocks are used.
2. Extract to a short path such as C:/NoC_Zed. Open a fresh Vivado session without opening a project. In the Vivado Tcl Console run these commands from the folder containing build.tcl.

       cd {C:/NoC_Zed}
       source build.tcl

   Alternatively, from the Vivado Command Prompt in that folder run

       vivado -mode batch -source build.tcl

3. Build inputs are rtl_only.f, demo.sv, fpga/zed_noc.sv and fpga/zedboard.xdc. The script selects top zed_noc and defines ZEDBOARD=1. It does not import sim, verification, testbenches or old timing constraints. Do not add a 20 ns constraint to Y9. It is the physical 100 MHz clock. An MMCM produces the internal 50 MHz clock and the three-stage synchronizer qualifies clock lock. Only the four asynchronous visual indicators are excluded from external output timing.
4. Each run creates build_<timestamp>. Check clocks.rpt for 10 ns input and 20 ns internal periods. Inspect check_timing.rpt for missing constraints, timing.rpt for setup, hold and pulse widths, route.rpt for completed routing, drc.rpt and methodology.rpt for issues. No DRC severity is downgraded. The final routed design reported one ZPS7-1 warning for missing PS7 and no DRC errors. Review this warning with your lab before programming. This build is for PL testing only. It does not initialize the Zynq PS.
5. Read routed LUT, flip-flop, slice, DSP, memory and clock counts in utilization.rpt. hierarchy.rpt splits the self-test from the mesh. Use slacks.txt and timing.rpt from this same run. Power is an estimate. Missing generated clock or negative setup/hold slack stops the script before bitstream generation. Verify a successful write_bitstream and address errors or unresolved critical warnings before using zed_noc.bit.

## Demonstrate over JTAG
With the correct board powered and USB-JTAG connected, open Vivado Hardware Manager. Choose Open Target > Auto Connect. Confirm the xc7z020 target. Choose Program Device and select this run's zed_noc.bit. This is a volatile download. No flash writing is required. Reprogram to repeat.

| LED | Meaning |
|---|---|
| LD0 (T22) | Latched pass |
| LD1 (T21) | Latched error or timeout |
| LD2 (U22) | Heartbeat, about 1.49 Hz at 50 MHz |
| LD3 (U21) | Synchronized clock lock |

Expected after programming are LD0 and LD3 on, LD1 off and LD2 blinking. This exact LED pattern was observed on December 31, 2026. The test runs too quickly to follow individual packets by eye. If LD3 stays off check the board, clock and bitstream. If LD1 lights, record the run as failed. Heartbeat alone cannot establish correct routing.

## What runs on the FPGA
80 rounds × 20 sources × 3 flits = 4,800 flits. Each round maps sources to unique destinations. Across the rounds each source reaches every destination, including itself, on all four injection VCs. A three-flit burst uses at most three of four initial FIFO credits. The next round waits for all tails and all injection credits. The checker tests the full 32-bit expected word per destination and credit returns. Error and timeout are sticky. The 24,000 field comparisons are performed by the separate simulation scoreboard, not by a hardware counter. This is a finite self-test, not proof of deadlock freedom.

## Verification
See ../VERIFICATION.md for the optional Questa regression. Run from the extracted folder using PowerShell

    powershell -NoProfile -ExecutionPolicy Bypass -File .\run_questa.ps1 -WithDemo

Reproduce the demo check using Verilator on Linux

    verilator --binary --timing --assert -Wno-fatal -Wno-TIMESCALEMOD -f rtl_only.f demo.sv sim/tb_scoreboard.sv --top-module tb_scoreboard
    ./obj_dir/Vtb_scoreboard

The local simulation drives demo directly with an ideal clock. The wrapper was elaborated with clock primitive interface stubs. The December 31 Vivado implementation, bitstream generation, JTAG download and on-board LED self-test succeeded. See [hardware validation evidence](../reports/zedboard_2026-12-31/README.md).

Pin reference https://github.com/Digilent/digilent-xdc/blob/master/Zedboard-Master.xdc

## Inspecting hardware waveforms (future work)

The validated bitstream has no supported debug core. ILA can capture internal traffic and allocation signals; VIO can provide manual injection controls through a protocol-aware injector. Instrumentation requires a separate build, fresh timing and resource checks, a matching bitstream and `.ltx` probes file, and repeat hardware validation. No ILA/VIO capture or manual injection result is claimed for the current build.
