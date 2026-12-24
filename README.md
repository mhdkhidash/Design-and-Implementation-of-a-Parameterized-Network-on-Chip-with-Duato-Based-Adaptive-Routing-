# Design and Implementation of a Parameterized Network-on-Chip with Duato-Based Adaptive Routing

**Group 5 · PGCP-VLSI · C-DAC Hyderabad**

<img width="2064" height="512" alt="Teamspace Home" src="https://github.com/user-attachments/assets/3c4f401e-2259-4f24-b2ae-f89bedbcd879" />


**Duato-based adaptive routing** is the central design feature of this parameterized SystemVerilog Network-on-Chip. At each router, a packet can take any shortest-path direction with an eligible adaptive virtual channel (VC). When none is available, the router tries a dedicated XY escape channel.

## Highlights

- **Duato-based routing with an XY escape channel.** VC1–VC3 support minimal adaptive routing. VC0 follows deterministic X-first routing from the current router.
- **Credit-aware path selection.** The allocator compares free adaptive VCs across all minimal outputs and selects the one with the most available downstream buffer slots.
- **Per-hop routing decisions.** A packet that arrives on VC0 can return to an adaptive VC at the next allocation.
- **Parameterized 2D mesh.** The default 4 × 4 network connects 16 five-port routers. Each input has four VCs with four flit slots each.
- **Wormhole switching.** The head reserves a port and VC for the packet. Two stages of round-robin arbitration schedule flits through a 5 × 5 crossbar.

## Duato-based adaptive routing

`duato_route_compute.sv` identifies the minimal output directions and the XY escape port. `duato_vc_alloc.sv` uses VC reservations and credit counts to choose the next hop. The fallback decision is local and requires no deadlock detector.

| Channel | Eligible outputs | Selection rule |
| --- | --- | --- |
| VC1–VC3 | Directions that reduce the remaining Manhattan distance | Choose the free VC with the highest credit count above zero. Break ties by port index, then VC index. |
| VC0 | X first, then Y, from the current router | Request the escape VC if no adaptive candidate qualifies. It must be free and have credit. |
| Local delivery | Local port | Eject the packet when both destination coordinates match. |

If neither allocation succeeds, the head waits and retries.

**Example.** At (0, 2), a packet bound for (3, 4) can move east or north. If no adaptive VC qualifies on either output and east VC0 is available with credit, the packet moves east to (1, 2) on VC0. At (1, 2), it can take an adaptive VC north to (1, 3) if that VC wins allocation.

## Router architecture

```text
Data     Input VC FIFOs → VC multiplexer → 5 × 5 crossbar → Output registers
Control  Route computation → VC allocation → Switch allocation
Credits  Downstream credit return → Credit counters → Transfer eligibility
```

Each input VC has a state machine. A valid head moves the lane from `IDLE` through `ROUTING` and `VA` to `ACTIVE`. A switch grant for the final flit returns the lane to `IDLE`.

<img width="4500" height="2900" alt="Duato_Router_LLD (1)" src="https://github.com/user-attachments/assets/baddef84-e906-4618-9790-88b330d359cf" />


## Repository layout

| Source | Function |
| --- | --- |
| `duato_pkg.sv` | Shared types, parameters and encodings |
| `duato_mesh_top.sv`, `duato_router_top.sv` | Mesh wiring and router integration |
| `duato_vc_fifo.sv`, `duato_vc_lane.sv` | Input buffering and packet state |
| `duato_route_compute.sv`, `duato_vc_alloc.sv` | Minimal directions, XY fallback and VC reservations |
| `duato_sw_alloc.sv`, `duato_rr_arb.sv` | Switch allocator with internal arbitration and a separate reusable arbiter |
| `duato_crossbar.sv`, `duato_output_stage.sv` | Flit selection, output registers and reservation release |
| `duato_credit_mgr.sv`, `duato_credit_return.sv` | Downstream capacity and upstream credit returns |
| `tb_units.sv`, `tb_smoke.sv` | Self-checking component and mesh tests |
| `sources.f`, `run_questa.do` | Compilation order and regression script |

## Default parameters

| Parameter | Default | Scope |
| --- | --- | --- |
| `NX` × `NY` | 4 × 4 | Mesh dimensions |
| `NUM_PORTS` | 5 | Fixed router topology |
| `NUM_VCS` | 4 | Channels per input |
| `VC_DEPTH` | 4 | Flits per FIFO |
| `FLIT_WIDTH` | 32 | Bits per flit |
| `X_WIDTH`, `Y_WIDTH` | 4 each | Destination coordinate widths |

The default flit carries the type in bits [31:30], destination X in [29:26], destination Y in [25:22] and payload in [21:0]. Each link carries a separate two-bit VC identifier and a valid flag.

## Getting started

Open PowerShell in the repository root with QuestaSim on PATH. Run both tests with `vsim -c -do run_questa.do` or use the individual commands below.

```powershell
if (!(Test-Path work)) { vlib work }
vlog -sv -f sources.f
vsim -c work.tb_units -do "run -all; quit -f"
vsim -c work.tb_smoke -do "run -all; quit -f"
```

## Verification status

**Duato routing tests.** `tb_units.sv` checks that the allocator selects the highest-credit adaptive VC for a VC0 input, falls back to XY VC0 when adaptive credits are exhausted and withholds the grant when all credits are zero.

| Test | Scope | Reported result in QuestaSim 2021.1 |
| --- | --- | --- |
| `tb_units` | FIFO depths 1, 3 and 5, routing, allocation, matching and credits | PASS |
| `tb_smoke` | 20 sources on a 4 × 5 mesh | PASS · 80 packets, 240 flits in 84 cycles |

The smoke test uses a fifth row to include destination (3, 4). The 84 cycles cover the complete workload. QuestaSim reported two port-kind warnings for `fifo_head` and zero errors in this run.

Open verification work includes sustained contention, starvation checks and a network-wide deadlock-freedom proof.

## Team

**Students** · Md. Abdul Kalam, Md. Fawaz Ansari, Md. Khidash, P. Ananditha

**Mentors** · Mr. Abhinandan, Mr. Khalid
