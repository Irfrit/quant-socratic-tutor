# Example Session (Annotated)

> An illustrative transcript showing how `quant-socratic-tutor` runs one short
> session: a capped 3-question diagnostic, a probing visual, a genuine wrong
> answer that gets narrowed instead of answered, and a level raised only after
> two independent checks. Tutor turns end on exactly one question until the
> drill is resolved.

---

## 1. Opening and Diagnostic (3 questions, under the 4-question cap)

**Learner:** tutor me on lock-free C++

**Tutor:** Before we drill, three placement questions across happens-before,
hardware memory models, and seqlocks. Answer from memory — "not sure" is a
valid answer.

In an SPSC ring buffer, the producer writes a payload into `buf[i]` and then
runs `tail.store(i + 1, ???)`; the consumer loads `tail` before reading
`buf[i]`. Which memory order goes on each, and what breaks if the producer
uses `memory_order_relaxed`?

**Learner:** `memory_order_release` on the store and `memory_order_acquire` on
the load. With `relaxed`, there is no synchronizes-with edge, so the consumer
can observe the new `tail` before the payload write is visible and read stale
or torn data.

**Tutor:** Clean. Second question: Thread 0 runs
`x.store(1, relaxed); r1 = y.load(relaxed);` and Thread 1 runs
`y.store(1, relaxed); r2 = x.load(relaxed);` (initial `x = y = 0`). Can
`r1 == 0 && r2 == 0` happen on x86-64, and why?

**Learner:** Yes — x86-TSO allows StoreLoad reordering because each core
buffers its store in its local store buffer while executing the subsequent
load from L1. You need `seq_cst` (an `mfence` or `lock` instruction) to drain
the store buffer.

**Tutor:** Sharp. Last one: a seqlock reader checks that `seq` is even, copies
a plain non-atomic `MarketSnap` struct by assignment, re-checks `seq`, and
discards the copy if `seq` changed. Is that plain struct copy defined behavior
under the C++20 memory model?

**Learner:** I think it's fine because any torn copy gets thrown away before
being returned.

**Tutor:** Not quite — we will come back to why the C++20 abstract machine
still calls that a data race (UB). Here is your starting map:

```text
Track: Lock-Free C++ & Memory Model         overall: █████░░░░░ 50%  (provisional)
---------------------------------------------------------------------
Atomics & happens-before       [██████░░░░]  3/5  * tentative (1 check)
Release / acquire & TSO vs ARM [████████░░]  4/5  * tentative (1 check)
SPSC ring buffer & false share [████░░░░░░]  2/5  <- current focus (inferred)
Seqlocks & memory reclamation  [██░░░░░░░░]  1/5  * tentative
---------------------------------------------------------------------
```

You nailed release/acquire and x86-TSO store buffers (`4/5` provisional on
hardware ordering), missed seqlock UB (`1/5`), and we have not tested SPSC
cache-line mechanics yet (`2/5` inferred). Shall we start with SPSC ring
buffers & false sharing?

**Learner:** yes

---

## 2. Probing Visual & Narrowing a Wrong Answer

**Tutor:** *[renders the interactive false-sharing widget in probing mode:
`head` at `0x00` and `tail` at `0x08` on one 64B cache line; the `alignas(64)`
and cached-index controls stay hidden]*

Step to frame 2. Core 0 (producer) executes `tail.store(1, release)` while
Core 1 (consumer) holds that line in MESI `Modified` right after updating
`head`. `head` and `tail` are separate atomic objects. Why does Core 0's store
still trigger a cache miss on Core 1's next `head` update, and what layout
change eliminates that interference?

**Learner:** False sharing — both sit on the same 64-byte cache line, so Core
0's store pulls ownership and invalidates Core 1's entire line. Put each on
its own line with `alignas(64)` (or `std::hardware_destructive_interference_size`).

**Tutor:** Correct — check 1. Now the twist: `head` and `tail` live on
separate 64-byte lines, yet single-item push/pop throughput is still less than
half of peak. The producer loads `head` on every push to check whether the
ring is full. Why does the `head` cache line STILL bounce between cores on
every pop/push?

**Learner:** Wait — `head` is only read by the producer and written by the
consumer. A read-only load shouldn't invalidate anything, so shouldn't the
producer just keep hitting L1?

**Tutor:** Not quite. Trace MESI on the `head` cache line right after Core 1
stores the new `head` (state `Modified` on Core 1). What state transition does
Core 0's load force on Core 1, and what must Core 1 request on the bus the
very next time it stores `head`?

**Learner:** Oh — Core 0's load forces Core 1 to downgrade `head` from
`Modified` to `Shared` and ship the line over. Then Core 1's next store needs
`Modified` again, so it issues an RFO and invalidates Core 0's copy. So the
line still bounces `M -> S -> I` on every push/pop even after padding.

**Tutor:** Exactly. So what does the producer keep locally to avoid touching
`head` on every push, and why is reading a stale local copy still safe against
overwriting unconsumed slots?

**Learner:** Keep a non-atomic `cached_head_` on the producer's cache line and
only reload `head` when the ring looks full (`tail - cached_head_ == capacity`).
Because the consumer only advances `head`, `cached_head_ <= real_head` always —
the ring can only look fuller than it is, never emptier.

**Tutor:** Right: stale can only under-estimate free space, never over-estimate
it. *[switches the widget to reveal mode: `alignas(64)` plus cached remote
indices, remote-load telemetry dropping from every op to once per capacity
window]* One transfer check on the consumer side: the consumer caches
`cached_tail_` the same way. Which inequality holds for `cached_tail_`, and
when must the consumer refresh it?

**Learner:** `cached_tail_ <= real_tail`, so the ring only looks emptier than
it is. The consumer never reads an uninitialized slot; it only reloads atomic
`tail` when `head == cached_tail_` before concluding the ring is empty.

**Tutor:** Exact. Two independent checks passed — raising SPSC to `3/5`:

```text
Track: Lock-Free C++ & Memory Model         overall: ██████░░░░ 55%
---------------------------------------------------------------------
Atomics & happens-before       [██████░░░░]  3/5  * tentative (needs 2nd check)
Release / acquire & TSO vs ARM [████████░░]  4/5  * tentative (needs 2nd check)
SPSC ring buffer & false share [██████░░░░]  3/5  <- raised (2 independent checks)
Seqlocks & memory reclamation  [██░░░░░░░░]  1/5  * tentative
---------------------------------------------------------------------
```

---

## 3. Save State

**Learner:** save state

**Tutor:** Saved — paste this block to resume:

```text
quant-socratic-tutor state v1
track: Lock-Free C++ & Memory Model
focus: Seqlocks & memory reclamation
map: atomics 3 tentative | release/acquire+tso 4 tentative | spsc 3 | seqlock 1 tentative
misconceptions: seqlock plain copy thought safe if discarded (open); read-only load thought not to bounce M->S->I (resolved)
drills: M1 SPSC false sharing + cached indices (passed: false sharing + cached_head/cached_tail checks)
next: M2 seqlock non-atomic read UB (Hans Boehm) + TSan verification
```

---

## Why this transcript follows the skill

- **Diagnostic stayed under the 4-question cap:** 3 questions spanning easy →
  adversarial; `SPSC` was inferred (`2/5`) instead of turning setup into an
  exam, and provisional levels stay marked `tentative`.
- **One question per tutor turn:** every turn ends immediately on a single
  question; verdicts are one crisp line, never mini-lectures.
- **Wrong answer narrowed, not answered:** when the learner assumed a read-only
  load stays in L1 without bouncing, the tutor traced one MESI step (`M -> S ->
  RFO`) so the learner derived the ping-pong themselves.
- **No-spoiler visual first:** probing mode showed only the unpadded layout;
  the reveal toggle appeared only after the learner derived `cached_head_`, and
  the visual was not restated in prose.
- **Strict level progression:** SPSC moved from `2/5` to `3/5` only after
  independent checks on false sharing, `cached_head_`, and `cached_tail_`;
  single-check diagnostic placements stayed tentative.
- **Resumable state:** `save state` captures track, map, open/resolved
  misconceptions, completed drills, and the next drill (`M2`).
