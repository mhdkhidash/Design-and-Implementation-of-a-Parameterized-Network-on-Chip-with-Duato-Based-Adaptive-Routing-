`timescale 1ns/1ps
module unit_fifo_depth #(parameter int D=3)(input logic clk, output logic done);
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

module tb_fifo;
  logic clk=0;
  wire [3:0] done;
  always #5 clk=~clk;
  unit_fifo_depth #(.D(1)) a(clk,done[0]);
  unit_fifo_depth #(.D(3)) b(clk,done[1]);
  unit_fifo_depth #(.D(4)) c(clk,done[2]);
  unit_fifo_depth #(.D(5)) d(clk,done[3]);
  initial begin
    repeat(100) @(negedge clk);
    if(done!==4'hf) $fatal(1,"FIFO timeout");
    $display("PASS tb_fifo depths 1, 3, 4 and 5");
    $finish;
  end
endmodule
