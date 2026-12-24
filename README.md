# Corrected Duato-based 5-port NoC RTL — proposed revision

This is a new revision of the supplied ZIP, not an overwrite of the original.
All 13 RTL modules are included. Interfaces at the mesh boundary are unchanged.
Default design: 5 ports (N,E,S,W,L), 4 VCs, depth 4, 32-bit flits, 4x4 mesh.
The 4x5 regression mesh deliberately includes coordinate (3,4).

## Routing policy (preserved)
- VC1..VC(N-1): minimal adaptive directions (X and/or Y toward destination).
- VC0: next-hop deterministic X-first XY from the CURRENT router.
- At each router, a packet head may return from VC0 to an adaptive VC.
- Select the free adaptive output VC with the highest positive credit count;
  ties: lowest port, then lowest VC. If none, try XY VC0 with positive credits.
  If no eligible output VC has space, stay in VA and retry on a later cycle.
- A downstream VC is reserved per packet, not independently per body flit.
  BODY/TAIL use the latched output port and VC until the packet tail departs.
- No deadlock detection hardware is introduced. This is an avoidance policy,
  not a proof of deadlock freedom. The full extended dependency graph, VC
  reservation/release protocol, arbitration, and sink assumptions need proof.

## Changes from supplied version

| Review item | Change |
|---|---|
| Zero-credit allocation | VA requires a positive credit; allows escape fallback instead of locking a blocked adaptive selection. |
| Congestion comparison | Search all eligible adaptive VCs, not just first free VC per port. |
| FIFO non-power-of-two depths | Explicit wrap at DEPTH-1; local count width, depth 1 support. |
| Full FIFO simultaneous read/write | Accept replacement on simultaneous pop; illegal overflow/underflow asserted. |
| Credit underflow/overflow | Guard counters and assert protocol violations. |
| Destination bounds | NX/NY propagated into route computation; invalid packet head held and flagged in simulation. |
| Missing neighbors | Per-router enabled-port mask prevents VA/credit use on disconnected ports. |
| Packet framing | Validate HEAD/HEAD_TAIL at start, BODY/TAIL after HEAD; fail-fast simulation checks. |
| Switch matching | Existing two-stage RR policy plus optional greedy completion of unmatched pairs. |
| Long VA path | Constant wrap arithmetic replaces modulo for NI search. MAX_VA_GRANTS limits grants per cycle if desired; this does not guarantee timing improvement. |
| Parameter consistency | Fixed 5-port topology, derived widths not independently configured, guards for invalid configuration. |
| Testbench | Self-checking unit and multi-source mesh regressions, assertions and progress timeout. |

Three unchanged datapath modules are included: crossbar, registered output
stage, registered credit return. The standalone RR helper remains available;
the revised switch allocator maintains its own pointers.

## Architecture options and trade-offs
- COMPLETE_MATCH=1 (default): add a greedy completion pass to the original
  two-stage arbitration. This yields a maximal matching of eligible requests,
  not necessarily maximum cardinality; it can cost combinational delay.
  Set COMPLETE_MATCH=0 on duato_mesh_top or duato_router_top for the original
  two-stage LLD behavior. Round-robin pointers advance on actual transfers.
- MAX_VA_GRANTS defaults to NUM_PORTS*NUM_VCS (no extra grant limit).
  Reducing it trades allocation throughput for fewer grants per cycle.
  It is NOT a synthesized area/timing guarantee; measure Fmax/area and consider
  pipelining in a separate microarchitecture change if required.
- A free reservation is not equivalent to a free downstream buffer slot.
  Positive-credit allocation is a deliberate policy change. Credits are
  reserved when the output register loads, not again when the link transmits.
- Invalid traffic is not repaired or dropped automatically: a malformed head
  or body stalls its lane and triggers a simulation fatal assertion. Overflow
  is rejected and flagged. Valid credit-respecting traffic must never overflow.
  Hardware recovery/error reporting would require an additional interface.
- A PE must maintain its own input credits, send well-formed packets in order
  within each VC, and return each consumed output flit's credit exactly once.
  Independent PE sources may inject on any legal VC, including VC0.
- Default standalone router has all ports enabled; set its PORT_ENABLE parameter
  if ports are absent. The mesh top computes enable masks automatically.
- Edit NUM_VCS (>=2), VC_DEPTH (>=1), FLIT_WIDTH, X_WIDTH, Y_WIDTH in the package.
  Coordinate widths must be positive, mesh sizes must fit them, and payload
  width must remain positive. The regression benches assume default-like
  parameters as explicitly asserted by each bench. Alternative configurations
  require their own verification.

## Run in QuestaSim (from this extracted folder)

```sh
vlib work
vlog -sv -f sources.f
vsim -c work.tb_units -do "run -all; quit -f"
vsim -c work.tb_smoke -do "run -all; quit -f"
```

Or use `vsim -c -do run_questa.do` on a QuestaSim installation.
Compile the package before the other sources; do not mix the old RTL and this
revision in the same compilation. For synthesis use the 13 RTL files only,
with duato_mesh_top or duato_router_top as the top level; omit both tb files.

Expected successful regression messages:
- PASS tb_units: FIFO depths 1/3/5, route validation, credit-aware VA, escape/adaptive, matching, credits
- PASS tb_smoke: 240 flits, 80 packets delivered ... cycles

The unit test intentionally checks input VC0 can select an adaptive output,
fallback when adaptive credits are zero, wait when all credits are zero,
duplicate-VC avoidance, completion-pass matching, credit exhaustion/return,
disabled boundary credits, and FIFO wraparound/full simultaneous push/pop.
The mesh test injects 80 three-flit packets from 20 simultaneous sources over
four rounds with credit-respecting injection and delayed sink credit returns.
It checks destination, payload, flit type, per-packet flit order, duplicates,
missing flits (timeout), source and sink credit accounting.

## Verification status
Static source review and package/file-list checks only. No HDL compiler,
simulator or synthesis tool was installed in the editing environment. These
are proposed corrections and runnable test sources, NOT a new passing QuestaSim
transcript. The old transcript is deliberately excluded. Run both tests and
inspect all assertions, then perform lint, synthesis/timing, stress, functional
coverage, and formal deadlock/liveness analysis before merging or claiming
the design is deadlock-free. Performance claims require measurements.
