# Design and Implementation of a Parameterized Network-on-Chip with Duato-Based Adaptive Routing

**Group 5 · PGCP-VLSI · C-DAC Hyderabad**

This SystemVerilog project connects processing elements through a configurable 2D mesh. Each router uses downstream buffer availability to select a shortest path. When the adaptive channels are unavailable, the router can request an X-first escape channel.

## Highlights

- The default mesh contains 16 routers. Each has North, East, South, West and Local ports.
- Each input stores up to 16 flits across four independent virtual channels (VCs).
- A head flit reserves an output port and VC for its packet. Body and tail flits reuse that reservation.
- Two stages of round-robin arbitration drive a 5 × 5 crossbar. An optional completion pass matches remaining eligible inputs and outputs.
- Per-VC credit counters prevent transmission to a full downstream buffer.

## Routing policy

| Channel | Eligible outputs | Selection rule |
| --- | --- | --- |
| VC1–VC3 | Directions that reduce the remaining Manhattan distance | Select the free VC with the most positive credits. Break ties by port index, then VC index. |
| VC0 | X first, then Y, from the current router | Request the escape VC if no adaptive candidate qualifies. It must be free and have credit. |
| Local delivery | Local port | Eject the packet when both destination coordinates match. |

If neither allocation succeeds, the head waits and retries. The next router makes a fresh decision. For example, a packet at (0, 2) bound for (3, 4) takes its first escape hop to (1, 2). There it may use an adaptive VC again. The unit test checks this transition.

## Router architecture

```text
Data     Input VC FIFOs → VC multiplexer → 5 × 5 crossbar → Output registers
Control  Route computation → VC allocation → Switch allocation
Credits  Downstream credit return → Credit counters → Transfer eligibility
```

Each input VC has a state machine. A valid head moves the lane from `IDLE` through `ROUTING` and `VA` to `ACTIVE`. A switch grant for the final flit returns the lane to `IDLE`.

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

| Test | Scope | Reported result in QuestaSim 2021.1 |
| --- | --- | --- |
| `tb_units` | FIFO depths 1, 3 and 5, routing, allocation, matching and credits | PASS |
| `tb_smoke` | 20 sources on a 4 × 5 mesh | PASS · 80 packets, 240 flits in 84 cycles |

The smoke test uses a fifth row to include destination (3, 4). The 84 cycles cover the complete workload. QuestaSim reported two port-kind warnings for `fifo_head` and zero errors in this run.

Open verification work includes sustained contention, starvation checks and a network-wide deadlock-freedom proof.

## Team

**Students** · Md. Abdul Kalam, Md. Fawaz Ansari, Md. Khidash, P. Ananditha

**Mentors** · Mr. Abhinandan, Mr. Khalid
