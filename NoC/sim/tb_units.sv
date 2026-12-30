`timescale 1ns/1ps
module fifo_regression #(parameter int D=3)(input logic clk, output logic done);
  logic rst_n=0, wr_en=0, rd_en=0;
  logic [31:0] wr_data='0, rd_data;
  logic full,empty;
  logic [$clog2(D+1)-1:0] cnt;
  duato_vc_fifo #(.DEPTH(D),.WIDTH(32)) dut(.*);
  initial begin
    done=0;
    repeat(2) @(negedge clk); rst_n=1;
    // Fill, replace head when full, drain. Repeated passes exercise wraparound.
    for (int pass=0; pass<5; pass++) begin
      for (int i=0;i<D;i++) begin
        wr_en=1; rd_en=0; wr_data=32'(pass*100+i);
        @(negedge clk);
      end
      assert(full && cnt==D && rd_data==32'(pass*100)) else $fatal(1,"FIFO fill/head D=%0d",D);
      wr_en=1; rd_en=1; wr_data=32'(pass*100+D);
      @(negedge clk); wr_en=0; rd_en=0;
      assert(full && cnt==D) else $fatal(1,"FIFO simultaneous R/W D=%0d",D);
      for (int i=1;i<=D;i++) begin
        assert(rd_data==32'(pass*100+i)) else $fatal(1,"FIFO order D=%0d",D);
        rd_en=1; @(negedge clk); rd_en=0;
      end
      assert(empty && cnt==0) else $fatal(1,"FIFO drain D=%0d",D);
    end
    done=1;
  end
endmodule

module tb_units;
  import duato_pkg::*;
  localparam int NI=NUM_PORTS*NUM_VCS;
  logic clk=0,rst_n=0;
  always #5 clk=~clk;
  logic d1,d3,d5;
  fifo_regression #(.D(1)) f1(clk,d1);
  fifo_regression #(.D(3)) f3(clk,d3);
  fifo_regression #(.D(5)) f5(clk,d5);
  logic [NI-1:0] req='0,rel='0,grant;
  logic [NI*PORT_ID_W-1:0] req_xy='0,grant_port;
  logic [NI*NUM_PORTS-1:0] req_adapt='0;
  logic [NI*CNT_W-1:0] cnt_flat='0;
  logic [NI*VC_ID_W-1:0] grant_vc;
  duato_vc_alloc va(.*);
  logic [NI-1:0] sa_req='0, sa_grant;
  logic [NI*PORT_ID_W-1:0] sa_port='0;
  logic [NUM_PORTS*VC_ID_W-1:0] in_sel_vc;
  logic [NUM_PORTS-1:0] out_valid;
  logic [NUM_PORTS*PORT_ID_W-1:0] out_sel_in;
  duato_sw_alloc sa(.*);
  logic [X_WIDTH-1:0] dest_x;
  logic [Y_WIDTH-1:0] dest_y;
  logic [PORT_ID_W-1:0] route_xy;
  logic [NUM_PORTS-1:0] route_adapt;
  logic route_valid;
  duato_route_compute #(.MY_X(1),.MY_Y(1),.NX(4),.NY(5)) route(.*);
  logic [NI-1:0] send='0,credit_in='0,credit_ok;
  logic [NI*CNT_W-1:0] cm_counts;
  duato_credit_mgr #(.PORT_ENABLE(5'b11110)) cm(
      .clk(clk),.rst_n(rst_n),.send(send),.credit_in(credit_in),
      .cnt_flat(cm_counts),.credit_ok(credit_ok));
  task automatic reset_router();
    @(negedge clk); rst_n=0; req='0; sa_req='0; send='0; credit_in='0; rel='0;
    repeat(2) @(negedge clk); rst_n=1;
  endtask
  initial begin
    if (NUM_VCS<3 || VC_DEPTH<4 || X_WIDTH<3 || Y_WIDTH<3)
      $fatal(1,"tb_units uses default-like package (>=3 VCs, >=4 depth, >=3 coordinate bits)");
    reset_router();
    dest_x=3; dest_y=4; #1;
    assert(route_valid && route_xy==PORT_E && route_adapt==5'b00011) else $fatal(1,"Route compute");
    dest_x=4; #1;
    assert(!route_valid && route_adapt=='0) else $fatal(1,"Invalid destination");
    req[0]=1; req_xy[0 +: PORT_ID_W]=PORT_E;
    req_adapt[PORT_E]=1; req_adapt[PORT_N]=1;
    cnt_flat[(PORT_E*NUM_VCS+1)*CNT_W +: CNT_W]=1;
    cnt_flat[(PORT_E*NUM_VCS+2)*CNT_W +: CNT_W]=4;
    cnt_flat[(PORT_N*NUM_VCS+1)*CNT_W +: CNT_W]=2;
    @(negedge clk); assert(grant[0] && grant_port[0+:PORT_ID_W]==PORT_E &&
        grant_vc[0+:VC_ID_W]==2) else $fatal(1,"Max credit / input VC0 can return adaptive");
    // No positive adaptive credit, escape has credit. Reset to clear reservations.
    reset_router(); cnt_flat='0; req[0]=1;
    cnt_flat[(PORT_E*NUM_VCS)*CNT_W +: CNT_W]=4;
    @(negedge clk); assert(grant[0] && grant_vc[0+:VC_ID_W]==0 &&
        grant_port[0+:PORT_ID_W]==PORT_E) else $fatal(1,"Escape fallback");
    reset_router(); cnt_flat='0; req[0]=1;
    @(negedge clk); assert(!grant[0]) else $fatal(1,"Must wait with zero credits");
    reset_router(); cnt_flat='0;
    // Two contenders for one output VC: at most one grant.
    req[0]=1; req[1]=1; req_xy[PORT_ID_W+:PORT_ID_W]=PORT_E;
    req_adapt[NUM_PORTS+PORT_E]=1;
    cnt_flat[(PORT_E*NUM_VCS+1)*CNT_W+:CNT_W]=1;
    @(negedge clk); assert($onehot(grant)) else $fatal(1,"Duplicate VA");
    reset_router();
    // Stage 1 both prefer East; input 1 also has a VC for North.
    sa_req[0]=1; sa_port[0+:PORT_ID_W]=PORT_E;
    sa_req[NUM_VCS]=1; sa_port[NUM_VCS*PORT_ID_W+:PORT_ID_W]=PORT_E;
    sa_req[NUM_VCS+1]=1; sa_port[(NUM_VCS+1)*PORT_ID_W+:PORT_ID_W]=PORT_N;
    // The optimized two-stage allocator serves East first. Its round-robin
    // state gives the competing input the next turn and then selects North.
    #1; assert(sa_grant===20'h00001 && out_valid===5'b00010)
      else $fatal(1,"First East winner");
    @(negedge clk); assert(sa_grant===20'h00010)
      else $fatal(1,"Second East winner");
    @(negedge clk); assert(sa_grant===20'h00021 && out_valid===5'b00011)
      else $fatal(1,"Parallel switch grants");
    reset_router();
    assert(!credit_ok[0] && cm_counts[0+:CNT_W]==0) else $fatal(1,"Boundary credit");
    send[NUM_VCS]=1;
    repeat(VC_DEPTH) @(negedge clk);
    send='0; #1;
    assert(!credit_ok[NUM_VCS]) else $fatal(1,"Credit exhaustion");
    credit_in[NUM_VCS]=1; @(negedge clk); credit_in='0; #1;
    assert(cm_counts[NUM_VCS*CNT_W+:CNT_W]==1) else $fatal(1,"Credit return");
    wait(d1 && d3 && d5);
    $display("PASS tb_units: FIFO depths 1/3/5, route validation, credit-aware VA, escape/adaptive, matching, credits");
    $finish;
  end
  initial begin #100000; $fatal(1,"Unit timeout"); end
endmodule
