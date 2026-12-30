`timescale 1ns/1ps
// Passive checker on the unmodified FPGA demo. Sample links before NBA updates.
module tb_scoreboard;
  logic clk=0;
  wire pass,fail,heartbeat;
  demo dut(.*);
  always #10 clk=~clk;
  int rx[20],tx[20],good[5],bad[5],injected,delivered,hits;
  logic [31:0] captured[20][240];
  int input_vc[20][80];
  bit [1599:0] seen='0;
  task automatic compare(input int field, input logic ok);
    if(ok===1'b1) good[field]++;
    else bad[field]++;
  endtask
  initial begin
    for(int cycle=1;cycle<=70000;cycle++) begin
      @(posedge clk);
      if(fail) $fatal(1,"Demo checker failed");
      if(dut.rst_n && !pass) begin
        for(int s=0;s<20;s++) if(dut.pe_in_valid[s]) begin
          int k,v;
          k=tx[s]; v=int'(dut.pe_in_vc[2*s+:2]);
          if(k>=240) $fatal(1,"Unexpected extra input");
          captured[s][k]=dut.pe_in_flit[32*s+:32];
          if(k%3==0) input_vc[s][k/3]=v;
          else if(input_vc[s][k/3]!=v) $fatal(1,"Packet changed injection VC");
          tx[s]++; injected++;
        end
        for(int d=0;d<20;d++) if(dut.pe_out_valid[d]) begin
          logic [31:0] f;
          int k,e,s,bin_id;
          k=rx[d]; e=k/3;
          // In each round (source + destination) mod 20 equals floor(round/4).
          s=(20+e/4-d)%20;
          if(k>=240 || k>=tx[s]) $fatal(1,"Unexpected output");
          f=dut.pe_out_flit[32*d+:32];
          compare(0,int'(f[29:26])==d%4);
          compare(1,int'(f[25:22])==d/4);
          compare(2,int'(f[4:0])==s);
          compare(3,int'(f[31:30])==k%3);
          compare(4,f[21:5]==captured[s][k][21:5]);
          if(k%3==2) begin
            bin_id=(20*s+d)*4+input_vc[s][e];
            if(seen[bin_id]) $fatal(1,"Duplicate combination");
            seen[bin_id]=1; hits++;
          end
          rx[d]++; delivered++;
        end
      end
      if(pass) begin
        $display("cycles=%0d injected=%0d delivered=%0d bins=%0d/1600",cycle,injected,delivered,hits);
        break;
      end
    end
    for(int i=0;i<5;i++) $display("field=%0d passed=%0d failed=%0d",i,good[i],bad[i]);
    if(!pass || fail || !(&seen) || delivered!=4800 || injected!=4800 || bad.sum()!=0) $fatal(1,"Scoreboard failure");
    $display("PASS scoreboard checks=%0d failures=%0d",good.sum(),bad.sum());
    $finish;
  end
endmodule
