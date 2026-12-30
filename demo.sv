`timescale 1ns/1ps
// Synthesizable self-test. Each round sends a permutation of 20 packets.
// Every endpoint injects three flits only after all credits have returned.
module demo(input wire clk,
`ifdef ZEDBOARD
  input wire clock_ready,
`endif
  output logic pass,fail, output wire heartbeat);
  logic [5:0] startup=0;
  always_ff @(posedge clk) begin
`ifdef ZEDBOARD
    if(!clock_ready) startup<=0; else
`endif
    startup<={startup[4:0],1'b1};
  end
  wire rst_n=startup[5];
  logic [24:0] ticks;
  assign heartbeat=ticks[24];
  wire [639:0] pe_in_flit,pe_out_flit;
  wire [39:0] pe_in_vc,pe_out_vc;
  wire [19:0] pe_in_valid,pe_out_valid;
  wire [79:0] pe_in_credit,pe_out_credit;
  duato_mesh_top #(.NX(4),.NY(5)) mesh(.*);
  logic [6:0] epoch;
  logic [1:0] phase;
  logic [15:0] watchdog;
  wire [19:0] done;
  logic [19:0] bad;
  wire advance=(&done) && !(|pe_out_valid) && !(|bad) && !pass && !fail;
  // Involution: partner(partner(n)) = n for a fixed round.
  function automatic logic [4:0] partner(input logic [4:0] n,input logic [4:0] shift);
    return (shift>=n) ? shift-n : 5'(6'd20+{1'b0,shift}-{1'b0,n});
  endfunction
  function automatic logic [31:0] word_for(input logic [4:0] src,dst,
                                          input logic [1:0] kind,input logic [6:0] r);
    return {kind,2'b0,dst[1:0],1'b0,dst[4:2],~src,~dst,r,src};
  endfunction
  for(genvar n=0;n<20;n++) begin: endpoint
    wire [4:0] peer=partner(5'(n),epoch[6:2]);
    wire [1:0] vc=2'(n)^epoch[1:0];
    wire [1:0] sink_vc=pe_out_vc[2*n+:2];
    logic [1:0] rx;
    logic [2:0] outstanding;
    wire returned=pe_in_credit[4*n+int'(vc)];
    wire sending=rst_n && !pass && !fail && phase<3;
    assign pe_in_valid[n]=sending;
    assign pe_in_vc[n*2+:2]=vc;
    assign pe_in_flit[n*32+:32]=word_for(5'(n),peer,phase,epoch);
    assign pe_out_credit[n*4+:4]=pe_out_valid[n] ? (4'b0001<<sink_vc) : 4'b0;
    assign done[n]=(rx==3 && outstanding==0 && phase==3);
    always_ff @(posedge clk) begin
      if(!rst_n) begin rx<=0; outstanding<=0; bad[n]<=0; end
      else begin
        if(advance) rx<=0;
        if(pe_out_valid[n]) begin
          if(rx==3 || pe_out_flit[32*n+:32]!=word_for(peer,5'(n),rx,epoch)) bad[n]<=1;
          rx<=rx+1'b1;
        end
        if(|(pe_in_credit[4*n+:4] & ~(4'b1<<vc))) bad[n]<=1;
        if(returned && outstanding==0 && !sending) bad[n]<=1;
        case({sending,returned})
          2'b10: outstanding<=outstanding+1'b1;
          2'b01: outstanding<=outstanding-1'b1;
          default: outstanding<=outstanding;
        endcase
      end
    end
  end
  always_ff @(posedge clk) begin
    if(!rst_n) begin
      pass<=0; fail<=0; ticks<=0; epoch<=0; phase<=0; watchdog<=0;
    end else begin
      ticks<=ticks+1'b1;
      if(|bad || (!pass && &watchdog)) begin fail<=1; pass<=0; end
      else if(!pass && !fail) begin
        watchdog<=watchdog+1'b1;
        if(phase<3) phase<=phase+1'b1;
        if(advance) begin
          if(epoch==79) pass<=1;
          else begin epoch<=epoch+1'b1; phase<=0; end
        end
      end
    end
  end
endmodule
