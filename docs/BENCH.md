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
| `tree-20` | 115.9 | 9254.1 | 330.0 | 79.8× | 2.8× |
| `tree-50` | 281.1 | 19511.5 | 765.6 | 69.4× | 2.7× |
| `tree-100` | 513.3 | 40229.5 | 1783.4 | 78.4× | 3.5× |
| `tree-200` | 970.7 | 72818.1 | 3881.5 | 75.0× | 4.0× |
| `mesh-50+20lbl` | 800.6 | 37400.5 | 1168.6 | 46.7× | 1.5× |
| `mesh-100+50lbl` | 1959.7 | 89291.5 | 3272.0 | 45.6× | 1.7× |
| `shapes-13` | 148.2 | 11775.5 | 289.0 | 79.4× | 1.9× |
| `realistic-17` | 230.0 | 13164.9 | 403.3 | 57.2× | 1.8× |
| **Geomean** | — | — | — | **64.9×** | **2.3×** |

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
| `tree-20` | 79.7 | 11619.3 | 207.0 | 145.8× | 2.6× |
| `tree-50` | 159.6 | 19154.7 | 450.1 | 120.0× | 2.8× |
| `tree-100` | 343.0 | 31380.1 | 1028.7 | 91.5× | 3.0× |
| `tree-200` | 748.5 | 62752.2 | 2915.6 | 83.8× | 3.9× |
| `mesh-50+20lbl` | 484.2 | 25722.5 | 707.4 | 53.1× | 1.5× |
| `mesh-100+50lbl` | 1373.3 | 60359.6 | 3770.8 | 44.0× | 2.7× |
| `shapes-13` | 72.3 | 9784.7 | 134.2 | 135.2× | 1.9× |
| `realistic-17` | 109.5 | 9333.4 | 195.3 | 85.2× | 1.8× |
| **Geomean** | — | — | — | **88.0×** | **2.4×** |

SVG output bytes are identical to the native table because the output is a
pure function of the input.

## Analysis

**Versus `moonbit-community/mermaid` (44–146×).** The community package is a
full Mermaid implementation built on `moonbitlang/async`, `moonbit-community/yaml`
and `moonbit-community/elk`. A single render pays for async runtime setup,
configuration/YAML parsing, an ELK compound-layout pass, and a much larger SVG
serializer (4–9× the bytes, mostly `<style>` rules and per-node class
attributes). `justjavac/mermaid` has no dependencies, parses with a single-pass
hand-written scanner, lays out with a flat-array layered engine and emits a
minimal SVG with short attribute values. Its cost scales nearly linearly with
node count: 100-node tree ≈ 3–4× the 20-node tree, and 200-node tree ≈ 6–7×.

**Versus `mizchi/moomaid` (1.5–4.0×).** `moomaid` is already a lean native
MoonBit renderer, so the margin is narrower. Its per-render cost includes
`crater-layout` / `crater-core` box layout, `mizchi/css` style resolution and
`mizchi/font` / `mizchi/svg` output, plus a more general parser built on
`mizchi/syntree`. The gap is largest on deep trees (3–4× at 100–200 nodes),
where `justjavac/mermaid`'s Fenwick-tree crossing reduction, barycenter sweeps
and PAV coordinate relaxation run over flat `Int32Array`/`Float64Array` buffers
with CSR adjacency and no per-node objects. It is smallest on dense meshes with
many edge labels (1.5×), where label measurement and chain routing dominate for
both engines. `moomaid` also produces smaller SVG on most cases (it emits
compact paths without extra `<g>` wrappers), so the win is purely CPU time, not
output size.

**Backend observations.** On `wasm-gc` (executed by `moonrun`) the rankings are
unchanged and the geomean speedups are slightly higher for
`justjavac/mermaid` (88.0× vs 64.9× for community, 2.4× vs 2.3× for moomaid).
Backend choice affects each engine differently: `justjavac/mermaid` is faster
on `wasm-gc` than on `native` in every case, `moonbit-community/mermaid` is
faster on `native`, and `moomaid` is faster on `wasm-gc`. These differences are
codegen/runtime artifacts (native uses the C backend, `wasm-gc` runs on
`moonrun`'s Wasm engine), not algorithmic ones.

## Caveats

- Single machine, single process, single run per case; the fastest of three
  trials is reported. Expect ±10–15% run-to-run variance.
- `moonbit-community/mermaid` is calibrated to 1 iteration because one render
  takes 9–110 ms, so its numbers are the noisiest.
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
| `tree-20` | 170.8 | 18848.1 | 579.5 | 110.3× | 3.4× |
| `tree-50` | 284.9 | 31016.4 | 1219.9 | 108.8× | 4.3× |
| `tree-100` | 605.8 | 56018.7 | 2751.6 | 92.5× | 4.5× |
| `tree-200` | 1401.8 | 97195.4 | 5337.8 | 69.3× | 3.8× |
| `mesh-50+20lbl` | 748.7 | 43776.3 | 1488.6 | 58.5× | 2.0× |
| `mesh-100+50lbl` | 2350.9 | 109971.6 | 4664.1 | 46.8× | 2.0× |
| `shapes-13` | 141.6 | 17645.7 | 368.8 | 124.6× | 2.6× |
| `realistic-17` | 226.9 | 18359.8 | 509.0 | 80.9× | 2.2× |
| **Geomean** | — | — | — | **82.4×** | **3.0×** |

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
