# Quant Developer & Low-Latency C++ Curriculum Tracks

Use these 2-level trees to scope a tutoring session cleanly into 4–10 concrete
subskills. The opening 3–4 question diagnostic infers starting levels on the
`0–5` scale; the columns below describe depth, mapping naturally onto
**Core (L1–L3)** vs. **Deep Dive (L4–L5)**.

---

## Track 1: Modern & Low-Latency C++ (C++20 / C++23 / C++26)

| Subskill | Core (L1–L3) | Deep Dive (L4–L5) |
| :--- | :--- | :--- |
| **Object Model, Lifetime & UB** | Value categories (lvalue/prvalue/xvalue), RAII, Rule of 0/5, strict aliasing basics | `std::start_lifetime_as`, implicit-lifetime types, provenance, `std::launder`, `std::bit_cast` vs `memcpy`, signed overflow codegen |
| **Zero-Overhead Abstractions** | `std::span`, `std::string_view`, `constexpr`/`consteval`, `std::expected` vs exceptions | Exception-table / cold-path layout vs `std::expected`, `[[no_unique_address]]`, EBO, ABI register-passing rules (SysV AMD64) |
| **Templates, Concepts & Dispatch** | `concepts`/`requires`, `if constexpr`, CRTP basics | Deducing `this` (C++23), `std::variant` + `overloaded` vs virtual dispatch, devirtualization, code-bloat / I-cache tradeoffs |
| **Memory Layout & Allocators** | Struct padding/alignment, `std::vector::reserve`, AoS vs SoA | Custom arenas/pools/slab allocators, PMR pitfalls (virtual call overhead), intrusive containers, `std::flat_map` / open-addressing hash tables |
| **Branchless Code & SIMD** | Conditional move (`cmov`), branch misprediction penalty, compiler auto-vectorization | `[[likely]]`/`[[unlikely]]`, branchless binary search / Eytzinger layout, AVX2/AVX-512 intrinsics, `std::simd`, avoiding lane-crossing/gather traps |
| **Reading Assembly & Codegen** | Compiler Explorer (`godbolt.org`), `-O3` vs `-O0`, inlining, DCE | Reading x86-64/ARM64 hot loops, `llvm-mca` port pressure & throughput, pointer aliasing (`__restrict`), LTO / PGO / BOLT |
| **Floating-Point & Numerical Correctness** | IEEE-754 binary64 rounding & `ulp`, `double` for signals/stats vs scaled `int64_t` for prices/qty, `std::isfinite` at feed boundaries | Catastrophic cancellation, Kahan/Neumaier vs pairwise summation, FMA (`std::fma`, contraction), `-ffast-math` / `-ffinite-math-only` breaking NaN checks & reassociating reductions |

**Sample Diagnostic Probes:**
- *Easy:* Why can `std::vector<Order>` push_back invalidate references, and how does `reserve()` help without eliminating all bugs?
- *Medium:* Why is `reinterpret_cast<uint64_t&>(double_val)` UB in C++, and what assembly does `std::bit_cast<uint64_t>(double_val)` emit on x86-64?
- *Hard:* You pass a 24-byte trivially copyable struct by value vs a 16-byte struct with a user-declared destructor on Linux SysV x86-64 ABI. Which passes in registers, and why?
- *Numerics (medium):* You compute a fee as `(notional + fee) - notional` in `double` with `notional = 1e9` and `fee = 1e-12`; the fee comes back as `0`. Why, and how do you compute it safely?
- *Numerics (hard):* Your backtest sums 10M mixed-sign `double` increments. `-O3` and `-O3 -ffast-math` return different 6th significant digits and the fast build runs 4× faster. Explain both observations, and which build do you trust for PnL?

---

## Track 2: Concurrency, C++ Memory Model & Lock-Free Systems

| Subskill | Core (L1–L3) | Deep Dive (L4–L5) |
| :--- | :--- | :--- |
| **C++ Memory Model & Happens-Before** | Data race = UB, `std::atomic` basics, why `volatile` is NOT synchronization | Modification order, coherence rules (read-read/write-write), release sequences, `std::atomic_thread_fence` vs atomic ops |
| **Memory Orderings & Hardware Models** | `relaxed`, `acquire`, `release`, `acq_rel`, `seq_cst` | x86-TSO store-buffer reordering (StoreLoad) vs ARM64 weak ordering (`ldar`/`stlr`/`dmb`), why `seq_cst` emits `mfence`/`lock xchg` |
| **Cache Coherence & False Sharing** | MESI protocol intuition, 64B cache lines, `alignas(64)` | Spatial prefetcher adjacency (128B pairs on Intel), `std::hardware_destructive_interference_size`, read-mostly vs write-contended lines |
| **Lock-Free Queues (SPSC / MPSC / MPMC)** | Bounded ring buffer, power-of-2 bitmask, head/tail acquire-release | Caching remote head/tail locally to cut cache-line bounces, batching, Vyukov MPMC bounded queue, progress guarantees (wait-free vs lock-free vs obstruction-free) |
| **Low-Latency Synchronization Patterns** | Spinlocks vs mutexes (`futex`), backoff & `_mm_pause()` | Seqlocks (and Hans Boehm's C++20 UB analysis: why readers must use `atomic_ref`/atomic loads + fences), double-buffering / RCU |
| **ABA Problem & Memory Reclamation** | Why lock-free stacks/lists hit ABA, tagged pointers | Double-width CAS (`cmpxchg16b`), hazard pointers (`std::hazard_pointer` C++26), epoch-based reclamation (EBR), quiescent-state RCU |

**Sample Diagnostic Probes:**
- *Easy:* Two threads increment two adjacent `std::atomic<uint64_t>` counters in the same struct. Why does throughput collapse as cores increase?
- *Medium:* In an SPSC ring buffer, which `memory_order` is sufficient on the producer's store to `tail` and load of `head`, and what breaks if the producer uses `relaxed` for storing `tail`?
- *Hard:* A classic seqlock uses plain non-atomic `memcpy` inside the reader retry loop and discards torn reads when the sequence counter changes. Why is this still UB under the C++ memory model, and how do you fix it without locking?

---

## Track 3: Computer Architecture, Linux Internals & Low-Latency Networking

| Subskill | Core (L1–L3) | Deep Dive (L4–L5) |
| :--- | :--- | :--- |
| **CPU Pipeline & OoO Execution** | Instruction pipelining, branch prediction, ILP, dependency chains | Front-end vs back-end stalls, ROB/RS limits, Top-Down Microarchitecture Analysis (TMA), store-to-load forwarding stalls |
| **Caches, TLB & Virtual Memory** | L1/L2/L3 latency ladder, page tables, TLB misses, page faults | Hugepages (2MiB/1GiB, THP pitfalls vs explicit `hugetlbfs`), `mlockall`, NUMA local vs remote access, hardware prefetchers |
| **Linux Scheduling & Jitter Control** | Context switches, syscalls, `taskset`, thread priority | `isolcpus`, `nohz_full`, `rcu_nocbs`, IRQ affinity, C-states/P-states, busy-polling vs `epoll`, timer/SMI jitter sources |
| **Profiling & Tail Latency Rigor** | `perf stat`, `perf record`, p50 vs p99 vs p99.9 | Coordinated omission (Gil Tene), HDR histograms, `RDTSC` / `RDTSCP` serialization & invariant TSC, `perf c2c` for false sharing |
| **Networking & Kernel Bypass** | TCP vs UDP, sockets, `TCP_NODELAY`, `SO_BUSY_POLL`, `epoll` | UDP multicast feed handling (sequence gaps, A/B feeds), `io_uring`, kernel bypass concepts (DPDK, `ef_vi`/OpenOnload, Solarflare), NIC ring buffers & hardware timestamping |

**Sample Diagnostic Probes:**
- *Easy:* Why can disabling Nagle's algorithm (`TCP_NODELAY`) cut tens of milliseconds off small order messages?
- *Medium:* Your median tick-to-trade latency is 4 µs, but p99.99 jumps to 350 µs every few seconds on a dedicated box. List 3 Linux/hardware root causes and how you isolate each.
- *Hard:* Explain Gil Tene's *coordinated omission* in a load generator measuring matching-engine latency, and how an open-loop vs closed-loop harness changes p99.9.

---

## Track 4: High-Performance & Production Python (Research → Production)

| Subskill | Core (L1–L3) | Deep Dive (L4–L5) |
| :--- | :--- | :--- |
| **CPython Internals & Object Model** | Dynamic dispatch cost, `PyObject` overhead, `slots=True`, refcounting + cyclic GC | Specializing adaptive interpreter (PEP 659), bytecode inspection (`dis`), GIL mechanics vs free-threaded Python (PEP 703), arena/pymalloc fragmentation |
| **NumPy, Memory Layout & Vectorization** | `ndarray` dtype/shape/strides, broadcasting, views vs copies | C-order vs F-order cache misses, `np.lib.stride_tricks` hazards, reducing temporary array allocations, Numba/Cython vs pure NumPy tradeoffs |
| **Columnar Engines (Polars / Arrow)** | Polars lazy API, expression pushdown, Arrow zero-copy memory | Zero-copy Arrow interchange across Python/C++, streaming/out-of-core tick analytics, Polars `join_asof` semantics, Parquet row-group pruning |
| **C++ ↔ Python FFI & Bindings** | `ctypes`/`cffi` limits, basic `pybind11` | `nanobind` (minimal binary/call overhead), Python Buffer Protocol & DLPack zero-copy, releasing the GIL safely (`nb::gil_scoped_release`), lifetime/keep-alive policies |
| **Profiling & Research-to-Prod Hygiene** | `time.perf_counter_ns`, `cProfile`, `pytest`, clean typing | Sampling profilers (`py-spy`, `scalene`), `memray` allocation tracking, deterministic backtest pipelines, eliminating lookahead/survivorship/point-in-time bugs |

**Sample Diagnostic Probes:**
- *Easy:* Why is `for row in df.iterrows(): ...` often 100x slower than a vectorized NumPy/Polars expression?
- *Medium:* Given a C-contiguous `float64` matrix `A` of shape `(100_000, 16)`, why is `A.T` O(1) while `np.sum(A, axis=0)` vs `np.sum(A, axis=1)` can differ dramatically in cache behavior?
- *Hard:* You expose a C++ order-book simulator to Python via `nanobind` and want to pass a 10M-row tick array without copying AND release the GIL during simulation. What lifetime and aliasing hazards must you guard against?

---

## Track 5: Market Microstructure, Trading Systems & Financial Plumbing

| Subskill | Core (L1–L3) | Deep Dive (L4–L5) |
| :--- | :--- | :--- |
| **Limit Order Books (LOB) & Matching** | Bids/asks, spread, midprice, microprice, price-time (FIFO) priority | Pro-rata vs FIFO matching, top-of-book allocation, iceberg/hidden/pegged orders, L1/L2/L3 (MBO) book data structures & integer fixed-point ticks |
| **Order Types, TIF & Execution Mechanics** | Limit, market, IOC, FOK, GTC, post-only / maker-taker fees | Self-trade prevention (STP), cancel-replace priority loss vs size reduction, auction crosses (open/close), queue position estimation |
| **Market Making & Adverse Selection** | Why market makers earn the spread and lose to informed flow | Adverse selection / toxic flow, inventory skew (Avellaneda-Stoikov intuition), winner's curse on stale quotes, latency arbitrage & race conditions |
| **Exchange Protocols & Feed Handlers** | FIX tag-value basics, binary feeds vs text feeds | NASDAQ ITCH/OUCH & CME MDP 3.0 / SBE zero-copy decoding, A/B multicast arbitration, snapshot + incremental book recovery on packet drop |
| **Tick-to-Trade & Risk Architecture** | Feed handler → book → strategy → OMS → risk → exchange | Inline vs out-of-band pre-trade risk checks (fat-finger, notional, position, rate-limit, kill switch), drop-copy reconciliation, deterministic replay / journaling |
| **Backtesting & Simulation Rigor** | Historical replay, transaction costs, slippage | Queue-position modeling, latency simulation, lookahead bias, survivorship/corporate-action adjustments, market-impact & fill-probability realism |

**Sample Diagnostic Probes:**
- *Easy:* Why must a matching engine represent prices as `int64_t` integer ticks (e.g., scaled by $10^8$) rather than `double`?
- *Medium:* A limit order for 500 shares sits at the top of the bid queue. The trader sends a cancel-replace changing quantity from 500 to 300, vs from 500 to 700. On standard FIFO exchanges, what happens to queue priority in each case?
- *Hard:* Your UDP multicast feed handler drops packet `#10482` on feed A and feed B during a burst. Walk through how you recover a consistent L3 order book without blocking or trading on a corrupt book.

---

## Track 6: Quant Math, Probability & Systems Design Interviews

| Subskill | Core (L1–L3) | Deep Dive (L4–L5) |
| :--- | :--- | :--- |
| **Discrete Probability & Expectation** | Linearity of expectation, indicator variables, symmetry, conditional expectation | First-step analysis, coupon collector, order statistics, expected hitting times |
| **Markov Chains & Martingales** | Transition matrices, gambler's ruin, fair-game intuition | Optional stopping theorem (and when its conditions FAIL!), reflection principle, random walks with barriers |
| **Bayesian Inference & Decision Theory** | Bayes' theorem, base-rate traps, updating under noisy signals | Optimal stopping / secretary-style games, asymmetric payoffs, Kelly criterion & fractional Kelly under estimation error |
| **Low-Latency Systems Design** | Single-threaded matching engine architecture, IPC boundaries | End-to-end deterministic trading system: feed arbitration, L3 LOB, risk gateway, journaling/replay, failover, and exact latency budgets per hop |

**Sample Diagnostic Probes:**
- *Easy:* You roll a fair 6-sided die repeatedly and can stop and take the face value or pay $1 to reroll (up to 3 total rolls). What is the fair value of the game?
- *Medium:* Why does the Optional Stopping Theorem fail for the doubling (Martingale) betting strategy with unbounded bet sizes?
- *Hard:* Design a single-symbol exchange matching engine targeting < 2 µs p99 matching latency and deterministic crash recovery. Specify thread topology, data structures, persistence mechanism, and failure modes.

---

## Track 7: Time-Series Data, Storage & SQL for Quant Systems

| Subskill | Core (L1–L3) | Deep Dive (L4–L5) |
| :--- | :--- | :--- |
| **Indexing & Query Plans** | B-tree composite index column order, covering indexes, `EXPLAIN ANALYZE` | Index-only scans, range + equality predicate ordering, visibility maps, why `SELECT *` defeats covering indexes |
| **Columnar & Tick Storage** | Row-store vs column-store, Parquet compression/encoding (RLE, delta, dictionary) | Partitioning by date/symbol, predicate & projection pushdown, ClickHouse / DuckDB / kdb+ design tradeoffs |
| **Time-Series Joins & Point-in-Time** | Window functions, rolling aggregations, resampling | `ASOF JOIN` mechanics & off-by-one timestamp leakage (strict `<` vs `<=` with exchange vs local receive timestamps) |
| **Transactions, Logs & Durability** | ACID, WAL, isolation levels (Read Committed, Repeatable Read, Serializable) | MVCC bloat, write amplification in LSM vs B-trees, deterministic binary event journals vs relational DBs on the hot path |
