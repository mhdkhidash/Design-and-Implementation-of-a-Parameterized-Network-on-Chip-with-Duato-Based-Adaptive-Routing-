# Design and Implementation of a Parameterized Network-on-Chip with Duato-Based Adaptive Routing

**Group 5 · PGCP-VLSI · C-DAC Hyderabad**

<img width="2064" height="512" alt="C-DAC PGCP VLSI Project Group 5" src="https://github.com/user-attachments/assets/3c4f401e-2259-4f24-b2ae-f89bedbcd879" />

## 1. Highlights

A SystemVerilog mesh of credit-controlled routers. The verification and hardware demo use a 4 × 5 mesh of 20 routers. Each input has four virtual channels with four flit slots per channel. The optimized router registers one VC request per cycle. Independently reserved packets can traverse different outputs in parallel.

**New to the project?** Start with the [reading roadmap](#reading-roadmap), then follow the [simulation instructions](#run-the-standard-regression).

## 2. Router implementations

This Group 5 design extends the virtual-channel router from C-DAC's [earlier Track B NoC project](https://github.com/cdacvlsiprojects/feb2026/tree/main/Design-and-Implementation-of-Parameterized-Network-On-Chip-Router). The current implementation and verification results below are specific to the optimized Duato-based variant.

| Level | Entry point | Role |
|---|---|---|
| Single router | [`duato_router_top.sv`](NoC/rtl/duato_router_top.sv) | Five ports with per-VC buffering, allocation and a 5 × 5 crossbar |
| Mesh | [`duato_mesh_top.sv`](NoC/rtl/duato_mesh_top.sv) | Connects instances of the same router with directional links and return credits |

## 3. Repository layout

| Path | Contents |
|---|---|
| [`NoC/rtl/`](NoC/rtl/) | SystemVerilog package, router blocks and mesh |
| [`NoC/sim/`](NoC/sim/) | Simulation testbenches and standalone scoreboard |
| [`NoC/verification/`](NoC/verification/) | Route, recovery, unit and deadlock stress tests |
| [`NoC/closure/`](NoC/closure/) | Extended traffic tests and coverage analysis |
| [`NoC/fpga/`](NoC/fpga/) | ZedBoard wrapper and constraints |
| [`NoC/reports/`](NoC/reports/) | Verification results and Vivado reports |
| [`NoC/docs/`](NoC/docs/) | Board setup and demonstration instructions |

### Router architecture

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

### Results at a glance

| Measurement | Result |
|---|---|
| QuestaSim 2021.1 standard regression | **77.11% RTL code coverage by instance** across 2,687 entries |
| RTL coverage progression | 42.60% (initial design) → 45.42% (optimized baseline) → **77.11%** |
| Functional coverage | **100%** of the 1,780 defined bins across two covergroups |
| Single-flit traffic | All 248 connected directional link and VC combinations |
| [Deadlock stress report](NoC/reports/deadlock/NoC_QuestaSim_Stress_Report.pdf) | 240 batches drained, 19,200 packets and 187,200 flits checked across five seeds |
| Standalone scoreboard | 4,800 flits delivered, 24,000 field checks passed |
| ZedBoard implementation (December 31, 2026) | **50 MHz**, 39,314 LUTs (73.90%), WNS +3.577 ns, WHS +0.024 ns |
| FPGA bitstream and deployment | **Generated and programmed successfully** on a physical ZedBoard |
| On-board self-test | **PASS — 4,800 flits, 1,600 source–destination–injection-VC combinations**, no failure indicated |
| Estimated on-chip power | 342 mW (medium confidence; not a board measurement) |

### Reading roadmap

Follow these steps in order. All source files are inside the [NoC project folder](NoC/).

| Step | Start with | What to understand |
|---:|---|---|
| 1 | [`duato_pkg.sv`](NoC/rtl/duato_pkg.sv) | Shared parameters, port and VC IDs, 32-bit flit format and head/body/tail types. |
| 2 | [`duato_mesh_top.sv`](NoC/rtl/duato_mesh_top.sv), [`duato_router_top.sv`](NoC/rtl/duato_router_top.sv) | How the mesh connects routers, and how one five-port router connects its internal blocks. |
| 3 | [`duato_vc_fifo.sv`](NoC/rtl/duato_vc_fifo.sv), [`duato_vc_lane.sv`](NoC/rtl/duato_vc_lane.sv) | Input buffering and the per-VC state machine: IDLE → ROUTING → VA → ACTIVE. |
| 4 | [`duato_route_compute.sv`](NoC/rtl/duato_route_compute.sv), [`duato_vc_alloc.sv`](NoC/rtl/duato_vc_alloc.sv) | Legal minimal directions, XY escape direction and reservation of a downstream VC based on credits. |
| 5 | [`duato_sw_alloc.sv`](NoC/rtl/duato_sw_alloc.sv), [`duato_crossbar.sv`](NoC/rtl/duato_crossbar.sv), [`duato_output_stage.sv`](NoC/rtl/duato_output_stage.sv) | Switch arbitration, flit selection, registered output and reservation release. [`duato_rr_arb.sv`](NoC/rtl/duato_rr_arb.sv) is a reusable arbiter. |
| 6 | [`duato_credit_mgr.sv`](NoC/rtl/duato_credit_mgr.sv), [`duato_credit_return.sv`](NoC/rtl/duato_credit_return.sv) | How downstream buffer space limits transfers and how FIFO pops return credits upstream. |
| 7 | [`tb_units.sv`](NoC/sim/tb_units.sv), [`tb_alloc.sv`](NoC/sim/tb_alloc.sv), [`tb_route_grid.sv`](NoC/verification/tb_route_grid.sv) | Begin with individual block tests. Then read the mesh tests in [`closure/`](NoC/closure/) to see traffic generation, checking and coverage. |
| 8 | [`VERIFICATION.md`](NoC/VERIFICATION.md), [`run_closure.ps1`](NoC/run_closure.ps1), [`RESULTS.md`](NoC/reports/RESULTS.md) | Run the complete QuestaSim regression, inspect coverage and understand the measured results. |
| 9 | [`demo.sv`](NoC/demo.sv), [`fpga/`](NoC/fpga/), [`build.tcl`](NoC/build.tcl) | Move from simulation to synthesis, implementation and the ZedBoard demo. Follow the [board guide](NoC/docs/ZEDBOARD.md). |

#### Follow a packet

For a packet travelling from router (0,0) to (1,0):

1. The Local input receives the head flit and stores it in its assigned VC FIFO.
2. Route computation identifies East as the minimal output. VC allocation tries an eligible adaptive VC, or XY escape VC0 if needed.
3. Switch allocation grants a transfer when the reserved downstream VC has credit. The crossbar selects the flit and the output stage sends it east.
4. Body and tail flits follow the reserved path. The tail releases the reservation, and each FIFO pop returns a credit to the upstream router.
5. At (1,0), the destination matches the router coordinates, so the packet is delivered to its Local port.

### Verification scope

[Run individual block tests](NoC/verification/unit/README.md) for ten router blocks and one single-router integration test. Each test can run independently of the mesh regression.

[Run the deadlock stress tests](NoC/verification/deadlock/) separately. All five QuestaSim runs matched the Verilator batch records and final counters. No deadlock was observed in the tested workloads.

## 4. Verification and coverage

The [SystemVerilog testbenches](NoC/VERIFICATION.md) use credit-aware traffic generators, monitors, a scoreboard, RTL assertions and functional covergroups. They check packet delivery, flit order and credit returns across the 4 × 5 mesh.

### Traffic patterns and test scenarios

- All source, destination and injection VC combinations, including local delivery
- Single-flit transfers and multi-flit packets with VC reservations
- Opposing diagonal routes and traffic between opposite coordinates
- Hotspot, transpose, cyclic shift and random destinations
- Backpressure, credit exhaustion and recovery
- Adaptive VC selection, XY escape and return to adaptive VCs
- Invalid destination encodings, FIFO boundary conditions and reset

### Measured results

| Verification flow | Result |
|---|---|
| [Individual block and router tests](NoC/verification/unit/README.md) | 11/11 testbenches passed with zero simulation errors |
| [Standalone scoreboard](NoC/sim/tb_scoreboard.sv) | 4,800/4,800 flits delivered, 24,000 field checks passed, 0 failed |
| [Mesh regression](NoC/closure/tb_mesh_cov.sv) | 1,600/1,600 source–destination–injection VC combinations and 248/248 connected directional link–VC combinations exercised |
| [Deadlock stress tests](NoC/reports/deadlock/README.md) | All 240 batches drained across five seeds, covering 19,200 packets and 187,200 flits |
| [RTL code coverage](NoC/reports/RESULTS.md) | **77.11%** by instance across 2,687 entries |
| [Functional coverage](NoC/reports/RESULTS.md) | **100%** of 1,780 defined bins across two covergroups (1,667 delivery and 113 recovery) |

The two coverage percentages come from the Iteration 6 QuestaSim regression. The unit tests, standalone scoreboard and deadlock stress runs are separate and do not contribute to those percentages.

Final coverage figures are from the December 30, 2026 run. Earlier results used different RTL and verification configurations; the optimized baseline and subsequent verification iterations are distinguished in the results report. The regression command below regenerates the QuestaSim reports. The coverage figures are not a formal proof of correctness.

The [coverage review](NoC/reports/LINE_REVIEW.md) links observed line misses to the new single-flit, diagonal and grid tests. Standard runs create Iteration6_Reports.zip with detailed and summary reports.

## 5. FPGA implementation

The [ZedBoard wrapper](NoC/fpga/zed_noc.sv) runs the [hardware self-test](NoC/demo.sv) on all 20 routers. An MMCM derives the 50 MHz mesh clock from the 100 MHz board clock. The [XDC file](NoC/fpga/zedboard.xdc) defines the pin assignments and input clock.

| Design | Device | Mesh clock | [Post-route timing](NoC/reports/zedboard_2026-12-31/timing.rpt) |
|---|---|---|---|
| 4 × 5 mesh (`zed_noc`) | XC7Z020-CLG484-1 | 50 MHz (20 ns) | WNS +3.577 ns, WHS +0.024 ns, TNS and THS 0 ns |

The [implemented design](NoC/reports/zedboard_2026-12-31/utilization.rpt) used **39,314 LUTs**, **14,715 registers** and **10,568 slices**. Vivado [routed all 53,042 nets](NoC/reports/zedboard_2026-12-31/route.rpt) with zero routing errors.

### Batch build

Simulate the [demo testbench](NoC/sim/tb_demo.sv) first. Then run the [build script](NoC/build.tcl) from the repository root in the Vivado 2025.1 Command Prompt.

```bat
cd NoC
vivado -mode batch -source build.tcl
```

Before programming `zed_noc.bit` over JTAG, review `timing.rpt`, `route.rpt` and `drc.rpt` in the new `NoC/build_<timestamp>/` directory.

### Hardware validation

The self-test checks 1,600 three-flit packets over 80 rounds. A pass requires all 4,800 flits to arrive in order with the expected data and all outstanding injection credits to return.

The December 31, 2026 Vivado 2025.1 ZedBoard run passed synthesis, placement, routing and all user-specified timing constraints. The bitstream was programmed over JTAG and the physical board's self-test indicated PASS (LD0 on, LD1 off, LD2 blinking, LD3 on). See [hardware validation evidence](NoC/reports/zedboard_2026-12-31/README.md).

## 6. Configuration

| Parameter | Verified configuration | Definition |
|---|---|---|
| `NX`, `NY` | 4 × 5 | Mesh dimensions in [`demo.sv`](NoC/demo.sv) |
| `NUM_PORTS` | 5 | Fixed ports per router |
| `NUM_VCS` | 4 | Virtual channels per input |
| `VC_DEPTH` | 4 | Flit slots per VC FIFO |
| `FLIT_WIDTH` | 32 bits | Flit width |
| `X_WIDTH`, `Y_WIDTH` | 4 bits each | Destination coordinate widths |

See [`duato_pkg.sv`](NoC/rtl/duato_pkg.sv) for the shared parameters.

### Run the standard regression

Extract or clone to a short path on Windows. Open PowerShell at the repository root with QuestaSim on PATH, then enter the project folder:

```powershell
cd NoC
powershell -NoProfile -ExecutionPolicy Bypass -File .\run_closure.ps1
```

The script uses five mesh seeds and writes reports under `NoC/iteration6_standard_<timestamp>`. For a quick smoke run append `-Runs 1`. The full comparison uses all five seeds. See [verification guide](NoC/VERIFICATION.md) for the test architecture and [measured results](NoC/reports/RESULTS.md) for the regression history.

### Build the ZedBoard demo

In a fresh Vivado Tcl session, change into `NoC/` and run `source build.tcl`. The script targets xc7z020clg484-1. Follow [board instructions](NoC/docs/ZEDBOARD.md) to check timing, resource use and pin assignments before programming. The hardware design does not import simulation sources.

## 7. Documentation

- [Verification guide](NoC/VERIFICATION.md)
- [Unit test instructions and results](NoC/verification/unit/README.md)
- [Deadlock stress tests and route model](NoC/verification/deadlock/README.md)
- [ZedBoard setup and demonstration](NoC/docs/ZEDBOARD.md)

See [test scope and results](NoC/reports/RESULTS.md).

## 8. Tools and software versions

| Tool | Version | Use |
|---|---|---|
| QuestaSim | 2021.1 | Simulation and coverage |
| Verilator | 5.054 | Independent stress regression |
| Vivado | 2025.1 | Synthesis, implementation and board programming |
| Python | 3 | Escape route analysis |

The simulation scripts use PowerShell. The Vivado build uses Tcl.

## 9. Important notes

Use the ordered [`rtl_only.f`](NoC/rtl_only.f) source list when compiling. Do not compile every SystemVerilog file recursively; the verification folders include alternative testbench versions.

The PL-only build retains a ZPS7-1 warning and a control-set utilization advisory. ILA/VIO instrumentation is not part of this validated build.

### Team

**Students** · Md. Abdul Kalam, Md. Fawaz Ansari, Md. Khidash, P. Ananditha

**Mentors** · Mr. Abhinandan, Mr. Khalid

## 10. License

This repository does not include a license file.
