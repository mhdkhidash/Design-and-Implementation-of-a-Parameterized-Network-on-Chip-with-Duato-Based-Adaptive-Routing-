# Router block tests

Run from the repository root in a VS Code PowerShell terminal with QuestaSim on PATH. Use the first command for all tests or the second for one block.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\NoC\verification\unit\run_units.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\NoC\verification\unit\run_units.ps1 -Test tb_fifo
```

Use the file name without the extension for `-Test`. Each run builds a fresh work library under `NoC/results_units_<timestamp>/` and saves one simulation log per test. The runner stops on compilation errors, simulation failures or a missing final PASS line.

| Block | Testbench | What it checks |
|---|---|---|
| VC FIFO | [tb_fifo.sv](tb_fifo.sv) | Buffer depths 1, 3, 4 and 5 |
| Route computation | [tb_route_compute.sv](tb_route_compute.sv) | 400 valid and 4,720 invalid destination cases over the 4 × 5 grid |
| VC lane | [tb_vc_lane.sv](tb_vc_lane.sv) | 17 cycle checks for state transitions, stalls and transfers |
| VC allocator | [tb_vc_alloc.sv](tb_vc_alloc.sv) | Credit preference, reservation, XY escape, retry and release |
| Round-robin arbiter | [tb_rr_arb.sv](tb_rr_arb.sv) | 320 checks including hold and wraparound. This reusable block is tested separately from switch arbitration. |
| Switch allocator | [tb_sw_alloc.sv](tb_sw_alloc.sv) | 20 contended rounds and 20 parallel rounds |
| Crossbar | [tb_crossbar.sv](tb_crossbar.sv) | 33 cases covering all 25 input-output connections |
| Credit manager | [tb_credit_mgr.sv](tb_credit_mgr.sv) | Exhaustion, recovery and simultaneous updates across 20 lanes |
| Credit return | [tb_credit_return.sv](tb_credit_return.sv) | Concurrent and consecutive FIFO pops and reset |
| Output stage | [tb_output_stage.sv](tb_output_stage.sv) | 80 transfers, tail releases, idle and reset |
| Single-router integration | [tb_router_top.sv](tb_router_top.sv) | 100 deliveries and corresponding input credit returns |

The FIFO, routing, VC allocator, crossbar and VC lane tests adapt earlier project checks. The remaining tests exercise the current RTL directly. For multi-router traffic use the [mesh regression](../../VERIFICATION.md).

## Validation

**QuestaSim 2021.1, Windows, 31 December 2026** — All 11 testbenches listed above passed with zero errors. The VC lane test passed all 17 cycle checks and recorded **100.00% functional coverage** for its own covergroup.

Each simulation issued one `vsim-8634` warning because the RTL was compiled without code coverage instrumentation. This run measured no new RTL code coverage. The [Iteration 6 regression](../../VERIFICATION.md) remains the source for the 77.11% RTL coverage result.

All 11 testbenches passed in Verilator with timing and assertions enabled. The portable build skips the VC lane covergroup and retains its cycle checks. QuestaSim runs the additional covergroup by default. These standalone results do not change the Iteration 6 merged coverage figures.

To repeat a portable test from the NoC directory, replace the test name as needed.

```bash
t=tb_fifo
verilator --binary --timing --assert -DPORTABLE -Wno-fatal -Wno-TIMESCALEMOD -f rtl_only.f verification/unit/$t.sv --top-module $t && ./obj_dir/V$t
```
