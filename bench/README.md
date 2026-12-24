# Benchmarks for `justjavac/mermaid`

This directory is a standalone nested MoonBit module (`justjavac/mermaid-bench`)
so benchmark dependencies do not leak into the library's `moon.mod`.
`moon.work` lists `..` as a workspace member, so `justjavac/mermaid` always
resolves to the local parent checkout, while `moonbit-community/mermaid` and
`mizchi/moomaid` are installed from mooncakes into `bench/.mooncakes/`.

## Run

From this `bench/` directory (Windows, Linux and macOS):

```bash
moon update

# justjavac/mermaid vs moonbit-community/mermaid (all four backends)
moon run --target native --release .
moon run --target wasm-gc --release .
moon run --target wasm --release .
moon run --target js --release .

# three-way comparison including mizchi/moomaid (official targets: js + wasm)
moon run --target js --release moomaid
moon run --target wasm --release moomaid
```

Build the native executable once and rerun it without recompiling:

```bash
moon build --target native --release .
./_build/native/release/build/justjavac/mermaid-bench/mermaid-bench.exe
```

## Method

Shared code is in `harness/`; entry points are `main.mbt` (this package, all
four targets, `justjavac` vs `moonbit-community`) and `moomaid/main.mbt`
(`js+wasm`, all three engines).

Per case, each engine warms up for ~20 ms (max 100 renders), calibrates an
iteration count for a ~20 ms trial (`clamp(floor(20000 / t_cal), 1, 2000)`), and
runs 5 interleaved rounds (each engine runs one trial per round back-to-back).
Each process reports the fastest round per engine; for the published tables we
run 3 separate processes and take the median per case. On hybrid Intel CPUs
(P/E-cores) pinning the runtime process to P-cores (`ProcessorAffinity`) with
`High` priority reduces cross-core scheduling noise. Full methodology and
measured tables: [`../docs/BENCH.md`](../docs/BENCH.md).

## Output format

Data rows:

```text
engine|case|nodes|edges|source_bytes|iters|us_per_op|svg_bytes|checksum
```

If an engine fails to render a case (empty SVG), that row is marked `SKIP` in
the `iters` column.

Summary rows (after all cases):

- `#summary|engine|<engine>|geomean_us|<µs>` — geometric mean µs per render
  over cases the engine completed.
- `#summary|speedup|<first>_over_<other>|factor|<x>` — geometric mean of
  `t_other / t_first` over cases both completed; `<first>` is `<x>` times faster.

## CI runs

The `bench` job in `.github/workflows/ci.yml` runs `moon check` and the full
`--release` benchmarks (3 separate processes per configuration) on
`ubuntu-latest` and `windows-latest`, records runner/toolchain details into
`bench-results/environment.txt`, and uploads raw outputs as the
`bench-results-<os>` workflow artifacts. Numbers in `docs/BENCH.md` are
generated from those CI artifacts.

Full write-up and measured numbers: [`../docs/BENCH.md`](../docs/BENCH.md).
