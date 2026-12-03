# SystemVerilog Practice :tropical-fish:

Six problems, each with an template to fill in, a self-checking testbench, and a
reference solution. They climb from a warm-up FIFO to a trading state machine 

| # | Problem | Concepts | Suggested time |
|---|---------|----------|----------------|
| P1 | `sync_fifo` | pointers + wrap bit, show-ahead read | 30-45 mins |
| P2 | `skid_buffer` | valid/ready, registered ready, full throughput | 45 mins |
| P6 | `dot_product` | DSP multipliers, adder tree, fixed point, latency | 60 mins |
| P3 | `async_fifo` | CDC, Gray code, 2-flop synchronizers | 60-90 mins |
| P4 | `itch_parser` | MoldUDP64 + ITCH 5.0, byte FSM, field extraction | 90-120 mins |
| P5 | `order_fsm` | trading FSM, risk check, timeouts, races | 2 hours |

## Setup (macOS)

```sh
brew install icarus-verilog verilator
brew install surfer      # or: install --cask gtkwave
chmod +x run.sh
```

## Running Example

```sh
./run.sh p1                 # your RTL, Icarus Verilog
./run.sh p1 --verilator     # your RTL: strict lint first, then the testbench
./run.sh p1 --solution      # the reference solution
./run.sh all                # everything
```

Each run ends with `*** Pn PASS ***` or `*** Pn FAIL ***` and the first
mismatches. Waveforms are saved to `build/pN/pN.vcd` (Icarus runs only):
`surfer build/p4/p4.vcd`.

Run the stub first and watch it fail; that's how you know the testbench is functional.

## Rules that help increase learning

1. **Read the README and the testbench before writing RTL.** The testbench 
2. is a good representation of the spec. Practice extracting it from the testbench.
3. Edit only the file in the problem folder (e.g. `p1_sync_fifo/sync_fifo.sv`).
   Keep the port list. Don't edit the testbench; copy it if you want to add tests.
4. Don't open `solution/` until you pass, or until your timer runs out.
   When you do open it, diff it against yours and write down one thing it does better.
5. Run `--verilator` at least once per problem. Its `-Wall` lint catches width
   mismatches, latches and unused signals the way a real code review would.
6. RTL style: `always_ff` / `always_comb`, typed `enum` states, a default
   assignment at the top of every combinational block, no `initial` in RTL.

## What the testbenches can't catch

Simulation has no metastability and no timing. A P3 FIFO that synchronizes
binary pointers will pass here and fail in silicon. A design with a
20 level combinational path will pass here and end up missing timing. 
For each problem, the README lists the questions commonly asked about 
the parts a simulator can't see. Understanding these is as important as 
the RTL code.

## Simulator notes

- Icarus 12 supports the SystemVerilog used here. It doesn't support `return`
  inside tasks, SVA concurrent assertions, or classes; Verilator 5 handles more.
- Verilator is 2-state (no X), Icarus is 4-state. A bug that only shows up as
  X in Icarus is usually an unreset register.
