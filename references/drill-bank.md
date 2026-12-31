# Canonical Quant Socratic Drill Bank

Ready-to-deploy, battle-tested Socratic probes spanning Modern C++, Lock-Free
Concurrency, CPU/Linux Performance, Fast Python/FFI, Market Microstructure, and
Time-Series/SQL. Use these directly or adapt them to the learner's current
subskill and `0–5` level.

**Rule:** Never show the "Hidden Trap" or "Devil's Advocate" section upfront—ask
only the probing question first!

---

## 1. Modern & Low-Latency C++

### Drill C1 — Strict Aliasing vs `std::bit_cast` (L2–L4)
- **Snippet:**
  ```cpp
  uint64_t bad_bits(double x) noexcept {
      return *reinterpret_cast<const uint64_t*>(&x);
  }
  uint64_t good_bits(double x) noexcept {
      return std::bit_cast<uint64_t>(x);
  }
  ```
- **Probe:** *"On x86-64 under `-O3`, both functions might look identical in isolation. Why is `bad_bits` still dangerous in real code, and what exact instruction does `good_bits` emit?"*
- **Hidden Trap:** Type-based alias analysis (TBAA) lets the compiler assume `uint64_t*` and `double*` never alias, silently miscompiling caller code after inlining. `std::bit_cast` is defined behavior and lowers to a single `movq rax, xmm0`.
- **Verify:** `scripts/godbolt-check.sh snippet.cpp --mode=asm --compiler=both`
- **Devil's Advocate:** *"What if you need to reinterpret a raw `std::byte` network packet buffer into a trivially copyable header struct without copying—does `std::bit_cast` work directly on a `std::span<const std::byte>`, or what C++23 tool fits?"* (`std::start_lifetime_as` / `memcpy`.)

### Drill C2 — Branchy vs Branchless & Data Predictability (L3–L5)
- **Probe:** *"You replace `if (x > threshold) sum += x;` with a branchless conditional move (`cmov`) in an inner loop over 1M ticks. Will it always be faster? When does branchless make performance WORSE?"*
- **Hidden Trap:** Branchless wins on unpredictable (~50/50) data by eliminating ~15-cycle branch-misprediction pipeline flushes, but **loses** on highly predictable (>95% taken/not-taken) data because it lengthens the data-dependency chain and executes both paths unconditionally.
- **Verify:** `scripts/godbolt-check.sh snippet.cpp --mode=all --compiler=both` (inspect `cmovg` vs `jle` + `llvm-mca` RThroughput).
- **Devil's Advocate:** *"Why does `[[likely]]` NOT guarantee a branchless `cmov`, and what does it actually affect in the binary layout?"* (Cold/hot block placement for I-cache locality.)

### Drill C3 — SysV AMD64 ABI & Hidden Non-Triviality Cost (L4–L5)
- **Probe:** *"Compare two 16-byte structs: `struct A { int64_t px, qty; };` and `struct B { int64_t px, qty; ~B() {} };`. You pass each by value into a hot helper function on Linux x86-64. What changes in the generated assembly?"*
- **Hidden Trap:** `A` is trivially copyable and fits in two 64-bit registers (`rdi`, `rsi`). Adding an empty user-declared destructor makes `B` non-trivial for calls under the Itanium/SysV ABI, forcing the caller to spill `B` to the stack and pass a hidden pointer in `rdi`!
- **Verify:** `scripts/godbolt-check.sh snippet.cpp --mode=asm --compiler=both`
- **Devil's Advocate:** *"Does `= default` inside the class body restore register passing? What about `= default` out-of-line in a `.cpp` file?"*

### Drill C4 — `std::function` Hot-Path Allocation Trap (L2–L4)
- **Probe:** *"An order-book callback interface takes `std::function<void(const Fill&)>`. A developer captures 5 pointers/counters by value in the lambda. What happens on every single call site constructing that `std::function`?"*
- **Hidden Trap:** Exceeding `std::function`'s small-buffer optimization (SBO, typically 16–32 bytes depending on libstdc++/libc++) triggers a **heap `new`/`delete` allocation** plus an indirect call through a type-erased manager pointer. Fix: template callable, non-owning `function_ref` (C++26), or compile-time policy.

### Drill C5 — Floating-Point Drift, Kahan & `-ffast-math` (L2–L4)
- **Snippet:**
  ```cpp
  #include <span>

  double naive_sum(std::span<const double> xs) noexcept {
      double s = 0.0;
      for (double x : xs) s += x;
      return s;
  }

  double kahan_sum(std::span<const double> xs) noexcept {
      double s = 0.0, c = 0.0;
      for (double x : xs) {
          double y = x - c;
          double t = s + y;
          c = (t - s) - y;
          s = t;
      }
      return s;
  }
  ```
- **Probe:** *"A backtest sums 10M mixed-sign `double` increments with `naive_sum`. Separately, `(1e9 + 1e-12) - 1e9` returns `0.0`. And building with `-O3 -ffast-math` makes `kahan_sum` as fast as `naive_sum` while changing the 6th significant digit. Explain all three, and which build do you trust for PnL?"*
- **Hidden Trap:** `double` has a 53-bit significand: `ulp(1e9) ≈ 1.19e-7`, so `1e-12` is below half an ulp and vanishes on the add — compute the fee directly (`notional * rate`) or use scaled `int64_t` ticks. FP addition is non-associative, so naive sequential sums carry O(n·ε) worst-case error (≈√n·ε for random signs). Kahan recovers low bits via `c = (t - s) - y` at ~4 flops/element. `-ffast-math` enables `-fassociative-math`, so the compiler legally reassociates/vectorizes both loops (`addpd`) and algebraically folds Kahan's `(t - s) - y` compensation to zero; `-ffinite-math-only` additionally deletes `std::isfinite`/NaN checks. Trust the IEEE-precise build for PnL; for SIMD speed, sum 4–8 independent accumulators in a fixed order or use pairwise summation.
- **Verify:** `scripts/godbolt-check.sh kahan.cpp --mode=asm --compiler=both`, then repeat with `--flags="-ffast-math"` — watch `kahan_sum` collapse into the same vectorized loop as `naive_sum`.
- **Devil's Advocate:** *"If Kahan is ~4× slower and `-ffast-math` is off-limits, how do you make the 10M-element sum both fast and accurate — and why does a fixed 4-way unroll stay deterministic across runs?"* (Multiple SIMD-friendly accumulators in fixed order, or pairwise tree reduction; determinism holds because the summation order is fixed in code.)

---

## 2. Concurrency & C++ Memory Model

### Drill M1 — SPSC False Sharing & Cached Indices (L3–L5)
- **Probe:** *"In a lock-free SPSC ring buffer, `head` and `tail` are `std::atomic<size_t>` side-by-side at offsets 0 and 8. Even with `acquire`/`release`, throughput stalls at ~15M ops/s. First, why? Second, after padding them with `alignas(64)`, why do you STILL get cross-core cache misses on every push/pop, and how do you eliminate 99% of them?"*
- **Hidden Trap:** (1) False sharing on the same 64B cache line causes MESI RFO ping-pong. (2) Even padded, reading the peer's atomic index on every push/pop bounces the line from Modified to Shared; caching `cached_head_` on the producer and `cached_tail_` on the consumer only reloads the remote atomic when the local view appears full/empty.
- **Visual:** Render Tier 1 MESI False Sharing Animator (probing mode first!).

### Drill M2 — Seqlock Non-Atomic Read UB (L4–L5)
- **Snippet:**
  ```cpp
  // Writer: seq.fetch_add(1, release); data = new_val; seq.fetch_add(1, release);
  // Reader:
  MarketSnap read() {
      MarketSnap out;
      uint64_t s1, s2;
      do {
          s1 = seq.load(std::memory_order_acquire);
          if (s1 & 1) continue;
          out = data; // plain struct copy!
          std::atomic_thread_fence(std::memory_order_acquire);
          s2 = seq.load(std::memory_order_relaxed);
      } while (s1 != s2);
      return out;
  }
  ```
- **Probe:** *"This classic HFT seqlock seems to discard torn reads whenever `s1 != s2`. Under the C++20 memory model, why is it STILL Undefined Behavior, and what could a compiler legally do to break it?"*
- **Hidden Trap:** A concurrent plain read (`out = data`) and write (`data = new_val`) is a **data race = UB** even if the reader later discards `out` (Hans Boehm's paper). Moreover, without atomic loads or compiler barriers, the compiler can reorder or speculate reads across `s1`/`s2`. Fix: store payload words as `std::atomic<uint64_t>` read/written with `memory_order_relaxed` + acquire/release fences.
- **Verify:** `scripts/godbolt-check.sh seqlock.cpp --mode=tsan --compiler=clang++`

### Drill M3 — Store Buffer Reordering: x86-TSO vs ARM64 (L4–L5)
- **Probe:** *"Thread 0 executes `x.store(1, relaxed); r1 = y.load(relaxed);` and Thread 1 executes `y.store(1, relaxed); r2 = x.load(relaxed);` (initial `x = y = 0`). Can `r1 == 0 && r2 == 0` happen on x86-64? Why—isn't x86 'strongly ordered'?"*
- **Hidden Trap:** **YES!** x86-TSO allows **StoreLoad** reordering because each core buffers its own store in its local store buffer while speculatively executing the subsequent load from L1. Only `seq_cst` (`mfence` or `lock xchg`) drains the store buffer.

---

## 3. High-Performance Python & C++ Interop

### Drill P1 — NumPy Strides, Views & Cache-Line Thrashing (L2–L4)
- **Probe:** *"Given a C-contiguous `float64` matrix `A` of shape `(200_000, 32)`, why is `B = A.T` instantaneous and zero-allocation, yet iterating/summing along the wrong axis on `B` can be 5–10x slower?"*
- **Hidden Trap:** `A.T` only swaps `shape` and `strides` (`base is A`, zero copy). Summing along a large stride jumps across cache lines (and hardware prefetcher streams), causing L1/L2 misses instead of sequential 64B fetches.
- **Verify:** `scripts/py-perf-check.py snippet.py --mode=layout` and `--mode=bench`.

### Drill P2 — `dataclass(slots=True)` & CPython Object Overhead (L2–L3)
- **Probe:** *"You store 2 million `Tick(ts, px, qty)` objects in Python during a research script. Compare a regular `@dataclass`, `@dataclass(slots=True)`, and a structured NumPy array (`np.dtype`). Predict the memory ratio and why."*
- **Hidden Trap:** Regular Python objects carry a per-instance `__dict__` hash table (~104+ B + object header + boxed `int`s = hundreds of bytes per tick). `slots=True` eliminates `__dict__` via descriptor offsets, while a structured NumPy/Arrow array packs fields contiguously at 24 bytes/tick with zero `PyObject` headers and SIMD scan speed.
- **Verify:** `scripts/py-perf-check.py snippet.py --mode=mem` and `--mode=dis`.

### Drill P3 — `nanobind` Zero-Copy + GIL Release Lifetime Trap (L4–L5)
- **Probe:** *"Your C++ simulator takes a NumPy array via `nanobind::ndarray<const int64_t, nanobind::c_contig>` and immediately releases the GIL (`nb::gil_scoped_release`) to run for 50ms on a worker thread. Another Python thread slices/mutates or drops its reference to that array. What can go wrong?"*
- **Hidden Trap:** (1) Dropping the last Python reference frees the backing buffer while C++ reads it unless the C++ wrapper holds a pinned ref/owner *before* releasing the GIL. (2) Concurrent Python mutation creates a C++ data race (UB) unless the buffer is marked read-only (`flags.writeable = False`) or copied/snapshotted.

---

## 4. Market Microstructure, Trading Systems & Storage

### Drill K1 — FIFO Cancel-Replace Priority & Fixed-Point Prices (L2–L4)
- **Probe:** *"Your resting bid for 500 shares at `100.05` is at the front of the FIFO queue. You send a cancel-replace (modify) to `300` shares, and later another modify to `600` shares. What happens to your queue priority in each case—and why does losing priority cost real money even if the price didn't change?"*
- **Hidden Trap:** Size **reduction** (`500 -> 300`) preserves FIFO priority on standard equities/futures venues; size **increase** (`300 -> 600`) or any price change sends you to the **back of the queue**. Being at the back exposes you to **adverse selection**: you only get filled when informed flow sweeps the entire level and moves the market against you!
- **Visual:** Render Tier 1 LOB Price-Time Matching Simulator.

### Drill K2 — Multicast Feed Packet Gap & L3 Book Recovery (L4–L5)
- **Probe:** *"Your ITCH/MDP UDP multicast feed handler receives sequence `#10481`, then `#10483` (packet `#10482` dropped on both A and B feeds). You must not pause incoming packets or trade on a stale/crossed book. Walk through the exact recovery state machine."*
- **Hidden Trap:** Mark the book `STALE/UNTRUSTED` (suppress trading immediately), **buffer** incoming incremental messages (`#10483+`), request a snapshot (or TCP retransmission of `#10482` if small gap), apply snapshot as of sequence `S`, discard buffered messages `<= S`, replay buffered messages `> S` in order, then mark `LIVE`.

### Drill K3 — ASOF Join Lookahead Bias & Coordinated Omission (L3–L5)
- **Probe:** *"In a backtest joining trade ticks to quotes using `ASOF JOIN` on `quote.exchange_ts <= trade.exchange_ts`, why can your simulated alpha look miraculously profitable and then lose money live?"*
- **Hidden Trap:** Matching on **exchange timestamps** ignores wire/processing latency (`local_rx_ts`): at the moment you would have sent an order in production, you had not yet received the quote stamped at `exchange_ts`! You must join on causal local receive timestamps (plus simulated order-entry wire latency).
