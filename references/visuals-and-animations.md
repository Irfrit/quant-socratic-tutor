# Interactive Diagrams, Graphics & Animated Videos

**Visual-first default:** Automatically render an interactive diagram,
animation, or chart whenever introducing or drilling a concept with spatial
state, structure, transitions, or quantitative comparisons—do not wait for the
learner to ask `"visualize this"` or fail twice. Never fall back to crude ASCII
box diagrams when `html_preview`/`html_render` is available (reserve plain text
for the skill map and terminal-only hosts). Only skip a visual on quick turns
continuing an already-rendered diagram or short verbal/diagnostic checks.

---

## 1. Tier 1 (Default): Interactive HTML & Live Animated Widgets

When `html_preview` and `html_render` are available (e.g., T3 Code), build a
self-contained inline HTML widget (`<style>` + `<script>`, zero external CDNs).

**Host capability check (check deferred tools first!):** `html_preview` and
`html_render` are **deferred MCP tools** on T3 Code—they will NOT appear in your
eager tool list until you call `tool_search("html_preview")`. Always probe
`tool_search` first when `tool_search` exists! Only if `tool_search` is absent
or reports no `html_preview` tool (e.g., Codex CLI, Claude Code, Gemini CLI, a
plain terminal), do NOT pretend to render a widget and do NOT dump raw HTML into
chat: write a self-contained `.html` file into the scratch/workspace directory
and give its path for the user to open in a browser, or drop straight to Tier 3
ASCII/Mermaid. Tier 2 `.mp4` export works anywhere `ffmpeg` is installed.

### Strict Host Layout & Theme Rules
- **Fluid width:** Designed cleanly for ~728px desktop and ~360px mobile.
- **Transparent outer page:** No outer page background, wrapper card, outer
  border, or giant banner title.
- **No `vh` or `height: 100%`** on `html`/`body`.
- **Native host CSS variables:** Use `--card`, `--border`, `--foreground`,
  `--muted-foreground`, `--primary`, `--success`, `--destructive`, `--warning`,
  `--info`, `--radius`, `--font-sans`, `--font-mono` so light and dark themes
  render natively.
- **Always validate first:** Call `html_preview` to check layout, verify zero
  console errors, and obtain `contentHeight`, then call `html_render`.

### Interactive Controls That Work Best for Quant Concepts
- **Mode Toggle** (Reveal/Contrast visuals only): e.g., `Unpadded (False Sharing)` vs `alignas(64)`, `AoS` vs `SoA`, `Relaxed (Race)` vs `Acquire-Release`, `FIFO` vs `Pro-Rata`.
- **Step Controls:** `Prev` / `Next` + numbered step pills (`1. Write`, `2. Store Buf`, `3. RFO`, `4. Observe`).
- **Play / Pause Animation Button:** Advances steps on a clean `setInterval` (e.g., 900–1200 ms) with smooth CSS transitions or `<svg>`/`<canvas>` motion so the widget behaves like an interactive mini-video right inside the chat. Always stop the interval on manual step click or at the last frame (with a `Replay` button).
- **Live Telemetry Badges:** Cache-line invalidations count, L1 misses, cycles, spread/midprice, queue position, refcount, or sequence number.
- **Bottom Callout Bar:** 1–2 crisp sentences explaining what changed on the active step (no spoilers when probing!).

### 7 High-Value Quant & C++ Visual Blueprints

1. **Pointers, References, `const` Placement & Stack/Static Lifetime Explorer:**
   - Stack frame boxes (`main` vs `foo`) + Static Data Segment box with live arrow connectors (`pp -> p -> v = 42`), toggleable parameter modes (`const int* p` copy vs `const int*& p` alias vs `const int* const& p` read-only alias vs `const int** pp`), and a lifetime stepper showing `local` dying on return (dangling UB) vs `static` surviving.
2. **Cache Line & False Sharing / MESI Animator:**
   - Render a 64-byte bar divided into 8-byte slots (`0x00..0x3F`) plus Core 0 L1d and Core 1 L1d cards with live MESI state pills (`M`, `E`, `S`, `I`).
   - Animate Core 0 writing `head` (`0x00`) → RFO invalidates Core 1's entire 64B line → Core 1 stalls updating `tail` (`0x08`). Toggle `alignas(64)` to split into two independent cache lines (`0x00..0x3F`, `0x40..0x7F`).
3. **SPSC Ring Buffer & Store-Buffer Reordering Stepper:**
   - Circular or linear slot strip (`buf[0..7]`) with `head` (consumer) and `tail` (producer) pointers, plus a `Core 0 Store Buffer` box showing buffered writes not yet visible to Core 1 until release/acquire synchronization.
4. **Limit Order Book (LOB) Price-Time Matching Simulator:**
   - Stacked Ask ladder (descending red/destructive depth bars) above Bid ladder (descending green/success depth bars), FIFO order pills (`#101: 200`, `#104: 500`) inside each price level, live `Best Bid / Best Ask / Spread / Mid` badges, and step buttons for incoming Limit, IOC, Market, and Cancel-Replace events.
5. **Struct Padding & AoS vs SoA / SIMD Lane Explorer:**
   - Byte-grid showing fields vs hatched padding bytes (`sizeof`, `alignof`, wasted %).
   - Toggle `AoS` vs `SoA` to highlight how a 4-wide AVX2 `float64` load pulls 4 useful prices in one 32B vector load vs striding across unrelated fields.
6. **Python / NumPy Strides & Zero-Copy View Explorer:**
   - Flat 1D backing buffer on the bottom + 2D logical grid on top; clicking a cell `(r, c)` highlights `offset = r * stride[0] + c * stride[1]` in the flat buffer, contrasting contiguous C-order scan vs strided transpose/column slice and `base is None` (copy) vs shared buffer (view).
7. **Tick-to-Trade Pipeline & Tail Latency Breakdown:**
   - Horizontal stage cards (`NIC -> Feed Parse -> LOB Update -> Signal -> Pre-Trade Risk -> Order Encode -> NIC`) with a toggle between `p50 (3.2 µs)` and `p99.99 (185 µs)` spotlighting the exact jitter source (page fault, IRQ, lock contention, or GC pause).

### Socratic No-Spoiler Rule
- **Probing visual (before the learner answers):** Render ONLY the setup, initial state, or broken/naive trace. Do NOT include the `Fixed` tab, optimal formula, or spoiler callout. End the turn with ONE question referencing the widget (e.g., *"Click Play or step to `t = 3` — why does Core 1's load stall even though it never touches `head`?"*).
- **Contrast / Reveal visual (after solving, after 2–3 failed tries, or on `"just tell me"`):** Render both tabs (`Broken / Naive` vs `Fixed / Low-Latency`) and immediately follow with a transfer question from a new angle.

---

## 2. Tier 2: Short Annotated Explainer Videos (MP4 / WebM)

Use Tier 2 when the user explicitly asks for a video (`"make a video"`, `"animate this as video"`, `"export clip"`) or wants a smooth continuous visualization (e.g., evolving LOB depth under toxic flow, cache-line ping-pong heatmap, latency histogram tail drift).

### Reliable Local Pipeline (Python + `ffmpeg`)
1. Write a small self-contained Python generator in the scratch/workspace directory (avoid polluting user project repos).
2. Render frames at `960x540` or `1280x720`, `30 fps`, duration `6–15 seconds` (`180–450` frames):
   - **Preferred (crisp anti-aliased graphics with zero global installs):** Run via `uv run --with pillow render.py` (or `uv run --with matplotlib,pillow render.py` for latency distributions / LOB heatmaps).
   - **Zero-dependency fallback:** Generate raw PPM/SVG frames from stdlib Python and pipe/encode directly via `ffmpeg`.
3. Encode for universal playback with `ffmpeg`:
   ```bash
   ffmpeg -y -framerate 30 -i /path/to/frames/frame_%04d.png \
     -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart \
     /path/to/output.mp4
   ```
4. Verify the output exists and has non-zero duration (`ffprobe` or `ls -lh`), then embed in the reply via Markdown `![caption](/abs/path/output.mp4)` (and link the file path).

### Video Design Standards
- **High-contrast dark engineering theme:** Slate canvas (`#0f172a`), card surfaces (`#1e293b`), crisp text (`#f8fafc`), muted labels (`#94a3b8`), cyan/blue accent (`#38bdf8`), green good (`#22c55e`), red hazard (`#ef4444`), amber warning (`#f59e0b`).
- **Readable typography:** Large monospace fonts for hex offsets, assembly, and prices; zero overlapping labels; top phase banner + bottom 1-line progress bar.
- **Socratic pacing:** When used as a probing clip, hold the final 1.5–2 seconds on a clean freeze-frame (`"What happens next?"` / `"Where is the race?"`) without revealing the fix.

---

## 3. Tier 3 (Fallback): Compact ASCII & Mermaid Diagrams

When `html_render` is unavailable (e.g., plain CLI terminal), use crisp, tight ASCII layouts or Mermaid flow/sequence diagrams — unless the user can open a generated `.html` file in a browser (see the host capability check above).

**Example — 64B Cache Line Layout (ASCII):**
```text
Cache Line 0 (bytes 0..63) — FALSE SHARING:
| head (8B) | tail (8B) | ... unused 48B ... |
  ^ Core 0 W  ^ Core 1 W   --> MESI RFO ping-pong every write
```

**Example — Minimal L2/L3 Order Book Ladder (ASCII):**
```text
ASK  100.03  [ 400 ]  (#205:150, #209:250)
ASK  100.02  [ 200 ]  (#201:200)            <- Best Ask
---  spread = 0.01 (1 tick)  ---
BID  100.01  [ 350 ]  (#198:100, #202:250)  <- Best Bid
BID  100.00  [ 600 ]  (#190:600)
```
