# Mermaid for MoonBit

[![ci](https://github.com/justjavac/moonbit-mermaid/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/justjavac/moonbit-mermaid/actions/workflows/ci.yml)
[![coverage](https://img.shields.io/codecov/c/github/justjavac/moonbit-mermaid/main?label=coverage)](https://codecov.io/gh/justjavac/moonbit-mermaid)

A fast, zero-dependency Mermaid **flowchart** renderer written in pure MoonBit.
It parses diagram text and renders an SVG string synchronously on `wasm`,
`wasm-gc`, `js` and `native`, without a DOM, canvas, JavaScript runtime or any
third-party package.

The design follows the performance lessons of
[`obsidianmd/pele`](https://github.com/obsidianmd/pele): a hand-written
single-pass parser, flat-array data structures, a custom layered layout, a
built-in font metric table, and integer-based coordinate formatting. See
[docs/PELE_ANALYSIS.md](docs/PELE_ANALYSIS.md) for the full analysis and
[docs/BENCH.md](docs/BENCH.md) for benchmarks.

## Installation

```bash
moon add justjavac/mermaid
```

## Quick Start

```moonbit
fn main {
  let svg = @mermaid.render(
    #|flowchart TD
    #|  A[Start] --> B{Is it working?}
    #|  B -->|Yes| C[Ship it]
    #|  B -->|No| D[Fix it]
    #|  D --> A
  )
  println(svg)
}
```

A runnable version is in `src/examples/basic`:

```bash
moon run --target native --release src/examples/basic
moon run --target wasm --release src/examples/basic
moon run --target js --release src/examples/basic
```

## API

### `render`

```moonbit
pub fn render(text : String) -> String raise MermaidError
```

Parses `text` as a Mermaid flowchart and returns a complete `<svg ...>...</svg>`
document. Raises `MermaidError` for empty input, non-flowchart diagrams or
malformed syntax.

### `render_with`

```moonbit
pub fn render_with(text : String, options : RenderOptions) -> String raise MermaidError
```

Same as `render`, with layout options:

```moonbit
let svg = @mermaid.render_with(
  "flowchart LR\n A[Hello] --> B[World]",
  @mermaid.RenderOptions::new(font_size=20, padding=12, node_sep=48, rank_sep=56),
)
```

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `font_size` | `Int` | `16` | Label font size in SVG user units. |
| `padding` | `Int` | `8` | Blank margin around the drawing. |
| `node_sep` | `Int` | `40` | Minimum gap between nodes in the same rank. |
| `rank_sep` | `Int` | `48` | Gap between consecutive ranks. |
| `edge_sep` | `Int` | `16` | Reserved spacing hint, kept for API symmetry. |
| `bold` | `Bool` | `false` | Use bold advance widths and draw bold labels. |

### Errors

`MermaidError` has three constructors and a `message()` method:

```moonbit
pub suberror MermaidError {
  UnsupportedDiagram(String)
  ParseError(String)
  LimitExceeded(String)
}
```

To capture errors without raising:

```moonbit
let result : Result[String, @mermaid.MermaidError] = Ok(@mermaid.render(src)) catch {
  e => Err(e)
}
```

## Supported Syntax

### Header and direction

```mermaid
flowchart TD
graph LR
flowchart RL
graph BT
```

`TD` and `TB` are equivalent; `LR` flows left to right, `RL` right to left and
`BT` bottom to top.

### Nodes and shapes

| Syntax | Shape |
| --- | --- |
| `A[text]` | rectangle |
| `A(text)` | rounded rectangle |
| `A([text])` | stadium / pill |
| `A[[text]]` | subroutine |
| `A[(text)]` | cylinder / database |
| `A((text))` | circle |
| `A(((text)))` | double circle |
| `A{text}` | diamond / decision |
| `A{{text}}` | hexagon |
| `A>text]` | flag |
| `A[/text/]` | parallelogram, leaning right |
| `A[\text\]` | parallelogram, leaning left |
| `A[/text\]` | trapezoid |
| `A[\text/]` | inverted trapezoid |

Labels may be wrapped in double quotes (`A["a [bracket] label"]`), may contain
`<br>` / `<br/>` / `<br />` for line breaks, and decode common HTML entities
(`&amp;`, `&lt;`, `&gt;`, `&quot;`, `&#39;`, `&nbsp;`, numeric entities).
Output text and attribute values are XML-escaped.

A bare id (`A`) creates a rectangular node whose label is the id itself.
Re-declaring a node with a label updates its shape and label.

### Edges

| Syntax | Meaning |
| --- | --- |
| `A --> B` | arrow |
| `A --- B` | open line |
| `A -.-> B` | dotted arrow |
| `A -.- B` | dotted line |
| `A ==> B` | thick arrow |
| `A === B` | thick line |
| `A ~~~ B` | invisible link (layout only) |
| `A --o B`, `A --x B` | circle / cross end marker |
| `A <--> B` | arrow at both ends |
| `A -- text --> B` | inline label |
| `A -. text .-> B` | inline label on dotted link |
| `A == text ==> B` | inline label on thick link |
| `A -->\|text\| B` | pipe label |
| `A --> B --> C` | chain |
| `A & B --> C & D` | cross product of groups |
| `A --> A` | self loop |

Extra dashes/equals increase edge length up to 5 ranks (e.g. `A ---> B`).

### Subgraphs, comments and skipped statements

```mermaid
flowchart TD
  subgraph client [Client]
    U[User] --> UI[Web UI]
  end
  subgraph edge
    CDN[CDN Cache] --> GW[API Gateway]
  end
  UI --> CDN
```

Subgraphs are rendered as rounded cluster boxes behind their member nodes with a
title at the top-left. Nested subgraphs expand the parent box. They currently
do **not** constrain the layered layout (nodes are ordered by edges only).

Lines starting with `%%` are comments; `%%{ ... }%%` directives are skipped.
`classDef`, `class`, `style`, `linkStyle`, `click`, `accTitle`, `accDescr` and
`direction` lines are parsed and ignored so Mermaid sources with styling can
still be rendered.

## Theming

The root `<svg>` sets CSS custom properties. Override the `--mermaid-*`
variables on the `<svg>` or any ancestor to retheme without re-rendering:

| Variable | Default | Used for |
| --- | --- | --- |
| `--mermaid-bg` | `#ffffff` | Background |
| `--mermaid-fg` | `#333333` | Text |
| `--mermaid-line` | `#333333` | Edges and arrowheads |
| `--mermaid-node-fill` | `#ECECFF` | Node fill |
| `--mermaid-node-border` | `#9370DB` | Node outline |
| `--mermaid-label-bg` | `#e8e8e8` | Edge label background |
| `--mermaid-cluster-fill` | `#ffffde` | Subgraph fill |
| `--mermaid-cluster-border` | `#aaaa33` | Subgraph outline |
| `--mermaid-font` | Trebuchet MS stack | Font family |

## Design and Performance

The implementation mirrors Pele's data-oriented pipeline:

- **Parsing (`src/parse.mbt`)**: one pass over UTF-16 code units with character
  code checks, no regular expressions. Node ids are interned in an
  open-addressed table backed by parallel arrays, comparing source ranges
  directly so repeated references do not allocate; parse-term buffers are
  reused between statements. Tokens and models are stored in flat arrays; edge
  count is capped at 5000.
- **Measurement (`src/measure.mbt`)**: built-in Arial advance table (95
  printable ASCII widths for regular and bold), wide/zero-width classes and
  `<br>` splitting that shares the original string for single-line labels.
  Deterministic across backends and no DOM required.
- **Layout (`src/layout.mbt`)**: custom Sugiyama-style layered layout:
  1. iterative DFS back-edge reversal for cycle removal;
  2. longest-path ranking via Kahn topological order;
  3. rank-to-rank edge segments with dummy nodes, middle-rank label nodes, and
     `step = 2` when labels or parallel edges need room;
  4. alternating barycenter sweeps with Fenwick-tree crossing counting, keeping
     the best order and stopping early at zero crossings;
  5. pooled-adjacent-violators compaction for x coordinates with 8 rounds of
     alternating relaxation;
  6. direction applied as a final coordinate mapping (`TD`/`BT`/`LR`/`RL`).
- **Rendering (`src/render.mbt`)**: SVG string assembly into one
  `StringBuilder`; coordinates are rounded to integer hundredths and written
  digit-by-digit directly into the builder without temporary strings;
  arrowheads are explicit paths (no `<defs>`/marker id collisions); labels have
  a single-line fast path; XML escaping only walks strings that need it.

All tests run on `wasm`, `wasm-gc`, `js` and `native`. See
`docs/PELE_ANALYSIS.md` for a detailed source-level analysis of Pele and a
mapping of which ideas were adopted.

### Benchmarks

End-to-end render time (parse + layout + SVG string), geometric mean speedup
across eight flowchart workloads from 13 to 200 nodes. Numbers are 3-process
medians measured on GitHub Actions CI ([run 51580272982](https://github.com/justjavac/moonbit-mermaid/actions/runs/51580272982))
on `ubuntu-latest` and `windows-latest`. Each cell shows `Ubuntu / Windows`
(× faster):

| Backend | vs `moonbit-community/mermaid` 0.2.3 | vs `mizchi/moomaid` 0.4.1 |
| --- | ---: | ---: |
| native | 153.4× / 236.9× | — (upstream targets `js+wasm`) |
| wasm-gc | 127.0× / 143.1× | — (upstream targets `js+wasm`) |
| js | 155.2× / 178.4× | 3.3× / 3.7× |
| wasm | 190.4× / 196.7× | 6.6× / 6.4× |

The benchmark harness lives in [`bench/`](bench/README.md) inside this
repository as a separate nested module, so benchmark dependencies do not leak
into the library's `moon.mod`. CI runs the full `--release` benchmarks on both
OS runners and uploads raw results as `bench-results-<os>` artifacts.
`moonbit-community/mermaid` 0.2.3 installs directly from mooncakes on Windows
(0.2.2 failed because its zip contained a file named `*.err`). `mizchi/moomaid`
0.4.1 officially supports only `js` and `wasm` and is compared unmodified on
those two backends. Full per-case tables, runner environment details, output
sizes, methodology and reproduction commands are in
[docs/BENCH.md](docs/BENCH.md).

## Limitations

- Only `flowchart` / `graph` diagrams are supported. Other Mermaid diagram types
  (sequence, class, state, pie, ...) raise `UnsupportedDiagram`.
- Subgraphs do not participate in layout constraints; their boxes are computed
  from member node bounds and may overlap other nodes in dense graphs.
- Text measurement uses Arial metrics, not the browser's actual font, so node
  sizes are deterministic estimates.
- No support for icons, images, markdown strings, math, links, or per-node CSS
  classes; such styling statements are ignored.
- Maximum 5000 edges per diagram (`LimitExceeded`).

## Development

```bash
moon check --target wasm --deny-warn
moon check --target wasm-gc --deny-warn
moon check --target js --deny-warn
moon check --target native --deny-warn
moon test --target wasm
moon test --target wasm-gc
moon test --target js
moon test --target native
moon fmt --check
```

## License

MIT. The Arial advance table and parts of the layout design are inspired by
[`obsidianmd/pele`](https://github.com/obsidianmd/pele) (MIT).
