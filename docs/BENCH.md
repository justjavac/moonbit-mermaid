# Benchmarks

`justjavac/mermaid` compared with [`moonbit-community/mermaid`](https://github.com/moonbit-community/mermaid.mbt)
and [`mizchi/moomaid`](https://github.com/mizchi/moomaid) on the **native** and
**wasm-gc** backends. Results for the legacy **wasm** target are included in the
appendix for completeness.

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
| `moonbit-community/mermaid` | 0.2.2 |
| `mizchi/moomaid` | 0.4.1 |

> **Note on `mizchi/moomaid` targets.** Upstream 0.4.1 declares
> `supported_targets = "js+wasm"`, so the MoonBit build planner refuses to link
> it for `wasm-gc` or `native`. For those two columns we used a local copy of
> the same 0.4.1 source in which only the `supported_targets` declaration in
> `src/moon.pkg` was extended (`"js+wasm+wasm-gc+native"`); no source code was
> modified. `justjavac/mermaid` and `moonbit-community/mermaid` run unmodified.
>
> `moonbit-community/mermaid` 0.2.2 cannot be installed from the registry on
> Windows because the package contains a file literally named `*.err`, which is
> an invalid filename. It was checked out locally and consumed as a workspace
> member without source changes.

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
layered layout; the other two engines apply full compound-graph layout. This is
a functional difference, not a timing trick, and it contributes to the gap on
that case.

## Results — native

µs per render, lower is better.

| Case | justjavac/mermaid | moonbit-community | mizchi/moomaid | vs community | vs moomaid |
|---|---:|---:|---:|---:|---:|
| `tree-20` | 40.5 | 9208.5 | 322.4 | 227.5× | 8.0× |
| `tree-50` | 88.9 | 17670.1 | 758.3 | 198.7× | 8.5× |
| `tree-100` | 176.2 | 35673.2 | 1481.5 | 202.4× | 8.4× |
| `tree-200` | 331.9 | 70276.9 | 3459.4 | 211.7× | 10.4× |
| `mesh-50+20lbl` | 209.7 | 34916.7 | 1226.0 | 166.5× | 5.8× |
| `mesh-100+50lbl` | 646.2 | 85157.3 | 3005.2 | 131.8× | 4.7× |
| `shapes-13` | 38.8 | 11392.4 | 260.5 | 293.3× | 6.7× |
| `realistic-17` | 61.1 | 13034.9 | 403.7 | 213.2× | 6.6× |
| **Geomean** | — | — | — | **200.9×** | **7.2×** |

SVG output size (bytes):

| Case | justjavac/mermaid | moonbit-community | mizchi/moomaid |
|---|---:|---:|---:|
| `tree-20` | 11882 | 50072 | 7293 |
| `tree-50` | 29161 | 82759 | 17938 |
| `tree-100` | 58059 | 143730 | 35614 |
| `tree-200` | 116805 | 248069 | 71185 |
| `mesh-50+20lbl` | 45311 | 121931 | 24465 |
| `mesh-100+50lbl` | 102425 | 235746 | 52450 |
| `shapes-13` | 10763 | 92883 | 6955 |
| `realistic-17` | 13950 | 57365 | 8329 |

## Results — wasm-gc

µs per render, lower is better.

| Case | justjavac/mermaid | moonbit-community | mizchi/moomaid | vs community | vs moomaid |
|---|---:|---:|---:|---:|---:|
| `tree-20` | 53.4 | 10278.5 | 193.3 | 192.5× | 3.6× |
| `tree-50` | 98.2 | 15165.6 | 375.4 | 154.4× | 3.8× |
| `tree-100` | 224.2 | 26336.9 | 883.0 | 117.5× | 3.9× |
| `tree-200` | 498.3 | 46362.8 | 2573.7 | 93.0× | 5.2× |
| `mesh-50+20lbl` | 244.9 | 23545.0 | 748.5 | 96.2× | 3.1× |
| `mesh-100+50lbl` | 911.1 | 48054.5 | 2099.6 | 52.7× | 2.3× |
| `shapes-13` | 43.2 | 8744.3 | 115.0 | 202.3× | 2.7× |
| `realistic-17` | 78.4 | 8841.7 | 179.1 | 112.7× | 2.3× |
| **Geomean** | — | — | — | **118.0×** | **3.2×** |

SVG output bytes are identical to the native table because the output is a
pure function of the input.

## Analysis

**Versus `moonbit-community/mermaid` (native 132–293×, wasm-gc 53–202×).** The
community package is a full Mermaid implementation built on
`moonbitlang/async`, `moonbit-community/yaml` and `moonbit-community/elk`. A
single render pays for async runtime setup, configuration/YAML parsing, an ELK
compound-layout pass, and a much larger SVG serializer (4–9× the bytes, mostly
`<style>` rules and per-node class attributes). `justjavac/mermaid` has no
dependencies, parses with a single-pass hand-written scanner, lays out with a
flat-array layered engine and emits a minimal SVG with short attribute values.

**Versus `mizchi/moomaid` (native 4.7–10.4×, wasm-gc 2.3–5.2×).** `moomaid` is
already a lean native MoonBit renderer, so the margin is narrower than against
the community package. Its per-render cost includes `crater-layout` /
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
than on `wasm-gc` in every case; `moonbit-community/mermaid` is also faster on
`native`, while `moomaid` is faster on `wasm-gc`. These differences are
codegen/runtime artifacts, not algorithmic ones.

## Caveats

- Single machine, single process, single run per case; the fastest of three
  trials is reported. Expect ±10–15% run-to-run variance.
- `moonbit-community/mermaid` is calibrated to 1 iteration because one render
  takes 9–85 ms, so its numbers are the noisiest.
- The benchmark measures rendering throughput only. It does not measure
  correctness on the full Mermaid grammar, feature coverage (sequence, class,
  state, ER, gantt, etc.), or browser-side rendering quality. `justjavac/mermaid`
  intentionally implements the flowchart subset only.
- `mizchi/moomaid`'s `wasm-gc` and `native` numbers rely on the
  `supported_targets` extension described above; on unsupported targets its
  official build is unavailable.

## Appendix — legacy `wasm` target

µs per render:

| Case | justjavac/mermaid | moonbit-community | mizchi/moomaid | vs community | vs moomaid |
|---|---:|---:|---:|---:|---:|
| `tree-20` | 78.1 | 16250.9 | 463.5 | 208.1× | 5.9× |
| `tree-50` | 127.1 | 29145.5 | 1177.8 | 229.2× | 9.3× |
| `tree-100` | 270.6 | 44197.5 | 2053.1 | 163.3× | 7.6× |
| `tree-200` | 496.8 | 88083.0 | 4590.5 | 177.3× | 9.2× |
| `mesh-50+20lbl` | 299.1 | 40303.9 | 1370.8 | 134.8× | 4.6× |
| `mesh-100+50lbl` | 936.3 | 99108.3 | 4160.4 | 105.8× | 4.4× |
| `shapes-13` | 55.6 | 16019.9 | 336.7 | 288.2× | 6.1× |
| `realistic-17` | 96.4 | 19127.7 | 450.9 | 198.4× | 4.7× |
| **Geomean** | — | — | — | **180.5×** | **6.2×** |

## Reproducing

```bash
# from the workspace root (D:/Code/moonbit)
cd moonbit-mermaid-bench
moon build --target native --release
./_build/native/release/build/justjavac/mermaid-bench/mermaid-bench.exe
moon run --target wasm-gc --release src
moon run --target wasm --release src
```

The bench module uses a `moon.work` workspace whose members are
`../moonbit-mermaid`, `../_ref/mermaid-community`, `../_ref/moomaid-gc` and
itself. `../_ref/moomaid-gc` is the local `mizchi/moomaid` 0.4.1 copy with the
`supported_targets` extension. Output rows have the form:

```
engine|case|nodes|edges|source_bytes|iters|us_per_op|svg_bytes|checksum
```
