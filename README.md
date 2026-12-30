# Design and Implementation of a Parameterized Network-on-Chip with Duato-Based Adaptive Routing

**Group 5 · PGCP-VLSI · C-DAC Hyderabad**

<img width="2064" height="512" alt="C-DAC PGCP VLSI Project Group 5" src="https://github.com/user-attachments/assets/3c4f401e-2259-4f24-b2ae-f89bedbcd879" />

A SystemVerilog mesh of credit-controlled routers. The verification and hardware demo use a 4 × 5 mesh of 20 routers. Each input has four virtual channels with four flit slots per channel. The optimized router registers one VC request per cycle. Independently reserved packets can traverse different outputs in parallel.

This Group 5 design extends the virtual-channel router from C-DAC's [earlier Track B NoC project](https://github.com/cdacvlsiprojects/feb2026/tree/main/Design-and-Implementation-of-Parameterized-Network-On-Chip-Router). The current implementation and verification results below are specific to the optimized Duato-based variant.

## Results at a glance

| Measurement | Result |
|---|---|
| QuestaSim 2021.1 standard regression | **77.11% RTL code coverage by instance** across 2,687 entries |
| Functional coverage | **100%** of the 1,780 defined bins across two covergroups |
| Single-flit traffic | All 248 connected directional link and VC combinations |
| Standalone scoreboard | 4,800 flits delivered, 24,000 field checks passed |
| Earlier 4 × 5 out-of-context FPGA build | 50 MHz, +2.401 ns setup slack, +0.027 ns hold slack |

The coverage figures are reported from the December 30, 2026 run; the full regression command below regenerates the QuestaSim reports. They are not a formal proof of correctness. The current board wrapper still requires a full Vivado build and physical ZedBoard validation. See [test scope and results](NoC/reports/RESULTS.md).

## Router architecture

```mermaid
flowchart TD
  A["North, east, south, west and local inputs"] --> B["Four VC FIFOs per input"]
  B --> C["Head flit route computation"]
  C --> D["Registered VC allocator"]
  D --> E["Two-stage round-robin switch allocation"]
  E --> F["5 × 5 crossbar"]
  B -->|"Selected flit"| F
  F --> G["Registered link outputs"]
  G -->|"Send"| H["Credit counters"]
  I["Downstream credit returns"] --> H
  H -->|"Available slots"| D
  H -->|"Credit available"| E
  E -->|"FIFO pop"| J["Credit return to upstream router"]
```

VC1–VC3 use minimal adaptive directions. The allocator ranks free adaptive VCs by downstream credits and uses VC0 in the XY direction when adaptive options are unavailable. Allocation is per hop. This version allows a packet arriving on VC0 to return to an adaptive VC. Deadlock freedom has not been formally established for these rules.

## Verification scope

The [coverage review](NoC/reports/LINE_REVIEW.md) links observed line misses to the new single-flit, diagonal and grid tests. Standard runs create Iteration6_Reports.zip with detailed and summary reports.

## Run the standard regression

Extract or clone to a short path on Windows. Open PowerShell at the repository root with QuestaSim on PATH, then enter the project folder:

```powershell
cd NoC
powershell -NoProfile -ExecutionPolicy Bypass -File .\run_closure.ps1
```

The script uses five mesh seeds and writes reports under `NoC/iteration6_standard_<timestamp>`. For a quick smoke run append `-Runs 1`. The full comparison uses all five seeds. See [verification guide](NoC/VERIFICATION.md) for the test architecture and [measured results](NoC/reports/RESULTS.md) for the regression history.

## Build the ZedBoard demo

In a fresh Vivado Tcl session, change into `NoC/` and run `source build.tcl`. The script targets xc7z020clg484-1. Follow [board instructions](NoC/docs/ZEDBOARD.md) to check timing, resource use and pin assignments before programming. The hardware design does not import simulation sources.

## Project structure

All design, verification and FPGA sources are in the [NoC project folder](NoC/).

| Path within NoC | Purpose |
|---|---|
| [rtl/](NoC/rtl/) | 13 optimized package and design files |
| [sim/](NoC/sim/) | Individual checks, updated unit test, smoke and demo scoreboards |
| [verification/](NoC/verification/) | Base mesh and escape allocator coverage tests |
| [closure/](NoC/closure/) | Extended mesh tests, shared driver and Python report analyzer |
| [reports/](NoC/reports/) | Coverage analysis, measured results and portable simulation evidence |
| [docs/](NoC/docs/) | ZedBoard build and programming guide |
| [fpga/](NoC/fpga/) | Board top and constraints |
| [demo.sv](NoC/demo.sv) | Synthesizable packet generator and checker |
| [rtl_only.f](NoC/rtl_only.f) | Ordered design source list |
| [run_closure.ps1](NoC/run_closure.ps1) | Standard and optional robustness regressions |
| [run_questa.ps1](NoC/run_questa.ps1) | Shorter base suite with optional demo scoreboard |
| [build.tcl](NoC/build.tcl) | Vivado implementation and reports |

Use the supplied source lists. Compiling every SystemVerilog file recursively would compile multiple versions of the same testbench.

## Team


**Students** · Md. Abdul Kalam, Md. Fawaz Ansari, Md. Khidash, P. Ananditha

**Mentors** · Mr. Abhinandan, Mr. Khalid
