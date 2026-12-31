#!/usr/bin/env bash
# Local Compiler Explorer ("Godbolt") + Sanitizer + llvm-mca verification helper
# for quant-socratic-tutor sessions.
#
# Usage:
#   godbolt-check.sh <file.cpp> [options]
#
# Options:
#   --mode=asm|sanitize|tsan|mca|all   (default: asm)
#   --compiler=g++|clang++|both        (default: g++)
#   --std=c++20|c++23|c++26            (default: c++23)
#   --arch=<march>                     (optional, e.g. native, znver3, skylake)
#   --flags="<extra compiler flags>"   (optional; asm/mca modes, e.g. "-ffast-math")
#   --exceptions                       (keep exceptions & RTTI in asm mode)
#   --args="<runtime args>"            (arguments passed to binary in sanitize/tsan)

set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <file.cpp> [--mode=asm|sanitize|tsan|mca|all] [--compiler=g++|clang++|both] [--std=c++23] [--arch=native] [--flags=\"-ffast-math\"] [--exceptions]" >&2
  exit 1
fi

SRC="$1"
shift

if [ ! -f "$SRC" ]; then
  echo "Error: source file not found: $SRC" >&2
  exit 1
fi

MODE="asm"
COMPILER="g++"
STD="c++23"
ARCH=""
KEEP_EXCEPTIONS=0
RUN_ARGS=""
EXTRA_FLAGS=()

for arg in "$@"; do
  case "$arg" in
    --mode=*) MODE="${arg#*=}" ;;
    --compiler=*) COMPILER="${arg#*=}" ;;
    --std=*) STD="${arg#*=}" ;;
    --arch=*) ARCH="${arg#*=}" ;;
    --flags=*) read -r -a EXTRA_FLAGS <<< "${arg#*=}" ;;
    --exceptions) KEEP_EXCEPTIONS=1 ;;
    --args=*) RUN_ARGS="${arg#*=}" ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

TMPDIR="$(mktemp -d /tmp/quant_godbolt.XXXXXX)"
trap 'rm -rf "$TMPDIR"' EXIT

WARN_FLAGS=(-Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion -Wshadow -Wnon-virtual-dtor)
ARCH_FLAGS=()
if [ -n "$ARCH" ]; then
  ARCH_FLAGS+=("-march=$ARCH")
fi

HAS_MAIN=0
if grep -Eq '(^|[[:space:]])main[[:space:]]*\(' "$SRC"; then
  HAS_MAIN=1
fi

filter_asm() {
  local raw="$1"
  local out
  if command -v c++filt >/dev/null 2>&1; then
    out="$(c++filt < "$raw")"
  else
    out="$(cat "$raw")"
  fi
  printf '%s\n' "$out" | awk '
    /^[[:space:]]*\.(file|ident|section[[:space:]]+"?\.note|cfi_|loc|size|type|globl|p2align|prefalign|align|addrsig|intel_syntax)/ { next }
    /^[[:space:]]*#/ { next }
    /^[[:space:]]*$/ { if (blank++) next; print; next }
    { blank=0; print }
  '
}

run_asm() {
  local cc="$1"
  local asm_file="$TMPDIR/${cc}.s"
  local extra_flags=(-O3 -DNDEBUG -S -masm=intel -fno-asynchronous-unwind-tables)
  if [ "$KEEP_EXCEPTIONS" -eq 0 ]; then
    extra_flags+=(-fno-exceptions -fno-rtti)
  fi
  if [ "${#EXTRA_FLAGS[@]}" -gt 0 ]; then
    extra_flags+=("${EXTRA_FLAGS[@]}")
  fi
  local hdr="$cc -std=$STD ${extra_flags[*]}"
  if [ "${#ARCH_FLAGS[@]}" -gt 0 ]; then
    hdr+=" ${ARCH_FLAGS[*]}"
  fi
  echo "=== ASM [$hdr] ==="
  "$cc" "-std=$STD" "${WARN_FLAGS[@]}" "${extra_flags[@]}" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} "$SRC" -o "$asm_file"
  filter_asm "$asm_file"
}

run_sanitize() {
  local cc="$1"
  local bin="$TMPDIR/${cc}_asan"
  local flags=(-O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer)
  echo "=== SANITIZE (ASan + UBSan) [$cc -std=$STD] ==="
  if [ "$HAS_MAIN" -eq 1 ]; then
    "$cc" "-std=$STD" "${WARN_FLAGS[@]}" "${flags[@]}" "$SRC" -o "$bin" -pthread
    # shellcheck disable=SC2086
    "$bin" $RUN_ARGS
    echo "[OK] ASan + UBSan passed with zero errors."
  else
    "$cc" "-std=$STD" "${WARN_FLAGS[@]}" "${flags[@]}" -c "$SRC" -o "$bin.o"
    echo "[OK] Compiled cleanly under strict warnings (no main() found to execute)."
  fi
}

run_tsan() {
  local cc="$1"
  local bin="$TMPDIR/${cc}_tsan"
  local flags=(-O1 -g -fsanitize=thread -fno-omit-frame-pointer)
  echo "=== TSAN (ThreadSanitizer) [$cc -std=$STD] ==="
  if [ "$HAS_MAIN" -eq 1 ]; then
    "$cc" "-std=$STD" "${WARN_FLAGS[@]}" "${flags[@]}" "$SRC" -o "$bin" -pthread
    # shellcheck disable=SC2086
    "$bin" $RUN_ARGS
    echo "[OK] TSan passed with zero data races."
  else
    echo "[SKIP] No main() found; TSan requires an executable multi-threaded test."
  fi
}

run_mca() {
  local cc="$1"
  if ! command -v llvm-mca >/dev/null 2>&1; then
    echo "[SKIP] llvm-mca not found in PATH." >&2
    return 0
  fi
  local asm_file="$TMPDIR/${cc}_mca.s"
  local extra_flags=(-O3 -DNDEBUG -S -fno-asynchronous-unwind-tables -fno-exceptions -fno-rtti)
  if [ "${#EXTRA_FLAGS[@]}" -gt 0 ]; then
    extra_flags+=("${EXTRA_FLAGS[@]}")
  fi
  local hdr="$cc -std=$STD"
  if [ "${#ARCH_FLAGS[@]}" -gt 0 ]; then
    hdr+=" ${ARCH_FLAGS[*]}"
  fi
  if [ "${#EXTRA_FLAGS[@]}" -gt 0 ]; then
    hdr+=" ${EXTRA_FLAGS[*]}"
  fi
  echo "=== LLVM-MCA THROUGHPUT [$hdr] ==="
  "$cc" "-std=$STD" "${extra_flags[@]}" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} "$SRC" -o "$asm_file"
  llvm-mca -timeline=false "$asm_file" | head -n 45
}

COMPILERS=()
if [ "$COMPILER" = "both" ]; then
  COMPILERS=(g++ clang++)
else
  COMPILERS=("$COMPILER")
fi

for cc in "${COMPILERS[@]}"; do
  if ! command -v "$cc" >/dev/null 2>&1; then
    echo "Error: compiler not found: $cc" >&2
    exit 1
  fi
  case "$MODE" in
    asm) run_asm "$cc" ;;
    sanitize) run_sanitize "$cc" ;;
    tsan) run_tsan "$cc" ;;
    mca) run_mca "$cc" ;;
    all)
      run_sanitize "$cc"
      echo ""
      run_asm "$cc"
      echo ""
      run_mca "$cc"
      ;;
    *)
      echo "Unknown mode: $MODE (expected asm, sanitize, tsan, mca, or all)" >&2
      exit 1
      ;;
  esac
done
