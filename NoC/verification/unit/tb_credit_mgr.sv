`timescale 1ns/1ps
module tb_credit_mgr;
  logic clk=0,rst_n=0;
  always #5 clk=~clk;
  logic [19:0] send=0,credit_in=0,credit_ok;
  logic [59:0] cnt_flat;
  int model[20];
  duato_credit_mgr dut(.*);
  task automatic step(input logic [19:0] used,returned);
    send=used; credit_in=returned;
    @(negedge clk);
    for(int k=0;k<20;k++) begin
      model[k]=rst_n ? model[k]+int'(returned[k])-int'(used[k]) : 4;
      if(cnt_flat[3*k+:3]!==3'(model[k]) || credit_ok[k] !== (model[k]>0))
        $fatal(1,"Mismatch lane %0d expected %0d",k,model[k]);
    end
  endtask
  initial begin
    step(0,0); rst_n=1;
    for(int i=0;i<20;i++) begin
      repeat(4) step(20'b1<<i,0);
      step(0,0);
      step(0,20'b1<<i);
      step(20'b1<<i,20'b1<<i);
      repeat(3) step(0,20'b1<<i);
    end
    step(20'h11111,0); rst_n=0; step(0,0);
    $display("PASS tb_credit_mgr all 20 lanes, exhaustion, recovery, simultaneous updates");
    $finish;
  end
endmodule
