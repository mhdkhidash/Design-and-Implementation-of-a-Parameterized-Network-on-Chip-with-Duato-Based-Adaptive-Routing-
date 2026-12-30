# Iteration 5 coverage review and Iteration 6 tests

The measured baseline is 76.95% RTL by instance and 100% across two functional covergroups. The 80% target requires another 3.05 percentage points. No exclusions, assertion overrides or RTL changes are applied. The detailed report counts individual instances across the smoke and mesh hierarchies. See [focused term totals](iteration5.lines.csv).

| RTL location | Evidence | Action |
|---|---|---|
| duato_vc_lane.sv, lines 69 and 72 | 167 unhit terms on connected lanes at each line for the single-flit type | Send a HEAD_TAIL flit while zero through three other VCs hold reservations. Require actual single-flit link transfers on 62 directed links × four VCs. |
| duato_sw_alloc.sv, line 23 | 3,258 missed expression terms, including 1,440 on disconnected input selections | Exercise two-axis routes. A missing input cannot win a grant. Other misses require individual checks against legal routes. |
| duato_route_compute.sv, line 40 | All 1,600 validity expression terms across the two mesh tops missed at least one required outcome. The standalone check covered both terms. | Validate all 256 encoded destinations at each of 20 positions separately, outside the scored mesh suite. Never inject invalid packet heads to raise the score. |
| duato_route_compute.sv, lines 42–52 | Direction choices depend on location and arrival direction. At (3,4) legal destinations cannot be east or north. | Sweep all 240 ordered source/destination pairs where both coordinates differ. The allocator chooses actual turns. |
| duato_vc_lane.sv, line 102 | All 1,600 condition terms miss the false case. The same predicate is asserted at line 81 during routing. | Keep the invalid-head assertion enabled. Violating it is a failed simulation. |
| duato_vc_lane.sv, lines 97–125 | 432 state and 864 transition misses are confined to disconnected lanes. | Keep these entries in the raw score. Connected lanes hit all 2,624 state and 3,936 transition bins in Iteration 5. |

The 334 targeted single-flit expression misses are terms, not distinct physical links. Even closing all 334 would raise the expression category by only 0.97 percentage points (334 of 34,299), or about 0.14 points on an equal-weight average of seven categories. This experiment does not guarantee 80%. A mathematical maximum has not been established.

## Compare after the run

Run the following inside the generated results directory with Python 3 available.

    python ../closure/line_gaps.py detailed_coverage.txt
    python ../closure/analyze.py rtl.txt

Compare the connected rows at lines 69 and 72 against the baseline CSV. A link observation by itself does not certify Questa's focused expression results. Check the new report's total, the two covergroups and any regression failures separately.
