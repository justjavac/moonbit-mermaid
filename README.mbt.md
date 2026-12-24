# Mermaid

[![ci](https://github.com/justjavac/moonbit-mermaid/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/justjavac/moonbit-mermaid/actions/workflows/ci.yml)
[![coverage](https://img.shields.io/codecov/c/github/justjavac/moonbit-mermaid/main?label=coverage)](https://codecov.io/gh/justjavac/moonbit-mermaid)

Fast, dependency-free Mermaid flowchart renderer for MoonBit. Same output on
`wasm`, `wasm-gc`, `js` and `native`, with no DOM or JavaScript runtime
required.

```mbt check
///|
test {
  let svg = @mermaid.render("flowchart LR\n A[Hello] --> B[World]")
  assert_true(svg.has_prefix("<svg"))
  assert_true(svg.contains("Hello"))
  let svg2 = @mermaid.render_with(
    "graph TD\n A --> B",
    @mermaid.RenderOptions::new(font_size=20, padding=12),
  )
  assert_true(svg2.contains("class=\"edge\""))
}
```

## API

- `render(text)` — parse and render a flowchart to an SVG string; raises
  `MermaidError` on unsupported or malformed input.
- `render_with(text, options)` — same with `RenderOptions::new(font_size~,
  padding~, node_sep~, rank_sep~, edge_sep~, bold~)`.
- `MermaidError::message()` — readable error text.

## Features

- `flowchart` / `graph` with `TD`, `TB`, `LR`, `RL`, `BT`.
- Node shapes: rectangle, rounded, stadium, subroutine, cylinder, circle,
  double circle, diamond, hexagon, flag, parallelogram, trapezoids, text.
- Edges: normal, thick, dotted, invisible, open links, arrow/circle/cross
  markers at either end, pipe and inline labels, chains, `&` groups, self loops,
  parallel edges.
- Subgraphs rendered as cluster boxes, `<br>` line breaks, quoted labels and
  HTML entities, comments, directives and style statements skipped.
- CSS-variable theming on the root `<svg>`.

## Limitations

- Only flowchart/graph diagrams are supported; other Mermaid diagram types
  raise `UnsupportedDiagram`.
- Subgraphs are drawn as bounding boxes of their members and do not constrain
  the layered layout.
- Text widths are estimated from Arial advance tables, not browser fonts.
- Diagram is limited to 5000 edges.

## Documentation

- `README.md` — full guide, syntax, options and architecture notes.
- `docs/PELE_ANALYSIS.md` — analysis of why `obsidianmd/pele` is fast and how
  this package applies those ideas.
- `docs/BENCH.md` — benchmarks against `moonbit-community/mermaid` (all four
  backends) and `mizchi/moomaid` (`js`/`wasm`); harness lives in `bench/`.

## License

MIT.
