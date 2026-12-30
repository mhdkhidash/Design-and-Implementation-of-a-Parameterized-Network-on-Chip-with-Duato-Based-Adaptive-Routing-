// =============================================================================
// duato_pkg.sv  -  Block B1: parameters, derived widths and shared types
// -----------------------------------------------------------------------------
// Single source of truth for the Stage 1 Duato router (Track B style).
// Every other module imports this package, so changing a parameter here
// resizes the supported fields; the 2-D mesh always has five ports.
//
// Port index convention (LLD Section 6.5, senior RTL convention):
//   0 = North, 1 = East, 2 = South, 3 = West, 4 = Local
//
// VC convention (LLD Section 6.1):
//   VC0        = escape channel, XY routing only
//   VC1..VC3   = adaptive channels, minimal routing
// =============================================================================
package duato_pkg;

  // ---------------------------------------------------------------- parameters
  localparam int NUM_PORTS  = 5;    // N, E, S, W, Local (fixed by 2-D mesh)
  parameter int NUM_VCS    = 4;    // VC0 escape + VC1..VC3 adaptive
  parameter int VC_DEPTH   = 4;    // flits per VC FIFO
  parameter int FLIT_WIDTH = 32;   // total flit width in bits
  parameter int X_WIDTH    = 4;    // mesh X coordinate width
  parameter int Y_WIDTH    = 4;    // mesh Y coordinate width

  // ------------------------------------------------------------ derived widths
  localparam int PORT_ID_W = ((NUM_PORTS > 1) ? $clog2(NUM_PORTS) : 1);     // 3 bits for 5 ports
  localparam int VC_ID_W   = ((NUM_VCS > 1) ? $clog2(NUM_VCS) : 1);         // 2 bits for 4 VCs
  localparam int PTR_W     = ((VC_DEPTH > 1) ? $clog2(VC_DEPTH) : 1);        // FIFO pointer width (2)
  localparam int CNT_W     = ((VC_DEPTH > 0) ? $clog2(VC_DEPTH + 1) : 1);    // FIFO/credit count width (3)
  localparam int TYPE_W    = 2;                       // flit type field
  localparam int PAYLOAD_W = FLIT_WIDTH - TYPE_W - X_WIDTH - Y_WIDTH; // 22 bits

  // ----------------------------------------------------------- port encoding
  typedef enum logic [PORT_ID_W-1:0] {
    PORT_N = 3'd0,
    PORT_E = 3'd1,
    PORT_S = 3'd2,
    PORT_W = 3'd3,
    PORT_L = 3'd4
  } port_e;

  // ------------------------------------------------------------ VC lane state
  // Lane FSM of LLD Section 6.3.
  typedef enum logic [1:0] {
    VC_IDLE    = 2'd0,   // lane empty
    VC_ROUTING = 2'd1,   // head flit present, route being computed/latched
    VC_VA      = 2'd2,   // waiting for a downstream VC
    VC_ACTIVE  = 2'd3    // holds a downstream VC, competes for the switch
  } vc_state_e;

  // ------------------------------------------------------------- flit format
  // ASSUMPTION (not in HLD/LLD, to be confirmed): the flit layout below is
  // proposed. The LLD fixes only the total width (32 bits).
  //   [31:30] ftype      flit_type_e
  //   [29:26] dest_x     destination X coordinate (X_WIDTH = 4)
  //   [25:22] dest_y     destination Y coordinate (Y_WIDTH = 4)
  //   [21:0]  payload    application data (PAYLOAD_W = 22)
  typedef enum logic [TYPE_W-1:0] {
    FLIT_HEAD = 2'b00,   // first flit of a packet, carries the destination
    FLIT_BODY = 2'b01,   // middle flit
    FLIT_TAIL = 2'b10,   // last flit, releases the VC
    FLIT_HEAD_TAIL = 2'b11 // single-flit packet (head and tail together)
  } flit_type_e;

  typedef struct packed {
    flit_type_e             ftype;
    logic [X_WIDTH-1:0]     dest_x;
    logic [Y_WIDTH-1:0]     dest_y;
    logic [PAYLOAD_W-1:0]   payload;
  } flit_t;

  // Width consistency: the packed struct must be exactly FLIT_WIDTH bits.
  // Checked in every module that uses flit_t (see duato_vc_fifo.sv).

endpackage : duato_pkg
