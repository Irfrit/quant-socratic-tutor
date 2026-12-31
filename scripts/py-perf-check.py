#!/usr/bin/env python3
"""Local Python bytecode, microbenchmark, allocation, and NumPy layout verifier
for quant-socratic-tutor sessions.

Usage:
  py-perf-check.py <script.py> [--func=<name>] [--mode=dis|bench|mem|layout|all]
                               [--warmup=5] [--reps=25] [--iters=1000]

Conventions for <script.py>:
  - For `--mode=dis`: disassembles `--func` (or all top-level functions if omitted).
  - For `--mode=bench` / `--mode=mem`: calls zero-arg `--func` (or every top-level
    function named `bench_*`).
  - For `--mode=layout`: inspects any NumPy `ndarray` globals (or values returned
    by `--func` / `inspect_arrays()`).
"""

from __future__ import annotations

import argparse
import dis
import importlib.util
import inspect
import statistics
import sys
import time
import tracemalloc
from pathlib import Path
from typing import Any, Callable

sys.dont_write_bytecode = True


def load_module(path: Path) -> Any:
    spec = importlib.util.spec_from_file_location("quant_tutor_target", path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load module from {path}")
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod
    spec.loader.exec_module(mod)
    return mod


def select_functions(mod: Any, func_name: str | None, bench_only: bool) -> list[tuple[str, Callable[..., Any]]]:
    if func_name:
        fn = getattr(mod, func_name, None)
        if fn is None or not callable(fn):
            raise RuntimeError(f"Function '{func_name}' not found in module.")
        return [(func_name, fn)]

    funcs: list[tuple[str, Callable[..., Any]]] = []
    for name, obj in inspect.getmembers(mod, inspect.isfunction):
        if obj.__module__ != mod.__name__:
            continue
        if bench_only and not name.startswith("bench_"):
            continue
        funcs.append((name, obj))
    return funcs


def run_dis(mod: Any, func_name: str | None) -> None:
    funcs = select_functions(mod, func_name, bench_only=False)
    if not funcs:
        print("[SKIP] No top-level functions found to disassemble.")
        return
    for name, fn in funcs:
        print(f"=== BYTECODE DISASSEMBLY [Python {sys.version.split()[0]}] :: {name}() ===")
        dis.dis(fn)
        print()


def run_bench(mod: Any, func_name: str | None, warmup: int, reps: int, iters: int) -> None:
    funcs = select_functions(mod, func_name, bench_only=(func_name is None))
    if not funcs:
        print("[SKIP] No bench_* functions (or --func) found to benchmark.")
        return
    print(f"=== BENCHMARK [Python {sys.version.split()[0]}, warmup={warmup}, reps={reps}, iters={iters}] ===")
    print(f"{'Function':<28} {'Median (us/op)':>15} {'p95 (us/op)':>13} {'IQR (us/op)':>13}")
    print("-" * 73)
    for name, fn in funcs:
        for _ in range(warmup):
            fn()
        samples_us: list[float] = []
        for _ in range(reps):
            t0 = time.perf_counter_ns()
            for _ in range(iters):
                fn()
            t1 = time.perf_counter_ns()
            samples_us.append((t1 - t0) / (iters * 1000.0))
        samples_us.sort()
        med = statistics.median(samples_us)
        p95 = samples_us[min(len(samples_us) - 1, int(0.95 * len(samples_us)))]
        q1 = samples_us[len(samples_us) // 4]
        q3 = samples_us[(3 * len(samples_us)) // 4]
        iqr = q3 - q1
        print(f"{name:<28} {med:>15.3f} {p95:>13.3f} {iqr:>13.3f}")
    print()


def run_mem(mod: Any, func_name: str | None) -> None:
    funcs = select_functions(mod, func_name, bench_only=(func_name is None))
    if not funcs:
        print("[SKIP] No bench_* functions (or --func) found for tracemalloc.")
        return
    print("=== MEMORY & ALLOCATIONS (tracemalloc) ===")
    for name, fn in funcs:
        fn()  # warm one-time imports/caches
        tracemalloc.start()
        snap_before = tracemalloc.take_snapshot()
        result = fn()
        current, peak = tracemalloc.get_traced_memory()
        snap_after = tracemalloc.take_snapshot()
        tracemalloc.stop()
        diff = snap_after.compare_to(snap_before, "lineno")
        alloc_blocks = sum(max(0, stat.count_diff) for stat in diff)
        result_size = sys.getsizeof(result) if result is not None else 0
        print(
            f"{name:<28} peak={peak:>9,d} B | net={current:>9,d} B | "
            f"+blocks={alloc_blocks:<6d} | sizeof(ret)={result_size} B"
        )
    print()


def run_layout(mod: Any, func_name: str | None) -> None:
    try:
        import numpy as np  # type: ignore
    except ImportError:
        print("[SKIP] NumPy not installed in this Python environment.")
        return

    arrays: list[tuple[str, Any]] = []
    if func_name:
        fn = getattr(mod, func_name, None)
        if callable(fn):
            out = fn()
            if isinstance(out, np.ndarray):
                arrays.append((f"{func_name}()", out))
            elif isinstance(out, dict):
                arrays.extend((str(k), v) for k, v in out.items() if isinstance(v, np.ndarray))
    elif hasattr(mod, "inspect_arrays") and callable(mod.inspect_arrays):
        out = mod.inspect_arrays()
        if isinstance(out, dict):
            arrays.extend((str(k), v) for k, v in out.items() if isinstance(v, np.ndarray))

    for name, obj in vars(mod).items():
        if not name.startswith("_") and isinstance(obj, np.ndarray):
            arrays.append((name, obj))

    if not arrays:
        print("[SKIP] No NumPy arrays found (define module-level arrays or inspect_arrays()).")
        return

    print("=== NUMPY MEMORY LAYOUT & ZERO-COPY VIEW CHECK ===")
    for name, arr in arrays:
        is_view = arr.base is not None
        ptr = arr.__array_interface__["data"][0]
        print(
            f"{name:<20} shape={str(arr.shape):<16} dtype={str(arr.dtype):<10} "
            f"strides={str(arr.strides):<16} C={int(arr.flags.c_contiguous)} "
            f"F={int(arr.flags.f_contiguous)} view={is_view} ptr=0x{ptr:x}"
        )
    print()


def main() -> int:
    parser = argparse.ArgumentParser(description="Quant Socratic Tutor Python perf/bytecode verifier")
    parser.add_argument("script", type=Path, help="Path to Python snippet file")
    parser.add_argument("--func", default=None, help="Target function name")
    parser.add_argument(
        "--mode",
        choices=("dis", "bench", "mem", "layout", "all"),
        default="all",
        help="Verification mode",
    )
    parser.add_argument("--warmup", type=int, default=5)
    parser.add_argument("--reps", type=int, default=25)
    parser.add_argument("--iters", type=int, default=1000)
    args = parser.parse_args()

    if not args.script.is_file():
        print(f"Error: script not found: {args.script}", file=sys.stderr)
        return 1

    mod = load_module(args.script)

    if args.mode in ("dis", "all"):
        run_dis(mod, args.func)
    if args.mode in ("bench", "all"):
        run_bench(mod, args.func, args.warmup, args.reps, args.iters)
    if args.mode in ("mem", "all"):
        run_mem(mod, args.func)
    if args.mode in ("layout", "all"):
        run_layout(mod, args.func)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
