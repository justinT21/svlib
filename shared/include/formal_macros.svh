`ifndef FORMAL_MACROS_SVH
`define FORMAL_MACROS_SVH

`define ASSERT_DEFAULT_CLK clk_i
`define ASSERT_DEFAULT_RST !rst_ni

// verilog_format: off

`ifdef SYNTHESIS
// Dummy Definitions

`define ASSERT(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define ASSUME(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define COVER(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define ASSERT_IMPLIES(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define ASSUME_IMPLIES(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define ASSERT_DELAY(__name, __ante, __cons, __cycles, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define ASSUME_DELAY(__name, __ante, __cons, __cycles, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define ASSERT_EVENTUALLY(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define ASSUME_EVENTUALLY(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define ASSUME_INIT(__name, __prop)
`define ASSERT_INIT(__name, __prop)
`define ASSERT_COMB(__name, __prop)

`elsif YOSYS
// Yosys Definitions
// Yosys does not scope assertion labels by generate block, so each property gets a generate block
// with its name instead of a label to stay unique inside loops

`define FORMAL_CHECK(__kind, __name, __guard, __prop, __clk) \
  if (1) begin : __name \
    always @(posedge __clk) if (__guard) __kind (__prop); \
  end

// shifts antecedent matches along until they are __cycles old, reset clears pending matches to
// match disable iff
`define FORMAL_DELAY_CHECK(__kind, __name, __ante, __cons, __cycles, __clk, __rst) \
  if ((__cycles) == 0) begin : __name \
    always @(posedge __clk) if (!(__rst) && (__ante)) __kind (__cons); \
  end else begin :  __name\
    logic [(__cycles)-1:0] ante_q = '0; \
    always @(posedge __clk) ante_q <= (__rst) ? '0 : (ante_q << 1) | ((__ante) ? 1'b1 : 1'b0); \
    always @(posedge __clk) if (!(__rst) && ante_q[(__cycles)-1]) __kind (__cons); \
  end

`define FORMAL_EVENTUALLY_CHECK(__kind, __name, __ante, __cons, __clk, __rst) \
  if (1) begin : __name \
    logic pending_q = 1'b0; \
    always @(posedge __clk) \
      pending_q <= (__rst) ? 1'b0 : (pending_q || (__ante)) && !(__cons); \
    always @(posedge __clk) __kind (s_eventually (!pending_q || (__cons) || (__rst))); \
  end

`define ASSERT(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `FORMAL_CHECK(assert, __name, !(__rst), __prop, __clk)

`define ASSUME(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `FORMAL_CHECK(assume, __name, !(__rst), __prop, __clk)

`define COVER(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `FORMAL_CHECK(cover, __name, !(__rst), __prop, __clk)

`define ASSERT_IMPLIES(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `FORMAL_CHECK(assert, __name, !(__rst) && (__ante), __cons, __clk)

`define ASSUME_IMPLIES(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `FORMAL_CHECK(assume, __name, !(__rst) && (__ante), __cons, __clk)

`define ASSERT_DELAY(__name, __ante, __cons, __cycles, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `FORMAL_DELAY_CHECK(assert, __name, __ante, __cons, __cycles, __clk, __rst)

`define ASSUME_DELAY(__name, __ante, __cons, __cycles, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `FORMAL_DELAY_CHECK(assume, __name, __ante, __cons, __cycles, __clk, __rst)

// only checked by sby "mode live", bounded modes drop liveness properties
`define ASSERT_EVENTUALLY(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `FORMAL_EVENTUALLY_CHECK(assert property, __name, __ante, __cons, __clk, __rst)

`define ASSUME_EVENTUALLY(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `FORMAL_EVENTUALLY_CHECK(assume property, __name, __ante, __cons, __clk, __rst)

// registers start with arbitrary values, so constrain the first cycle (usually into reset)
`define ASSUME_INIT(__name, __prop) \
  if (1) begin : __name \
    initial assume (__prop); \
  end

`define ASSERT_INIT(__name, __prop) \
  if (!(__prop)) begin : __name \
    $fatal(2, `"Static assertion __name failed: __prop`"); \
  end

`define ASSERT_COMB(__name, __prop) \
  if (1) begin : __name \
    always_comb assert (__prop); \
  end

`else
// Standard Definitions

`define ASSERT(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  __name: assert property (@(posedge __clk) disable iff (__rst !== '0) (__prop));

`define ASSUME(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  __name: assume property (@(posedge __clk) disable iff (__rst !== '0) (__prop));

`define COVER(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  __name: cover property (@(posedge __clk) disable iff (__rst !== '0) (__prop));

`define ASSERT_IMPLIES(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSERT(__name, (__ante) |-> (__cons), __clk, __rst)

`define ASSUME_IMPLIES(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSUME(__name, (__ante) |-> (__cons), __clk, __rst)

`define ASSERT_DELAY(__name, __ante, __cons, __cycles, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSERT(__name, (__ante) |-> ##(__cycles) (__cons), __clk, __rst)

`define ASSUME_DELAY(__name, __ante, __cons, __cycles, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSUME(__name, (__ante) |-> ##(__cycles) (__cons), __clk, __rst)

`define ASSERT_EVENTUALLY(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSERT(__name, (__ante) |-> s_eventually (__cons), __clk, __rst)

`define ASSUME_EVENTUALLY(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSUME(__name, (__ante) |-> s_eventually (__cons), __clk, __rst)

// JasperGold sets up the initial state from the reset tcl command
`define ASSUME_INIT(__name, __prop)

`ifdef FORMAL
`define ASSERT_INIT(__name, __prop) \
  if (!(__prop)) begin : __name \
    $fatal(2, `"Static assertion __name failed: __prop`"); \
  end
`else
`define ASSERT_INIT(__name, __prop) \
  initial begin \
    __name: assert (__prop) else $fatal(1, "Assertion failed: %m"); \
  end
`endif

`define ASSERT_COMB(__name, __prop) \
  always_comb begin \
    __name: assert final (__prop) else $error("Assertion failed: %m"); \
  end

`endif

// Derived Definitions

`define ASSERT_NEXT(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSERT_DELAY(__name, __ante, __cons, 1, __clk, __rst)

`define ASSUME_NEXT(__name, __ante, __cons, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSUME_DELAY(__name, __ante, __cons, 1, __clk, __rst)

`ifdef YOSYS
`define ASSERT_KNOWN(__name, __sig, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`define ASSERT_KNOWN_IF(__name, __sig, __cond, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST)
`else
`define ASSERT_KNOWN(__name, __sig, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSERT(__name, !$isunknown(__sig), __clk, __rst)

`define ASSERT_KNOWN_IF(__name, __sig, __cond, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSERT_IMPLIES(__name, __cond, !$isunknown(__sig), __clk, __rst)
`endif

`define ASSERT_NEVER(__name, __prop, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSERT(__name, !(__prop), __clk, __rst)

`define ASSERT_STABLE_IF(__name, __sig, __cond, __clk = `ASSERT_DEFAULT_CLK, __rst = `ASSERT_DEFAULT_RST) \
  `ASSERT_NEXT(__name, __cond, $stable(__sig), __clk, __rst)

// verilog_format: on
`endif  //FORMAL_MACROS_SVH
