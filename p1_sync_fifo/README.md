# P1: synchronous show-ahead FIFO

Warm-up. Get the toolchain working and the handshake semantics into your fingers.

## Spec

- Parameters `WIDTH` (default 8) and `DEPTH` (default 16, a power of 2).
- Synchronous active-high `rst` empties the FIFO.
- **Write:** a word is pushed on a rising edge where `wr_valid && wr_ready`.
  `wr_ready` is high whenever the FIFO is not full.
- **Read:** show-ahead (first-word fall-through). `rd_valid` is high whenever
  the FIFO is not empty, and `rd_data` already holds the oldest word. The word
  is popped on a rising edge where `rd_valid && rd_ready`.
- Push and pop in the same cycle are both allowed (when not full / not empty).
  When full, `wr_ready` is low even if a pop is happening that cycle.
- `count` is the number of words stored, `0..DEPTH`.

## Hints

- Give each pointer one extra MSB (the wrap bit). Empty: pointers equal.
  Full: wrap bits differ and the lower bits are equal.
- `count = wr_ptr - rd_ptr` works because of the wrap bit.

## Interview questions this sets up

- Why the extra pointer bit instead of a separate counter? What does each cost?
- Your `rd_data` is a combinational read of the memory array. What does that
  infer on an FPGA (distributed vs block RAM)? How would the design change if
  you had to use a BRAM with a 1-cycle read latency?
- How would you allow a push when full if a pop happens in the same cycle, and
  what timing path does that create?

## Stretch

- Add `almost_full` with a parameterized threshold.
- Rewrite it around a BRAM-style memory with registered read data while
  keeping the show-ahead interface (hint: a small prefetch register).
