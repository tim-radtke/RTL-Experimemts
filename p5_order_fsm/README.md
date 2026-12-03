# P5: order lifecycle FSM with a risk check (TIMED: 2 hours)

Modeled on IMC's online screen: one trading-related state machine, a
provided cycle-accurate testbench, 2 hours. Set a timer before you open the
stub. Read this whole spec and `tb_order_fsm.sv` first; spend the first 15
minutes drawing the state diagram on paper.

## Timing convention

Everything is registered. Inputs are sampled on a rising edge; outputs
change on that same edge and are visible during the next cycle. "Pulse" means
high for exactly one cycle. Synchronous active-high `rst` clears everything
(state IDLE, position 0, remaining 0, all pulses low).

## States (encoding is fixed; the testbench checks `state`)

| Code | State | Meaning |
|------|-------|---------|
| 0 | IDLE | No working order |
| 1 | PENDING | Order sent, waiting for the exchange ack |
| 2 | LIVE | Order accepted and resting |
| 3 | CXL_PENDING | Cancel sent, waiting for the cancel ack |

Inputs not listed for the current state are ignored.

## Behavior

**IDLE**, on `sig_valid`:
- Projected position = `position + qty` for a buy, `position - qty` for a sell.
- If `-MAX_POS <= projected <= MAX_POS`: pulse `ord_valid` with `ord_side`,
  `ord_qty`, `ord_price` copied from the signal; `remaining <= sig_qty`; go to PENDING.
- Otherwise pulse `risk_reject` and stay in IDLE.

**PENDING:**
- `ack_valid && ack_accept`: go to LIVE.
- `ack_valid && !ack_accept`: pulse `ord_rejected`, `remaining <= 0`, go to IDLE.
- **Timeout:** number the edge that set `ord_valid` as edge 0. An ack sampled
  on edges 1 through `ACK_TIMEOUT` is honored (an ack on edge `ACK_TIMEOUT`
  wins over the timeout). If none arrives, edge `ACK_TIMEOUT` pulses
  `cxl_valid` and moves to CXL_PENDING.

**LIVE:**
- `fill_valid`: `position` moves by `fill_qty` (up for a buy order, down for
  a sell) and `remaining -= fill_qty`. The bench never fills more than `remaining`.
- If `remaining` reaches 0 this cycle: go to IDLE. A full fill wins over a
  `cancel_req` in the same cycle (no cancel is sent).
- Else, on `cancel_req`: pulse `cxl_valid`, go to CXL_PENDING. A partial fill
  and a cancel in the same cycle: apply the fill, then cancel.

**CXL_PENDING:**
- Fills still apply exactly as in LIVE (the exchange can fill before it sees the cancel).
- Go to IDLE with `remaining <= 0` on `cxl_ack_valid`, or when a fill brings
  `remaining` to 0.
- A late `ack_valid` (after a timeout) is ignored.

**Outputs:** `ord_side`, `ord_qty`, `ord_price` are only checked while
`ord_valid` is high. `position` and `remaining` are checked every cycle.

## Reading the testbench output

A mismatch prints the cycle number, the scenario name and the field:
`cycle 37 [5 ack timeout -> cancel] MISMATCH: cxl_valid=0 expected 1`.
Open `build/p5/p5.vcd`, jump to that cycle, compare against your state diagram.
The coverage line at the end shows how many times each path was hit.

## Interview questions this sets up (round 2 will grill your code)

- Walk me through your state diagram. What happens if a fill and a cancel ack
  arrive in the same cycle?
- Why is the risk check computed on the current position only? What would
  change if you allowed several working orders?
- What is the critical path in your design? (Probably the 32-bit add and
  two compares of the risk check feeding the state register.) How would you
  shorten it without adding a cycle of latency?
- How would you add a throttle: at most K orders in any window of W cycles?
- What would you assert in SVA? (e.g. `ord_valid |-> state was IDLE`,
  `remaining == 0` whenever IDLE, `cxl_valid` only from PENDING or LIVE.)

## Stretch (no testbench: write your own checks)

- Add the throttle above.
- Support a modify (cancel-replace) request in LIVE.
- Make `MAX_POS` a runtime input register instead of a parameter.
