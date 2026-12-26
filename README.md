# Five-Stage Pipelined RISC-V Processor

This is a 32-bit, single-issue, in-order RISC-V processor implemented in
SystemVerilog/Verilog to study data hazards, operand forwarding, and
performance-area tradeoffs.

## Architecture

- Five pipeline stages: IF, ID, EX, MEM, WB
- RV32I arithmetic, logical, load/store, branch and jump instructions
- Configurable EX/MEM and MEM/WB forwarding
- RAW hazard detection and load-use interlocks
- Execute-stage branch resolution and pipeline flushing
- Cycle, retirement, stall and redirect counters

## Benchmark Results

Both configurations execute the same instruction sequences.

| Benchmark | Stall-only cycles | Forwarding cycles |
|---|---:|---:|
| Independent instructions | 69 | 69 |
| Dependent ALU chain | 198 | 70 |
| Load-use dependencies | 137 | 103 |
| Branch loop | 121 | 87 |
| Forwarding priority | 22 | 15 |

Forwarding eliminates 128 stall cycles in the dependent ALU benchmark,
resulting in a 2.83x cycle-count speedup.

## Synthesis and Timing

The processor core was synthesized using Yosys with the Nangate45
standard-cell library. Pre-layout timing was evaluated using OpenSTA.

| Metric | Stall-only | Forwarding |
|---|---:|---:|
| Cell area (um2) | 16068.26 | 16572.86 |
| Setup slack at 50 MHz (ns) | 0.9309 | 1.3179 |
| Hold slack (ns) | 0.0080 | 0.0080 |

Forwarding increases standard-cell area by approximately 3.14%.

These results represent the synthesized processor core, excluding
instruction and data memories. Timing results are pre-layout estimates.

## Running Tests

Requirements: Icarus Verilog and Python 3.

Run from the repository root:

    python3 scripts/run_tests.py

## Synthesis

Requires Yosys, OpenSTA and Nangate45.

Place the Nangate45 Liberty file at `technology/Nangate45.lib`.
The library is not included in this repository.

    ./scripts/synthesize.sh

    PERIOD=20 MODE=baseline sta -exit scripts/timing.tcl
    PERIOD=20 MODE=forwarding sta -exit scripts/timing.tcl


## Limitations

The core implements a subset of RV32I integer instructions
with separate instruction and data memories. Caches, virtual memory,
privileged execution and full exception handling are outside the project scope.

The core assumes fixed-latency memory access. The memory fault signal
is asserted only for invalid memory transactions. General-purpose
registers and data memory are not initialized by reset, so programs
must initialize the values they use.
