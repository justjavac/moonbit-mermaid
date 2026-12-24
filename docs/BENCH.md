# Benchmarks

`justjavac/mermaid` compared with [`moonbit-community/mermaid`](https://github.com/moonbit-community/mermaid.mbt)
on **native**, **wasm-gc**, **js** and **wasm**, and with
[`mizchi/moomaid`](https://github.com/mizchi/moomaid) on its officially
supported **js** and **wasm** targets.

All numbers are end-to-end synchronous render time: parse Mermaid flowchart
text and produce a complete SVG string. No DOM, browser, canvas or file I/O is
involved.

## Environment

| Item | Value |
|---|---|
| CPU | 13th Gen Intel Core i7-13650HX (6 P-cores + 8 E-cores, 14 cores / 20 threads) |
| RAM | 23.7 GB |
| OS | Windows 11 (win32) |
| MoonBit | moon 0.1.20261221 (d34308b 2026-12-21), moonc v1.0.0-rc3+af7ca5108-nightly (2026-12-20), moonrun 0.1.20261221 |
| Node.js (`js` runs) | v26.13.1 |
| `justjavac/mermaid` | 0.1.0 (local checkout via workspace member `..`) |
| `moonbit-community/mermaid` | 0.2.3 (from mooncakes, unmodified) |
| `mizchi/moomaid` | 0.4.1 (from mooncakes, unmodified) |

> **Windows registry install of `moonbit-community/mermaid` (recovered in 0.2.3).**
> `moonbit-community/mermaid` 0.2.2 could not be installed from mooncakes on
> Windows because the published zip contained a root-level file literally named
> `*.err` (`*` is invalid in Win32/NTFS filenames; `0.2.2.zip` has 813 entries
> including `*.err`). `0.2.3` (published 2026-12-24) no longer contains it
> (`0.2.3.zip` has 810 entries, no Windows-invalid names). We verified on this
> Windows 11 machine that `moon add moonbit-community/mermaid` / mooncakes
> resolution downloads and extracts 0.2.3 cleanly, and that `@mermaid.render`
> builds and produces SVG on `native`, `wasm-gc`, `js` and `wasm` with no local
> checkout and no source patches.

> **Note on `mizchi/moomaid` targets.** Upstream 0.4.1 declares
> `supported_targets = "js+wasm"` in `src/moon.pkg`, so the MoonBit build
> planner refuses to link it for `native` or `wasm-gc` ("active dependency graph
> does not support this backend"). Here we use the **unmodified** registry
> package from mooncakes and run it only on `js` and `wasm` (its
> `preferred_target` is `js`). No `supported_targets` patching or vendored copy
> is needed.

## Method

The benchmark lives in [`bench/`](../bench) **inside this repository**.
`bench/` is its own nested MoonBit module (`justjavac/mermaid-bench`) with its
own `moon.mod` and a `moon.work` declaring `members = [".", ".."]`. That has two
benefits:

- `justjavac/mermaid` resolves to the local parent checkout (not registry
  0.1.0), so the benchmark measures the code in your working tree.
- Heavy benchmark dependencies (`moonbit-community/mermaid`, `mizchi/moomaid`,
  and their `async` / `yaml` / `elk` / `crater` trees) stay out of the
  library's `moon.mod`. Root `moon check`, `moon test`, `moon package` and
  `moon publish` ignore `bench/` entirely.

Entry points:

- `bench/main.mbt` (`justjavac/mermaid` vs `moonbit-community/mermaid`):
  `native`, `wasm-gc`, `js`, `wasm`. The **native** and **wasm-gc** tables below
  come from this entry point.
- `bench/moomaid/main.mbt` (`justjavac/mermaid`, `moonbit-community/mermaid`,
  `mizchi/moomaid`): `js` and `wasm` (`supported_targets = "js+wasm"`). The
  **js** and **wasm** tables below come from this three-way entry point so all
  three columns on a given backend are measured in the same process run.
- Both call the shared timing harness in `bench/harness/harness.mbt`.

Timing protocol per case:

1. Each engine warms up for ~20 ms of wall-clock time (at most 100 renders).
2. One calibration render measures `t_cal` (µs). Iteration count per trial is
   `iters = clamp(floor(20000 / t_cal), 1, 2000)` when `0 < t_cal < 5000` µs,
   otherwise `iters = 1`. This aims for ~20 ms trials while capping slow
   engines at 1 render per trial and tiny cases at 2000.
3. **5 interleaved rounds**: in each round every engine runs one trial of
   `iters` renders immediately one after another. Interleaving engines within
   a case means transient background CPU/memory spikes hit all engines
   similarly instead of penalising whichever engine ran first.
4. Within one process run, each engine's result for a case is its **fastest**
   round expressed as µs per render (`best_trial_us / iters`).
5. The whole benchmark is executed in **3 separate processes**, and the
   **median of the 3 process results** is reported in the tables below.
6. Rendered SVG lengths are accumulated into `checksum` so the compiler cannot
   eliminate the rendering work.

On this hybrid P/E-core Windows machine, published runs additionally set the
benchmark runtime process's `ProcessorAffinity` to `0xFFF` (logical CPUs 0–11,
the P-cores) and `PriorityClass` to `High` (not `RealTime`) via a small
PowerShell wrapper, to prevent Windows Thread Director from migrating a
single-threaded benchmark between P-cores and E-cores mid-run. Plain `moon run`
works everywhere; pinning mainly reduces variance on hybrid CPUs.

The `realistic-17` diagram uses `subgraph` blocks. `justjavac/mermaid`
recognises and renders subgraph clusters but does not let them constrain the
layered layout; `moonbit-community/mermaid` and `mizchi/moomaid` apply full
compound-graph layout. This is a functional difference, not a timing trick,
and it contributes to the gap on that case.

Cases (all share the exact same source string across engines):

| Case | Shape | Nodes | Edges |
|---|---|---:|---:|
| `tree-20` | fan-out-3 tree, labelled nodes | 20 | 19 |
| `tree-50` | fan-out-3 tree, labelled nodes | 50 | 49 |
| `tree-100` | fan-out-3 tree, labelled nodes | 100 | 99 |
| `tree-200` | fan-out-3 tree, labelled nodes | 200 | 199 |
| `mesh-50+20lbl` | pseudo-random DAG, 20 edge labels | 50 | 69 |
| `mesh-100+50lbl` | pseudo-random DAG, 50 edge labels | 100 | 149 |
| `shapes-13` | node shapes and edge styles | 13 | 14 |
| `realistic-17` | service architecture with 3 subgraphs and labels | 17 | 17 |

## Results — native

µs per render (median of 3 process runs), lower is better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | vs community |
|---|---:|---:|---:|
| `tree-20` | 51.4 | 11784.9 | 229.1× |
| `tree-50` | 116.4 | 23446.8 | 201.5× |
| `tree-100` | 218.3 | 44060.2 | 201.8× |
| `tree-200` | 441.7 | 83293.9 | 188.6× |
| `mesh-50+20lbl` | 243.2 | 40480.4 | 166.5× |
| `mesh-100+50lbl` | 737.2 | 95302.7 | 129.3× |
| `shapes-13` | 53.7 | 14848.7 | 276.3× |
| `realistic-17` | 74.5 | 17832.7 | 239.5× |
| **Geomean** | **159.3** | **31762.6** | **199.4×** |

## Results — wasm-gc

µs per render (median of 3 process runs), lower is better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | vs community |
|---|---:|---:|---:|
| `tree-20` | 51.1 | 10636.9 | 208.3× |
| `tree-50` | 107.1 | 18620.2 | 173.9× |
| `tree-100` | 278.2 | 30864.3 | 110.9× |
| `tree-200` | 573.9 | 57518.3 | 100.2× |
| `mesh-50+20lbl` | 280.1 | 25546.9 | 91.2× |
| `mesh-100+50lbl` | 936.2 | 52055.8 | 55.6× |
| `shapes-13` | 51.9 | 10499.3 | 202.5× |
| `realistic-17` | 74.0 | 10678.5 | 144.4× |
| **Geomean** | **175.0** | **21874.7** | **125.0×** |

## Results — js

µs per render (median of 3 process runs, three-way entry point), lower is
better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | `mizchi/moomaid` | vs community | vs moomaid |
|---|---:|---:|---:|---:|---:|
| `tree-20` | 76.2 | 23074.0 | 422.6 | 303.0× | 5.5× |
| `tree-50` | 148.0 | 32399.1 | 686.9 | 218.9× | 4.6× |
| `tree-100` | 288.5 | 47695.3 | 1558.7 | 165.3× | 5.4× |
| `tree-200` | 598.8 | 88059.4 | 3801.0 | 147.1× | 6.3× |
| `mesh-50+20lbl` | 464.9 | 49416.6 | 978.7 | 106.3× | 2.1× |
| `mesh-100+50lbl` | 1551.9 | 109053.1 | 3298.0 | 70.3× | 2.1× |
| `shapes-13` | 81.7 | 20744.5 | 178.8 | 254.0× | 2.2× |
| `realistic-17` | 120.1 | 22854.6 | 246.0 | 190.4× | 2.0× |
| **Geomean** | **246.8** | **41023.9** | **838.4** | **166.2×** | **3.4×** |

## Results — wasm

µs per render (median of 3 process runs, three-way entry point), lower is
better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | `mizchi/moomaid` | vs community | vs moomaid |
|---|---:|---:|---:|---:|---:|
| `tree-20` | 74.6 | 19208.0 | 556.9 | 257.3× | 7.5× |
| `tree-50` | 145.5 | 31414.6 | 1121.5 | 215.9× | 7.7× |
| `tree-100` | 258.2 | 54088.0 | 2291.8 | 209.5× | 8.9× |
| `tree-200` | 531.0 | 99599.2 | 5540.2 | 187.6× | 10.4× |
| `mesh-50+20lbl` | 337.8 | 47459.2 | 1637.8 | 140.5× | 4.8× |
| `mesh-100+50lbl` | 1010.3 | 103443.0 | 4885.6 | 102.4× | 4.8× |
| `shapes-13` | 63.6 | 17976.9 | 390.8 | 282.5× | 6.1× |
| `realistic-17` | 104.3 | 20439.2 | 553.1 | 196.0× | 5.3× |
| **Geomean** | **207.0** | **39447.7** | **1387.2** | **190.6×** | **6.7×** |

## SVG output size

Bytes per rendered SVG (median across process runs, measured on the last
warm-up render). Lower is smaller; size does not imply layout or visual
equivalence.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | `mizchi/moomaid` |
|---|---:|---:|---:|
| `tree-20` | 11882 | 50072 | 7293 |
| `tree-50` | 29161 | 82759 | 17938 |
| `tree-100` | 58059 | 143730 | 35614 |
| `tree-200` | 116805 | 248069 | 71185 |
| `mesh-50+20lbl` | 45311 | 121931 | 24465 |
| `mesh-100+50lbl` | 102425 | 235746 | 52450 |
| `shapes-13` | 10763 | 92883 | 6955 |
| `realistic-17` | 13950 | 57365 | 8329 |

## Analysis

**Versus `moonbit-community/mermaid` 0.2.3 (geomean 199.4× on native, 125.0× on
wasm-gc, 166.2× on js, 190.6× on wasm).** The community package is a full,
browser-faithful Mermaid port covering dozens of diagram types. A single render
runs text preprocessing/entity shielding, diagram-type detection, config and
frontmatter merging (`moonbit-community/yaml`), its own layout pipeline (with
`moonbit-community/elk` in the dependency tree), a DOM element tree and CSS
stylesheet compilation, producing SVGs roughly 2.3–8.6× larger than
`justjavac/mermaid`'s (mostly `<style>` blocks, class attributes and verbose
markup). `justjavac/mermaid` is a zero-dependency flowchart-only renderer: a
single-pass hand-written scanner, flat-array layered layout, a built-in font
metric table and an integer-based minimal SVG writer account for most of the
throughput gap.

**Versus `mizchi/moomaid` 0.4.1 (geomean 3.4× on js, 6.7× on wasm).** `moomaid`
is a much leaner baseline than the community port. Its per-render cost includes
parsing via `mizchi/syntree`, `crater-layout` / `crater-core` box layout,
`mizchi/css` style resolution and `mizchi/font` / `mizchi/svg` output. The gap
is smallest on dense meshes and small labelled cases (2.0–2.1× on `js` mesh and
`realistic-17`) where label measurement and layout dominate for both engines,
and largest on trees (up to 6.3× on `js` and 10.4× on `wasm` `tree-200`) where
`justjavac/mermaid`'s flat-array layout and scratch-buffer reuse avoid per-node
object overhead. `moomaid` also emits smaller SVGs on every case (~0.55–0.65×
our byte count), so `justjavac/mermaid`'s win over `moomaid` is CPU time, not
output size.

**Backend observations.** `justjavac/mermaid` is fastest on `native` (159.3 µs
geomean) and nearly as fast on `wasm-gc` (175.0 µs), with legacy `wasm`
(207.0 µs) and `js` (246.8 µs) slower in the three-way runs. For
`moonbit-community/mermaid` 0.2.3 the fastest backend measured here is
`wasm-gc` (21.9 ms geomean vs 31.8 ms on `native`). `mizchi/moomaid` is faster
on `js` (838 µs geomean) than on legacy `wasm` run under `moonrun` (1387 µs),
consistent with upstream setting `preferred_target = "js"`.

## Caveats

- The benchmark measures **rendering throughput on eight flowchart inputs
  only**. It does not measure full Mermaid grammar coverage, correctness,
  feature breadth (sequence, class, ER, state, gantt, etc.) or visual quality.
  `moonbit-community/mermaid` implements many diagram types and targets
  byte-for-byte Mermaid browser compatibility; `justjavac/mermaid`
  intentionally implements the flowchart subset only. Do not read the speedup
  ratio as a like-for-like feature comparison.
- `mizchi/moomaid` columns appear only on `js` and `wasm` because upstream
  0.4.1 restricts `supported_targets` to `"js+wasm"`. No patched local copy is
  used, so there are no official-target numbers for `moomaid` on `native` or
  `wasm-gc` in these tables.
- `moonbit-community/mermaid` is calibrated to `iters = 1` on every case (one
  render takes ~10–110 ms depending on case and backend), so its single-render
  numbers are noisier than `justjavac/mermaid`'s multi-iteration averages. The
  5 interleaved rounds and 3-process median reduce, but do not eliminate,
  run-to-run variance; expect ~10–20% variation across runs on a shared
  desktop.
- On `shapes-13`, `moonbit-community/mermaid`'s rendered SVG byte count varies
  slightly (~40 bytes, ~0.04%) between renders; the size column reports the
  median of the last warm-up render sizes across processes. Timing is
  unaffected.
- `realistic-17` has the subgraph layout semantic difference described in
  Method.

## Reproducing

All commands run from `bench/` inside this repository (works on Windows,
Linux and macOS):

```bash
cd bench
moon update

# justjavac/mermaid vs moonbit-community/mermaid (all four backends)
moon run --target native --release .
moon run --target wasm-gc --release .
moon run --target js --release .
moon run --target wasm --release .

# three-way comparison including mizchi/moomaid (official js + wasm targets)
moon run --target js --release moomaid
moon run --target wasm --release moomaid
```

For native you can also build once and execute the binary directly:

```bash
moon build --target native --release .
# Windows:
./_build/native/release/build/justjavac/mermaid-bench/mermaid-bench.exe
# Linux / macOS:
# ./_build/native/release/build/justjavac/mermaid-bench/mermaid-bench
```

Optional Windows PowerShell wrapper to pin a run to P-cores (`0xFFF` on
12-logical-CPU P-core topologies) with `High` priority, matching how the tables
above were measured:

```powershell
$p = Start-Process -FilePath ".\_build\native\release\build\justjavac\mermaid-bench\mermaid-bench.exe" -PassThru -RedirectStandardOutput "out.txt"
$p.ProcessorAffinity = [IntPtr]0xFFF
$p.PriorityClass = "High"
$p.WaitForExit()
```

Build warnings mentioning `Milky2018/moon_yazi` or `link.js.exports` during
three-way builds come from upstream `mizchi/moomaid` 0.4.1's package manifests
and dependencies, not from this benchmark code.

Output rows have the form:

```text
engine|case|nodes|edges|source_bytes|iters|us_per_op|svg_bytes|checksum
```

followed by `#summary|...` lines with per-engine geometric mean µs and
geomean speedup factors. See [`bench/README.md`](../bench/README.md) for the
summary row format.
