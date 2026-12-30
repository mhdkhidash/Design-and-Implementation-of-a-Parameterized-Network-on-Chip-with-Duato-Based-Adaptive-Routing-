`timescale 1ns/1ps
module tb_mesh_cov;
  import duato_pkg::*;
  logic clk=0,rst_n=0;
  always #5 clk=~clk;
  logic [639:0] pe_in_flit='0,pe_out_flit;
  logic [19:0] pe_in_valid='0,pe_out_valid;
  logic [39:0] pe_in_vc='0,pe_out_vc;
  logic [79:0] pe_in_credit,pe_out_credit='0;
  duato_mesh_top #(.NX(4),.NY(5)) dut(.*);

  // Sample only complete packets after checking every received flit.
`ifndef PORTABLE
  covergroup delivery with function sample(int src,int dst,int ivc,int len,int mode);
    cp_src: coverpoint src { bins nodes[]={[0:19]}; }
    cp_dst: coverpoint dst { bins nodes[]={[0:19]}; }
    cp_in: coverpoint ivc { bins vcs[]={[0:3]}; }
    cp_len: coverpoint len { bins lengths[]={1,2,3,7}; }
    cp_mode: coverpoint mode { bins sweep={0}; bins hotspot={1}; bins random_dest={2}; }
    traffic: cross cp_src,cp_dst,cp_in;
    format_vc: cross cp_len,cp_in;
  endgroup
  delivery cg=new();
`endif
  int credits[20][4], pending[20][4], dest[20], iv[20], length_f[20], tx[20], rx[20];
  logic [31:0] expected[20][7];
  bit [1599:0] hit;
  int packets, words, cycles, blocked,full_sink;
  `include "exercise.svh"
  initial begin
    int mode,done,seed,s,k,v;
    flit_t f;
    if(!$value$plusargs("SEED=%d",seed)) seed=5020;
    $display("Traffic seed %0d",seed);
    void'($urandom(seed));
    for(int n=0;n<20;n++) for(int j=0;j<4;j++) credits[n][j]=4;
    repeat(4) @(negedge clk);
    exercise_links();
    rst_n=1;
    // Each source sends one packet per round. Waiting for all tails
    // avoids assuming ordering between independent routes or VCs.
    for(int r=0;r<108;r++) begin
      mode=(r<80)?0:(r<100)?1:2;
      done=0;
      for(int n=0;n<20;n++) begin
        dest[n]=(mode==0)?(n+r/4)%20:(mode==1)?r-80:$urandom_range(19,0);
        iv[n]=(mode==2)?$urandom_range(3,0):(r+n)%4;
        length_f[n]=(mode==0)?((n+r/4)%4+1):7;
        if(length_f[n]==4) length_f[n]=7;
        tx[n]=0; rx[n]=0;
        for(int i=0;i<length_f[n];i++) begin
          f.ftype=(length_f[n]==1)?FLIT_HEAD_TAIL:(i==0)?FLIT_HEAD:
                  (i==length_f[n]-1)?FLIT_TAIL:FLIT_BODY;
          f.dest_x=4'(dest[n]%4); f.dest_y=4'(dest[n]/4);
          f.payload={7'($urandom),7'(r),3'(i),5'(n)};
          expected[n][i]=f;
        end
      end
      for(int age=0;done<20 || age<4;age++) begin
        if(age>4000) $fatal(1,"Timeout round %0d delivered %0d",r,done);
        cycles++;
        for(int n=0;n<20;n++) begin
          v=iv[n];
          pe_in_valid[n]=(tx[n]<length_f[n] && credits[n][v]>0);
          if(tx[n]<length_f[n] && !credits[n][v]) blocked++;
          pe_in_vc[2*n+:2]=2'(v);
          if(pe_in_valid[n]) pe_in_flit[32*n+:32]=expected[n][tx[n]];
          // Withhold sink credits briefly, then guarantee periodic service.
          for(int j=0;j<4;j++) pe_out_credit[4*n+j]=(pending[n][j]>0 &&
            (mode==0 || (age>=32 && (age+n+j)%4!=0)));
        end
        @(posedge clk);
        assert(!$isunknown({pe_out_valid,pe_in_credit})) else $fatal(1,"Unknown link control");
        for(int n=0;n<20;n++) begin
          if(pe_in_valid[n]) begin credits[n][iv[n]]--; tx[n]++; end
          for(int j=0;j<4;j++) begin
            if(pe_in_credit[4*n+j]) credits[n][j]++;
            if(pe_out_credit[4*n+j]) pending[n][j]--;
          end
          if(pe_out_valid[n]) begin
            f=flit_t'(pe_out_flit[32*n+:32]);
            assert(!$isunknown({f,pe_out_vc[2*n+:2]})) else $fatal(1,"Unknown output");
            s=int'(f.payload[4:0]);
            if(s>=20) $fatal(1,"Bad source");
            k=rx[s];
            if(n!=dest[s] || k>=tx[s] || f!==expected[s][k])
              $fatal(1,"Misroute, corrupt data or order error round=%0d src=%0d dst=%0d idx=%0d",r,s,n,k);
            v=int'(pe_out_vc[2*n+:2]); pending[n][v]++;
            if(pending[n][v]==4) full_sink++;
            words++; rx[s]++;
            if(rx[s]==length_f[s]) begin
              done++; packets++;
              hit[(s*20+n)*4+iv[s]]=1;
`ifndef PORTABLE
              cg.sample(s,n,iv[s],length_f[s],mode);
`endif
            end
          end
          for(int j=0;j<4;j++) begin
            assert(credits[n][j] inside {[0:4]}) else $fatal(1,"Source credit error");
            assert(pending[n][j] inside {[0:4]}) else $fatal(1,"Sink credit error");
          end
        end
        @(negedge clk);
      end
      if(r==79 && !(&hit)) $fatal(1,"Incomplete sweep");
    end
    pe_in_valid='0;
    repeat(32) begin
      for(int n=0;n<20;n++) for(int j=0;j<4;j++) pe_out_credit[4*n+j]=pending[n][j]>0;
      @(posedge clk);
      if(pe_out_valid!=='0) $fatal(1,"Late output");
      for(int n=0;n<20;n++) for(int j=0;j<4;j++) begin
        if(pe_in_credit[4*n+j]) credits[n][j]++;
        if(pe_out_credit[4*n+j]) pending[n][j]--;
      end
      @(negedge clk);
    end
    for(int n=0;n<20;n++) for(int j=0;j<4;j++)
      if(credits[n][j]!=4 || pending[n][j]!=0) $fatal(1,"Credit drain failed");
    if(packets!=2160 || words!=9120 || full_sink==0) $fatal(1,"Missing traffic or stall");
    $display("PASS mesh packets=%0d flits=%0d combinations=%0d/1600 blocked_source_cycles=%0d full_sink_events=%0d",packets,words,$countones(hit),blocked,full_sink);
    $finish;
  end
endmodule
