# Verification guide

[Run individual block tests](verification/unit/README.md) for ten router blocks and one single-router integration test. Each test can run independently of the mesh regression.

```mermaid
flowchart TD
  A["Seed and traffic schedule"] --> B["Credit-aware source driver"]
  B --> C["4 × 5 mesh"]
  B --> D["Expected flits and stream order"]
  C --> E["Destination monitors"]
  E --> F["Delivery checker"]
  D --> F
  F --> G["Completion and credit checks"]
  F --> H["Delivery covergroup in main workload"]
  I["VC allocator tests"] --> J["Recovery covergroup"]
  H --> K["Questa UCDB merge"]
  J --> K
  C -->|"RTL coverage"| K
```

## Deadlock stress tests

[Run the six traffic patterns](verification/deadlock/) and [inspect the per-seed results](reports/deadlock/). This suite checks stream progress, packet delivery, credit restoration and complete mesh drainage separately from the coverage regression.

## Iteration 6

The two extended mesh tops retain all prior traffic. They add 3,968 flits in reservation tests and 3,840 in diagonal tests. Every normal directed phase checks 76,736 flits before the original workload. Single-flit coverage is checked by sampling the actual link valid, VC ID and flit type. The 48 diagonal displacements cover all 240 ordered pairs that differ in both axes, with four input VCs and four flits per packet.

The separate tb_route_grid checks all 5,120 coordinate/address pairs against a Manhattan-distance model. It does not contribute hardware instances to the merged score. See [line review](reports/LINE_REVIEW.md) for interpretation.

## Retained Iteration 5 tests

The main PowerShell script first runs the updated tb_units independently so it does not add hardware instances to the score. It checks FIFO depths 1, 3 and 5, routing, credit exhaustion, pipelined grants and successive switch winners. It replaces the old test's assumption that a second matching pass runs in the same cycle.

The merged regression retains the five tops tb_alloc, tb_edges, tb_escape_cov, tb_smoke and tb_mesh_cov. The extended copies of the last two come from closure. The smoke and mesh directed phases share exercise.svh.

- **Allocator choices.** 20 requesters × four diagonal direction pairs × 25 credit pairs give 2,000 comparisons. The expected result uses maximum positive credit, then the lowest flattened eligible index for ties. When both adaptive credits are zero it requires the XY escape VC. The original 80 recovery checks also run.
- **Split destinations.** Every source drives its four VCs toward four distinct destinations. Sixty rounds use four-flit packets and twenty rounds use single-flit packets. This adds 20,800 flits per extended mesh test. The checker reconstructs the source for each possible injection VC with the inverse destination mapping. It requires exactly one matching outstanding word and verifies order, delivery counts and credit balance.
- **Scope.** The Iteration 5 directed phase totals 68,928 checked flits per extended test, excluding reset-aborted trials. The main scoreboard and smoke workloads follow separately. A directed flit is not the same unit as one field comparison. The coverage plan is unchanged.
- **Separate stress mode.** Running with -BodyProbe adds non-head coordinate conflicts and out-of-range non-head fields. Keep these results separate from normal traffic. They may violate the system-level flit format. Never merge this database into the standard measurement.

## Reports

Check progress.txt, functional.txt, rtl.txt, gaps.csv and html/index.html. A successful standard script creates Iteration6_Reports.zip. Check the 2,687 baseline entries and bin totals before comparing. Functional bins cover delivery and allocation scenarios. They do not establish exhaustive RTL coverage or prove network liveness.

Run `python closure/analyze.py path/to/rtl.txt` to produce per-metric and connected-transition CSVs. The boundary grouping is diagnostic. Never substitute its adjusted percentages for the by-instance total.

## Reproduce the portable tests

Use Verilator with timing support from the `NoC/` project directory. PORTABLE omits SystemVerilog covergroups. Leave it undefined for Questa.

```bash
mkdir -p obj_dir
for src in verification/tb_route_grid.sv sim/tb_units.sv verification/tb_escape_cov.sv closure/tb_smoke.sv closure/tb_mesh_cov.sv; do
  top=$(basename "$src" .sv)
  verilator --binary --timing --assert -Wno-fatal -Wno-TIMESCALEMOD -DPORTABLE -Iclosure -f rtl_only.f "$src" --top-module "$top" --Mdir "obj_dir/$top" || exit 1
  "obj_dir/$top/V$top" +SEED=5020 || exit 1
done
```
