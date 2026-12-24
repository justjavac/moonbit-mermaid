# Benchmarks

`justjavac/mermaid` compared with [`moonbit-community/mermaid`](https://github.com/moonbit-community/mermaid.mbt)
on **native**, **wasm-gc**, **js** and **wasm**, and with
[`mizchi/moomaid`](https://github.com/mizchi/moomaid) on its officially
supported **js** and **wasm** targets.

All numbers in this document were measured **on GitHub Actions CI runners**,
not on a developer desktop. Source run: [ci #51580272982](https://github.com/justjavac/moonbit-mermaid/actions/runs/51580272982)
(`2026-12-24`), at commit [`ccb8aeb`](https://github.com/justjavac/moonbit-mermaid/commit/ccb8aeb70d4befae91a7e4f8ec30cbd823d430eb):

- `ubuntu-latest` job: [`bench (ubuntu-latest)`](https://github.com/justjavac/moonbit-mermaid/actions/runs/51580272982/job/159420357267),
  artifact `bench-results-ubuntu-latest`.
- `windows-latest` job: [`bench (windows-latest)`](https://github.com/justjavac/moonbit-mermaid/actions/runs/51580272982/job/159420357528),
  artifact `bench-results-windows-latest`.

Each artifact contains the raw stdout of every benchmark process (3 files per
configuration) plus `environment.txt` with the runner image, CPU, RAM,
toolchain and Node.js versions quoted below. On both jobs `stable` checks,
`bench` jobs and `coverage` on those runners passed; zero cases reported
`SKIP`.

All numbers are end-to-end synchronous render time: parse Mermaid flowchart
text and produce a complete SVG string. No DOM, browser, canvas or file I/O is
involved.

## Environment

Both `bench` jobs ran on GitHub-hosted x86-64 runners (4 vCPUs, no hybrid P/E
core topology) and ran all engines on a given OS inside the same runner
environment.

| Item | `ubuntu-latest` | `windows-latest` |
|---|---|---|
| Runner image (`image_os`) | `ubuntu26` (`20261214.36.1`) | `win25-vs2026` (`20261213.340.1`) |
| OS / kernel (`os_release`) | Linux `7.0.0-1024-azure` | Windows `10.0.26100` |
| Architecture | x86-64 (`x64`) | x86-64 (`x64`) |
| CPU model | `INTEL(R) XEON(R) PLATINUM 8573C` | `AMD EPYC 9V45 96-Core Processor` |
| Logical CPUs (`os.cpus().length`) | 4 | 4 |
| RAM | 15.6 GB | 16.0 GB |
| `moon` / `moonrun` | `0.1.20261218 (6ec65ea 2026-12-18)` | `0.1.20261218 (6ec65ea 2026-12-18)` |
| `moonc` | `v1.0.0-rc3+59b6157b9 (2026-12-22)` | `v1.0.0-rc3+59b6157b9 (2026-12-22)` |
| Node.js (for `js` runs) | `v24.24.0` | `v22.24.0` |
| `justjavac/mermaid` | `0.1.1` (local checkout `ccb8aeb` via workspace member `..`) | `0.1.1` (local checkout `ccb8aeb` via workspace member `..`) |
| `moonbit-community/mermaid` | `0.2.3` (from mooncakes, unmodified) | `0.2.3` (from mooncakes, unmodified) |
| `mizchi/moomaid` | `0.4.1` (from mooncakes, unmodified) | `0.4.1` (from mooncakes, unmodified) |

Note that `js` runs use the runner image's default `node` on `PATH`, which was
`v24.24.0` on the Ubuntu image and `v22.24.0` on the Windows image. Within each
OS table all three engines run on that same Node binary, so per-OS comparisons
are apples-to-apples; avoid reading cross-OS `js` differences as pure engine
differences.

> **Windows registry install of `moonbit-community/mermaid` (recovered in 0.2.3).**
> `moonbit-community/mermaid` 0.2.2 could not be installed from mooncakes on
> Windows because the published zip contained a root-level file literally named
> `*.err` (`*` is invalid in Win32/NTFS filenames; `0.2.2.zip` has 813 entries
> including `*.err`). `0.2.3` (published 2026-12-24) no longer contains it
> (`0.2.3.zip` has 810 entries, no Windows-invalid names). On the
> `windows-latest` CI runner (Windows 11-era kernel `10.0.26100`), mooncakes
> downloaded and extracted 0.2.3 directly into `bench/.mooncakes` and ran it
> unmodified on all four backends — no local checkout or source patches. We
> also verified the same on a Windows 11 desktop.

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

- `justjavac/mermaid` resolves to the local parent checkout, so the benchmark
  measures the exact commit CI checked out.
- Heavy benchmark dependencies (`moonbit-community/mermaid`, `mizchi/moomaid`,
  and their `async` / `yaml` / `elk` / `crater` trees) stay out of the
  library's `moon.mod`. Root `moon check`, `moon test`, `moon package` and
  `moon publish` do not pull them in.

CI workflow (`.github/workflows/ci.yml`, `bench` job, `shell: bash` on both
OSes):

1. `moon -C bench check --target ... --deny-warn` for all bench packages and
   targets (passes on both CI runners).
2. Record `moon version --all`, `node --version` and `node` `os` metadata into
   `bench-results/environment.txt`.
3. Build **all six** benchmark artifacts with `--release` **before** running
   any timing step, so compiler/linker load is finished before measurement.
4. Run each configuration **3 separate times sequentially**, invoking the
   runtime binary directly (not `moon run`, avoiding any wrapper overhead in
   process stdout):
   - native executable directly (`.../mermaid-bench.exe`),
   - `moonrun <file>.wasm --` for `wasm-gc` and `wasm`,
   - `node --enable-source-maps <file>.js` for `js`.
5. Upload `bench-results/` as the `bench-results-<os>` workflow artifact
   (`if: always()`).

Timing harness (`bench/harness/harness.mbt`), per case and per process:

1. Each engine warms up for ~20 ms of wall-clock time (at most 100 renders).
2. One calibration render measures `t_cal` (µs). Iteration count per trial is
   `iters = clamp(floor(20000 / t_cal), 1, 2000)` when `0 < t_cal < 5000` µs,
   otherwise `iters = 1`. This aims for ~20 ms trials while capping slow
   engines at 1 render per trial and tiny cases at 2000.
3. **5 interleaved rounds**: in each round every engine runs one trial of
   `iters` renders immediately one after another. Interleaving engines within
   a case means transient background CPU/memory spikes on shared CI hosts hit
   all engines similarly instead of penalising whichever engine ran first.
4. Within one process run, each engine's result for a case is its **fastest**
   round expressed as µs per render (`best_trial_us / iters`).
5. Tables report the **median of the 3 process results** per case. The
   `Geomean` µs row is the geometric mean of the 8 case medians; the `vs ...`
   ratio column and its `Geomean` row report geometric mean speedup
   (`t_other / t_justjavac`, so higher is better for `justjavac/mermaid`).
6. Rendered SVG lengths are accumulated into `checksum` so the compiler cannot
   eliminate the rendering work.

Entry points and which tables use them:

- `bench/main.mbt` (`justjavac/mermaid` vs `moonbit-community/mermaid`):
  `native`, `wasm-gc`. The **native** and **wasm-gc** tables come from
  `native_p*.txt` and `wasm_gc_p*.txt` produced by this entry point.
- `bench/moomaid/main.mbt` (`justjavac/mermaid`, `moonbit-community/mermaid`,
  `mizchi/moomaid`): `js` and `wasm` (`supported_targets = "js+wasm"`). The
  **js** and **wasm** tables come from `js_moomaid_p*.txt` and
  `wasm_moomaid_p*.txt` so all three columns on a given backend were measured
  in the same process run. CI also runs the 2-engine `js` and `wasm`
  configurations (`js_p*.txt`, `wasm_p*.txt`); their per-engine geomeans match
  the 3-way runs closely (e.g. `js` geomean for `justjavac/mermaid`: 244.4 µs
  2-engine vs 246.2 µs 3-way on Ubuntu, 211.7 µs vs 203.2 µs on Windows).

The `realistic-17` diagram uses `subgraph` blocks. `justjavac/mermaid`
recognises and renders subgraph clusters but does not let them constrain the
layered layout; `moonbit-community/mermaid` and `mizchi/moomaid` apply full
compound-graph layout. This is a functional difference, not a timing trick,
and it contributes to the gap on that case.

Cases (all share the exact same source string across engines and OSes):

| Case | Shape | Nodes | Edges | Source bytes |
|---|---|---:|---:|---:|
| `tree-20` | fan-out-3 tree, labelled nodes | 20 | 19 | 565 |
| `tree-50` | fan-out-3 tree, labelled nodes | 50 | 49 | 1503 |
| `tree-100` | fan-out-3 tree, labelled nodes | 100 | 99 | 3103 |
| `tree-200` | fan-out-3 tree, labelled nodes | 200 | 199 | 6503 |
| `mesh-50+20lbl` | pseudo-random DAG, 20 edge labels | 50 | 69 | 1123 |
| `mesh-100+50lbl` | pseudo-random DAG, 50 edge labels | 100 | 149 | 2534 |
| `shapes-13` | node shapes and edge styles | 13 | 14 | 296 |
| `realistic-17` | service architecture with 3 subgraphs and labels | 17 | 17 | 639 |

## Summary (geometric mean speedup of `justjavac/mermaid`)

Higher is better. All ratios are `× faster` than the named engine on that
backend.

| Backend | vs `moonbit-community/mermaid` 0.2.3 (Ubuntu / Windows) | vs `mizchi/moomaid` 0.4.1 (Ubuntu / Windows) |
|---|---:|---:|
| native | **153.4× / 236.9×** | — (`js+wasm` only) |
| wasm-gc | **127.0× / 143.1×** | — (`js+wasm` only) |
| js | **155.2× / 178.4×** | **3.3× / 3.7×** |
| wasm | **190.4× / 196.7×** | **6.6× / 6.4×** |

## Results — ubuntu-latest (Linux x64)

### native

µs per render (median of 3 process runs), lower is better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | vs community |
|---|---:|---:|---:|
| `tree-20` | 29.1 | 5734.6 | 196.9× |
| `tree-50` | 70.1 | 11152.6 | 159.2× |
| `tree-100` | 134.0 | 21443.5 | 160.0× |
| `tree-200` | 272.3 | 45037.6 | 165.4× |
| `mesh-50+20lbl` | 168.9 | 19864.5 | 117.6× |
| `mesh-100+50lbl` | 555.5 | 43889.4 | 79.0× |
| `shapes-13` | 33.1 | 7376.6 | 223.0× |
| `realistic-17` | 48.1 | 8587.7 | 178.6× |
| **Geomean** | **101.3** | **15545.9** | **153.4×** |

### wasm-gc

µs per render (median of 3 process runs), lower is better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | vs community |
|---|---:|---:|---:|
| `tree-20` | 49.6 | 11622.7 | 234.5× |
| `tree-50` | 99.6 | 16603.4 | 166.6× |
| `tree-100` | 248.4 | 30831.3 | 124.1× |
| `tree-200` | 598.3 | 57709.5 | 96.5× |
| `mesh-50+20lbl` | 264.8 | 25012.2 | 94.4× |
| `mesh-100+50lbl` | 956.3 | 53412.3 | 55.9× |
| `shapes-13` | 51.1 | 10328.6 | 201.9× |
| `realistic-17` | 74.4 | 10112.0 | 135.8× |
| **Geomean** | **170.3** | **21629.8** | **127.0×** |

### js

µs per render (median of 3 process runs, three-way entry point), lower is
better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | `mizchi/moomaid` | vs community | vs moomaid |
|---|---:|---:|---:|---:|---:|
| `tree-20` | 73.3 | 19845.3 | 398.3 | 270.6× | 5.4× |
| `tree-50` | 151.5 | 29396.0 | 715.4 | 194.0× | 4.7× |
| `tree-100` | 292.7 | 49251.0 | 1461.2 | 168.2× | 5.0× |
| `tree-200` | 631.9 | 85548.4 | 3241.4 | 135.4× | 5.1× |
| `mesh-50+20lbl` | 482.7 | 45089.1 | 910.4 | 93.4× | 1.9× |
| `mesh-100+50lbl` | 1335.2 | 97440.7 | 2917.7 | 73.0× | 2.2× |
| `shapes-13` | 84.0 | 19781.1 | 188.9 | 235.6× | 2.2× |
| `realistic-17` | 121.5 | 21288.9 | 269.6 | 175.2× | 2.2× |
| **Geomean** | **246.2** | **38214.1** | **808.5** | **155.2×** | **3.3×** |

### wasm

µs per render (median of 3 process runs, three-way entry point), lower is
better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | `mizchi/moomaid` | vs community | vs moomaid |
|---|---:|---:|---:|---:|---:|
| `tree-20` | 56.0 | 15520.9 | 476.9 | 277.4× | 8.5× |
| `tree-50` | 131.0 | 28262.1 | 1050.2 | 215.7× | 8.0× |
| `tree-100` | 250.2 | 50616.3 | 2140.3 | 202.3× | 8.6× |
| `tree-200` | 502.4 | 93867.4 | 5085.6 | 186.8× | 10.1× |
| `mesh-50+20lbl` | 332.0 | 45642.8 | 1515.5 | 137.5× | 4.6× |
| `mesh-100+50lbl` | 998.3 | 98644.4 | 4067.0 | 98.8× | 4.1× |
| `shapes-13` | 61.8 | 16750.5 | 359.7 | 271.1× | 5.8× |
| `realistic-17` | 93.2 | 19339.9 | 510.1 | 207.6× | 5.5× |
| **Geomean** | **190.8** | **36337.6** | **1255.3** | **190.4×** | **6.6×** |

## Results — windows-latest (Windows x64)

### native

µs per render (median of 3 process runs), lower is better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | vs community |
|---|---:|---:|---:|
| `tree-20` | 28.1 | 7418.5 | 264.0× |
| `tree-50` | 63.4 | 15087.5 | 237.9× |
| `tree-100` | 119.7 | 29622.4 | 247.5× |
| `tree-200` | 238.1 | 58185.3 | 244.4× |
| `mesh-50+20lbl` | 138.0 | 27099.3 | 196.3× |
| `mesh-100+50lbl` | 380.4 | 62844.2 | 165.2× |
| `shapes-13` | 30.4 | 9926.2 | 326.1× |
| `realistic-17` | 44.7 | 11028.7 | 246.6× |
| **Geomean** | **88.1** | **20868.3** | **236.9×** |

### wasm-gc

µs per render (median of 3 process runs), lower is better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | vs community |
|---|---:|---:|---:|
| `tree-20` | 30.4 | 7950.4 | 261.7× |
| `tree-50` | 68.3 | 13091.6 | 191.8× |
| `tree-100` | 169.7 | 22312.4 | 131.5× |
| `tree-200` | 355.6 | 42269.9 | 118.9× |
| `mesh-50+20lbl` | 175.3 | 17985.5 | 102.6× |
| `mesh-100+50lbl` | 563.9 | 38439.2 | 68.2× |
| `shapes-13` | 34.3 | 7188.7 | 209.3× |
| `realistic-17` | 49.5 | 7596.8 | 153.4× |
| **Geomean** | **109.8** | **15707.9** | **143.1×** |

### js

µs per render (median of 3 process runs, three-way entry point), lower is
better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | `mizchi/moomaid` | vs community | vs moomaid |
|---|---:|---:|---:|---:|---:|
| `tree-20` | 156.0 | 21378.7 | 499.3 | 137.1× | 3.2× |
| `tree-50` | 111.1 | 28725.9 | 606.8 | 258.6× | 5.5× |
| `tree-100` | 209.7 | 45994.9 | 1115.6 | 219.3× | 5.3× |
| `tree-200` | 453.2 | 78798.6 | 2929.5 | 173.9× | 6.5× |
| `mesh-50+20lbl` | 336.9 | 45235.7 | 764.8 | 134.3× | 2.3× |
| `mesh-100+50lbl` | 988.7 | 80234.7 | 2549.3 | 81.2× | 2.6× |
| `shapes-13` | 63.6 | 17524.7 | 197.2 | 275.4× | 3.1× |
| `realistic-17` | 83.2 | 21064.0 | 286.2 | 253.3× | 3.4× |
| **Geomean** | **203.2** | **36250.6** | **758.0** | **178.4×** | **3.7×** |

### wasm

µs per render (median of 3 process runs, three-way entry point), lower is
better.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | `mizchi/moomaid` | vs community | vs moomaid |
|---|---:|---:|---:|---:|---:|
| `tree-20` | 66.1 | 11946.2 | 437.4 | 180.8× | 6.6× |
| `tree-50` | 88.6 | 20556.4 | 675.6 | 232.0× | 7.6× |
| `tree-100` | 173.0 | 37943.8 | 1438.2 | 219.3× | 8.3× |
| `tree-200` | 344.4 | 66284.3 | 3497.8 | 192.5× | 10.2× |
| `mesh-50+20lbl` | 208.4 | 32191.4 | 946.6 | 154.5× | 4.5× |
| `mesh-100+50lbl` | 564.1 | 69827.0 | 2740.2 | 123.8× | 4.9× |
| `shapes-13` | 40.3 | 11991.9 | 234.3 | 297.9× | 5.8× |
| `realistic-17` | 61.9 | 13736.6 | 324.5 | 221.8× | 5.2× |
| **Geomean** | **133.7** | **26297.1** | **857.8** | **196.7×** | **6.4×** |

## SVG output size

Bytes per rendered SVG (median of the last warm-up render size across the 3
processes). `justjavac/mermaid` and `mizchi/moomaid` byte counts are identical
on both runners; `moonbit-community/mermaid` `shapes-13` was `92848` on
`ubuntu-latest` and `92875` on `windows-latest` (values below are from
`ubuntu-latest`). Lower is smaller; size does not imply layout or visual
equivalence.

| Case | `justjavac/mermaid` | `moonbit-community/mermaid` | `mizchi/moomaid` |
|---|---:|---:|---:|
| `tree-20` | 11882 | 50072 | 7293 |
| `tree-50` | 29161 | 82759 | 17938 |
| `tree-100` | 58059 | 143730 | 35614 |
| `tree-200` | 116805 | 248069 | 71185 |
| `mesh-50+20lbl` | 45311 | 121931 | 24465 |
| `mesh-100+50lbl` | 102425 | 235746 | 52450 |
| `shapes-13` | 10763 | 92848 | 6955 |
| `realistic-17` | 13950 | 57365 | 8329 |

## Analysis

**Versus `moonbit-community/mermaid` 0.2.3 (geomean 127.0×–236.9× faster across
backends and runners).** `justjavac/mermaid` wins every individual case on every
backend on both CI hosts (per-case speedup ranges from **55.9×** on Ubuntu
`wasm-gc` `mesh-100+50lbl` to **326.1×** on Windows `native` `shapes-13`). The
community package is a full, browser-faithful Mermaid port covering dozens of
diagram types. A single render runs text preprocessing/entity shielding,
diagram-type detection, config and frontmatter merging
(`moonbit-community/yaml`), its layout pipeline (with `moonbit-community/elk`
in the dependency tree), a DOM element tree and CSS stylesheet compilation,
producing SVGs roughly 2.1–8.6× larger than `justjavac/mermaid`'s (mostly
`<style>` blocks, class attributes and verbose markup). `justjavac/mermaid` is
a zero-dependency flowchart-only renderer: a single-pass hand-written scanner,
flat-array layered layout, a built-in font metric table and an integer-based
minimal SVG writer account for most of the throughput gap.

The ratio against `moonbit-community/mermaid` varies between the two runners
most on `native` (153.4× on Ubuntu vs 236.9× on Windows), while `wasm-gc` is
closer (127.0× vs 143.1×). For `justjavac/mermaid` native geomean is already fast
and close on both hosts (101.3 µs vs 88.1 µs), whereas the community native
geomean is 15.5 ms on the Ubuntu Xeon host and 20.9 ms on the Windows EPYC host
(native C backend compiled for different OS toolchains and hosts, plus
single-render noise on `iters = 1` cases). The community ratio is also lowest
on dense meshes with many edge labels (`mesh-100+50lbl` 79.0× on Ubuntu native
and 68.2× on Windows wasm-gc) where per-render layout and edge-label work
dominate for both engines, and highest on small/shape-heavy cases (up to
326.1× on Windows `shapes-13`).

**Versus `mizchi/moomaid` 0.4.1 (geomean 3.3× / 3.7× on js, 6.6× / 6.4× on wasm).**
`moomaid` is a much leaner baseline than the community port. Its per-render
cost includes parsing via `mizchi/syntree`, `crater-layout` / `crater-core` box
layout, `mizchi/css` style resolution and `mizchi/font` / `mizchi/svg` output.
On `js` the gap is smallest on labelled/dense cases (`mesh-50+20lbl` 1.9× on
Ubuntu, 2.3× on Windows; `realistic-17` 2.2× on Ubuntu) and largest on trees
(up to 5.4× on Ubuntu `tree-20` and 6.5× on Windows `tree-200`). On legacy
`wasm` under `moonrun` the geomean advantage is larger (6.6× on Ubuntu, 6.4× on
Windows) because `moomaid` slows down more on `moonrun` than
`justjavac/mermaid` does. `moomaid` also emits smaller SVGs on every case
(~0.51–0.65× our byte count), so `justjavac/mermaid`'s win over `moomaid` is CPU
time, not output size.

**Backend observations.** `justjavac/mermaid` has the same backend ordering on
both runners: fastest on `native` (101.3 µs Ubuntu / 88.1 µs Windows geomean),
then `wasm-gc` (170.3 / 109.8 µs), legacy `wasm` (190.8 / 133.7 µs) and `js`
(246.2 / 203.2 µs). For `moonbit-community/mermaid` 0.2.3, `native` is faster
than `wasm-gc` on Ubuntu (15.5 ms vs 21.6 ms geomean) while `wasm-gc` is faster
on Windows (15.7 ms vs 20.9 ms). `mizchi/moomaid` is faster on `js`
(808.5 / 758.0 µs) than on legacy `wasm` run under `moonrun`
(1255.3 / 857.8 µs), consistent with upstream setting `preferred_target = "js"`.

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
- GitHub-hosted runners are **shared 4-vCPU VMs**. Even with 5 interleaved
  rounds and 3 separate processes per configuration, individual cases still
  see occasional spikes: taking each case's three process results, the
  largest single-case `(max - min) / min` spread across runs in this batch was
  **51.1%** on `ubuntu-latest` and **56.3%** on `windows-latest` (reporting the
  median filters those single-process spikes). Expect future CI runs on fresh
  hosts (possibly different CPU models behind the same `*-latest` label) to
  shift absolute numbers; compare ratios within the same run/host.
- `moonbit-community/mermaid` is calibrated to `iters = 1` on every case (one
  render takes ~5.7–99 ms across cases and backends), so its single-render
  numbers are inherently noisier than multi-iteration averages. On the Windows
  `js` run, `justjavac/mermaid`'s `tree-20` (the very first case of the first
  engine) also shows residual JIT warm-up variance (156.0 µs vs 111.1 µs on
  `tree-50`).
- On `shapes-13`, `moonbit-community/mermaid`'s rendered SVG byte count varies
  slightly between renders (~0.04%); the size column reports the median of the
  last warm-up render sizes across processes. Timing is unaffected.
- `realistic-17` has the subgraph layout semantic difference described in
  Method.

## Reproducing

### Download the exact CI raw results

```bash
# requires gh CLI, authenticated against the repo
gh run download 51580272982 --repo justjavac/moonbit-mermaid \
  --name bench-results-ubuntu-latest --dir ci-bench-ubuntu
gh run download 51580272982 --repo justjavac/moonbit-mermaid \
  --name bench-results-windows-latest --dir ci-bench-windows
```

New pushes to `main` or pull requests automatically run the `bench` job on both
OS runners and upload fresh `bench-results-<os>` artifacts on their own run
pages. Note that if `justjavac/mermaid`'s public API or performance changes,
`moon info` (`pkg.generated.mbti` diff check) in CI must stay in sync as usual.

### Run locally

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

To match CI's 3-process protocol locally, build all `--release` targets
first, then execute the runtime binaries directly 3 times per configuration:

```bash
moon build --target native --release .
# Direct executable (with the MoonBit version used here the file is named
# mermaid-bench.exe on both Windows and Linux):
./_build/native/release/build/justjavac/mermaid-bench/mermaid-bench.exe

# Other targets (examples):
moonrun ./_build/wasm-gc/release/build/justjavac/mermaid-bench/mermaid-bench.wasm --
moonrun ./_build/wasm/release/build/justjavac/mermaid-bench/mermaid-bench.wasm --
node --enable-source-maps ./_build/js/release/build/justjavac/mermaid-bench/mermaid-bench.js
```

On desktop CPUs with hybrid P-cores and E-cores, also pinning the process to
P-cores (`ProcessorAffinity`) helps reduce cross-core migration variance; CI
runners used here have homogeneous x86-64 vCPUs and no affinity pinning.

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
