`timescale 1ns/1ps
module tb_vc_alloc;
  import duato_pkg::*;
  logic clk=0,rst_n=0;
  logic [19:0] req=0,rel=0,grant;
  logic [59:0] req_xy=0,cnt_flat=0,grant_port;
  logic [99:0] req_adapt=0;
  logic [39:0] grant_vc;
  duato_vc_alloc dut(.*);
  always #10 clk=~clk;
  task automatic check_one(input int p,v);
    @(negedge clk);
    if(grant!==1 || grant_port[2:0]!==3'(p) || grant_vc[1:0]!==2'(v))
      $fatal(1,"Wrong winner");
    @(negedge clk);
    req=0;
  endtask
  initial begin
    repeat(3) @(negedge clk);
    rst_n=1;
    req=1; req_xy[2:0]=1; req_adapt[4:0]=5'b00011;
    cnt_flat[2*3+:3]=4; cnt_flat[7*3+:3]=3; cnt_flat[4*3+:3]=4;
    check_one(0,2);
    req=1; check_one(1,3);
    req=1; check_one(1,0);
    req=1;
    repeat(4) begin @(negedge clk); if(grant!==0) $fatal(1,"Reused busy VC"); end
    rel[2]=1; cnt_flat[2*3+:3]=0;
    @(negedge clk); rel=0;
    repeat(3) begin @(negedge clk); if(grant!==0) $fatal(1,"Granted at zero credit"); end
    cnt_flat[2*3+:3]=1;
    repeat(4) begin
      @(negedge clk);
      if(grant==1 && grant_vc[1:0]==2 && grant_port[2:0]==0) begin
        $display("PASS tb_vc_alloc credit preference, reservation, XY escape, retry and release");
        break;
      end
    end
    if(grant!==1 || grant_vc[1:0]!==2 || grant_port[2:0]!==0) $fatal(1,"No progress");
    $finish;
  end
endmodule
