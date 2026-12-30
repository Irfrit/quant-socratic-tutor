# Example Session (Annotated)

> An illustrative transcript showing how `quant-socratic-tutor` runs one short
> session: a capped 3-question diagnostic, a probing visual, a wrong answer that
> gets narrowed instead of answered, and a level that is only raised after two
> independent checks. Tutor turns end on exactly one question until the drill is
> resolved.

---

## 1. Opening and Diagnostic (3 questions, under the 4-question cap)

**Learner:** tutor me on lock-free C++

**Tutor:** Before we drill, three placement questions across atomics, memory
ordering, and SPSC queues. Answer from memory — "not sure" is a valid answer.

Two threads each increment their own `std::atomic<uint64_t>` counter; the two
counters sit next to each other in one struct (offsets 0 and 8). Single-threaded
the pair costs about 5 ns; on two cores it collapses to roughly 40 ns per pair
and gets worse as cores are added. What hardware effect causes that, and what is
the one-line layout fix?

**Learner:** false sharing — both counters live on the same 64-byte cache line,
so the cores ping-pong it. `alignas(64)` on each counter.

**Tutor:** Correct. In a single-producer/single-consumer ring buffer with
power-of-two capacity, the producer writes the payload then
`tail.store(i + 1, ???)` and the consumer loads `tail` before reading the
payload. Which memory order goes on each, and what breaks if the producer uses
`relaxed`?

**Learner:** release on the store, acquire on the load. With relaxed, the
consumer can see the new tail before the payload write is visible.

**Tutor:** Right. Last one, harder. A seqlock reader checks that the sequence
number is even, copies a plain `MarketSnap` struct by assignment, re-checks the
sequence, and retries on mismatch. A colleague says "the torn copy is
discarded, so it is fine." Under the C++20 memory model, is the reader's plain
struct copy defined behavior?

**Learner:** It's still a data race, so UB. I think compilers could reorder or
invent reads even if we throw the result away... but I'd struggle to say exactly
what the standard says.

**Tutor:** Correct on UB — that is Hans Boehm's seqlock result. Here is where
you stand:

```text
Track: Lock-Free C++ & Memory Model        overall: ██████░░░░ 50%  (provisional)
--------------------------------------------------------------------
Atomics & happens-before       [████████░░]  4/5  * tentative (1 check)
Release / acquire & TSO vs ARM [██████░░░░]  3/5  <- current focus
SPSC ring buffer & false share [████░░░░░░]  2/5
Seqlock & reclamation          [██░░░░░░░░]  1/5
```

Two crisp answers and one right-but-shaky one. I inferred SPSC mechanics at
2/5 because you have not shown the cached-index part yet, and seqlock at 1/5
pending a second check. Shall we start with SPSC queues?

**Learner:** yes

---

## 2. Probing Visual — No Spoilers

**Tutor:** *[renders the interactive false-sharing widget in probing mode: the
ring buffer with `head` at `0x00` and `tail` at `0x08` on one cache line; the
`alignas(64)` and cached-index controls are hidden until the question is
answered]*

Step to frame 2 and stop. Core 0 (producer) runs `tail.store(1, release)` while
Core 1 (consumer) holds that line modified because it just updated `head`.
`head` and `tail` are separate atomic objects. Why does Core 0's store still
cost Core 1 a cache miss on its next `head` update?

**Learner:** because both objects share one 64-byte line, so the store
invalidates the whole line including `head`. Core 1 has to get it back.

**Tutor:** Yes — false sharing. Now the twist: each index is padded onto its
own cache line, so the two no longer interfere directly. The producer still
loads `head` on every push. Core 1's line is Modified right after its store.
What must happen for Core 0's load to read it, and what does Core 1's next
store then do?

**Learner:** Core 0's load makes Core 1 downgrade to Shared and send a copy.
Then Core 1's store needs Modified again and invalidates Core 0's copy... so
the `head` line bounces on every push/pop anyway, even after padding?

**Tutor:** Exactly. So what does the producer stop doing on every push, and why
is the value it reads instead still safe against overwriting unconsumed data?

**Learner:** Cache `head` locally and only reload it when the ring looks full.
Stale `head` is always ≤ real `head`, so the ring only looks fuller than it
is — it never lets the producer overwrite unconsumed slots.

**Tutor:** Correct: stale can only shrink apparent capacity, never grow it.
*[switches the widget to reveal mode: padding plus cached indices, remote-load
telemetry dropping from every op to once per capacity window]* One more check
on the same model: the consumer caches `tail` the same way. Which way can that
cache be stale, and why does it not cause the consumer to read an empty slot?

**Learner:** Stale `tail` is ≤ real `tail`, so the ring looks emptier than it
is. It only reads when cached tail is ahead of `head`, and if it thinks there's
data there really is at least that much. It refreshes only when it catches up.
Wait — catching up means it might need to reload before concluding it's empty,
not before reading. Right.

**Tutor:** Right — refresh before concluding "empty", never before reading
what the local view already guarantees.

```text
Track: Lock-Free C++ & Memory Model        overall: ███████░░░ 61%
--------------------------------------------------------------------
Atomics & happens-before       [████████░░]  4/5  * tentative (needs 2nd check)
Release / acquire & TSO vs ARM [██████░░░░]  3/5  * tentative
SPSC ring buffer & false share [██████░░░░]  3/5  <- raised: probe + cached-index checks
Seqlock & reclamation          [██░░░░░░░░]  1/5
```

---

## 3. Save State

**Learner:** save state

**Tutor:** Saved — paste this block to resume:

```text
quant-socratic-tutor state v1
track: Lock-Free C++ & Memory Model
focus: SPSC ring buffer & false sharing
map: atomics 4 tentative | release/acquire 3 tentative | spsc 3 | seqlock 1
misconceptions: (none open; initial guess that padding alone removes bouncing was corrected)
drills: M1 SPSC false sharing + cached indices (passed, 2 independent checks)
next: M3 store buffer reordering (x86-TSO vs ARM64)
```

---

## Why this transcript follows the skill

- **Diagnostic stayed under the cap:** 3 questions, one per high-leverage
  subskill; the untouched SPSC/ring-buffer depth was inferred from the answers,
  and provisional levels are labelled tentative instead of being claimed as earned.
- **One question per tutor turn:** every turn ends on a single question; verdicts
  are one line, never mini-lectures.
- **Wrong or shaky answers get narrowed:** instead of explaining the Modified →
  Shared transition, the tutor asked what Core 0's load forces Core 1 to do.
- **No-spoiler visual first:** probing mode showed only the unpadded setup;
  the reveal toggle arrived after the learner derived the mechanism, and the
  widget was not restated in prose.
- **Level raised only after two independent checks:** the false-sharing probe
  plus the cached-index safety check moved SPSC from 2/5 to 3/5; atomics stayed
  tentative because the diagnostic gave only one data point.
- **Resumable state:** the compact `save state` block carries track, map,
  misconceptions, drills, and the next drill.
