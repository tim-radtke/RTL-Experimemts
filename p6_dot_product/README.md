# P6: pipelined int8 dot product with ReLU and requantization

A single neuron of a quantized neural network, built the way you'd build it
on an FPGA for nanosecond inference. This is the problem to talk about in the
Hardware ML interview.

## Spec

- Parameters: `N` lanes (default 8, power of 2), `SHIFT` (default 6),
  `ACC_W = 16 + $clog2(N)` (19 for N = 8).
- Inputs `a`, `b`: N signed int8 lanes each, lane `i` at `[8*i +: 8]`.
- `out_acc` = exact sum over lanes of `a[i] * b[i]` (signed, `ACC_W` bits; it never overflows).
- `out_q` = ReLU + requantize to int8:
  - if `out_acc <= 0`: 0
  - else `r = (out_acc + 2**(SHIFT-1)) >>> SHIFT` (round half up), saturated to 127
- `out_valid` marks results. **Full throughput** (a new input every cycle),
  **constant latency**, at most **6 cycles** from `in_valid` to `out_valid`.
  `out_acc` and `out_q` appear in the same cycle.
- Synchronous active-high `rst` clears the valid pipeline (data registers need no reset).

## Hints

- Stage 1: N multipliers, registered. Stages 2..: one registered level of
  pairwise adds per stage, `log2(N)` levels. Last stage: requantize, registered.
- Carry `in_valid` down a shift register of the same length.
- Watch your signedness: `$signed(a[8*i +: 8])`. A part-select is unsigned by default.

## Interview questions this sets up

- Why is `ACC_W = 16 + log2(N)` exactly enough? What's the largest magnitude sum?
- On a Xilinx part, how many DSP slices does this use? Could two int8
  multiplies share one DSP? (Yes, with the packing trick, at a cost in care.)
- Which stage is the critical path? Could you merge the last two adder levels
  into one stage, and what would it cost?
- What does `SHIFT` correspond to in a quantized network? (The ratio of input
  and weight scales to the output scale, as a power of 2.)
- Fully unrolled vs folded (reuse one multiplier over N cycles): latency,
  throughput and area for each. Which does a trading path want?

## Stretch

- Add a per-neuron signed bias input added before the ReLU.
- Chain 4 of these into a 8-input, 4-output layer and measure latency.
- Make the multiply stage use a pipelined multiplier (2 stages) and check the bench still passes.
