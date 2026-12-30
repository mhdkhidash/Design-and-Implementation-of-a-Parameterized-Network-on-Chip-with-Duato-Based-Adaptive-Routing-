`timescale 1ns/1ps
module zed_noc(input wire clk100, output wire [3:0] led);
  wire clk_in,fb_raw,fb,slow,clk50,locked;
  IBUF input_buf(.I(clk100),.O(clk_in));
  // 100 MHz * 10 / 1 = 1000 MHz VCO. Divide by 20 to clock the mesh.
  MMCME2_BASE #(.CLKIN1_PERIOD(10.0),.DIVCLK_DIVIDE(1),
    .CLKFBOUT_MULT_F(10.0),.CLKOUT0_DIVIDE_F(20.0)) pll (
    .CLKIN1(clk_in),.CLKFBIN(fb),.CLKFBOUT(fb_raw),.CLKOUT0(slow),
    .LOCKED(locked),.PWRDWN(1'b0),.RST(1'b0));
  BUFG feedback_buf(.I(fb_raw),.O(fb));
  BUFG mesh_buf(.I(slow),.O(clk50));
  (* ASYNC_REG="TRUE" *) logic [2:0] ready=0;
  always_ff @(posedge clk50 or negedge locked)
    if(!locked) ready<=0; else ready<={ready[1:0],1'b1};
  wire pass,fail,heartbeat;
  demo selftest(.clk(clk50),.clock_ready(ready[2]),.pass(pass),.fail(fail),.heartbeat(heartbeat));
  assign led={ready[2],heartbeat,fail,pass};
endmodule
