`timescale 1ns/1ps
module tb_credit_return;
  logic clk=0,rst_n=0;
  logic [19:0] popped=0,credit_out;
  always #5 clk=~clk;
  duato_credit_return dut(.*);
  task automatic check(input logic [19:0] value);
    logic [19:0] previous;
    previous=credit_out;
    popped=value;
    #1;
    if(credit_out!==previous) $fatal(1,"Unregistered credit");
    @(negedge clk);
    if(credit_out!==(rst_n?value:20'b0)) $fatal(1,"Wrong return mask");
  endtask
  initial begin
    repeat(2) @(negedge clk);
    rst_n=1;
    for(int i=0;i<20;i++) check(20'b1<<i);
    check(20'h84218);
    check(0);
    check(1); check(1);
    rst_n=0; check(1);
    $display("PASS tb_credit_return 20 lanes, concurrent and consecutive pops, reset");
    $finish;
  end
endmodule
