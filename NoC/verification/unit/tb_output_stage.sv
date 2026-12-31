`timescale 1ns/1ps
module tb_output_stage;
  logic clk=0,rst_n=0;
  always #5 clk=~clk;
  logic [159:0] xbar_flit=0,link_flit;
  logic [4:0] xbar_valid=0,link_valid;
  logic [9:0] xbar_vc=0,link_vc;
  logic [19:0] send,rel;
  initial begin
    logic [19:0] active,release_map;
    repeat(2) @(negedge clk);
    rst_n=1;
    for(int v=0;v<4;v++) for(int kind=0;kind<4;kind++) begin
      active=0;
      xbar_valid='1;
      for(int p=0;p<5;p++) begin
        xbar_flit[32*p+:32]={2'(kind),30'(p+v*8)};
        xbar_vc[2*p+:2]=2'(v);
        active[4*p+v]=1;
      end
      release_map=(kind>=2)?active:0;
      #1;
      if(send!==active) $fatal(1,"Wrong combinational send");
      @(negedge clk);
      if(link_valid!==xbar_valid || link_vc!==xbar_vc ||
         link_flit!==xbar_flit || rel!==release_map) $fatal(1,"Registered output mismatch");
    end
    xbar_valid=0;
    @(negedge clk);
    if(send!==0 || rel!==0 || link_valid!==0) $fatal(1,"Idle mismatch");
    rst_n=0;
    @(negedge clk);
    if({link_flit,link_vc,link_valid,rel}!=='0) $fatal(1,"Reset mismatch");
    $display("PASS tb_output_stage 80 transfers, tail releases, idle and reset");
    $finish;
  end
  duato_output_stage dut(.*);
endmodule
