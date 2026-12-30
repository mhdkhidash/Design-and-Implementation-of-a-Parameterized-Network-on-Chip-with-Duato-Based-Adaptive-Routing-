`timescale 1ns/1ps
// Self-checking 4x5 mesh traffic: simultaneous sources, multi-flit packets,
// same-VC packet boundaries, returned input credits, delayed sink credits,
// payload/type/destination/order checks and progress watchdog.
module tb_smoke;
  import duato_pkg::*;
  localparam int NX=4, NY=5, NN=NX*NY, ROUNDS=4, NF=3, TOTAL=NN*ROUNDS*NF;
  logic clk=0,rst_n=0;
  always #5 clk=~clk;
  logic [NN*FLIT_WIDTH-1:0] pe_in_flit='0, pe_out_flit;
  logic [NN-1:0] pe_in_valid='0,pe_out_valid;
  logic [NN*VC_ID_W-1:0] pe_in_vc='0,pe_out_vc;
  logic [NN*NUM_VCS-1:0] pe_in_credit,pe_out_credit='0;
  duato_mesh_top #(.NX(NX),.NY(NY)) dut(.*);
  int source_credit[NN][NUM_VCS];
  int pending[NN][NUM_VCS];
  int seen[NN*ROUNDS];
  int sent[NN];
  int received=0,cycle=0;

  function automatic flit_t make_flit(int node,int index);
    flit_t f;
    int id,dest,seq;
    id=(index/NF)*NN+node; seq=index%NF; dest=NN-1-node;
    f.ftype=(seq==0)?FLIT_HEAD:((seq==NF-1)?FLIT_TAIL:FLIT_BODY);
    f.dest_x=X_WIDTH'(dest%NX); f.dest_y=Y_WIDTH'(dest/NX);
    f.payload=PAYLOAD_W'(id*NF+seq);
    return f;
  endfunction
  // All bookkeeping uses posedge sampling; drive at negedge.
  `include "exercise.svh"
  always @(posedge clk) begin : collect
    flit_t got, expected;
    int id, seq, src, vc;
    if (!rst_n || exercising) begin
      received=0; cycle=0;
      for (int k=0;k<NN*ROUNDS;k++) seen[k]=0;
      for (int n=0;n<NN;n++) begin
        sent[n]=0;
        for (int v=0;v<NUM_VCS;v++) begin
          source_credit[n][v]=VC_DEPTH; pending[n][v]=0;
        end
      end
    end else begin
      cycle++;
      for (int n=0;n<NN;n++) begin
        for (int v=0;v<NUM_VCS;v++) begin
          if (pe_in_credit[n*NUM_VCS+v]) source_credit[n][v]++;
          if (pe_out_credit[n*NUM_VCS+v]) pending[n][v]--;
        end
        if (pe_in_valid[n]) begin
          vc=int'(pe_in_vc[n*VC_ID_W+:VC_ID_W]);
          source_credit[n][vc]--;
          sent[n]++;
        end
        if (pe_out_valid[n]) begin
          vc=int'(pe_out_vc[n*VC_ID_W+:VC_ID_W]);
          got=flit_t'(pe_out_flit[n*FLIT_WIDTH+:FLIT_WIDTH]);
          id=int'(got.payload)/NF; seq=int'(got.payload)%NF;
          assert(id>=0 && id<NN*ROUNDS) else $fatal(1,"Bad packet ID");
          src=id%NN;
          expected=make_flit(src,(id/NN)*NF+seq);
          assert(n==NN-1-src && got===expected && seen[id]==seq)
            else $fatal(1,"Wrong destination, data, type, duplicate or order: id=%0d seq=%0d PE=%0d",id,seq,n);
          seen[id]++; received++; pending[n][vc]++;
        end
        for(int v=0;v<NUM_VCS;v++) begin
          assert(source_credit[n][v]>=0 && source_credit[n][v]<=VC_DEPTH)
            else $fatal(1,"PE injection credit imbalance");
          assert(pending[n][v]>=0 && pending[n][v]<=VC_DEPTH)
            else $fatal(1,"PE sink credit imbalance");
        end
      end
    end
  end

  initial begin : drive
    int v;
    if (X_WIDTH<2 || Y_WIDTH<3 || PAYLOAD_W<8 || NUM_VCS<2)
      $fatal(1,"tb_smoke requires >=4x5 coordinates, 8 payload bits, >=2 VCs");
    repeat(3) @(negedge clk); exercise_links(); rst_n=1;
    while(received<TOTAL) begin
      for(int n=0;n<NN;n++) begin
        v=1+n%(NUM_VCS-1);
        pe_in_valid[n]=(sent[n]<ROUNDS*NF && source_credit[n][v]>0);
        pe_in_vc[n*VC_ID_W+:VC_ID_W]=VC_ID_W'(v);
        pe_in_flit[n*FLIT_WIDTH+:FLIT_WIDTH]=make_flit(n,sent[n]);
        for(int k=0;k<NUM_VCS;k++)
          pe_out_credit[n*NUM_VCS+k]=(pending[n][k]>0 && ((cycle+n)%7>=3));
      end
      @(negedge clk);
      if(cycle>10000) $fatal(1,"Timeout: received %0d/%0d (possible progress failure)",received,TOTAL);
    end
    pe_in_valid='0;
    for(int n=0;n<NN;n++) assert(sent[n]==ROUNDS*NF) else $fatal(1,"Incomplete source");
    for(int id=0;id<NN*ROUNDS;id++) assert(seen[id]==NF) else $fatal(1,"Incomplete packet");
    // Drain pending credits and check for late duplicates.
    repeat(20) begin
      for(int n=0;n<NN;n++) for(int k=0;k<NUM_VCS;k++)
        pe_out_credit[n*NUM_VCS+k]=(pending[n][k]>0);
      @(negedge clk);
    end
    assert(received==TOTAL) else $fatal(1,"Unexpected flits after completion");
    $display("PASS tb_smoke: %0d flits, %0d packets delivered in %0d cycles",received,NN*ROUNDS,cycle);
    $finish;
  end
endmodule
