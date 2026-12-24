// Two-stage separable round robin plus optional matching completion pass.
// COMPLETE_MATCH=0 preserves the LLD's original two-stage matching.
// COMPLETE_MATCH=1 fills otherwise-idle outputs from unmatched inputs.
// The initial round-robin matching is never displaced by completion.
module duato_sw_alloc
  import duato_pkg::*;
#(parameter bit COMPLETE_MATCH = 1'b1) (
  input logic clk, rst_n,
  input logic [NUM_PORTS*NUM_VCS-1:0] sa_req,
  input logic [NUM_PORTS*NUM_VCS*PORT_ID_W-1:0] sa_port,
  output logic [NUM_PORTS*NUM_VCS-1:0] sa_grant,
  output logic [NUM_PORTS*VC_ID_W-1:0] in_sel_vc,
  output logic [NUM_PORTS-1:0] out_valid,
  output logic [NUM_PORTS*PORT_ID_W-1:0] out_sel_in
);
  logic [VC_ID_W-1:0] in_ptr[NUM_PORTS];
  logic [PORT_ID_W-1:0] out_ptr[NUM_PORTS];
  logic [PORT_ID_W-1:0] completion_ptr;
  logic [NUM_PORTS-1:0] used_in, selected;
  int first_v[NUM_PORTS], first_p[NUM_PORTS];

  function automatic int wrap_index(input int base, offset, size);
    int s;
    s = base + offset;
    return (s >= size) ? s-size : s;
  endfunction

  always_comb begin : match
    int v,i,p,ov;
    v=0; i=0; p=0; ov=0;
    sa_grant='0; in_sel_vc='0; out_valid='0; out_sel_in='0;
    used_in='0; selected='0;
    for (int n=0; n<NUM_PORTS; n++) begin
      first_v[n]=0; first_p[n]=0;
      // Stage 1: choose one requesting VC for each input.
      for (int k=0; k<NUM_VCS; k++) begin
        v=wrap_index(int'(in_ptr[n]),k,NUM_VCS);
        if (rst_n && !selected[n] && sa_req[n*NUM_VCS+v]) begin
          selected[n]=1;
          first_v[n]=v;
          first_p[n]=int'(sa_port[(n*NUM_VCS+v)*PORT_ID_W +: PORT_ID_W]);
        end
      end
    end
    // Stage 2: one round-robin winner for each requested output.
    for (int q=0; q<NUM_PORTS; q++) begin
      for (int k=0; k<NUM_PORTS; k++) begin
        i=wrap_index(int'(out_ptr[q]),k,NUM_PORTS);
        if (!out_valid[q] && selected[i] && first_p[i]==q) begin
          v=first_v[i];
          used_in[i]=1;
          sa_grant[i*NUM_VCS+v]=1;
          in_sel_vc[i*VC_ID_W +: VC_ID_W]=VC_ID_W'(v);
          out_valid[q]=1;
          out_sel_in[q*PORT_ID_W +: PORT_ID_W]=PORT_ID_W'(i);
        end
      end
    end
    // Greedy maximal matching: consider every still-idle output and every
    // unmatched input's eligible VCs. No already-granted pair is changed.
    if (COMPLETE_MATCH && rst_n) begin
      for (int q=0; q<NUM_PORTS; q++) begin
        p=wrap_index(int'(completion_ptr),q,NUM_PORTS);
        for (int k=0; k<NUM_PORTS; k++) begin
          i=wrap_index(int'(out_ptr[p]),k,NUM_PORTS);
          for (int j=0; j<NUM_VCS; j++) begin
            ov=wrap_index(int'(in_ptr[i]),j,NUM_VCS);
            if (!out_valid[p] && !used_in[i] && sa_req[i*NUM_VCS+ov] &&
                int'(sa_port[(i*NUM_VCS+ov)*PORT_ID_W +: PORT_ID_W])==p) begin
              used_in[i]=1;
              sa_grant[i*NUM_VCS+ov]=1;
              in_sel_vc[i*VC_ID_W +: VC_ID_W]=VC_ID_W'(ov);
              out_valid[p]=1;
              out_sel_in[p*PORT_ID_W +: PORT_ID_W]=PORT_ID_W'(i);
            end
          end
        end
      end
    end
  end
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      completion_ptr <= '0;
      for (int p=0; p<NUM_PORTS; p++) begin
        in_ptr[p] <= '0; out_ptr[p] <= '0;
      end
    end else begin
      completion_ptr <= PORT_ID_W'(wrap_index(int'(completion_ptr),1,NUM_PORTS));
      for (int p=0; p<NUM_PORTS; p++) begin
        if (used_in[p])
          in_ptr[p] <= VC_ID_W'(wrap_index(int'(in_sel_vc[p*VC_ID_W +: VC_ID_W]),1,NUM_VCS));
        if (out_valid[p])
          out_ptr[p] <= PORT_ID_W'(wrap_index(int'(out_sel_in[p*PORT_ID_W +: PORT_ID_W]),1,NUM_PORTS));
      end
    end
  end
endmodule
