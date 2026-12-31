`timescale 1ns/1ps
// Independent check of every address at every coordinate, outside the mesh UCDB.
module tb_route_compute;
  logic [3:0] x,y;
  wire [2:0] xy[20];
  wire [4:0] mask[20];
  wire valid[20];
  for(genvar n=0;n<20;n++) begin : g
    duato_route_compute #(.NX(4),.NY(5),.MY_X(n%4),.MY_Y(n/4)) rc(
      .dest_x(x),.dest_y(y),.route_xy(xy[n]),.route_adapt(mask[n]),.route_valid(valid[n]));
  end
  function automatic int dist1(int a,int b);
    return a>b ? a-b:b-a;
  endfunction
  initial begin
    int ok,bad,xx,yy,h,expect_xy;
    logic [4:0] expected;
    ok=0; bad=0;
    for(int addr=0;addr<256;addr++) begin
      x=4'(addr/16); y=4'(addr%16); #1;
      for(int n=0;n<20;n++) begin
        xx=n%4; yy=n/4;
        if(x>=4 || y>=5) begin
          if(valid[n]!==0 || mask[n]!==0 || xy[n]!==4) $fatal(1,"Invalid destination accepted");
          bad++;
        end else begin
          // A minimal neighbor shortens Manhattan distance by one.
          h=dist1(xx,int'(x))+dist1(yy,int'(y));
          expected[0]=yy<4 && dist1(xx,int'(x))+dist1(yy+1,int'(y))==h-1;
          expected[1]=xx<3 && dist1(xx+1,int'(x))+dist1(yy,int'(y))==h-1;
          expected[2]=yy>0 && dist1(xx,int'(x))+dist1(yy-1,int'(y))==h-1;
          expected[3]=xx>0 && dist1(xx-1,int'(x))+dist1(yy,int'(y))==h-1;
          expected[4]=h==0;
          expect_xy=expected[1]?1:expected[3]?3:expected[0]?0:expected[2]?2:4;
          if(valid[n]!==1 || mask[n]!==expected || xy[n]!==3'(expect_xy))
            $fatal(1,"Route mismatch router=%0d address=%0d",n,addr);
          ok++;
        end
      end
    end
    if(ok!=400 || bad!=4720) $fatal(1,"Sweep incomplete");
    $display("PASS tb_route_compute valid=400 invalid=4720 total=5120");
    $finish;
  end
endmodule
