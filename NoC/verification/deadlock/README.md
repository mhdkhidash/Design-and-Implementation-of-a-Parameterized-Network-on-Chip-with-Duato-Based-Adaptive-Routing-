# Mesh deadlock stress tests

[QuestaSim report](../../reports/deadlock/NoC_QuestaSim_Stress_Report.pdf) · [Run evidence](../../reports/deadlock/)

From the repository root in Windows PowerShell, with QuestaSim on PATH, run

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\NoC\verification\deadlock\run_stress.ps1 -RtlRoot .\NoC
python .\NoC\verification\deadlock\check_escape.py
```

The second command is a separate Python 3 routing check. The runner writes per-seed logs and summary.txt under `NoC/verification/deadlock/results_<timestamp>/`. Append `-Runs 1` for a shorter test. The probes assume the optimized 4 × 5 mesh, four VCs, four FIFO slots per VC and 32-bit flits. Keep this simulation separate from the coverage merge and FPGA build.

## What passes

Each batch admits one packet per source and injection VC, 80 total. Sources rotate among VCs according to returned credits. Sinks accept allowed flits but delay all credit returns for the first 64 cycles by default. After this interval every pending sink VC can return one credit per cycle. The next batch starts only when all 80 packets are complete and the mesh has drained. No reset separates batches.

| Mode | Traffic |
|---|---|
| 0 | Opposing diagonal traffic in 2 × 2 squares in the first four rows. Last row targets the bottom row. |
| 1 | All sources to one destination, 16 flits per packet |
| 2 | Opposite coordinates, 16 flits per packet |
| 3 | Rectangular transpose permutation |
| 4 | Cyclic destination shifts |
| 5 | Seeded random destinations |

Other modes cycle through 1, 3, 4, 5, 7, 8, 9 and 16 flits around FIFO depth boundaries. Only mode 5 varies with seed. These are finite batches, not perpetual injection.

The scoreboard checks each 32-bit word, destination, stream order, credits and complete delivery. DRAIN requires all 400 lane FSMs idle, all FIFO empty flags asserted, enabled reservations free, all link output valids clear, and internal and endpoint credit accounting restored. Each run must exercise input blocking and both directions of VC class changes. Transition counts use directional input and directional output allocator grants, excluding local injection and ejection. Counts are grants, not distinct packets.

## Results and interpretation

QuestaSim 2021.1 and Verilator 5.054 produced identical DRAIN records and PASS counters. The five standard seeds 5020–5024 passed 240 batches, 19,200 packets and 187,200 checked flits. There were 5,752 adaptive-to-VC0 and 3,071 VC0-to-adaptive directional grants. The longest batch lasted 1,331 cycles. The longest gap to a stream's first or next delivery was 1,303 cycles. The longest consecutive quiet interval after sink service began was one cycle. See the [summary](../../reports/deadlock/summary.txt).

Additional Verilator-only checks used 0 and 128 cycles of sink credit withholding. Both passed. An intentionally short two-cycle stream limit raised a timeout on healthy traffic, demonstrating why a timeout requires investigation. These extra checks are outside the table totals.

| Argument | Default | Meaning |
|---|---:|---|
| -Seed, -Runs | 5020, 5 | Initial seed and number of successive runs |
| -Batches | 8 | Batches per mode, 1 to 170 |
| -HoldCycles | 64 | Initial sink credit delay per batch |
| -QuietCycles | 256 | Consecutive cycles without injection, internal FIFO pop or delivery after sink service starts |
| -GapCycles | 4096 | Maximum permitted gap after first injection or previous delivery for a still incomplete stream, including sink delay |

A separate batch deadline is HoldCycles + 2 × GapCycles. Limits are adjustable diagnostics chosen for testing, not proven delay bounds. The individual alarm watches one stream even when others make progress. A long stream gap can be ordinary hotspot queueing. SUSPECT prints undelivered streams and router state. For each router, lane j = 4 × input port + VC. State uses two bits per lane starting at bit 2j, with 0 idle, 1 routing, 2 waiting for VC, 3 active. Credits use three bits per output VC. Ports 0 through 4 are north, east, south, west and local. Check endpoint service and credit conservation, then trace holders of each requested resource and all legal alternatives. Confirm a closed wait with no possible progress before diagnosing deadlock. The test stops on failure and never forces recovery.

## Why returning from VC0 deserves a closer look

Run the Python command above. The independent routing model covers all 400 ordered endpoints including local pairs. It enumerates 1,524 minimal paths and checks 438 distinct ordered pairs of possible VC0 links across 62 directed links. It retains earlier escape links across intervening adaptive hops.

Rank horizontal east links by departure x and west links by 3−x. Rank vertical north links by 3+y and south links by 3+(4−y). Horizontal ranks span 0–2 and vertical ranks 3–6. Minimal movement cannot reverse direction. A vertical XY escape hop is legal only when the destination column is reached. All subsequent minimal hops must then remain vertical until ejection. Therefore every later escape link has higher rank even if adaptive links intervene. This rules out cycles in this modeled escape ordering.

A full RTL proof would also have to show that blocked heads retain a usable escape request when resources become available, arbiter and reservation interactions preserve progress, credit returns are conserved and finite packets complete under fair injection and ejection. The model omits these stateful mechanisms. A finite stress run and the rank check do not establish liveness for every reachable RTL state.

## Portable reproduction

From the NoC directory, use the following commands on Linux. The pip-installed Verilator command may be named verilator-cli.

```bash
verilator --binary --timing --assert -Wno-fatal -Wno-TIMESCALEMOD -j 4 -f rtl_only.f verification/deadlock/tb_deadlock_stress.sv --top-module tb_deadlock_stress
for s in 5020 5021 5022 5023 5024; do
  ./obj_dir/Vtb_deadlock_stress +SEED=$s || exit 1
done
```
