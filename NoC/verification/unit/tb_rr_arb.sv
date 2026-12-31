`timescale 1ns/1ps
// Test the reusable arbiter separately. The switch uses its own arbitration.
module tb_rr_arb;
  logic clk=0,rst_n=0,update=0,any;
  logic [4:0] req=0,grant;
  logic [2:0] idx;
  always #5 clk=~clk;
  duato_rr_arb #(.N(5)) dut(.*);
  initial begin
    int first,winner;
    first=0;
    repeat(2) @(negedge clk); rst_n=1;
    for(int t=0;t<320;t++) begin
      req=5'(t/2); update=t[0]; winner=-1;
      for(int d=0;d<5;d++)
        if(winner<0 && req[(first+d)%5]) winner=(first+d)%5;
      #1;
      if(winner<0) begin
        if(any!==0 || grant!==0) $fatal(1,"Grant on empty request");
      end else begin
        if(any!==1 || grant!==(5'b1<<winner) || idx!==3'(winner)) $fatal(1,"Priority error");
        if(update) first=(winner+1)%5;
      end
      @(negedge clk);
    end
    $display("PASS tb_rr_arb 320 checks including update hold and wraparound");
    $finish;
  end
endmodule
