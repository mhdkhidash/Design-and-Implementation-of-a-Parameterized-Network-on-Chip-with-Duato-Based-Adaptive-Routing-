`timescale 1ns/1ps
module tb_sw_alloc;
  logic clk=0,rst_n=0;
  always #5 clk=~clk;
  logic [19:0] sa_req=0,sa_grant;
  logic [59:0] sa_port=0;
  logic [9:0] in_sel_vc;
  logic [14:0] out_sel_in;
  logic [4:0] out_valid;
  duato_sw_alloc dut(.*);
  initial begin
    int winner;
    logic [19:0] expected;
    repeat(2) @(negedge clk); rst_n=1;
    // Five continuously active input VCs share a single output.
    sa_req=20'h11111;
    for(int t=0;t<20;t++) begin
      winner=t%5; #1;
      if(sa_grant!==(20'b1<<(4*winner)) || out_valid!==5'b1 ||
         out_sel_in[2:0]!==3'(winner)) $fatal(1,"Output fairness failure");
      @(negedge clk);
    end
    // All four VCs per input now request the same dedicated output.
    // Every input last served VC0, so each should start from VC1.
    sa_req='1;
    for(int r=0;r<20;r++) begin
      expected=0;
      for(int i=0;i<5;i++) begin
        expected[4*i+(r+1)%4]=1;
        for(int v=0;v<4;v++) sa_port[3*(4*i+v)+:3]=3'((i+r)%5);
      end
      #1;
      if(sa_grant!==expected || out_valid!=='1) $fatal(1,"Parallel grants");
      for(int i=0;i<5;i++)
        if(in_sel_vc[2*i+:2]!==2'((r+1)%4) || out_sel_in[3*((i+r)%5)+:3]!==3'(i))
          $fatal(1,"Crossbar selection");
      @(negedge clk);
    end
    sa_req=0; #1;
    if(sa_grant!==0 || out_valid!==0) $fatal(1,"Spurious grant");
    $display("PASS tb_sw_alloc 20 contended and 20 parallel rounds");
    $finish;
  end
endmodule
