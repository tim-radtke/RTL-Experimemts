# P4: MoldUDP64 + Nasdaq ITCH 5.0 parser (byte-wide)

The core of a feed handler, one byte per clock. It's also a first slice of
your planned SystemVerilog ITCH portfolio project.

## Input stream

One MoldUDP64 packet (the UDP payload) per burst; `in_last` marks its final
byte. `in_valid` can drop for any number of cycles mid-packet: only
`in_valid` cycles carry bytes. All integers are big-endian.

```
MoldUDP64 header (20 bytes)
  0..9    session          10 ASCII bytes (ignore)
  10..17  sequence number  u64: sequence number of the first message in this packet
  18..19  message count    u16: 0 = heartbeat
then, message count times:
  2 bytes  message length  u16: bytes in the message that follows
  N bytes  ITCH message    byte 0 is the message type
```

## Messages to decode (offsets within the message; byte 0 = type)

| Type | Name | Length | Fields |
|------|------|--------|--------|
| `'A'` | Add Order | 36 | 1..2 stock locate, 3..4 tracking, 5..10 timestamp, **11..18 order ref (u64)**, **19 side (`'B'`/`'S'`)**, **20..23 shares (u32)**, **24..31 stock (8 ASCII, space-padded)**, **32..35 price (u32, 4 implied decimals)** |
| `'D'` | Order Delete | 19 | **11..18 order ref** |
| `'E'` | Order Executed | 31 | **11..18 order ref**, **19..22 executed shares (u32)**, 23..30 match number |

Every other message type must be skipped using its length prefix. The
testbench sends `'S'`, `'R'`, `'F'`, `'X'`, `'U'`, `'P'`. Watch out for
`'F'` (Add Order with MPID): it looks like an add but must not produce one.

## Outputs

- `add_valid`, `del_valid`, `exe_valid`: one-cycle pulse per decoded message,
  with its fields valid in the same cycle. Any latency is fine; order matters.
- `add_side` is 1 for buy (`'B'`), 0 for sell.
- `add_stock` holds the 8 characters with the first character in `[63:56]`.
- **Sequence gaps:** after each header, the next expected sequence number is
  `sequence + count`. If a header's sequence number differs from the expected
  one, pulse `gap_valid` with `gap_expected` and `gap_received`. No gap check on
  the first packet after reset.
- Synchronous active-high `rst` returns to "expecting a header" and forgets
  the expected sequence number.

## Hints

- States: header, length high byte, length low byte, body.
- Keep a byte index within the message. Big-endian fields fill naturally with
  a left shift: `f <= {f[55:0], in_data}` at the right offsets.
- `in_last` always returns you to the header state.

## Interview questions this sets up

- Now widen it to 64 bits per beat at 156.25 MHz (10GbE). Messages start on
  any byte lane. Draw the realigner. What is the critical path?
  (Length of message k picks the mux select for message k+1.)
- How would you decode all message types in parallel instead of after the type byte?
- What happens on a dropped packet? How does a real system recover a gap?
  (Request retransmission from a MoldUDP64 rewind server, or fail over to the
  other A/B feed line.)
- How do you verify this against a real capture? (Replay a pcap, decode it in
  software too, diff the event streams.)

## Stretch

- Add `'X'` (Order Cancel, 23 bytes: order ref 11..18, cancelled shares 19..22).
- Process two bytes per cycle. Then four. Notice where it gets hard.
- Track a per-symbol filter: only emit adds for symbols in a small table.
