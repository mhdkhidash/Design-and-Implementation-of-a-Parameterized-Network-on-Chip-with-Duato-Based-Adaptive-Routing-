// =============================================================================
// duato_vc_fifo.sv  -  Block B2: one virtual-channel FIFO (4 flits deep)
// -----------------------------------------------------------------------------
// One instance per (input port, VC): 5 x 4 = 20 instances in the router.
//
// Behaviour (LLD Figure 1 / Section 6.7):
//   * wr_en writes wr_data at wr_ptr, then advances wr_ptr.
//   * rd_en removes the head flit, then advances rd_ptr.
//   * rd_data always shows the head flit (first-word fall-through), so the
//     route-computation stage can look at it without an extra clock.
//   * cnt counts stored flits (0..VC_DEPTH).
//   * Storage array is written WITHOUT reset so it synthesises as memory.
//     Only pointers and count are reset.
//
// Flow control: the upstream credit counter (B9) guarantees that a write never
// arrives when the FIFO is full. A full FIFO may accept a simultaneous read/write; otherwise an
// illegal write is rejected and a simulation assertion detects the violation.
// =============================================================================
module duato_vc_fifo
  import duato_pkg::*;
#(
  parameter int DEPTH = VC_DEPTH,
  parameter int WIDTH = FLIT_WIDTH,
  localparam int LOCAL_CNT_W = (DEPTH > 0) ? $clog2(DEPTH+1) : 1
) (
  input  logic              clk,
  input  logic              rst_n,

  input  logic              wr_en,
  input  logic [WIDTH-1:0]  wr_data,

  input  logic              rd_en,
  output logic [WIDTH-1:0]  rd_data,   // head flit (valid when !empty)

  output logic              empty,
  output logic              full,
  output logic [LOCAL_CNT_W-1:0]  cnt        // number of stored flits
);

  localparam int PTR_BITS = (DEPTH > 1) ? $clog2(DEPTH) : 1;

  // synthesis translate_off
  initial begin
    assert (DEPTH >= 1 && WIDTH >= 1) else $fatal(1, "Invalid FIFO parameters");
  end
  always @(posedge clk) if (rst_n) begin
    assert (!(wr_en && !do_wr)) else $fatal(1, "FIFO overflow");
    assert (!(rd_en && !do_rd)) else $fatal(1, "FIFO underflow");
    assert (count <= DEPTH) else $fatal(1, "FIFO count out of range");
  end
  // synthesis translate_on

  // Width check: the flit type must match the configured FLIT_WIDTH.
  if ($bits(flit_t) != FLIT_WIDTH) begin : g_width_check
    $error("duato_pkg: flit_t is %0d bits but FLIT_WIDTH is %0d", $bits(flit_t), FLIT_WIDTH);
  end

  logic [WIDTH-1:0]    mem [DEPTH];    // no reset: synthesises as memory
  logic [PTR_BITS-1:0] wr_ptr;
  logic [PTR_BITS-1:0] rd_ptr;
  logic [LOCAL_CNT_W-1:0]    count;

  // A full FIFO may replace its head on a simultaneous pop and push.
  logic do_wr, do_rd;
  assign do_wr = rst_n && wr_en && (!full || do_rd);
  assign do_rd = rst_n && rd_en && !empty;

  assign rd_data = mem[rd_ptr];
  assign empty   = (count == '0);
  assign full    = (count == LOCAL_CNT_W'(DEPTH));
  assign cnt     = count;

  // Storage: written on the clock edge, no reset.
  always_ff @(posedge clk) begin
    if (do_wr) mem[wr_ptr] <= wr_data;
  end

  // Pointers and count: reset.
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      wr_ptr <= '0;
      rd_ptr <= '0;
      count  <= '0;
    end else begin
      if (do_wr) wr_ptr <= (wr_ptr == PTR_BITS'(DEPTH-1)) ? '0 : wr_ptr + PTR_BITS'(1);
      if (do_rd) rd_ptr <= (rd_ptr == PTR_BITS'(DEPTH-1)) ? '0 : rd_ptr + PTR_BITS'(1);
      case ({do_wr, do_rd})
        2'b10:   count <= count + LOCAL_CNT_W'(1);
        2'b01:   count <= count - LOCAL_CNT_W'(1);
        default: count <= count;            // both or neither: unchanged
      endcase
    end
  end

endmodule : duato_vc_fifo
