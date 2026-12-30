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

## Iteration 6 portable simulation

[Verilator output](verilator_iteration6.txt) records the route grid test, smoke and mesh runs with seed 5020. Each extended top checked 76,736 directed flits and observed all 248 directed link/VC combinations carrying single-flit packets. The standalone route test passed 5,120 comparisons.

## Iteration 5 portable simulation

[Verilator output](verilator_iteration5.txt) records the individual runs. Each of five seeds (5020–5024) passed 68,928 directed flit checks followed by 9,120 workload flits, covering 1,600 source, destination and injection-VC combinations. The separate smoke run completed its 240-flit workload after the same directed phase. The allocator passed 80 retry cases and 2,000 credit comparisons. The updated unit test passed.

These portable simulations exclude covergroups. The covergroup-enabled design elaborated with slang using --allow-use-before-declare for pre-existing FIFO declaration ordering.

## Historical Vivado results

Earlier out-of-context self-test builds for XC7Z020-CLG484-1 targeted 50 MHz.

| Mesh | LUTs | Registers | Setup slack | Hold slack |
|---|---:|---:|---:|---:|
| 2 × 2 | 5,537 | 2,394 | +5.395 ns | +0.039 ns |
| 4 × 4 | 30,574 | 11,588 | +3.639 ns | +0.027 ns |
| 4 × 5 | 39,405 | 14,778 | +2.401 ns | +0.027 ns |

The 4 × 5 build used 74.07% of LUTs and 79.55% of slices. These results predate the board wrapper. Hardware timing, utilization and physical operation of the current ZedBoard build require separate validation.
