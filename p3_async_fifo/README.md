# P3: asynchronous (dual-clock) FIFO

The standard answer to "how do you move a data stream across clock domains,"
and the design every CDC question eventually lands on.

## Spec

- Parameters `WIDTH` (default 8), `ADDR_W` (default 4, so depth 16).
- Two independent clocks. Each domain has its own synchronous active-high
  reset (`wrst` on `wclk`, `rrst` on `rclk`); the testbench resets both together.
- **Write side:** `wdata` is stored on a `wclk` edge where `winc && !wfull`.
  A write while `wfull` is ignored.
- **Read side:** show-ahead. When `rempty` is low, `rdata` holds the oldest
  word. It is popped on an `rclk` edge where `rinc && !rempty`. A read while
  `rempty` is ignored.
- Capacity is exactly `2**ADDR_W` words: `wfull` must assert after that many
  writes with no reads.
- Flags may be pessimistic (assert early or release a few cycles late) but must
  never be optimistic: no overwrite of unread data, no read of a stale word.
  `rempty` must release within 4 read clocks of data being present.

## Required structure (Cummings, SNUG 2002)

- Binary pointers of `ADDR_W+1` bits in each domain, converted to Gray code
  (`g = b ^ (b >> 1)`) and registered.
- Each Gray pointer crosses into the other domain through **2 flops**, with
  no logic in between.
- **Empty** (read domain): next read Gray pointer == synchronized write Gray pointer.
- **Full** (write domain): next write Gray pointer == synchronized read Gray
  pointer with its **top two bits inverted**.

## The part the testbench can't check

Simulation has no metastability. If you synchronize binary pointers, or
synchronize each bit with combinational logic in front, this bench will still
pass. Be ready to explain why that design is broken: multiple bits change at
once, they resolve on different cycles, and the far side sees a pointer value
that never existed.

## Interview questions this sets up

- Why Gray code? Why is it safe even though the synchronized value lags?
- Why is the full test "top two bits inverted" in Gray, when in binary it's
  "MSB differs, rest equal"?
- Why must the depth be a power of 2 for this scheme?
- What timing constraint do you put on the pointer crossing in the FPGA tool?
  (`set_max_delay -datapath_only` or clock groups; `ASYNC_REG` on the sync flops.)
- How many cycles of latency does the crossing add? Why do low-latency designs
  try to avoid it on the hot path?

## Stretch

- Add `wcount` / `rcount` (approximate occupancy in each domain).
- Replace the Gray scheme with a req/ack handshake for single words and
  compare latency and throughput.
