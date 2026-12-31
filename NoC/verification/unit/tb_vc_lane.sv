`timescale 1ns/1ps

module tb_vc_lane;
  import duato_pkg::*;
  logic clk = 0;
  always #5 clk = ~clk;

  logic rst_n = 0, fifo_empty = 1;
  flit_t fifo_head;
  logic va_req, va_grant = 0;
  logic [PORT_ID_W-1:0] va_route_xy, va_port = '0;
  logic [NUM_PORTS-1:0] va_route_adapt;
  logic [VC_ID_W-1:0] va_vc = '0;
  logic sa_req, sa_grant = 0;
  logic [PORT_ID_W-1:0] out_port;
  logic [VC_ID_W-1:0] out_vc;
  logic [NUM_PORTS*NUM_VCS-1:0] credit_ok_all = '0;
  vc_state_e state;

  int passed = 0;
  real functional_coverage;

  duato_vc_lane #(.MY_X(1), .MY_Y(1), .NX(4), .NY(5)) dut (.*);

`ifndef PORTABLE
  // Cover legal operational transitions; reset and fatal protocol violations
  // are not included in this covergroup's transition denominator.
  covergroup lane_cg with function sample (
    vc_state_e next_state, int unsigned transition_id,
    bit transferred, flit_type_e transfer_type,
    int unsigned stall_code
  );
    option.per_instance = 1;

    cp_state: coverpoint next_state {
      bins idle    = {VC_IDLE};
      bins routing = {VC_ROUTING};
      bins va      = {VC_VA};
      bins active  = {VC_ACTIVE};
    }
    cp_transition: coverpoint transition_id {
      bins idle_wait      = {0};
      bins idle_to_route  = {1};
      bins route_to_va    = {6};
      bins va_wait        = {10};
      bins va_to_active   = {11};
      bins active_hold    = {15};
      bins active_to_idle = {12};
    }
    cp_flit: coverpoint transfer_type iff (transferred) {
      bins head        = {FLIT_HEAD};
      bins body        = {FLIT_BODY};
      bins tail        = {FLIT_TAIL};
      bins single_flit = {FLIT_HEAD_TAIL};
    }
    cp_stall: coverpoint stall_code iff (stall_code != 0) {
      bins no_vc_grant     = {1};
      bins empty_fifo      = {2};
      bins no_credit       = {3};
      bins no_switch_grant = {4};
    }
  endgroup
  lane_cg lane_cov = new();
`endif

  function automatic flit_t make_flit(
    input flit_type_e kind, input int x, y, payload
  );
    flit_t f;
    f.ftype = kind;
    f.dest_x = X_WIDTH'(x);
    f.dest_y = Y_WIDTH'(y);
    f.payload = PAYLOAD_W'(payload);
    return f;
  endfunction

  // Drive between rising edges, check handshake before the next edge,
  // and check the updated state after nonblocking assignments settle.
  task automatic step(
    input vc_state_e expected_state,
    input bit expected_va, expected_sa,
    input string label
  );
    vc_state_e previous_state;
    flit_type_e kind;
    bit transferred;
    int unsigned stall_code;

    #1;
    previous_state = state;
    kind = fifo_head.ftype;
    if (va_req !== expected_va || sa_req !== expected_sa)
      $fatal(1, "%s: request mismatch va=%b expected=%b sa=%b expected=%b",
        label, va_req, expected_va, sa_req, expected_sa);

    transferred = (state == VC_ACTIVE && sa_req && sa_grant);
    if (sa_grant && !sa_req)
      $fatal(1, "%s: testbench issued illegal switch grant", label);

    stall_code = 0;
    if (state == VC_VA && va_req && !va_grant) stall_code = 1;
    else if (state == VC_ACTIVE && fifo_empty) stall_code = 2;
    else if (state == VC_ACTIVE && !credit_ok_all[int'(out_port)*NUM_VCS+int'(out_vc)])
      stall_code = 3;
    else if (state == VC_ACTIVE && sa_req && !sa_grant) stall_code = 4;

    @(posedge clk);
    #1;
    if (state !== expected_state)
      $fatal(1, "%s: state=%0d expected=%0d", label, state, expected_state);

`ifndef PORTABLE
    lane_cov.sample(state, int'(previous_state)*4 + int'(state),
                    transferred, kind, stall_code);
`endif
    passed++;
    $display("PASS %s", label);
  endtask

  task automatic check_allocation(input port_e p, input int v);
    if (out_port !== PORT_ID_W'(p) || out_vc !== VC_ID_W'(v))
      $fatal(1, "Allocation changed or incorrect: port=%0d VC=%0d expected=%0d/%0d",
        out_port, out_vc, p, v);
  endtask

  initial begin
    if (NUM_VCS < 3 || X_WIDTH < 2 || Y_WIDTH < 3)
      $fatal(1, "Requires VC0..VC2 and 4x5-capable coordinate fields");
    fifo_head = make_flit(FLIT_HEAD, 3, 4, 1);
    repeat (2) @(posedge clk);
    #1;
    if (state !== VC_IDLE) $fatal(1, "Reset did not enter IDLE");
    rst_n = 1;

    step(VC_IDLE, 0, 0, "Empty FIFO remains IDLE");
    fifo_empty = 0;
    step(VC_ROUTING, 0, 0, "Head starts routing");
    step(VC_VA, 0, 0, "Latch adaptive and escape routing");
    if (va_route_xy !== PORT_E || va_route_adapt !== 5'b00011)
      $fatal(1, "Incorrect latched routing for destination (3,4)");

    step(VC_VA, 1, 0, "Wait for VC grant");
    va_port = PORT_E;
    va_vc = VC_ID_W'(2);
    va_grant = 1;
    step(VC_ACTIVE, 1, 0, "VC grant enters ACTIVE");
    va_grant = 0;
    check_allocation(PORT_E, 2);

    step(VC_ACTIVE, 0, 0, "No downstream credit");
    credit_ok_all[int'(PORT_E)*NUM_VCS+2] = 1;
    step(VC_ACTIVE, 0, 1, "Credit available but switch not granted");
    sa_grant = 1;
    step(VC_ACTIVE, 0, 1, "Transfer HEAD");

    sa_grant = 0;
    fifo_empty = 1;
    step(VC_ACTIVE, 0, 0, "Empty FIFO in active packet");
    fifo_empty = 0;
    fifo_head = make_flit(FLIT_BODY, 3, 4, 2);
    check_allocation(PORT_E, 2);
    sa_grant = 1;
    step(VC_ACTIVE, 0, 1, "Transfer BODY");

    fifo_head = make_flit(FLIT_TAIL, 3, 4, 3);
    check_allocation(PORT_E, 2);
    step(VC_IDLE, 0, 1, "Transfer TAIL releases lane");
    sa_grant = 0;
    fifo_empty = 1;
    step(VC_IDLE, 0, 0, "Idle after multi-flit packet");

    // Single-flit packet, using local delivery and VC0.
    fifo_head = make_flit(FLIT_HEAD_TAIL, 1, 1, 4);
    fifo_empty = 0;
    step(VC_ROUTING, 0, 0, "Single-flit packet starts routing");
    step(VC_VA, 0, 0, "Local delivery route");
    if (va_route_xy !== PORT_L || va_route_adapt !== 5'b10000)
      $fatal(1, "Incorrect local route");
    va_port = PORT_L;
    va_vc = '0;
    va_grant = 1;
    step(VC_ACTIVE, 1, 0, "Allocate local VC0");
    va_grant = 0;
    check_allocation(PORT_L, 0);
    credit_ok_all[int'(PORT_L)*NUM_VCS] = 1;
    sa_grant = 1;
    step(VC_IDLE, 0, 1, "Transfer HEAD_TAIL releases lane");
    sa_grant = 0;
    fifo_empty = 1;
    step(VC_IDLE, 0, 0, "Idle after single-flit packet");

`ifndef PORTABLE
    functional_coverage = lane_cov.get_inst_coverage();
    $display("VC lane functional coverage: %0.2f%%", functional_coverage);
    if (functional_coverage < 100.0)
      $fatal(1, "VC lane coverage target not met");
`endif
    $display("PASS tb_vc_lane %0d cycle checks",passed);
    $finish;
  end
endmodule
