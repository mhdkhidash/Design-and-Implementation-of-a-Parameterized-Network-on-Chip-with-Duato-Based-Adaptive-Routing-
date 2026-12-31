`timescale 1ns/1ps
// Single router at (1,2). Rotate five input ports across all five outputs.
module tb_router_top;
  import duato_pkg::*;
  logic clk=0,rst_n=0;
  always #5 clk=~clk;
  logic [159:0] in_flit='0,out_flit;
  logic [4:0] in_valid=0,out_valid;
  logic [9:0] in_vc=0,out_vc;
  logic [19:0] in_credit_out,out_credit_in=0;
  duato_router_top #(.NX(4),.NY(5),.MY_X(1),.MY_Y(2)) dut(.*);
  initial begin
    flit_t f;
    logic [31:0] expected[5];
    logic [4:0] seen;
    logic [19:0] due;
    int checked,p,v;
    checked=0;
    repeat(3) @(negedge clk);
    rst_n=1;
    for(int r=0;r<20;r++) begin
      seen=0; due=0;
      for(int i=0;i<5;i++) begin
        p=(i+r)%5;
        v=(i+r/5)%4;
        f.ftype=FLIT_HEAD_TAIL;
        f.dest_x=4'(p==1?2:p==3?0:1);
        f.dest_y=4'(p==0?3:p==2?1:2);
        f.payload=22'(5*r+i);
        expected[p]=f;
        in_flit[32*i+:32]=f;
        in_vc[2*i+:2]=2'(v);
        due[4*i+v]=1;
      end
      in_valid='1;
      repeat(32) begin
        @(negedge clk);
        in_valid=0;
        out_credit_in=0;
        if($isunknown({out_valid,in_credit_out}) || |(in_credit_out & ~due))
          $fatal(1,"Unexpected upstream credit or unknown control");
        due &= ~in_credit_out;
        for(int j=0;j<5;j++) if(out_valid[j]) begin
          if(seen[j] || out_flit[32*j+:32]!==expected[j] || $isunknown(out_vc[2*j+:2]))
            $fatal(1,"Delivery mismatch round %0d output %0d",r,j);
          seen[j]=1;
          checked++;
          out_credit_in[4*j+int'(out_vc[2*j+:2])]=1;
        end
      end
      if(seen!=='1 || due!==0) $fatal(1,"Missing flit or credit");
    end
    if(checked!=100) $fatal(1,"Incomplete sweep");
    $display("PASS tb_router_top 100 deliveries and input credit returns");
    $finish;
  end
endmodule
