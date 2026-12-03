# P2: skid buffer

The most common building block in a pipelined datapath with backpressure,
and a classic "write it on the whiteboard" question.

## Why it exists

In a long valid/ready pipeline, a combinational `ready` ripples backwards
through every stage in one cycle. That path grows with the pipeline and kills
Fmax. A skid buffer registers `ready`. The price: when downstream stalls, one
word already in flight has nowhere to go, so it "skids" into a second register.

## Spec

- Transfers happen on rising edges where `valid && ready` on each side.
- **Every output (`s_ready`, `m_valid`, `m_data`) must come straight from a
  flop.** The testbench checks that `s_ready` never changes between clock edges.
- Full throughput: with `s_valid` and `m_ready` held high, one word per cycle.
- No loss, no duplication, order preserved. At most 2 words stored.
- AXI-stream hold rule on the output: once `m_valid` is high and not accepted,
  `m_valid` stays high and `m_data` stays stable until accepted.
- Synchronous active-high `rst`: nothing valid, `s_ready` low during reset.

## Hints

- Two registers: main (drives the output) and skid.
- Ask, every cycle: can the main register load this cycle (`!m_valid || m_ready`)?
  If yes, it takes the skid word if there is one, else the incoming word.
  If no and a word arrives, it goes to skid.
- `s_ready` next = "skid will be empty next cycle".

## Interview questions this sets up

- Draw the timing diagram for: stream, downstream stalls one cycle, resumes.
  Where does the skid word sit?
- Why must `m_valid` never depend combinationally on `m_ready`?
- If you put 10 of these in a row, what is the longest combinational path?
- What does this cost in latency compared to a plain register? (Nothing in the
  steady state: one register stage either way.)

## Stretch

- Make a parameter that bypasses the skid buffer entirely (a plain wire) so a
  pipeline can choose per stage.
- Write a concurrent SVA property for the hold rule and run it in Verilator.
