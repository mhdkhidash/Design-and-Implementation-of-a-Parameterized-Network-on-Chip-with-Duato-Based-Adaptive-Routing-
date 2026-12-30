module duato_sw_alloc
  import duato_pkg::*;
#(parameter bit COMPLETE_MATCH = 1'b0) (
  input logic clk, rst_n,
  input logic [NUM_PORTS*NUM_VCS-1:0] sa_req,
  input logic [NUM_PORTS*NUM_VCS*PORT_ID_W-1:0] sa_port,
  output logic [NUM_PORTS*NUM_VCS-1:0] sa_grant,
  output logic [NUM_PORTS*VC_ID_W-1:0] in_sel_vc,
  output logic [NUM_PORTS-1:0] out_valid,
  output logic [NUM_PORTS*PORT_ID_W-1:0] out_sel_in
);
  // Fixed wiring between the input and output arbitration stages.
  localparam int P=NUM_PORTS, V=NUM_VCS;
  logic [V-1:0] im[P], sel[P];
  logic [P-1:0] om[P], win[P], requests[P];
  for(genvar i=0;i<P;i++) begin : g_port
    wire [V-1:0] a = sa_req[i*V+:V];
    wire [V-1:0] b = |(a & im[i]) ? (a & im[i]) : a;
    assign sel[i] = b & (~b + 1'b1);
    for(genvar j=0;j<P;j++) begin : g_edge
      wire [V-1:0] hits;
      for(genvar v=0;v<V;v++)
        assign hits[v]=sel[i][v] && (sa_port[(i*V+v)*PORT_ID_W+:PORT_ID_W]==PORT_ID_W'(j));
      assign requests[j][i]=|hits;
    end
    wire [P-1:0] d = |(requests[i] & om[i]) ? (requests[i] & om[i]) : requests[i];
    assign win[i] = rst_n ? (d & (~d + 1'b1)) : '0;
    assign out_valid[i]=|win[i];
    wire [P-1:0] served;
    for(genvar j=0;j<P;j++) assign served[j]=win[j][i];
    assign sa_grant[i*V+:V]=(|served) ? sel[i] : '0;
    always_ff @(posedge clk) begin
      if(!rst_n) begin im[i]<='1; om[i]<='1; end
      else begin
        if(|served) im[i]<=~(sel[i] | (sel[i]-1'b1));
        if(|win[i]) om[i]<=~(win[i] | (win[i]-1'b1));
      end
    end
  end
  always_comb begin
    in_sel_vc='0;
    out_sel_in='0;
    for(int i=0;i<P;i++) begin
      for(int j=0;j<P;j++)
        out_sel_in[i*PORT_ID_W+:PORT_ID_W] |= {PORT_ID_W{win[i][j]}} & PORT_ID_W'(j);
      for(int v=0;v<V;v++)
        in_sel_vc[i*VC_ID_W+:VC_ID_W] |= {VC_ID_W{sel[i][v]}} & VC_ID_W'(v);
    end
  end
  // synthesis translate_off
  initial assert(!COMPLETE_MATCH) else $fatal(1,"FPGA variant requires two-stage matching");
  // synthesis translate_on
endmodule
