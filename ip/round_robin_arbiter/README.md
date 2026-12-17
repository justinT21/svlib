## Steps to run Formal Analysis

### SymbiYosys

Requires `yosys`, `sby` and `yices`

```bash
# unbounded proof by k-induction
fusesoc run --target=formal_sby justint:arbiter:round_robin:1.0.0
# check the fairness windows and grant lock are reachable (sby does not flag vacuous antecedents)
fusesoc run --target=formal_sby_cover justint:arbiter:round_robin:1.0.0
# PDR (IC3) proof, needs yosys-abc
fusesoc run --target=formal_sby_pdr justint:arbiter:round_robin:1.0.0
```

Counterexamples are written to
`build/justint_arbiter_round_robin_1.0.0/<target>-symbiyosys/build/engine_0/`.

### JasperGold

1. Build the module

```bash
fusesoc run --setup --target=formal justint:arbiter:round_robin:1.0.0
```

2. Run the following tcl script (to be tested) in jaspergold using the command below.
