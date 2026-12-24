// Credit-aware VC allocator: maximum positive credits among all free minimal
// adaptive VCs, then positive-credit XY escape VC0. Otherwise retry VA.
// VC0 is temporary; a later router may select an adaptive VC again.
// First matching port/VC wins ties; rotating input priority prevents fixed bias.
module duato_vc_alloc
  import duato_pkg::*;
#(
  parameter logic [NUM_PORTS-1:0] PORT_ENABLE = '1,
  parameter int MAX_GRANTS = NUM_PORTS*NUM_VCS
) (
  input  logic                                    clk,
  input  logic                                    rst_n,

  // requests, one per input VC (index = port*NUM_VCS + vc)
  input  logic [NUM_PORTS*NUM_VCS-1:0]            req,
  input  logic [NUM_PORTS*NUM_VCS*PORT_ID_W-1:0]  req_xy,
  input  logic [NUM_PORTS*NUM_VCS*NUM_PORTS-1:0]  req_adapt,

  // output VCs released this cycle (tail left the output register)
  input  logic [NUM_PORTS*NUM_VCS-1:0]            rel,

  // downstream credit counts, used to prefer the less congested port
  input  logic [NUM_PORTS*NUM_VCS*CNT_W-1:0]      cnt_flat,

  // results, one entry per input VC
  output logic [NUM_PORTS*NUM_VCS-1:0]            grant,
  output logic [NUM_PORTS*NUM_VCS*PORT_ID_W-1:0]  grant_port,
  output logic [NUM_PORTS*NUM_VCS*VC_ID_W-1:0]    grant_vc
);

  localparam int NI = NUM_PORTS*NUM_VCS;   // input VCs
  localparam int NO = NUM_PORTS*NUM_VCS;   // output VCs

  logic [NO-1:0]          free_q;
  logic [NO-1:0]          free_next;
  logic [$clog2(NI)-1:0]  rr_q;

  // Working variables of the combinational allocator.
  int k, i, p, w, bp, bw, xp, sc, bs, grants_made;
  logic [NO-1:0] fc;

  always_comb begin : alloc

    fc = free_q | rel;
    grant = '0;
    grant_port = '0;
    grant_vc = '0;
    grants_made = 0;
    i = 0; p = 0; w = 0; bp = -1; bw = -1; xp = 0; sc = 0; bs = 0;
    for (k = 0; k < NI; k++) begin
      i = int'(rr_q) + k;
      if (i >= NI) i = i - NI;
      bp = -1; bw = -1; bs = 0;
      if (rst_n && req[i] && grants_made < MAX_GRANTS) begin
        for (p = 0; p < NUM_PORTS; p++) begin
          if (PORT_ENABLE[p] && req_adapt[i*NUM_PORTS+p]) begin
            for (w = 1; w < NUM_VCS; w++) begin
              sc = int'(cnt_flat[(p*NUM_VCS+w)*CNT_W +: CNT_W]);
              if (fc[p*NUM_VCS+w] && sc > bs) begin
                bs = sc; bp = p; bw = w;
              end
            end
          end
        end
        xp = int'(req_xy[i*PORT_ID_W +: PORT_ID_W]);
        if (bp < 0 && xp < NUM_PORTS) begin
          if (PORT_ENABLE[xp] && fc[xp*NUM_VCS] &&
              cnt_flat[(xp*NUM_VCS)*CNT_W +: CNT_W] != '0) begin
            bp = xp; bw = 0;
          end
        end
        if (bp >= 0) begin
          fc[bp*NUM_VCS+bw] = 1'b0;
          grant[i] = 1'b1;
          grant_port[i*PORT_ID_W +: PORT_ID_W] = PORT_ID_W'(bp);
          grant_vc[i*VC_ID_W +: VC_ID_W] = VC_ID_W'(bw);
          grants_made++;
        end
      end
    end
    free_next = fc;
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      for (int n = 0; n < NO; n++) free_q[n] <= PORT_ENABLE[n/NUM_VCS];               // enabled output VCs start free
      rr_q   <= '0;
    end else begin
      free_q <= free_next;
      rr_q   <= (rr_q == ($clog2(NI))'(NI-1)) ? '0 : rr_q + 1'b1;
    end
  end

endmodule : duato_vc_alloc
