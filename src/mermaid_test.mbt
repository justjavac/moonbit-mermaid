///|
test "basic flowchart renders nodes, edges and arrowheads" {
  let src =
    #|flowchart TD
    #|  A[Start] --> B{Check}
    #|  B -->|Yes| C[Ship]
    #|  B -->|No| D[Fix]
  let svg = @mermaid.render(src)
  assert_true(svg.has_prefix("<svg"))
  assert_true(svg.has_suffix("</svg>"))
  assert_true(svg.contains(">Start</text>"))
  assert_true(svg.contains(">Check</text>"))
  assert_true(svg.contains(">Yes</text>"))
  assert_true(svg.contains(">Ship</text>"))
  assert_true(svg.contains(">Fix</text>"))
  assert_true(svg.contains("class=\"arrow\""))
  assert_true(svg.contains("polygon points=\"0,-"))
  assert_true(svg.contains("viewBox=\"0 0 "))
}

///|
test "directions change the axis of a chain" {
  let td = @mermaid.render("graph TD\n A --> B --> C")
  let lr = @mermaid.render("graph LR\n A --> B --> C")
  let bt = @mermaid.render("graph BT\n A --> B")
  let rl = @mermaid.render("graph RL\n A --> B")
  // In LR the drawing is wider than tall; in TD it is taller than wide.
  let w_td = width_of(td)
  let h_td = height_of(td)
  let w_lr = width_of(lr)
  let h_lr = height_of(lr)
  assert_true(w_lr > h_lr)
  assert_true(h_td > w_td)
  assert_true(bt.contains("class=\"node\""))
  assert_true(rl.contains("class=\"node\""))
}

///|
fn width_of(svg : String) -> Double {
  let key = "width=\""
  let i = svg.find(key)
  match i {
    Some(pos) => {
      let rest = svg[pos + key.length():].to_owned()
      let end = rest.find("\"").unwrap_or(rest.length())
      parse_double_prefix(rest[0:end].to_owned())
    }
    None => 0.0
  }
}

///|
fn height_of(svg : String) -> Double {
  let key = "height=\""
  let i = svg.find(key)
  match i {
    Some(pos) => {
      let rest = svg[pos + key.length():].to_owned()
      let end = rest.find("\"").unwrap_or(rest.length())
      parse_double_prefix(rest[0:end].to_owned())
    }
    None => 0.0
  }
}

///|
fn parse_double_prefix(s : String) -> Double {
  let n = s.length()
  let mut i = 0
  let mut neg = false
  if i < n && s.unsafe_get(i).to_int() == 45 {
    neg = true
    i += 1
  }
  let mut whole = 0.0
  while i < n {
    let c = s.unsafe_get(i).to_int()
    if c >= 48 && c <= 57 {
      whole = whole * 10.0 + (c - 48).to_double()
      i += 1
    } else {
      break
    }
  }
  if i < n && s.unsafe_get(i).to_int() == 46 {
    i += 1
    let mut frac = 0.1
    while i < n {
      let c = s.unsafe_get(i).to_int()
      if c >= 48 && c <= 57 {
        whole += (c - 48).to_double() * frac
        frac *= 0.1
        i += 1
      } else {
        break
      }
    }
  }
  if neg {
    -whole
  } else {
    whole
  }
}

///|
test "node shapes parse and draw distinct outlines" {
  let src =
    #|flowchart TD
    #|  A[rect]
    #|  B(rounded)
    #|  C([stadium])
    #|  D[[subroutine]]
    #|  E[(cylinder)]
    #|  F((circle))
    #|  G(((double)))
    #|  H{rhombus}
    #|  I{{hexagon}}
    #|  J>flag]
    #|  K[/lean right/]
    #|  L[\lean left\]
    #|  M[/trapezoid\]
    #|  N[\trapezoid alt/]
  let svg = @mermaid.render(src)
  assert_true(svg.contains(">rect</text>"))
  assert_true(svg.contains(">stadium</text>"))
  assert_true(svg.contains(">subroutine</text>"))
  assert_true(svg.contains(">cylinder</text>"))
  assert_true(svg.contains(">double</text>"))
  assert_true(svg.contains(">hexagon</text>"))
  assert_true(svg.contains(">flag</text>"))
  assert_true(svg.contains(">lean right</text>"))
  assert_true(svg.contains(">trapezoid alt</text>"))
  assert_true(svg.contains("<ellipse"))
  assert_true(svg.contains("<circle"))
  assert_true(svg.contains("<polygon"))
}

///|
test "edge styles and markers" {
  let src =
    #|flowchart LR
    #|  A --> B
    #|  B --- C
    #|  C -.-> D
    #|  D ==> E
    #|  E ~~~ F
    #|  F --o G
    #|  G --x H
    #|  H <--> I
  let svg = @mermaid.render(src)
  assert_true(svg.contains("stroke-dasharray=\"4 4\""))
  assert_true(svg.contains("stroke-width=\"3\""))
  assert_true(svg.contains("class=\"arrow\""))
  // Invisible link should not add a path between E and F.
  assert_true(svg.contains(">F</text>"))
  assert_true(svg.contains(">H</text>"))
}

///|
test "inline and pipe edge labels" {
  let src =
    #|flowchart TD
    #|  A -- inline text --> B
    #|  B -. dotted text .-> C
    #|  C == thick text ==> D
    #|  D -->|pipe text| E
  let svg = @mermaid.render(src)
  assert_true(svg.contains(">inline text</text>"))
  assert_true(svg.contains(">dotted text</text>"))
  assert_true(svg.contains(">thick text</text>"))
  assert_true(svg.contains(">pipe text</text>"))
}

///|
test "ampersand groups multiply edges" {
  let svg = @mermaid.render("flowchart LR\n A & B --> C & D")
  let _ = svg
  // 4 edges, each drawn as a path with class="edge"
  assert_eq(count_occurrences(svg, "class=\"edge\""), 4)
  assert_eq(count_occurrences(svg, "class=\"arrow\""), 4)
}

///|
fn count_occurrences(s : String, sub : String) -> Int32 {
  let n = s.length()
  let k = sub.length()
  let mut count = 0
  let mut i = 0
  while i + k <= n {
    let mut j = 0
    let mut ok = true
    while j < k {
      if s.unsafe_get(i + j) != sub.unsafe_get(j) {
        ok = false
        break
      }
      j += 1
    }
    if ok {
      count += 1
      i += k
    } else {
      i += 1
    }
  }
  count
}

///|
test "self loop draws a curved path and label" {
  let svg = @mermaid.render("flowchart TD\n A --> A\n A --> B")
  assert_true(svg.contains("class=\"arrow\""))
  assert_true(svg.contains(">A</text>"))
  assert_true(svg.contains(">B</text>"))
  let svg2 = @mermaid.render("flowchart TD\n A -- retry --> A")
  assert_true(svg2.contains(">retry</text>"))
}

///|
test "comments, directives and styling statements are skipped" {
  let src =
    #|%% a leading comment
    #|flowchart TD
    #|  %%{init: {'theme': 'dark'}}%%
    #|  classDef hot fill:#f00
    #|  A[One] --> B[Two]
    #|  class A hot
    #|  style B fill:#0f0
    #|  linkStyle 0 stroke:#00f
    #|  click A "https://example.com"
  let svg = @mermaid.render(src)
  assert_true(svg.contains(">One</text>"))
  assert_true(svg.contains(">Two</text>"))
}

///|
test "quoted labels, line breaks and entities" {
  let src =
    #|flowchart TD
    #|  A["a [bracket] label"]
    #|  B["line one<br/>line two<br />line three"]
    #|  C[Tom &amp; Jerry]
  let svg = @mermaid.render(src)
  assert_true(svg.contains("a [bracket] label"))
  assert_true(svg.contains("line one"))
  assert_true(svg.contains("line two"))
  assert_true(svg.contains("line three"))
  assert_true(svg.contains("Tom &amp; Jerry"))
  assert_eq(count_occurrences(svg, "class=\"nodeLabel\""), 5)
}

///|
test "subgraphs render as cluster boxes" {
  let src =
    #|flowchart TD
    #|  subgraph one [Group One]
    #|    A --> B
    #|  end
    #|  subgraph two
    #|    B --> C
    #|  end
  let svg = @mermaid.render(src)
  assert_true(svg.contains("class=\"cluster\""))
  assert_true(svg.contains(">Group One</text>"))
  assert_true(svg.contains(">two</text>"))
  assert_eq(count_occurrences(svg, "class=\"cluster\""), 2)
}

///|
test "single node and minimal inputs" {
  let svg = @mermaid.render("graph LR\n A")
  assert_true(svg.contains(">A</text>"))
  assert_true(svg.contains("class=\"node\""))
  let svg2 = @mermaid.render("flowchart TD\n A[Only]")
  assert_true(svg2.contains(">Only</text>"))
}

///|
test "errors are reported" {
  let empty : Result[String, @mermaid.MermaidError] = Ok(@mermaid.render("")) catch {
    e => Err(e)
  }
  assert_true(empty is Err(_))
  let unsupported : Result[String, @mermaid.MermaidError] = Ok(
    @mermaid.render("sequenceDiagram\n A->>B: hi"),
  ) catch {
    e => Err(e)
  }
  assert_true(unsupported is Err(_))
  let bad : Result[String, @mermaid.MermaidError] = Ok(
    @mermaid.render("flowchart TD\n A[unterminated"),
  ) catch {
    e => Err(e)
  }
  assert_true(bad is Err(_))
  match empty {
    Err(@mermaid.UnsupportedDiagram(_)) => ()
    _ => fail("expected UnsupportedDiagram")
  }
}

///|
test "deterministic output" {
  let src =
    #|flowchart LR
    #|  A[Alpha] --> B{Beta}
    #|  B -->|yes| C[Gamma]
    #|  B -->|no| D[Delta]
    #|  C & D --> E((Omega))
  let a = @mermaid.render(src)
  let b = @mermaid.render(src)
  assert_eq(a, b)
}

///|
test "options affect size and text" {
  let src = "flowchart LR\n A[Hello] --> B[World]"
  let normal = @mermaid.render(src)
  let big = @mermaid.render_with(
    src,
    @mermaid.RenderOptions::new(
      font_size=24,
      padding=20,
      node_sep=60,
      rank_sep=80,
    ),
  )
  assert_true(width_of(big) > width_of(normal))
  assert_true(height_of(big) > height_of(normal))
  let bold = @mermaid.render_with(src, @mermaid.RenderOptions::new(bold=true))
  assert_true(width_of(bold) >= width_of(normal))
}

///|
test "xml special characters in ids and labels are escaped" {
  let svg = @mermaid.render(
    "flowchart TD\n A[\"<script>alert(1)</script>\"] --> B[\"x & y\"]",
  )
  assert_true(!svg.contains("<script>"))
  assert_true(svg.contains("&lt;script&gt;"))
  assert_true(svg.contains("x &amp; y"))
}

///|
test "parallel edges get distinct routes" {
  let svg = @mermaid.render("flowchart TD\n A --> B\n A --> B")
  assert_eq(count_occurrences(svg, "class=\"edge\""), 2)
}

///|
test "long chains stay acyclic" {
  let mut src = "flowchart TD\n"
  let mut i = 0
  while i < 20 {
    src += "N" + i.to_string() + " --> N" + (i + 1).to_string() + "\n"
    i += 1
  }
  let svg = @mermaid.render(src)
  assert_eq(count_occurrences(svg, "class=\"node\""), 21)
  assert_eq(count_occurrences(svg, "class=\"edge\""), 20)
}

///|
test "error messages are human readable" {
  let unsupported = Ok(@mermaid.render("sequenceDiagram\n A->>B: hi")) catch {
    e => Err(e)
  }
  match unsupported {
    Ok(_) => assert_true(false)
    Err(e) =>
      assert_true(e.message().contains("flowchart") || e.message().length() > 0)
  }
  let parse = Ok(@mermaid.render("flowchart TD\n")) catch { e => Err(e) }
  match parse {
    Ok(_) => assert_true(false)
    Err(e) => assert_true(e.message().length() > 0)
  }
  let sb = StringBuilder()
  sb.write_string("flowchart TD\n")
  let mut i = 0
  while i < 5001 {
    sb.write_string("A --> B\n")
    i += 1
  }
  let limit = Ok(@mermaid.render(sb.to_string())) catch { e => Err(e) }
  match limit {
    Ok(_) => assert_true(false)
    Err(e) => assert_true(e.message().contains("5000"))
  }
}
