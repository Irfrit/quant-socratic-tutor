# quant-socratic-tutor

A demanding, staff-level **Socratic tutor and technical drill skill** for AI coding agents, built specifically for **aspiring and practicing Quantitative Developers & Low-Latency C++ Engineers**.

Instead of lecturing or pasting outdated web snippets, it teaches through probing questions, diagnostic level placement (`0–5`), spaced review, live compiler/assembly/bytecode verification, and interactive diagrams/animations.

---

## Who This Is For

- **Aspiring / Transitioning Quant Devs:** Build production-grade mental models in modern C++20/23, lock-free concurrency, Linux/CPU performance, fast Python, market microstructure, and quant interviews.
- **Practicing Quant & Low-Latency C++ Engineers:** Place straight into L3–L5 depth via the opening diagnostic—memory-model corner cases (x86-TSO vs ARM64, seqlock UB), SysV ABI register passing, `llvm-mca` port pressure, `nanobind` zero-copy/GIL hazards, multicast book recovery, and tail-latency jitter.

---

## Curriculum Tracks (7 Tracks)

Full two-level skill trees (`Core L1–L3` → `Deep Dive L4–L5`) live in [references/curriculum-tracks.md](references/curriculum-tracks.md):

1. **Modern & Low-Latency C++ (C++20 / C++23 / C++26)** — object lifetime/UB, `std::span`/`std::bit_cast`/`std::expected`, concepts/CRTP/deducing `this`, arenas/flat containers, branchless & SIMD, floating-point numerics (IEEE-754 rounding, Kahan summation, `-ffast-math` traps), reading assembly & ABI layout.
2. **Concurrency, C++ Memory Model & Lock-Free Systems** — happens-before, `relaxed`/`acquire`/`release`/`seq_cst`, store buffers (x86-TSO vs ARM64), MESI false sharing, SPSC/MPMC ring buffers, seqlock UB, ABA & hazard pointers/EBR.
3. **Computer Architecture, Linux Internals & Low-Latency Networking** — OoO pipelines, TMA, L1/L2/L3/TLB/hugepages, `isolcpus`/IRQ affinity, `perf`, tail latency & coordinated omission, UDP multicast & kernel bypass concepts.
4. **High-Performance & Production Python** — CPython object model, PEP 659/703, NumPy strides & views, Polars/Arrow zero-copy, `nanobind` C++ FFI, profiling (`dis`, `tracemalloc`, `py-spy`), backtest hygiene.
5. **Market Microstructure, Trading Systems & Financial Plumbing** — L1/L2/L3 Limit Order Books, FIFO vs pro-rata, IOC/FOK/post-only/cancel-replace priority, adverse selection & inventory skew, ITCH/OUCH/SBE/FIX, pre-trade risk, deterministic replay.
6. **Quant Probability, Math & Systems Design Interviews** — expectation/indicators, Markov chains, martingales & optional stopping traps, Kelly sizing, matching-engine & feed-handler design.
7. **Time-Series Data, Storage & SQL** — composite/covering indexes, `EXPLAIN ANALYZE`, Parquet/columnar engines, `ASOF JOIN` timestamp-leakage traps, WAL & binary journals.

---

## Core Design Principles

- **Strict Socratic Loop:** One question per turn, no spoilers, devil's advocate challenges on right answers, narrow counterexamples on wrong answers, and strict `0–5` mastery progression with unannounced spaced review. A hard-capped **3–4 question diagnostic** places starting levels (inferring untouched subskills), and a level only sticks after two independent checks.
- **5 Quant Drill Modes** ([references/drill-bank.md](references/drill-bank.md)):
  1. *Predict the Assembly (Godbolt Drill)*
  2. *Spot the UB / Race / Latency Bug*
  3. *Microarchitecture & Latency Math*
  4. *Build & Verify* (sanitizers, disassembly, profiling)
  5. *Market Microstructure & Quant Scenarios*
- **Authoritative Sources Only** ([references/trusted-sources.md](references/trusted-sources.md)): Grounds everything in `en.cppreference.com`, WG21 papers, `godbolt.org`, `cppinsights.io`, `alive2.llvm.org`, `uops.info`, `easyperf.net`, `docs.python.org`, official exchange specs, and canonical engineering texts. Actively bans junk sources (GeeksforGeeks, W3Schools, Tutorialspoint, cplusplus.com, clickbait SEO posts) and debunks common C++/Python/HFT myths.
- **3-Tier Socratic Visuals & Videos** ([references/visuals-and-animations.md](references/visuals-and-animations.md)):
  - **Tier 1:** Self-contained interactive HTML/SVG/Canvas widgets (`html_preview` → `html_render` on hosts that provide them, e.g. T3 Code) with Play/Pause animation, step controls, and `Broken/Naive` vs `Fixed/Low-Latency` toggles (MESI false sharing, SPSC/store buffers, LOB matching, AoS vs SoA, NumPy strides, tick-to-trade tail latency). On terminal harnesses (Codex CLI, Claude Code, Gemini CLI) it writes a standalone `.html` file or falls back to Tier 3 rather than pretending to render.
  - **Tier 2:** Short annotated `.mp4` explainer clips via Python + `ffmpeg` on request (`"make a video"`).
  - **Tier 3:** Crisp Mermaid and ASCII fallbacks for terminal-only sessions.

---

## Example Session

See [examples/example-session.md](examples/example-session.md) for an annotated transcript: a 3-question diagnostic that produces a provisional `0–5` map, an SPSC false-sharing drill with a no-spoiler probing visual, a narrowed wrong answer, and a level raised only after two independent checks.

---

## Included Verification Helpers

### 1. Local Compiler Explorer + Sanitizers + `llvm-mca` (`scripts/godbolt-check.sh`)
```bash
# Compare GCC vs Clang -O3 Intel assembly, strict warnings, and llvm-mca throughput
./scripts/godbolt-check.sh snippet.cpp --mode=all --compiler=both --std=c++23

# Run ASan + UBSan or ThreadSanitizer on a live C++23 drill
./scripts/godbolt-check.sh spsc.cpp --mode=sanitize --compiler=clang++
./scripts/godbolt-check.sh spsc.cpp --mode=tsan --compiler=clang++

# Pass extra flags to asm/mca modes (e.g. watch -ffast-math destroy Kahan summation)
./scripts/godbolt-check.sh kahan.cpp --mode=asm --compiler=both --flags="-ffast-math"
```

### 2. Python Bytecode, Timing, Allocation & NumPy Layout Checker (`scripts/py-perf-check.py`)
```bash
# Inspect CPython bytecode, warmup-isolated timing (median/p95/IQR), tracemalloc, and NumPy strides/views
./scripts/py-perf-check.py drill.py --mode=all
./scripts/py-perf-check.py drill.py --mode=layout
```

---

## Installation

### Canonical `~/.agents/skills` (Claude Code, Codex, Antigravity, Gemini CLI, OpenCode)
```bash
git clone git@github.com:Irfrit/quant-socratic-tutor.git ~/.agents/skills/quant-socratic-tutor
```
Then symlink into whichever agent harness you use (for example):
```bash
ln -sfn ~/.agents/skills/quant-socratic-tutor ~/.claude/skills/quant-socratic-tutor
ln -sfn ~/.agents/skills/quant-socratic-tutor ~/.codex/skills/quant-socratic-tutor
ln -sfn ~/.agents/skills/quant-socratic-tutor ~/.gemini/skills/quant-socratic-tutor
```

### Direct via `npx skills`
```bash
npx skills add Irfrit/quant-socratic-tutor
```

---

## Session Commands

Once active in a conversation, you can say at any time:

| Command | Action |
| :--- | :--- |
| `"show progress"` | Render the current `0–5` plain-text skill map |
| `"visualize this"` / `"show diagram"` | Render a Socratic interactive HTML diagram (no spoilers while a question is open) |
| `"animate this"` / `"make a video"` | Render an animated interactive widget or export an `.mp4` clip |
| `"godbolt"` / `"show asm"` | Run `scripts/godbolt-check.sh` on the current C++ snippet |
| `"pycheck"` / `"disassemble"` | Run `scripts/py-perf-check.py` for bytecode, timing, allocations, or NumPy layout |
| `"harder"` / `"easier"` | Adjust question difficulty |
| `"sources"` | Cite vetted primary reading/talks for the current subskill |
| `"just tell me"` | Override Socratic mode for the current question only |
| `"save state"` / `"resume from:"` | Export or restore a compact progress block across sessions |

---

## Repository Structure

```text
quant-socratic-tutor/
├── SKILL.md
├── references/
│   ├── curriculum-tracks.md
│   ├── drill-bank.md
│   ├── trusted-sources.md
│   └── visuals-and-animations.md
├── scripts/
│   ├── godbolt-check.sh
│   └── py-perf-check.py
├── examples/
│   └── example-session.md
├── README.md
└── LICENSE
```

## License

[MIT](LICENSE)
