// =============================================================================
// duato_rr_arb.sv  -  Standalone round-robin arbiter helper (retained for reuse)
// -----------------------------------------------------------------------------
// Grants one of N requests. The search starts just after the last winner, so
// persistent requesters take turns when updates continue.
//   req    : request bits
//   update : advance the pointer past the winner (only if a grant is made)
//   grant  : one-hot winner
//   idx    : index of the winner
//   any    : at least one request was granted
// =============================================================================
module duato_rr_arb #(
  parameter int N = 4,
  localparam int ID_W = (N > 1) ? $clog2(N) : 1
) (
  input  logic                    clk,
  input  logic                    rst_n,
  input  logic [N-1:0]            req,
  input  logic                    update,
  output logic [N-1:0]            grant,
  output logic [ID_W-1:0]    idx,
  output logic                    any
);

  logic [ID_W-1:0] ptr;

  always_comb begin : pick
    int j;
    j = 0;
    grant = '0;
    idx   = '0;
    any   = 1'b0;
    for (int k = 0; k < N; k++) begin
      j = int'(ptr) + k;
      if (j >= N) j = j-N;
      if (rst_n && !any && req[j]) begin
        grant[j] = 1'b1;
        idx      = ID_W'(j);
        any      = 1'b1;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (!rst_n)
      ptr <= '0;
    else if (update && any)
      ptr <= ((idx == ID_W'(N-1)) ? '0 : idx + 1'b1);
  end

endmodule : duato_rr_arb
