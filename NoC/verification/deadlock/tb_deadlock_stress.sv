`timescale 1ns/1ps
// Simulation only. Fixed to the Group 5 optimized 4 x 5 configuration.
module tb_deadlock_stress;
  import duato_pkg::*;
  logic clk=0, rst_n=0;
  always #10 clk=~clk;
  logic [639:0] pe_in_flit,pe_out_flit;
  logic [19:0] pe_in_valid,pe_out_valid;
  logic [39:0] pe_in_vc,pe_out_vc;
  logic [79:0] pe_in_credit,pe_out_credit;
  duato_mesh_top #(.NX(4),.NY(5)) dut(.*);

  // Read-only probes. A directional input VC0 grant to VC1..3 on another
  // directional port is a real escape-to-adaptive hop, not local injection.
  wire [19:0] empty[20],freevc[20],vgrant[20],pop[20],enabled[20];
  wire [59:0] counts[20],ports[20];
  wire [39:0] states[20],vcs[20];
  for(genvar n=0;n<20;n++) begin: monitor
    `define R dut.g_row[n/4].g_col[n%4].u_router
    assign freevc[n]=`R.u_va.free_q;
    assign vgrant[n]=`R.va_grant_flat;
    assign pop[n]=`R.sa_grant;
    assign ports[n]=`R.va_port_flat;
    assign vcs[n]=`R.va_vc_flat;
    assign counts[n]=`R.cnt_flat;
    for(genvar j=0;j<20;j++) begin: lane
      assign empty[n][j]=`R.fifo_empty[j];
      assign enabled[n][j]=`R.PORT_ENABLE[j/4];
      assign states[n][2*j+:2]=`R.g_in[j/4].g_vc[j%4].u_lane.state;
    end
    `undef R
  end

  int tx[80],rx[80],dest[80],len[80],credit[80],owed[80],last[80],rr[20];
  int seed=5020, batches=8, holdoff=64, limit=4096, quiet_limit=256;
  int cycle_no,mode,batch,quiet,peak,peak_gap,esc,back,vc0,blocked,total,packets;
  int sent,received,planned;
  int unsigned rng;
  function automatic int unsigned draw();
    rng=rng^(rng<<13); rng=rng^(rng>>17); rng=rng^(rng<<5);
    return rng;
  endfunction
  function automatic flit_t word_at(input int id,input int idx);
    flit_t f;
    f.dest_x=4'(dest[id]%4); f.dest_y=4'(dest[id]/4);
    f.ftype=(len[id]==1)?FLIT_HEAD_TAIL:(idx==0)?FLIT_HEAD:
      (idx==len[id]-1)?FLIT_TAIL:FLIT_BODY;
    f.payload={10'(batch),7'(id),5'(idx)};
    return f;
  endfunction
  task automatic snapshot(input string reason);
    $display("SUSPECT %s seed=%0d mode=%0d batch=%0d cycle=%0d sent=%0d received=%0d target=%0d quiet=%0d",
      reason,seed,mode,batch,cycle_no,sent,received,planned,quiet);
    for(int i=0;i<80;i++) if(rx[i]<len[i])
      $display("source=%0d vc=%0d dst=%0d tx=%0d rx=%0d len=%0d credit=%0d",i/4,i%4,dest[i],tx[i],rx[i],len[i],credit[i]);
    for(int n=0;n<20;n++) if(states[n]!='0 || !(&empty[n]) || freevc[n]!=enabled[n])
      $display("router=%0d states=%h empty=%h free=%h credits=%h VA=%h pop=%h",n,states[n],empty[n],freevc[n],counts[n],vgrant[n],pop[n]);
    $fatal(1,"Investigate stalls, endpoint service and dependencies before calling this deadlock");
  endtask

  // Admit a finite batch, one packet per source/VC. No further heads are
  // admitted until all bodies, tails and credits have drained.
  task automatic run_batch;
    int i,k,d,pick,idx,outid,gap;
    bit progress,drained;
    flit_t f;
    planned=0; sent=0; received=0; quiet=0; cycle_no=0; drained=0;
    for(int n=0;n<20;n++) rr[n]=batch%4;
    for(i=0;i<80;i++) begin
      k=i/4;
      tx[i]=0; rx[i]=0; last[i]=-1;
      case(mode)
        0: d=(k<16)?(k^5):(19-k); // opposing diagonals of 2x2 squares
        1: d=batch%20;              // all sources target one endpoint
        2: d=19-k;                  // opposite coordinates
        3: d=(k%4)*5+k/4;           // rectangular transpose permutation
        4: d=(k+1+(batch%19))%20;   // cyclic shift
        default: d=int'(draw()%20);
      endcase
      dest[i]=d;
      case((batch+i)%8)
        0: len[i]=1;
        1: len[i]=VC_DEPTH-1;
        2: len[i]=VC_DEPTH;
        3: len[i]=VC_DEPTH+1;
        4: len[i]=2*VC_DEPTH-1;
        5: len[i]=2*VC_DEPTH;
        6: len[i]=2*VC_DEPTH+1;
        default: len[i]=4*VC_DEPTH;
      endcase
      if(mode==1 || mode==2) len[i]=4*VC_DEPTH;
      planned+=len[i];
    end
    while(!drained) begin
      pe_in_valid='0; pe_in_flit='0; pe_in_vc='0; pe_out_credit='0;
      // Rotate between VCs, never send on a zero credit or abandon a body.
      for(int n=0;n<20;n++) begin
        pick=-1;
        for(int j=0;j<4;j++) begin
          i=4*n+(rr[n]+j)%4;
          if(tx[i]<len[i] && credit[i]==0) blocked++;
          if(pick<0 && tx[i]<len[i] && credit[i]>0) pick=i;
          if(cycle_no>=holdoff && owed[i]>0) pe_out_credit[i]=1;
        end
        if(pick>=0) begin
          pe_in_valid[n]=1; pe_in_vc[2*n+:2]=2'(pick%4);
          pe_in_flit[32*n+:32]=word_at(pick,tx[pick]);
          rr[n]=(pick+1)%4;
        end
      end
      @(posedge clk);
      progress=0;
      if($isunknown({pe_in_credit,pe_out_valid})) $fatal(1,"Unknown control");
      for(int n=0;n<20;n++) begin
        if(pe_in_valid[n]) begin
          i=n*4+int'(pe_in_vc[n*2+:2]);
          if(tx[i]==0) last[i]=cycle_no;
          credit[i]--; tx[i]++; sent++; progress=1;
        end
        if(|pop[n]) progress=1;
        for(int j=0;j<20;j++) if(vgrant[n][j] && ports[n][3*j+:3]<4) begin
          if(vcs[n][2*j+:2]==0) begin
            vc0++;
            if(j<16 && j%4!=0) esc++;
          end else if(j<16 && j%4==0) back++;
        end
        if(pe_out_valid[n]) begin
          if($isunknown({pe_out_flit[32*n+:32],pe_out_vc[2*n+:2]})) $fatal(1,"Unknown delivery");
          f=flit_t'(pe_out_flit[32*n+:32]); i=int'(f.payload[11:5]);
          if(i>=80) $fatal(1,"Invalid stream tag");
          if(n!=dest[i] || rx[i]>=tx[i] || f!==word_at(i,rx[i]))
            $fatal(1,"Misroute, corruption, duplicate or reorder batch=%0d stream=%0d index=%0d",batch,i,rx[i]);
          outid=4*n+int'(pe_out_vc[2*n+:2]); owed[outid]++;
          gap=cycle_no-last[i]; if(gap>peak_gap) peak_gap=gap;
          last[i]=cycle_no; rx[i]++; received++; progress=1;
        end
      end
      for(i=0;i<80;i++) begin
        credit[i]+=int'(pe_in_credit[i]); owed[i]-=int'(pe_out_credit[i]);
        if(credit[i]<0 || credit[i]>VC_DEPTH || owed[i]<0 || owed[i]>VC_DEPTH)
          $fatal(1,"Endpoint credit invariant failed at %0d",i);
        if(last[i]>=0 && rx[i]<len[i] && cycle_no-last[i]>limit)
          snapshot("individual stream delivery timeout");
      end
      quiet=(progress || cycle_no<holdoff)?0:quiet+1;
      if(quiet>peak) peak=quiet;
      if(quiet>=quiet_limit) snapshot("no flit movement with sinks enabled");
      if(cycle_no>holdoff+2*limit) snapshot("batch drain deadline");
      @(negedge clk);
      cycle_no++;
      drained=(received==planned && sent==planned && pe_out_valid==='0 && pe_in_credit==='0);
      if(drained) begin
        for(i=0;i<80;i++) if(credit[i]!=VC_DEPTH || owed[i]!=0 || rx[i]!=len[i]) drained=0;
        for(int n=0;n<20;n++) begin
          if(states[n]!=='0 || empty[n]!=='1 || freevc[n]!==enabled[n] || dut.rv_out[n]!=='0) drained=0;
          for(int j=0;j<20;j++)
            if(counts[n][3*j+:3] !== (enabled[n][j]?3'd4:3'd0)) drained=0;
        end
      end
    end
    total+=received; packets+=80;
    $display("DRAIN mode=%0d batch=%0d cycles=%0d checked=%0d",mode,batch,cycle_no,received);
  endtask

  initial begin
    void'($value$plusargs("SEED=%d",seed));
    void'($value$plusargs("BATCHES=%d",batches));
    void'($value$plusargs("HOLD=%d",holdoff));
    void'($value$plusargs("GAP=%d",limit));
    void'($value$plusargs("QUIET=%d",quiet_limit));
    if(batches<1 || batches>170 || seed<=0 || holdoff<0 || limit<1 || quiet_limit<1)
      $fatal(1,"Invalid stress arguments");
    rng=seed; total=0; packets=0; peak=0; peak_gap=0; blocked=0; esc=0; back=0; vc0=0;
    pe_in_valid='0; pe_in_flit='0; pe_in_vc='0; pe_out_credit='0;
    for(int i=0;i<80;i++) begin credit[i]=VC_DEPTH; owed[i]=0; end
    repeat(4) @(negedge clk);
    rst_n=1;
    for(batch=0;batch<6*batches;batch++) begin
      mode=batch/batches;
      run_batch();
    end
    if(vc0==0 || back==0 || esc==0 || blocked==0) $fatal(1,"Insufficient stress coverage");
    $display("PASS tb_deadlock_stress seed=%0d batches=%0d packets=%0d flits=%0d max_quiet=%0d max_stream_gap=%0d VC0_grants=%0d adaptive_to_0=%0d zero_to_adaptive=%0d blocked_stream_cycles=%0d",seed,batch,packets,total,peak,peak_gap,vc0,esc,back,blocked);
    $finish;
  end
endmodule
