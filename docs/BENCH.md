# Benchmarks

`justjavac/mermaid` compared with [`mizchi/moomaid`](https://github.com/mizchi/moomaid)
on the **native** and **wasm-gc** backends. Results for the legacy **wasm**
target are included in the appendix for completeness.

All numbers are end-to-end synchronous render time: parse Mermaid flowchart
text and produce a complete SVG string. No DOM, browser, canvas or file I/O is
involved.

## Environment

| Item | Value |
|---|---|
| CPU | 13th Gen Intel Core i7-13650HX (14 cores / 20 threads) |
| RAM | 23.7 GB |
| OS | Windows 11 (win32) |
| MoonBit | moon 0.1.20261215 (721347e), moonc v1.0.0-rc2+5c9cb3262 (2026-12-14) |
| `justjavac/mermaid` | 0.1.0 (this repository) |
| `mizchi/moomaid` | 0.4.1 |

> **Note on `mizchi/moomaid` targets.** Upstream 0.4.1 declares
> `supported_targets = "js+wasm"`, so the MoonBit build planner refuses to link
> it for `wasm-gc` or `native`. For those two columns we used a local copy of
> the same 0.4.1 source in which only the `supported_targets` declaration in
> `src/moon.pkg` was extended (`"js+wasm+wasm-gc+native"`); no source code was
> modified. `justjavac/mermaid` runs unmodified.

## Method

The harness lives in `moonbit-mermaid-bench/src/main.mbt` (outside this
repository, kept alongside it in the workspace).

1. Each engine renders the input once as warm-up.
2. A calibration call measures one render; the iteration count is
   `clamp(40000 µs / t_calibration, 1, 2000)`. This keeps every timed trial in
   the 10–40 ms range and caps the number of iterations for slow engines.
3. Three timed trials run; the **fastest** trial is reported as µs per render.
4. The rendered SVG length is accumulated across iterations (printed as
   `checksum`), so the compiler cannot eliminate the rendering work.
5. Every engine receives the exact same source string. `justjavac/mermaid`
   supports the same flowchart subset used by all cases.

Cases:

| Case | Shape | Nodes | Edges |
|---|---|---:|---:|
| `tree-20` | binary tree, labelled nodes | 20 | 19 |
| `tree-50` | binary tree, labelled nodes | 50 | 49 |
| `tree-100` | binary tree, labelled nodes | 100 | 99 |
| `tree-200` | binary tree, labelled nodes | 200 | 199 |
| `mesh-50+20lbl` | pseudo-random DAG, 20 edge labels | 50 | 69 |
| `mesh-100+50lbl` | pseudo-random DAG, 50 edge labels | 100 | 149 |
| `shapes-13` | every supported node shape and edge style | 13 | 14 |
| `realistic-17` | service architecture with 3 subgraphs and labels | 17 | 17 |

The `realistic-17` diagram uses `subgraph` blocks. `justjavac/mermaid`
recognises and renders subgraph clusters but does not let them constrain the
layered layout; `mizchi/moomaid` applies full compound-graph layout. This is a
functional difference, not a timing trick, and it contributes to the gap on
that case.

## Results — native

µs per render, lower is better.

| Case | justjavac/mermaid | mizchi/moomaid | vs moomaid |
|---|---:|---:|---:|
| `tree-20` | 40.5 | 322.4 | 8.0× |
| `tree-50` | 88.9 | 758.3 | 8.5× |
| `tree-100` | 176.2 | 1481.5 | 8.4× |
| `tree-200` | 331.9 | 3459.4 | 10.4× |
| `mesh-50+20lbl` | 209.7 | 1226.0 | 5.8× |
| `mesh-100+50lbl` | 646.2 | 3005.2 | 4.7× |
| `shapes-13` | 38.8 | 260.5 | 6.7× |
| `realistic-17` | 61.1 | 403.7 | 6.6× |
| **Geomean** | — | — | **7.2×** |

SVG output size (bytes):

| Case | justjavac/mermaid | mizchi/moomaid |
|---|---:|---:|
| `tree-20` | 11882 | 7293 |
| `tree-50` | 29161 | 17938 |
| `tree-100` | 58059 | 35614 |
| `tree-200` | 116805 | 71185 |
| `mesh-50+20lbl` | 45311 | 24465 |
| `mesh-100+50lbl` | 102425 | 52450 |
| `shapes-13` | 10763 | 6955 |
| `realistic-17` | 13950 | 8329 |

## Results — wasm-gc

µs per render, lower is better.

| Case | justjavac/mermaid | mizchi/moomaid | vs moomaid |
|---|---:|---:|---:|
| `tree-20` | 53.4 | 193.3 | 3.6× |
| `tree-50` | 98.2 | 375.4 | 3.8× |
| `tree-100` | 224.2 | 883.0 | 3.9× |
| `tree-200` | 498.3 | 2573.7 | 5.2× |
| `mesh-50+20lbl` | 244.9 | 748.5 | 3.1× |
| `mesh-100+50lbl` | 911.1 | 2099.6 | 2.3× |
| `shapes-13` | 43.2 | 115.0 | 2.7× |
| `realistic-17` | 78.4 | 179.1 | 2.3× |
| **Geomean** | — | — | **3.2×** |

SVG output bytes are identical to the native table because the output is a
pure function of the input.

## Analysis

**Versus `mizchi/moomaid` (native 4.7–10.4×, wasm-gc 2.3–5.2×).** `moomaid` is
already a lean native MoonBit renderer, so the margin is measured against a
strong baseline. Its per-render cost includes `crater-layout` /
`crater-core` box layout, `mizchi/css` style resolution and `mizchi/font` /
`mizchi/svg` output, plus a more general parser built on `mizchi/syntree`. The
gap is largest on deep trees and small shape-heavy diagrams, where
`justjavac/mermaid`'s Fenwick-tree crossing reduction, barycenter sweeps and PAV
coordinate relaxation run over flat `Int32Array`/`Float64Array` buffers with
CSR adjacency and no per-node objects. It is smallest on dense meshes with many
edge labels, where label measurement and chain routing dominate for both
engines. `moomaid` also produces smaller SVG on most cases (it emits compact
paths without extra `<g>` wrappers), so the win is purely CPU time, not output
size.

**Optimization notes.** Relative to the initial release, the current version is
about 2.5–3× faster on native and 1.2–1.7× faster on wasm-gc. The main changes
were: (1) formatting coordinates digit-by-digit directly into the SVG
`StringBuilder` instead of building temporary strings (the SVG writer is the
largest stage at roughly 40–50% of render time), (2) interning node ids from
source ranges without allocating for repeated references and reusing parse-term
arrays, (3) skipping redundant label copies for single-line labels and removing
unused per-line width arrays, and (4) reusing scratch buffers for crossing
counting and barycenter reordering in the layered layout.

**Backend observations.** On `native` (C backend) `justjavac/mermaid` is faster
than on `wasm-gc` in every case, while `moomaid` is faster on `wasm-gc`. These
differences are codegen/runtime artifacts, not algorithmic ones.

## Caveats

- Single machine, single process, single run per case; the fastest of three
  trials is reported. Expect ±10–15% run-to-run variance.
- The benchmark measures rendering throughput only. It does not measure
  correctness on the full Mermaid grammar, feature coverage (sequence, class,
  state, ER, gantt, etc.), or browser-side rendering quality. `justjavac/mermaid`
  intentionally implements the flowchart subset only.
- `mizchi/moomaid`'s `wasm-gc` and `native` numbers rely on the
  `supported_targets` extension described above; on unsupported targets its
  official build is unavailable.

## Appendix — legacy `wasm` target

µs per render:

| Case | justjavac/mermaid | mizchi/moomaid | vs moomaid |
|---|---:|---:|---:|
| `tree-20` | 78.1 | 463.5 | 5.9× |
| `tree-50` | 127.1 | 1177.8 | 9.3× |
| `tree-100` | 270.6 | 2053.1 | 7.6× |
| `tree-200` | 496.8 | 4590.5 | 9.2× |
| `mesh-50+20lbl` | 299.1 | 1370.8 | 4.6× |
| `mesh-100+50lbl` | 936.3 | 4160.4 | 4.4× |
| `shapes-13` | 55.6 | 336.7 | 6.1× |
| `realistic-17` | 96.4 | 450.9 | 4.7× |
| **Geomean** | — | — | **6.2×** |

## Reproducing

```bash
# from the workspace root (D:/Code/moonbit)
cd moonbit-mermaid-bench
moon build --target native --release
./_build/native/release/build/justjavac/mermaid-bench/mermaid-bench.exe
moon run --target wasm-gc --release src
moon run --target wasm --release src
```

The bench module lives outside this repository in a local `moon.work`
workspace that links `../moonbit-mermaid` and `../_ref/moomaid-gc` (the local
`mizchi/moomaid` 0.4.1 copy with the `supported_targets` extension). Output
rows have the form:

```
engine|case|nodes|edges|source_bytes|iters|us_per_op|svg_bytes|checksum
```
