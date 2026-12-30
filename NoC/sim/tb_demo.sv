`timescale 1ns/1ps
module tb_demo;
  logic clk=0;
  wire pass,fail,heartbeat;
  demo dut(.*);
  always #10 clk=~clk;
  int delivered=0, combinations=0;
  bit [1599:0] seen='0;
  int seqno[20];
  initial begin
    for(int cycle=1;cycle<=70000;cycle++) begin
      @(posedge clk);
      if(fail) $fatal(1,"Hardware checker failed");
      if(dut.rst_n) for(int d=0;d<20;d++) begin
        if(dut.pe_out_valid[d]) begin
          logic [31:0] f;
          int src,epoch,idx;
          f=dut.pe_out_flit[32*d+:32];
          src=int'(f[4:0]); epoch=int'(f[11:5]);
          idx=80*src+4*d+(src%4 ^ (epoch%4));
          if(int'(f[29:26])!=d%4 || int'(f[25:22])!=d/4 ||
             src>=20 || (src+d)%20!=epoch/4 || epoch!=(delivered/60)%80 ||
             int'(f[31:30])!=seqno[d]) $fatal(1,"Bad destination, source, epoch or order");
          if(seqno[d]==0) begin
            if(seen[idx]) $fatal(1,"Duplicate packet");
            seen[idx]=1; combinations++;
          end
          seqno[d]=(seqno[d]+1)%3;
          delivered++;
        end
      end
      if(pass) begin
        if(!(&seen) || delivered!=4800 || combinations!=1600) $fatal(1,"Incomplete sweep");
        $display("PASS 4x5 demo: %0d flits, %0d packets, 400 pairs x 4 injection VCs, %0d cycles including startup and pass sampling",delivered,combinations,cycle);
        break;
      end
    end
    if(!pass || fail) $fatal(1,"Timeout or failure");
    $finish;
  end
endmodule
