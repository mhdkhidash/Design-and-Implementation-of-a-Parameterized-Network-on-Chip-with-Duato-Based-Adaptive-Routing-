`timescale 1ns/1ps
module tb_escape_cov;
  import duato_pkg::*;
  logic clk=0,rst_n=0;
  always #5 clk=~clk;
  logic [19:0] req=0,rel=0,grant;
  logic [59:0] req_xy=0,cnt_flat=0,grant_port;
  logic [99:0] req_adapt=0;
  logic [39:0] grant_vc;
  duato_vc_alloc dut(.*);
  int checked;
`ifndef PORTABLE
  covergroup allocation with function sample(int p,int v,int c,int lane);
    cp_port: coverpoint p { bins ports[]={[0:4]}; }
    cp_vc: coverpoint v { bins escape_xy={0}; bins adaptive[]={[1:3]}; }
    cp_credit: coverpoint c { bins levels[]={[1:4]}; }
    cp_lane: coverpoint lane { bins requesters[]={[0:19]}; }
    recovery: cross cp_port,cp_vc,cp_credit;
  endgroup
  allocation cg=new();
`endif
  initial begin
    int lane,out_id;
    repeat(3) @(negedge clk);
    rst_n=1;
    for(int p=0;p<5;p++) for(int v=0;v<4;v++) for(int c=1;c<=4;c++) begin
      lane=(p*4+v+c-1)%20;
      out_id=4*p+v;
      req[lane]=1;
      req_xy[lane*3+:3]=3'(p);
      req_adapt[lane*5+:5]=5'b1<<p;
      // Keep the request asserted through a failed allocation and retry.
      cnt_flat=0;
      repeat(2) begin
        @(negedge clk);
        assert(grant==='0) else $fatal(1,"Granted with no credits");
      end
      // VC0 has four credits when adaptive is available. Adaptive must win.
      cnt_flat[12*p+:3]=4;
      cnt_flat[3*out_id+:3]=3'(c);
      @(negedge clk);
      assert(grant===req && grant_port[3*lane+:3]===3'(p) &&
             grant_vc[2*lane+:2]===2'(v)) else $fatal(1,"Wrong retry p=%0d v=%0d c=%0d",p,v,c);
      checked++;
`ifndef PORTABLE
      cg.sample(int'(grant_port[3*lane+:3]),int'(grant_vc[2*lane+:2]),c,lane);
`endif
      // The grant is consumed on the next rising edge, then release.
      @(negedge clk);
      req=0; rel[out_id]=1;
      @(negedge clk); rel=0;
    end
    if(checked!=80) $fatal(1,"Incomplete allocator sweep");
    // Compare two legal minimal directions against a simple reference.
    // Every requester sees 25 credit pairs on all four diagonal turns.
    for(int i=0;i<20;i++) for(int x=1;x<=3;x+=2) for(int y=0;y<=2;y+=2)
      for(int a=0;a<=4;a++) for(int b=0;b<=4;b++) begin
        int ex,ey,best;
        ex=4*x+1+(i%3); ey=4*y+1+((i+1)%3);
        req=20'b1<<i; req_xy[i*3+:3]=3'(x);
        req_adapt[i*5+:5]=(5'b1<<x)|(5'b1<<y);
        cnt_flat=0;
        cnt_flat[3*ex+:3]=3'(a); cnt_flat[3*ey+:3]=3'(b);
        cnt_flat[12*x+:3]=4;
        if(a==0 && b==0) best=4*x;
        else if(a>b || (a==b && ex<ey)) best=ex;
        else best=ey;
        @(negedge clk);
        if(grant!==req || grant_port[3*i+:3]!==3'(best/4) ||
           grant_vc[2*i+:2]!==2'(best%4))
          $fatal(1,"Choice mismatch i=%0d x=%0d y=%0d a=%0d b=%0d",i,x,y,a,b);
        checked++;
        @(negedge clk); req=0; rel[best]=1;
        @(negedge clk); rel=0;
      end
    if(checked!=2080) $fatal(1,"Incomplete diagonal sweep");
    $display("Iteration5 allocator choices=2000");
    $display("PASS allocator 80 retry cases including 20 forced XY escape grants");
    $finish;
  end
endmodule
