# Authoritative Sources & Anti-Pattern Blocklist

There is a vast amount of outdated, UB-ridden C++, slow Python, and clickbait
"quant" advice on the internet. This skill enforces a **strict primary-source
policy**: ground explanations, citations, and web lookups exclusively in vetted
engineering references and empirical compiler/hardware verification.

---

## 0. Non-Negotiable Code & Numerical Standards

- **Modern C++20/23/26:**
  - Prefer `std::span`, `std::string_view`, `std::bit_cast`, `std::expected`,
    `concepts`/`requires`, `constexpr`/`consteval`, `[[no_unique_address]]`,
    explicit `std::memory_order`, `alignas(64)` /
    `std::hardware_destructive_interference_size`, and flat contiguous storage.
  - All C++ examples must be UB-free and clean under
    `-Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion -Wshadow`.
  - **Never teach or emit:** `volatile` for thread sync, `reinterpret_cast` type
    punning, raw owning `new`/`delete`, `std::endl` on hot paths, `rand()`,
    pointer-chasing `std::map`/`std::list` on hot paths without analyzing cache
    cost, or floating-point (`double`/`float`) keys for exchange prices/qty.
- **Modern High-Performance Python (3.12+):**
  - Use modern typing (`X | Y`, `collections.abc`, `Protocol`,
    `dataclass(slots=True)`), zero-copy views (`memoryview`, NumPy strides,
    Polars/Apache Arrow), `nanobind` or buffer-protocol FFI for C++ hot paths,
    `time.perf_counter_ns` / `dis` / `cProfile` / `py-spy` for profiling, and
    strict point-in-time / zero-lookahead hygiene in backtests.
  - **Never teach or emit:** `df.iterrows()` on numerical paths, claiming
    `.apply()` is vectorized, ignoring GIL vs free-threaded (PEP 703)
    semantics, or silent `float` money arithmetic.
- **Floating-Point & Numerical Correctness:**
  - Treat `double` as IEEE-754 binary64: 53-bit significand (~15–17 significant
    decimal digits), non-associative addition, `ulp(1e9) ≈ 1.19e-7`.
  - `double` is acceptable for signals, volatility, statistics, and research
    estimators; never for money, prices, quantities, or exchange keys—use scaled
    `int64_t` (or `__int128` for sums) there.
  - Never enable `-ffast-math` on PnL, risk, or feed-validation paths: it
    implies `-ffinite-math-only` (deletes `std::isfinite`/NaN checks),
    `-fno-signed-zeros`, and `-fassociative-math` (reassociates reductions,
    destroys Kahan compensation, changes results across compilers/flags).
  - For long mixed-sign sums use Kahan/Neumaier or pairwise summation; use
    `std::fma` where FMA is intended (and note `-ffp-contract=fast` changes
    results); validate market-data inputs with `std::isfinite`.

---

## 1. Empirical Verification & Inspection Tools (First Choice)

| Tool | URL / Local Equivalent | Use For |
| :--- | :--- | :--- |
| **Compiler Explorer** | `godbolt.org` / local `scripts/godbolt-check.sh` | Inspecting real GCC/Clang `-O3` x86-64/ARM64 asm, vectorization, devirtualization, ABI passing |
| **C++ Insights** | `cppinsights.io` | Seeing compiler-desugared lambdas, range-for, coroutines, structured bindings, CTAD |
| **Quick C++ Benchmarks** | `quick-bench.com` / local Google Benchmark + `perf stat` | Quick microbenchmark sanity checks (always corroborate with `perf stat` locally) |
| **Alive2** | `alive2.llvm.org` | Formally verifying LLVM IR transformations and UB/poison semantics |
| **uops.info** | `uops.info` | Exact x86 instruction latency, reciprocal throughput, and execution port breakdown |
| **Agner Fog Manuals** | `agner.org/optimize` | Instruction tables and microarchitecture optimization guides (Intel/AMD) |

---

## 2. Vetted Primary Sources by Domain

### Modern C++ (C++20 / C++23 / C++26)
- **Specs & Reference:**
  - `en.cppreference.com` — canonical language and STL reference.
  - **ISO C++ Core Guidelines** (`isocpp.github.io/CppCoreGuidelines/CppCoreGuidelines`).
  - **WG21 Standard Drafts & Papers** (`eel.is/c++draft`, `open-std.org/jtc1/sc22/wg21`, `wg21.link`).
  - **System V AMD64 ABI** (`gitlab.com/x86-psABIs/x86-64-ABI`) for register-passing & struct-layout truth.
- **Canonical Books:**
  - Fedor Pikus — *The Art of Writing Efficient Programs* & *Hands-On Design Patterns with C++*.
  - Anthony Williams — *C++ Concurrency in Action* (2nd ed.).
  - Nicolai Josuttis — *C++20: The Complete Guide* & *C++ Move Semantics*.
  - Scott Meyers — *Effective Modern C++* (foundational move/forwarding/type-deduction mental models; pair with C++20/23 updates).
  - Björn Andrist & Viktor Sehr — *C++ High Performance* (2nd ed.).
- **High-Signal Conference Talks & Blogs:**
  - **CppCon / C++Now / Meeting C++ / Core C++ / CppNorth:** Carl Cook (*When a Microsecond Is an Eternity*), David Gross (*Low Latency C++ in Trading Systems*), Fedor Pikus (*C++ Atomics, from Basic to Advanced*, *Branchless Programming*), Matt Godbolt (*What Has My Compiler Done for Me Lately?*), Chandler Carruth (*Efficiency with Algorithms, Performance with Data Structures*), Timur Doumler (*Undefined Behavior / Lifetime*), Herb Sutter, Andreas Fertig, Hans Boehm (*Can Seqlocks Get Along with Programming Language Memory Models?*), Paul McKenney (*Is Parallel Programming Hard, And, If So, What Can You Do About It?* / `perfbook`).
  - Blogs: `preshing.com` (Jeff Preshing on memory ordering & lock-free), `1024cores.net` (Dmitry Vyukov on lock-free queues), `quuxplusone.github.io/blog` (Arthur O'Dwyer), `lemire.me` (Daniel Lemire on SIMD/parsing), `rigtorp.se` (Erik Rigtorp on SPSC/low-latency C++).

### Floating-Point & Numerical Computing
- **IEEE 754-2019** standard; `en.cppreference.com/w/cpp/numeric/math` (`std::fma`, `std::isfinite`, `std::numeric_limits`).
- **David Goldberg — *What Every Computer Scientist Should Know About Floating-Point Arithmetic*** (ACM Computing Surveys, 1991; updated web edition).
- **William Kahan** — *How Futile are Mindless Assessments of Roundoff in Floating-Point Computation?* and his lecture notes on summation.
- **Nick Higham — *Accuracy and Stability of Numerical Algorithms*** (2nd ed.) for error analysis, summation, and FMA.
- **Python docs** — `math.fsum` (exact summation) and `decimal` module; `math.sumprod` for accurate dot products.

### CPU Microarchitecture, Linux & Low-Latency Networking
- Denis Bakhvalov — *Performance Analysis and Tuning on Modern CPUs* & `easyperf.net`.
- Brendan Gregg — *Systems Performance* (2nd ed.) & `brendangregg.com`.
- Ulrich Drepper — *What Every Programmer Should Know About Memory*.
- Bryant & O'Hallaron — *Computer Systems: A Programmer's Perspective (CS:APP)*.
- Remzi & Andrea Arpaci-Dusseau — *Operating Systems: Three Easy Pieces (OSTEP)*.
- Linux kernel documentation (`docs.kernel.org`) and Michael Kerrisk's Linux man-pages (`man7.org`).
- Intel 64 and IA-32 Architectures Optimization Reference Manual & AMD Software Optimization Guides.
- Martin Thompson (*Mechanical Sympathy* / LMAX Disruptor / Aeron) & Gil Tene (*How NOT to Measure Latency* / HdrHistogram).

### High-Performance & Production Python
- Official Python documentation (`docs.python.org`) and PEPs (`peps.python.org` — especially PEP 659 adaptive specialization, PEP 703 free-threaded CPython, PEP 3118 buffer protocol).
- Luciano Ramalho — *Fluent Python* (2nd ed.).
- Micha Gorelick & Ian Ozsvald — *High Performance Python* (2nd ed.).
- Anthony Shaw — *CPython Internals*.
- Official library internals docs: `numpy.org/doc`, `docs.pola.rs`, `arrow.apache.org/docs`, `nanobind.readthedocs.io`, `cython.readthedocs.io`.

### Market Microstructure, Trading Systems & Quant Engineering
- Larry Harris — *Trading and Exchanges: Market Microstructure for Practitioners*.
- Martin D. Gould et al. — *Limit Order Books* (Quantitative Finance survey).
- Álvaro Cartea, Sebastian Jaimungal, José Penalva — *Algorithmic and High-Frequency Trading*.
- Marcos López de Prado — *Advances in Financial Machine Learning* (specifically backtest overfitting, triple-barrier/event sampling, and data-leakage pitfalls).
- Official Exchange Specifications: NASDAQ TotalView-ITCH 5.0, NASDAQ OUCH 5.0, CME MDP 3.0 / Simple Binary Encoding (SBE), FIX Trading Community specs (`fixtrading.org`).
- Engineering Blogs: Jane Street Tech Blog (`blog.janestreet.com`), Hudson River Trading (`hudsonrivertrading.com/hrtbeat`), Citadel Securities / Optiver / Jump / IMC engineering posts.

### Databases, Time-Series & Quant Math
- Markus Winand — *SQL Performance Explained* / `use-the-index-luke.com`.
- Martin Kleppmann — *Designing Data-Intensive Applications (DDIA)*.
- Andy Pavlo / CMU 15-445 & 15-721 database systems course notes.
- Xinfeng Zhou — *A Practical Guide to Quantitative Finance Interviews* (Green Book).
- Frederick Mosteller — *Fifty Challenging Problems in Probability*.
- Joe Blitzstein & Jessica Hwang — *Introduction to Probability* (Harvard Stat 110).

---

## 3. Hard Blocklist — Sources to NEVER Rely On or Cite

When searching the web or recommending study material, **reject**:
- **GeeksforGeeks, W3Schools, Tutorialspoint, JavaTpoint, Programiz:** Frequently contain UB, raw `new`/`delete`, broken concurrency code, and stale C++98 idioms.
- **cplusplus.com:** Outdated pre-C++14 reference; always use `en.cppreference.com`.
- **Generic Medium / Dev.to / LinkedIn SEO posts** (*"10 C++ Tricks for HFT"*, *"How I Made $700k as a Quant Intern"*): High myth-to-signal ratio.
- **Unverified pre-2017 StackOverflow answers:** C++17 guaranteed copy elision, C++20 `std::bit_cast`/`concepts`, C++23 `std::expected`/`start_lifetime_as`, and Python 3.12+/3.13+ internals obsolete many old top-voted answers.
- **Hype "AI trading bot" / DeepLOB backtest blogs** lacking real microstructure or execution-systems rigor.

---

## 4. Common Web Myths to Actively Catch & Debunk Socratic-Style

If a learner states any of these, probe them until they see why it fails:
1. **`volatile` makes a variable thread-safe.** (False: `volatile` only prevents compiler elision of memory-mapped I/O; it provides zero atomicity and zero cross-thread ordering.)
2. **`std::map` or `std::list` is best for a limit order book because insert/erase is O(log N) / O(1).** (Misleading: per-node heap allocation + pointer chasing destroys L1/L2 cache locality; flat arrays/pools/intrusive lists beat `std::map` dramatically at real book depths.)
3. **`std::shared_ptr` is thread-safe.** (Half-truth: only the control-block refcount is atomic; concurrent reads/writes to the same `shared_ptr` instance or the pointee are data races—plus atomic refcount traffic causes cache-line bouncing.)
4. **A seqlock reader using plain `memcpy` is fine if you check the sequence counter afterward.** (UB under the C++ memory model: a data race on non-atomic objects is UB even if you discard the torn value; see Boehm's paper.)
5. **`double` is fine for financial prices.** (False for matching/accounting: `0.1 + 0.2 != 0.3` breaks price-level hashing/equality and accumulates drift; use scaled `int64_t` integer ticks. `double` is acceptable for signals, volatility, and statistics, never for money or price keys.)
6. **Pandas `.apply()` is vectorized.** (False: `.apply()` is a Python loop over rows/Series; true vectorization stays in C/Rust/SIMD loops via NumPy or Polars expressions.)
7. **Benchmarking with `std::chrono` around a loop in `-O2` proves a speedup.** (Dangerous: without `DoNotOptimize`/`ClobberMemory`, warmup, realistic data, core pinning, and `perf stat` counters, compilers fold away work or branch predictors lie.)
8. **`-ffast-math` is a free performance win.** (False for correctness-sensitive code: it implies `-ffinite-math-only` (NaN/Inf checks deleted), `-fno-signed-zeros`, and `-fassociative-math` (reassociates float ops, vectorizes reductions, destroys Kahan compensation), so results change and can differ across compilers/flags.)
