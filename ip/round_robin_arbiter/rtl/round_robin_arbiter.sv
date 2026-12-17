module round_robin_arbiter #(
    parameter int unsigned N = 8
) (
    input clk_i,
    input rst_ni,
    input ready_i,
    input [N-1:0] req_i,
    output logic valid_o,
    output logic [N-1:0] gnt_o
);
  `include "formal_macros.svh"
  `ASSERT_INIT(CheckNGreaterZero_A, N > 0)

  // We have a masked priority arbiter that finds any requests above, if there
  // are none then we use the unmasked arbiter which finds one starting from
  // the bottom
  // Note: an optimization for large amounts of data and requests is to make
  // a binary tree of muxes that pass the data at the same time as choosing
  logic [N-1:0]
      grant_masked, grant_unmasked, masked_req, mask, raw_grant, locked_grant, final_raw_grant;
  logic is_locked;

  assign masked_req = req_i & mask;

  fixed_priority_arbiter #(
      .N(N)
  ) masked_arb (
      .clk_i  (clk_i),
      .rst_ni (rst_ni),
      .ready_i(1'b1),
      .req_i  (masked_req),
      .valid_o(),
      .gnt_o  (grant_masked)
  );

  fixed_priority_arbiter #(
      .N(N)
  ) unmasked_arb (
      .clk_i  (clk_i),
      .rst_ni (rst_ni),
      .ready_i(1'b1),
      .req_i  (req_i),
      .valid_o(),
      .gnt_o  (grant_unmasked)
  );

  assign raw_grant = (masked_req != '0) ? grant_masked : grant_unmasked;
  assign valid_o = |req_i;
  assign gnt_o = ready_i ? final_raw_grant : '0;
  assign final_raw_grant = is_locked ? locked_grant : raw_grant;

  always_ff @(posedge clk_i or negedge rst_ni) begin : mask_update
    if (!rst_ni) begin
      mask <= '1;
    end else begin
      // only update on handshake
      if (valid_o && ready_i) begin
        // creates a mask of 1s above next_grant
        mask <= ~((final_raw_grant - 1'b1) | final_raw_grant);
      end
    end
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin : grant_lock_logic
    if (!rst_ni) begin
      locked_grant <= '0;
      is_locked    <= 1'b0;
    end else if (valid_o && ready_i) begin
      is_locked <= 1'b0;
    end else if (valid_o && !ready_i && !is_locked) begin
      locked_grant <= raw_grant;
      is_locked    <= 1'b1;
    end
  end

  // Assertions
  `ASSERT_KNOWN(GrantKnown_A, gnt_o)
  `ASSERT_KNOWN(ValidKnown_A, valid_o)
  `ASSERT(HotOne_A, $onehot0(gnt_o))

  `ASSERT_IMPLIES(GntImpliesReady_A, |gnt_o, ready_i)
  `ASSERT_IMPLIES(GntImpliesValid_A, |gnt_o, valid_o)
  `ASSERT_IMPLIES(ReqReadyImplyGrant_A, |req_i && ready_i, |gnt_o)
  `ASSERT_IMPLIES(ReqImpliesValid_A, |req_i, valid_o)
  `ASSERT_IMPLIES(ReadyValidImplyGrant_A, ready_i && valid_o, |gnt_o)
  `ASSERT_IMPLIES(NoReadyValidNoGrant_A, !(ready_i || valid_o), gnt_o == '0)
  // after a handshake, checks that a grant index is higher than previous if one exists
  `ASSERT_NEXT(RoundRobin_A, valid_o && ready_i,
               !(valid_o && ready_i && |(req_i & ~($past(gnt_o) ^ ($past(gnt_o) - 1))))
               || gnt_o > $past(gnt_o))

  `ASSUME_NEXT(ReqStaysHighUntilGnt_M, |req_i && !ready_i, (req_i & $past(req_i)) == $past(req_i))
  `ASSERT_NEXT(LockGnt_A, |req_i && !ready_i, final_raw_grant == $past(final_raw_grant))

  // internal invariants, these let k-induction rule out unreachable lock and mask states
  `ASSERT_IMPLIES(LockedGrantOneHot_A, is_locked, $onehot(locked_grant))
  `ASSERT_IMPLIES(LockedGrantRequested_A, is_locked, (req_i & locked_grant) == locked_grant)
  // mask is all ones above the last grant, so its inverse is contiguous ones from bit 0
  `ASSERT(MaskContiguous_A, (~mask & (~mask + 1'b1)) == '0)

`ifdef FORMAL
  `ASSUME_INIT(StartInReset_M, !rst_ni)

  // symbolic variables
  (* anyconst *) int unsigned k;
  (* anyconst *) bit ReadyStable;
  (* anyconst *) bit ReqStable;

  `ASSUME_NEXT(KStable_M, 1'b1, $stable(k))
  `ASSUME(KInRange_M, k < N)
  // stability assumptions
  `ASSUME_NEXT(ReadyVarStable_M, 1'b1, $stable(ReadyStable))
  `ASSUME_NEXT(ReqVarStable_M, 1'b1, $stable(ReqStable))
  `ASSUME_NEXT(ReadyStable_M, 1'b1, !ReadyStable || $stable(ready_i))
  `ASSUME_NEXT(ReqStable_M, 1'b1, !ReqStable || $stable(req_i))

  `ASSUME_NEXT(ReqStaysHighUntilGntFormal_M, req_i[k] && !gnt_o[k], req_i[k])

  // Formal Assertions
  `ASSERT_IMPLIES(GntImpliesRequest_A, gnt_o[k], req_i[k])

  `ASSERT_EVENTUALLY(NoStarvation_A, ReadyStable && ReqStable && ready_i && req_i[k], gnt_o[k])

  // grants to k, wide enough to hold the at most N grants in a fairness window (wraps otherwise)
  logic [$clog2(N+1)-1:0] gnt_cnt;

  always_ff @(posedge clk_i or negedge rst_ni) begin : gnt_cnt_loop
    if (!rst_ni) begin
      gnt_cnt <= '0;
    end else begin
      gnt_cnt <= gnt_cnt + gnt_o[k];
    end
  end

  for (genvar i = 1; i <= N; i++) begin : gen_fairness
    logic window_start;
    assign window_start = ReqStable && ReadyStable && ready_i && req_i[k] && $countones(req_i) == i;

    `ASSERT_DELAY(Fairness_A, window_start, gnt_cnt == $past(gnt_cnt, i) + 1'b1, i)
    `COVER(FairnessWindow_C, window_start)
  end

  // sby does not flag vacuous antecedents, so cover that the lock and fairness cases are reachable
  `COVER(LockHeld_C, is_locked && |req_i)
`endif
endmodule
