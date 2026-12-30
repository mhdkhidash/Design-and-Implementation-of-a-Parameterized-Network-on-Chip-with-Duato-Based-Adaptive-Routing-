// Called at a falling edge before the original workload. No force or RTL changes.
bit exercising=1;
bit probe_body;
int extra_mode;
function automatic int permuted(int n,int step,int inverse);
  // coprime multipliers modulo 20 and their inverses
  int a,b;
  case(step/20)
    0: begin a=3; b=7; end
    1: begin a=9; b=9; end
    default: begin a=17; b=13; end
  endcase
  return inverse!=0 ? (b*(n+20-step%20))%20 : (a*n+step)%20;
endfunction
function automatic int target_node(int n,int q,int hops);
  case(q)
    0:return n+4*hops<20?n+4*hops:-1;
    1:return n%4+hops<4?n+hops:-1;
    2:return n>=4*hops?n-4*hops:-1;
    3:return n%4>=hops?n-hops:-1;
    5: begin
      // Mirrored permutation. Every source has one distinct sink per
      // round, and applying the same mapping twice recovers the source.
      return 4*((5+hops/4-n/4)%5)+(4+hops%4-n%4)%4;
    end
    6: begin
      // Swap opposite corners of a selected rectangle. Four origins
      // inject concurrently. Skip nodes outside the selected rectangle.
      int x,y,x0,y0,w,h;
      x=n%4; y=n/4; w=1+(hops/12)%3; h=1+(hops/36)%4;
      x0=(hops%3)%(4-w); y0=((hops/3)%4)%(5-h);
      if((x==x0 || x==x0+w) && (y==y0 || y==y0+h))
        return 4*(2*y0+h-y)+(2*x0+w-x);
      return -1;
    end
    7:return permuted(n,hops,0);
    8:return permuted(n,hops,1);
    default:return n;
  endcase
endfunction
// For each injection VC, use a bijection. Simultaneous streams from
// the same physical input compete for four different destinations.
function automatic int split_map(int n,int v,int trial,int inv);
  int step;
  step=20*((trial/20)%3)+(trial+5*v)%20;
  return permuted(n,step,inv);
endfunction
// Trial selects a direction and the number of already reserved VCs.
// A single-flit packet follows 0, 1, 2 or 3 long packet heads.
function automatic int packet_size(int q,int trial,int v,int default_size);
  if(q==11 && v==trial%4) return 1;
  return default_size;
endfunction
// Translate the source by a nonzero displacement on both axes.
// The inverse map lets the scoreboard identify the only legal source.
function automatic int diag_node(int n,int trial,int inv);
  int dx,dy,x,y;
  dx=(trial%3+1)*((trial/12)%2==0?1:-1);
  dy=((trial/3)%4+1)*(trial<24?1:-1);
  x=n%4+(inv==0?dx:-dx); y=n/4+(inv==0?dy:-dy);
  if(x<0 || x>=4 || y<0 || y>=5) return -1;
  return y*4+x;
endfunction
function automatic logic [31:0] test_word(int n,int d,int v,int i,int pattern,int len);
  // A unique full word per source, injection VC and sequence index.
  logic [21:0] data_bits;
  logic [7:0] fields;
  fields={4'(d%4),4'(d/4)};
  // Only in the optional robustness suite. HEAD stays valid and unchanged.
  // A later word should never re-route the reserved packet.
  if(extra_mode==8 && i!=0) begin
    case (i)
      1: fields=8'h00;
      2: fields=8'h34;
      3: fields=8'h04;
      4: fields=8'h30;
      5: fields=8'hf0;
      6: fields=8'h0f;
      7: fields=8'hff;
      8: fields={4'(n%4),4'(n/4)};
      9: fields=8'h12;
      default: fields=8'h55;
    endcase
  end
  data_bits={12'(pattern),4'(i),2'(v),4'(n)} ^ (n>=16?22'h100000:22'b0);
  if(pattern[0]) data_bits=~data_bits;
  // Preserve packet identity while varying the full payload between rounds.
  if(extra_mode>=7) data_bits ^= 22'(pattern*32'h45d9f3b);
  return {len==1?2'b11:i==0?2'b00:(i==len-1?2'b10:2'b01),fields,data_bits};
endfunction
task automatic exercise_links;
  int sent_count[20][4],received_count[20][4],free_slots[20][4],owed[20][4];
  int single_words,diag_words,split_total,candidate,extra_total,len,turn_total,offset,d,j,p,src,found,total,observed,want,cut,pattern,stalls,full_events,aborts;
  bit [319:0] link_seen,single_seen;
  logic [31:0] got_word;
  probe_body=$test$plusargs("BODY_PROBE");
  extra_total=0;
  split_total=0; turn_total=0;
  if(!$value$plusargs("SEED=%d",offset)) offset=5020;
  offset=offset%4096;
  single_words=0; diag_words=0; single_seen='0; total=0; stalls=0; full_events=0; aborts=0; link_seen='0;
  // Four concurrent long packets per active source. All four VCs must
  // reserve the same output before tails can free any reservations.
  for(int q=0;q<13;q++) begin
    if(q==8 && !probe_body) continue;
    for(int trial=0;trial<(q==12?48:q==11?16:q==10?20:q==9?60:q==8?5:q==7?60:q==5?40:q==6?36:q==4?41:24);trial++) begin
      extra_mode=q;
      len=q==12?4:q==11?5:q==10?1:q==9?4:q==7?3:q==5?3:q==6?4:11;
      cut=q<5 && trial<17 ? trial+1 : 0;
      // Second local reset sweep shifts the lane independently of reset time.
      if(q==4 && trial>=24) cut=trial-23;
      p=trial<21 ? 1 : 1+(trial-20)%(q==4?1:(q%2==0?4:3));
      if(q==7) p=trial;
      if(q==5) p=trial%20;
      if(q==6) p=(trial%12)+12*((trial/12+offset)%3)+36*((trial/12+offset)%4);
      pattern=(trial*173+q*47+(q>=5?offset:0))%4096;
      pe_in_valid='0; pe_out_credit='0; pe_in_flit='0; pe_in_vc='0;
      rst_n=0; repeat(3) @(negedge clk);
      rst_n=1; observed=0; want=0;
      for(int n=0;n<20;n++) begin
        if(q==11) begin
          if(target_node(n,trial/4,1)>=0) want+=16;
        end else if(q==12) begin
          if(diag_node(n,trial,0)>=0) want+=16;
        end else if(target_node(n,q==8?trial:q,p)>=0) want+=4*len;
        for(int v=0;v<4;v++) begin
          sent_count[n][v]=0; received_count[n][v]=0;
          free_slots[n][v]=4; owed[n][v]=0;
        end
      end
      for(int t=0;t<600;t++) begin
        pe_in_valid='0;
        for(int n=0;n<20;n++) begin
          d=target_node(n,q==8?trial:q,p);
          j=(t+trial+n+((q==4 && trial>=24)?1:0))%4;
          if(q==11) begin d=target_node(n,trial/4,1); j=t%4; end
          else if(q==12) d=diag_node(n,trial,0);
          else if(q>=9) d=split_map(n,j,trial,0);
          // Rotate lanes, pause producers, then hold off sink credits.
          if(d>=0 && sent_count[n][j]<packet_size(q,trial,j,len) && !(t>=4 && t<12)) begin
            if(free_slots[n][j]>0) begin
              pe_in_valid[n]=1; pe_in_vc[2*n+:2]=2'(j);
              pe_in_flit[32*n+:32]=test_word(n,d,j,sent_count[n][j],pattern,packet_size(q,trial,j,len));
            end else stalls++;
          end
          for(int v=0;v<4;v++)
            pe_out_credit[4*n+v]=owed[n][v]>0 && t>=72 && (t+n+v)%5!=0;
        end
        @(posedge clk);
        if($isunknown({pe_in_credit,pe_out_valid})) $fatal(1,"Unknown link control");
        for(int n=0;n<20;n++) begin
          if(pe_in_valid[n]) begin
            j=int'(pe_in_vc[2*n+:2]); free_slots[n][j]--; sent_count[n][j]++;
          end
          for(int v=0;v<4;v++) begin
            if(pe_in_credit[4*n+v]) free_slots[n][v]++;
            if(pe_out_credit[4*n+v]) owed[n][v]--;
          end
          if(cut==0 && q<4 && p==1 && dut.rv_out[n][q]) begin
            if(target_node(n,q,1)<0 || $isunknown(dut.rvc_out[n][2*q+:2])) $fatal(1,"Invalid link");
            link_seen[16*n+4*q+int'(dut.rvc_out[n][2*q+:2])]=1;
          end
          if(q==11 && dut.rv_out[n][trial/4] &&
             dut.rf_out[n][(trial/4)*32+30+:2]===2'b11) begin
            if(target_node(n,trial/4,1)<0 || $isunknown(dut.rvc_out[n][(trial/4)*2+:2]))
              $fatal(1,"Invalid single-flit link");
            single_seen[16*n+4*(trial/4)+int'(dut.rvc_out[n][(trial/4)*2+:2])]=1;
          end
          if(pe_out_valid[n]) begin
            src=target_node(n,q==7?8:q==8?(trial==4?4:(trial+2)%4):q>=4?q:(q+2)%4,p);
            if(q==11) src=target_node(n,(trial/4+2)%4,1);
            if(q==12) src=diag_node(n,trial,1);
            if(src<0 || $isunknown(pe_out_vc[2*n+:2])) $fatal(1,"Misroute");
            got_word=pe_out_flit[32*n+:32]; found=-1;
            for(int v=0;v<4;v++) begin
              candidate=(q==9 || q==10) ? split_map(n,v,trial,1) : src;
              if(received_count[candidate][v]<sent_count[candidate][v] &&
                 got_word===test_word(candidate,n,v,received_count[candidate][v],pattern,packet_size(q,trial,v,len))) begin
                if(found!=-1) $fatal(1,"Ambiguous output match");
                found=v;
              end
            end
            if(found<0) $fatal(1,"Unexpected payload, duplicate or order q=%0d trial=%0d dst=%0d",q,trial,n);
            if(q==9 || q==10) src=split_map(n,found,trial,1);
            received_count[src][found]++; observed++;
            j=int'(pe_out_vc[2*n+:2]); owed[n][j]++;
            if(owed[n][j]==4) full_events++;
          end
          for(int v=0;v<4;v++) begin
            if(free_slots[n][v]<0 || free_slots[n][v]>4 || owed[n][v]<0 || owed[n][v]>4)
              $fatal(1,"Credit imbalance");
          end
        end
        @(negedge clk);
        // Synchronous global reset aborts only explicitly designated runs.
        if(cut==t+1) begin aborts++; break; end
        if(observed==want && t>=220) break;
      end
      if(cut==0) begin
        if(observed!=want) $fatal(1,"Timeout q=%0d trial=%0d got=%0d want=%0d",q,trial,observed,want);
        for(int n=0;n<20;n++) for(int v=0;v<4;v++)
          if(free_slots[n][v]!=4 || owed[n][v]!=0) $fatal(1,"Missing credit");
        total+=observed;
        if(q==5 || q==6) turn_total+=observed;
        if(q==11) single_words+=observed;
        else if(q==12) diag_words+=observed;
        else if(q>=9) split_total+=observed;
        else if(q>=7) extra_total+=observed;
      end
    end
  end
  $display("Iteration6 single_link_VCs=%0d/248 reservation_flits=%0d diagonal_flits=%0d",$countones(single_seen),single_words,diag_words);
  if(single_words!=3968 || diag_words!=3840 || $countones(single_seen)!=248)
    $fatal(1,"Incomplete targeted link sweep");
  if(split_total!=20800) $fatal(1,"Incomplete split destination sweep");
  $display("Iteration5 split_destination_flits=%0d",split_total);
  if(extra_total!=(probe_body?18008:14400)) $fatal(1,"Extra traffic incomplete");
  $display("Iteration4 extra_flits=%0d body_probe=%0d",extra_total,probe_body);
  if(turn_total!=11904) $fatal(1,"Permutation/rectangle phase incomplete");
  $display("Additional traffic: permutation_rectangle_flits=%0d",turn_total);
  if($countones(link_seen)!=248 || full_events==0 || stalls==0) $fatal(1,"Incomplete link or backpressure exercise");
  $display("Directed phase: checked_flits=%0d directional_link_VCs=%0d/248 reset_trials=%0d blocked_slots=%0d full_sink_events=%0d",total,$countones(link_seen),aborts,stalls,full_events);
  pe_in_valid='0; pe_out_credit='0; pe_in_flit='0; pe_in_vc='0; rst_n=0;
  repeat(3) @(negedge clk);
  exercising=0;
endtask
