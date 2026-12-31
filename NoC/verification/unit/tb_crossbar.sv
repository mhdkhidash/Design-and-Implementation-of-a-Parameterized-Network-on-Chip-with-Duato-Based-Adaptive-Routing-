`timescale 1ns/1ps
module tb_crossbar;
  import duato_pkg::*;

  logic [NUM_PORTS*FLIT_WIDTH-1:0] in_flit;
  logic [NUM_PORTS*PORT_ID_W-1:0]  sel_in;
  logic [NUM_PORTS-1:0]            valid;
  logic [NUM_PORTS*FLIT_WIDTH-1:0] out_flit;

  int passed = 0;

  duato_crossbar dut (.*);

  // Independently check every output against the applied selection.
  task automatic check_case(input string test_name);
    logic [FLIT_WIDTH-1:0] expected;
    int selected;
    #1;
    for (int p = 0; p < NUM_PORTS; p++) begin
      expected = '0;
      if (valid[p]) begin
        selected = int'(sel_in[p*PORT_ID_W +: PORT_ID_W]);
        if (selected >= NUM_PORTS || selected < 0)
          $fatal(1, "Illegal selection in test %s", test_name);
        expected = in_flit[selected*FLIT_WIDTH +: FLIT_WIDTH];
      end
      if (out_flit[p*FLIT_WIDTH +: FLIT_WIDTH] !== expected)
        $fatal(1, "%s output %0d: expected %h, got %h",
          test_name, p, expected, out_flit[p*FLIT_WIDTH +: FLIT_WIDTH]);
    end
    passed++;
    $display("PASS %s", test_name);
    #9;
  endtask

  initial begin
    in_flit = '0;
    sel_in  = '0;
    valid   = '0;
    for (int i = 0; i < NUM_PORTS; i++)
      in_flit[i*FLIT_WIDTH +: FLIT_WIDTH] = FLIT_WIDTH'(32'hA5A50010 + i);

    // No active outputs: all output data must be zero.
    check_case("No valid outputs");

    // Exercise all 25 possible input-to-output connections.
    for (int i = 0; i < NUM_PORTS; i++) begin
      for (int p = 0; p < NUM_PORTS; p++) begin
        valid = '0;
        sel_in = '0;
        valid[p] = 1'b1;
        sel_in[p*PORT_ID_W +: PORT_ID_W] = PORT_ID_W'(i);
        check_case($sformatf("Input %0d -> Output %0d", i, p));
      end
    end

    // Five simultaneous independent transfers, rotated over five patterns.
    for (int shift = 0; shift < NUM_PORTS; shift++) begin
      valid = '1;
      for (int p = 0; p < NUM_PORTS; p++)
        sel_in[p*PORT_ID_W +: PORT_ID_W] = PORT_ID_W'((p+shift)%NUM_PORTS);
      check_case($sformatf("Parallel rotation %0d", shift));
    end

    // Only North and South outputs are active, each with a different input.
    valid = '0;
    sel_in = '0;
    valid[PORT_N] = 1'b1;
    valid[PORT_S] = 1'b1;
    sel_in[PORT_N*PORT_ID_W +: PORT_ID_W] = PORT_ID_W'(PORT_E);
    sel_in[PORT_S*PORT_ID_W +: PORT_ID_W] = PORT_ID_W'(PORT_L);
    check_case("Partial independent transfers");

    // Change all input data without changing the selection.
    for (int i = 0; i < NUM_PORTS; i++)
      in_flit[i*FLIT_WIDTH +: FLIT_WIDTH] = FLIT_WIDTH'(32'h5A5A00F0 + i);
    check_case("Back-to-back data change");

    $display("PASS tb_crossbar: %0d test cases, all %0d input-output connections",
              passed, NUM_PORTS*NUM_PORTS);
    $finish;
  end
endmodule
