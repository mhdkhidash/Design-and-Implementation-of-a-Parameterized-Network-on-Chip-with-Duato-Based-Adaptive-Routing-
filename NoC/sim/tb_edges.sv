`timescale 1ns/1ps
module tb_edges;
  import duato_pkg::*;
  logic clk=0,rst_n=0;
  always #10 clk=~clk;
  logic [3:0] dest_x,dest_y;
  wire [2:0] route_xy;
  wire [4:0] route_adapt;
  wire route_valid;
  duato_route_compute #(.NX(4),.NY(5),.MY_X(1),.MY_Y(2)) r(.*);
  logic wr_en=0,rd_en=0;
  logic [31:0] wr_data;
  wire [31:0] rd_data;
  wire empty,full;
  wire [2:0] cnt;
  duato_vc_fifo fifo(.*);
  logic [19:0] send=0,credit_in=0;
  wire [59:0] cnt_flat;
  wire [19:0] credit_ok;
  duato_credit_mgr cm(.*);
  initial begin
    for(int x=0;x<16;x++) for(int y=0;y<16;y++) begin
      logic [4:0] mask;
      int xy;
      dest_x=4'(x); dest_y=4'(y);
      #1;
      mask=0; xy=4;
      if(x<4 && y<5) begin
        mask={x==1 && y==2,x<1,y<2,x>1,y>2};
        xy=x<1 ? 3 : x>1 ? 1 : y<2 ? 2 : y>2 ? 0 : 4;
      end
      if(route_valid!==(x<4 && y<5) || route_adapt!==mask || int'(route_xy)!=xy)
        $fatal(1,"Route mismatch");
    end
    @(negedge clk); rst_n=1;
    for(int i=0;i<4;i++) begin
      wr_en=1; wr_data=i+10; send=1; @(negedge clk);
    end
    if(!full || cnt!=4 || credit_ok[0] || rd_data!=10) $fatal(1,"Fill or credit failure");
    rd_en=1; wr_data=14; send=0; credit_in=1;
    @(negedge clk);
    if(!full || cnt!=4 || cnt_flat[2:0]!=1) $fatal(1,"Concurrent pop/push failed");
    wr_en=0;
    for(int i=11;i<=14;i++) begin
      if(rd_data!=i) $fatal(1,"FIFO order");
      send=1; credit_in=1;
      @(negedge clk);
      if(cnt_flat[2:0]!=1) $fatal(1,"Concurrent credit update");
    end
    if(!empty) $fatal(1,"Drain failure");
    $display("PASS route sweep at (1,2): 20 valid and 236 invalid destinations, full FIFO pop/push and credit updates");
    $finish;
  end
endmodule
