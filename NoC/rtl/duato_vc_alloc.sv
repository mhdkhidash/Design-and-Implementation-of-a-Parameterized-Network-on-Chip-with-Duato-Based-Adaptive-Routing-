module duato_vc_alloc
  import duato_pkg::*;
#(
  parameter logic [NUM_PORTS-1:0] PORT_ENABLE = '1,
  parameter int MAX_GRANTS = 1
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

  // FPGA variant. Accept a persistent request into a one-stage pipeline.
  // VC_VA holds its request and coordinates until grant. Exclude the lane
  // already being served. A blocked request re-enters the round robin.
  logic [NI-1:0] mask_q, lane_q, waiting, preferred, pick;
  logic [NUM_PORTS-1:0] adapt_q, xy_q;
  logic [NO-1:0] free_q, avail, escape, winner, candidates;
  logic [NO-1:0] by_count[1:VC_DEPTH];
  logic [PORT_ID_W-1:0] port_id;
  logic [VC_ID_W-1:0] vc_id;
  assign waiting = req & ~lane_q;
  assign preferred = |(waiting & mask_q) ? (waiting & mask_q) : waiting;
  assign pick = preferred & (~preferred + 1'b1);
  assign avail = free_q | rel;
  // Compare against each legal credit count in parallel. Highest count wins.
  for(genvar j=0;j<NO;j++) begin : g_score
    wire [CNT_W-1:0] count = cnt_flat[j*CNT_W+:CNT_W];
    wire eligible = PORT_ENABLE[j/NUM_VCS] && avail[j];
    assign escape[j] = (j%NUM_VCS==0) && xy_q[j/NUM_VCS] && eligible && |count;
    for(genvar c=1;c<=VC_DEPTH;c++) begin : g_level
      assign by_count[c][j] = (j%NUM_VCS!=0) && adapt_q[j/NUM_VCS] &&
                               eligible && (count==CNT_W'(c));
    end
  end
  always_comb begin
    candidates = escape;
    for(int c=1;c<=VC_DEPTH;c++)
      if (|by_count[c]) candidates = by_count[c];
    winner = (rst_n && |(lane_q & req)) ?
             (candidates & (~candidates + 1'b1)) : '0;
    port_id='0;
    vc_id='0;
    for(int j=0;j<NO;j++) begin
      port_id |= {PORT_ID_W{winner[j]}} & PORT_ID_W'(j/NUM_VCS);
      vc_id |= {VC_ID_W{winner[j]}} & VC_ID_W'(j%NUM_VCS);
    end
    grant = lane_q & {NI{|winner}};
    grant_port='0;
    grant_vc='0;
    for(int i=0;i<NI;i++) begin
      grant_port[i*PORT_ID_W+:PORT_ID_W] = port_id;
      grant_vc[i*VC_ID_W+:VC_ID_W] = vc_id;
    end
  end
  logic [NUM_PORTS-1:0] adapt_d, xy_d;
  always_comb begin
    adapt_d='0;
    xy_d='0;
    for(int i=0;i<NI;i++) begin
      adapt_d |= {NUM_PORTS{pick[i]}} & req_adapt[i*NUM_PORTS+:NUM_PORTS];
      for(int p=0;p<NUM_PORTS;p++)
        xy_d[p] |= pick[i] && (req_xy[i*PORT_ID_W+:PORT_ID_W]==PORT_ID_W'(p));
    end
  end
  always_ff @(posedge clk) begin
    if(!rst_n) begin
      mask_q<='1;
      lane_q<='0;
      adapt_q<='0;
      xy_q<='0;
      for(int j=0;j<NO;j++) free_q[j]<=PORT_ENABLE[j/NUM_VCS];
    end else begin
      lane_q<=pick;
      adapt_q<=adapt_d;
      xy_q<=xy_d;
      if(|pick) mask_q<=~(pick | (pick-1'b1));
      free_q<=avail & ~winner;
    end
  end
  // synthesis translate_off
  initial assert(MAX_GRANTS==1) else $fatal(1,"FPGA variant requires one grant");
  always @(posedge clk) if(rst_n) begin
    assert($onehot0(grant) && $onehot0(winner));
    assert((lane_q & ~req)=='0);
  end
  // synthesis translate_on
endmodule
