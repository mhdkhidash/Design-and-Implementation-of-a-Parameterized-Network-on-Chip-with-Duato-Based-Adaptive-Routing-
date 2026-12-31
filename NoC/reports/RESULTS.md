# Verification and implementation results

## QuestaSim standard regression

| Run | RTL coverage by instance | Functional covergroups |
|---|---:|---:|
| Initial Duato RTL (earlier verification suite) | 42.60% | 100% (earlier plan) |
| Optimized RTL baseline | 45.42% | Not measured by current covergroups |
| Iteration 1 | 52.65% | 100% |
| Iteration 2 | 73.84% | 100% |
| Iteration 3 | 76.23% | 100% |
| Iteration 4 | 76.53% | 100% |
| Iteration 5 | 76.95% | 100% |
| **Iteration 6** | **77.11%** | **100%** |

The earlier Duato RTL report recorded 42.60%, before the allocator optimization and expanded verification. The first optimized RTL coverage report measured 45.42%, and the Iteration 1 report measured 52.65%. Coverage increased to 77.11% during the optimized verification series (+31.69 percentage points from 45.42%). The older initial design and final suite differ in RTL and test scope, so their two scores are historical milestones rather than a controlled comparison.

The December 30, 2026 QuestaSim 2021.1 standard run merged nine UCDBs from five testbench tops, including mesh seeds 5020 through 5024. The console reported 2,687 instance entries and an increase of 0.16 percentage points from Iteration 5. The 80% target remains 2.89 points away. The reported score includes disconnected input lanes.

In the seed 5024 mesh run, the directed phase checked 76,736 flits. The following workload delivered 2,160 packets comprising 9,120 flits and exercised 1,600 source, destination and injection VC combinations. The two phases are separate.

The two covergroups define 113 recovery and 1,667 delivery bins. Coverage refers only to the defined plan. The earlier standalone scoreboard delivered 4,800 flits and passed all 24,000 field checks. It is a separate workload.

Iteration 3's detailed FSM analysis found all 2,624 connected state bins and 3,936 connected transition bins hit across two mesh hierarchies. Each mesh has 72 disconnected lanes because 18 boundary inputs lack neighbors. Their unvisited states and transitions remain in the raw result. No waiver is applied.

## Deadlock stress tests

[QuestaSim results and PDF](deadlock/) cover 240 completed batches and 187,200 checked flits. All five seeds matched the Verilator results. The separate routing model checks escape ordering. Full RTL deadlock freedom remains unproven.

## Iteration 6 portable simulation

[Verilator output](verilator_iteration6.txt) records the route grid test, smoke and mesh runs with seed 5020. Each extended top checked 76,736 directed flits and observed all 248 directed link/VC combinations carrying single-flit packets. The standalone route test passed 5,120 comparisons.

## Iteration 5 portable simulation

[Verilator output](verilator_iteration5.txt) records the individual runs. Each of five seeds (5020–5024) passed 68,928 directed flit checks followed by 9,120 workload flits, covering 1,600 source, destination and injection-VC combinations. The separate smoke run completed its 240-flit workload after the same directed phase. The allocator passed 80 retry cases and 2,000 credit comparisons. The updated unit test passed.

These portable simulations exclude covergroups. The covergroup-enabled design elaborated with slang using --allow-use-before-declare for pre-existing FIFO declaration ordering.

## Final ZedBoard implementation

The latest verified physical-board run is the December 31, 2026 Vivado 2025.1 run documented below. The December 30 build is retained for comparison.

### December 30 board-wrapper build (historical)

The December 30, 2026 build of `zed_noc` in Vivado 2026.1 targeted **XC7Z020-CLG484-1**. Synthesis, placement, routing and bitstream generation completed successfully. The 100 MHz external board clock produces a 50 MHz internal mesh clock (20 ns period).

### Routed resource utilization

| Resource | Used | Available | Utilization |
|---|---:|---:|---:|
| Slice LUTs | 39,330 | 53,200 | 73.93% |
| Slice registers (flip-flops) | 14,763 | 106,400 | 13.88% |
| Slices | 10,836 | 13,300 | 81.47% |
| Distributed RAM LUTs | 6,936 | 17,400 | 39.86% |
| Block RAM tiles | 0 | 140 | 0% |
| DSPs | 0 | 220 | 0% |
| MMCM | 1 | 4 | 25% |
| BUFGs | 2 | 32 | 6.25% |

The distributed RAM LUTs are included in total slice LUTs. There are 13,870 unused LUTs.

### Post-route static timing analysis

| Metric | Result |
|---|---:|
| Worst negative setup slack (WNS) | +3.193 ns |
| Total negative setup slack (TNS) | 0.000 ns |
| Worst hold slack (WHS) | +0.031 ns |
| Total hold slack (THS) | 0.000 ns |
| Worst pulse width slack (WPWS) | +3.000 ns |
| Setup / hold failing endpoints | 0 / 0 (86,313 endpoints analyzed for each) |
| Unconstrained internal endpoints | 0 |
| Unrouted / partly routed nets | 0 / 0 |

All user-specified timing constraints are met. The four LED outputs are intentionally false-pathed because they are asynchronous visual indicators. DRC found no errors and one ZPS7-1 warning (PS7 block required for correct default configuration). The implementation is PL-only; review this warning with the lab before physical programming. Bitstream generation completed successfully as `zed_noc.bit`. Physical hardware testing of this December 30 bitstream was not recorded. The December 31 run was subsequently validated on the board.

### December 31 board-wrapper build and physical validation

Target: XC7Z020-CLG484-1, Vivado 2025.1, top `zed_noc`; external clock 100 MHz, generated mesh clock 50 MHz.

| Resource | Used | Available | Utilization |
|---|---:|---:|---:|
| Slice LUTs | 39,314 | 53,200 | 73.90% |
| Flip-flops | 14,715 | 106,400 | 13.83% |
| Slices | 10,568 | 13,300 | 79.46% |
| Distributed RAM LUTs (included in LUT total) | 6,936 | 17,400 | 39.86% |
| Block RAM tiles | 0 | 140 | 0% |
| DSPs | 0 | 220 | 0% |
| MMCM | 1 | 4 | 25% |
| BUFGs | 2 | 32 | 6.25% |

| Post-route timing or routing metric | Result |
|---|---:|
| WNS | +3.577 ns |
| TNS | 0.000 ns |
| WHS | +0.024 ns |
| THS | 0.000 ns |
| WPWS | +3.000 ns |
| Setup / hold failing endpoints | 0 / 0 (86,169 analyzed for each) |
| Unconstrained internal endpoints | 0 |
| Fully routed nets | 53,042 / 53,042 |
| Routing errors | 0 |

The worst setup path is a credit-manager register to a local VC2 FIFO write-enable in router row 1, column 1: 15.738 ns data path delay (2.596 ns logic, 13.142 ns routing), with 13 logic levels. All specified timing constraints were met at 50 MHz; 100 MHz operation of the mesh is not claimed. The positive 24 ps hold margin is small. DRC reported one ZPS7-1 warning; methodology reported ULMTCS-1 (1,279 control sets, above the 7.5% guideline). Estimated on-chip power: 0.342 W (0.233 W dynamic, 0.109 W static), medium confidence, no simulation activity file.

The bitstream was successfully programmed via USB-JTAG. Startup status HIGH and the observed outputs LD0=ON, LD1=OFF, LD2=blinking, LD3=ON establish the RTL-defined on-board PASS indication. The synthesizable self-test executes 80 rounds × 20 endpoints × 3 flits = 4,800 full-word comparisons on 1,600 source–destination–injection-VC combinations (including local deliveries), checks injection credit accounting and waits for round completion. The separate simulation scoreboard's 24,000 field checks are not an on-board counter. This finite workload does not prove deadlock freedom or exhaustive internal routing-path coverage.

[December 31 raw reports and hardware validation notes](zedboard_2026-12-31/README.md)

## Historical Vivado results

Earlier out-of-context self-test builds for XC7Z020-CLG484-1 targeted 50 MHz.

| Mesh | LUTs | Registers | Setup slack | Hold slack |
|---|---:|---:|---:|---:|
| 2 × 2 | 5,537 | 2,394 | +5.395 ns | +0.039 ns |
| 4 × 4 | 30,574 | 11,588 | +3.639 ns | +0.027 ns |
| 4 × 5 | 39,405 | 14,778 | +2.401 ns | +0.027 ns |

The 4 × 5 build used 74.07% of LUTs and 79.55% of slices. These results predate the board wrapper. The board-wrapper builds and December 31 physical validation are documented above.
