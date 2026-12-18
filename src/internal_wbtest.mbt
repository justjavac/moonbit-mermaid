///|
fn fmt_num(v : Double) -> String {
  let sb = StringBuilder(capacity=16)
  write_num(sb, v)
  sb.to_string()
}

///|
test "text measurement covers ASCII, wide, zero-width and surrogate pairs" {
  assert_true(measure_width("Hello", 16, false) > 0.0)
  assert_true(
    measure_width("Hello", 16, true) > measure_width("Hello", 16, false),
  )
  assert_eq(measure_width("中", 16, false), 16.0)
  assert_eq(measure_width("\u{0301}", 16, false), 0.0)
  assert_eq(measure_width("\u{00AD}", 16, false), 0.0)
  assert_eq(measure_width("\u{200B}", 16, false), 0.0)
  assert_eq(measure_width("😀", 16, false), 16.0)
  assert_eq(measure_width("\u{0001}", 16, false), 0.0)
  assert_true(measure_width("é", 16, false) > 0.0)
  assert_eq(measure_width("", 16, false), 0.0)
  // Wide ranges and zero-width ranges across their boundaries.
  assert_true(is_wide(0x1100))
  assert_true(is_wide(0x2E80))
  assert_true(is_wide(0xAC00))
  assert_true(is_wide(0xF900))
  assert_true(is_wide(0xFE30))
  assert_true(is_wide(0xFF00))
  assert_true(is_wide(0xFFE0))
  assert_true(is_zero_width(0x300))
  assert_true(is_zero_width(0x200B))
  assert_true(is_zero_width(0xDC00))
  assert_true(is_zero_width(0xFE00))
  assert_true(is_zero_width(0xFEFF))
}

///|
test "line splitting handles br variants, newlines and non-br tags" {
  assert_eq(split_lines("a<br>b<br/>c<br />d"), ["a", "b", "c", "d"])
  assert_eq(split_lines("a\nb"), ["a", "b"])
  assert_eq(split_lines("a<b>c"), ["a<b>c"])
  assert_eq(split_lines(""), [""])
  assert_eq(match_br("x<br>", 1, 5), 5)
  assert_eq(match_br("x<BR />", 1, 7), 7)
  assert_eq(match_br("x<br", 1, 4), -1)
  assert_eq(match_br("x<b>", 1, 4), -1)
  assert_eq(match_br("x<bx>", 1, 5), -1)
}

///|
test "shape sizing handles every shape and clamp" {
  let (w1, h1) = shape_size(SHAPE_TEXT, 10.0, 20.0)
  assert_eq(w1, 10.0)
  assert_eq(h1, 20.0)
  let (c1, c2) = shape_size(SHAPE_CIRCLE, 5.0, 5.0)
  assert_eq(c1, 44.0)
  assert_eq(c2, 44.0)
  let (c3, c4) = shape_size(SHAPE_CIRCLE, 100.0, 100.0)
  assert_true(c3 > 100.0)
  assert_eq(c3, c4)
  let (d1, d2) = shape_size(SHAPE_DOUBLE_CIRCLE, 5.0, 5.0)
  assert_eq(d1, 53.0)
  assert_eq(d2, 53.0)
  let (dc1, _) = shape_size(SHAPE_DOUBLE_CIRCLE, 200.0, 100.0)
  assert_true(dc1 > 200.0)
  let (dia1, dia2) = shape_size(SHAPE_DIAMOND, 5.0, 5.0)
  assert_eq(dia1, 64.0)
  assert_eq(dia2, 56.0)
  let (dia3, dia4) = shape_size(SHAPE_DIAMOND, 100.0, 100.0)
  assert_true(dia3 > 100.0)
  assert_true(dia4 > 100.0)
  let (s1, s2) = shape_size(SHAPE_STADIUM, 10.0, 20.0)
  assert_eq(s1, 60.0)
  assert_true(s2 > 20.0)
  let (cyl1, _) = shape_size(SHAPE_CYLINDER, 2.0, 20.0)
  assert_eq(cyl1, 56.0)
  let (cyl2, cylh2) = shape_size(SHAPE_CYLINDER, 100.0, 20.0)
  assert_true(cyl2 > 100.0)
  assert_true(cylh2 > 44.0)
  let (cyl3, cylh3) = shape_size(SHAPE_CYLINDER, 500.0, 20.0)
  assert_true(cyl3 > 500.0)
  assert_true(cylh3 > cylh2)
  let (hx, _) = shape_size(SHAPE_HEXAGON, 5.0, 10.0)
  assert_eq(hx, 64.0)
  let (fl, _) = shape_size(SHAPE_FLAG, 5.0, 10.0)
  assert_eq(fl, 64.0)
  let (lr, _) = shape_size(SHAPE_LEAN_RIGHT, 5.0, 10.0)
  assert_eq(lr, 64.0)
  let (ll, _) = shape_size(SHAPE_LEAN_LEFT, 5.0, 10.0)
  assert_eq(ll, 64.0)
  let (tp, _) = shape_size(SHAPE_TRAPEZOID, 5.0, 10.0)
  assert_eq(tp, 72.0)
  let (tpa, _) = shape_size(SHAPE_TRAPEZOID_ALT, 5.0, 10.0)
  assert_eq(tpa, 72.0)
  let (sr, _) = shape_size(SHAPE_SUBROUTINE, 20.0, 10.0)
  assert_eq(sr, 72.0)
  let (rr, _) = shape_size(SHAPE_RECT, 5.0, 10.0)
  assert_eq(rr, 48.0)
}

///|
test "coordinate formatting rounds to hundredths" {
  assert_eq(fmt_num(0.0), "0")
  assert_eq(fmt_num(-0.001), "0")
  assert_eq(fmt_num(1.0), "1")
  assert_eq(fmt_num(1.5), "1.5")
  assert_eq(fmt_num(1.25), "1.25")
  assert_eq(fmt_num(1.04), "1.04")
  assert_eq(fmt_num(-2.5), "-2.5")
  assert_eq(fmt_num(-1.04), "-1.04")
  assert_eq(fmt_num(12.345), "12.35")
  assert_eq(fmt_num(1234.5), "1234.5")
  assert_eq(fmt_num(0.5), "0.5")
  assert_eq(fmt_num(12345.6), "12345.6")
}

///|
test "xml escaping and entity decoding" {
  assert_eq(escape_xml("plain"), "plain")
  assert_eq(
    escape_xml("a & b < c > d \"e\""),
    "a &amp; b &lt; c &gt; d &quot;e&quot;",
  )
  assert_eq(decode_entities("no entities"), "no entities")
  assert_eq(
    decode_entities("&amp;&lt;&gt;&quot;&apos;&#39;&nbsp;"),
    "&<>\"''\u{00A0}",
  )
  assert_eq(decode_entities("&#65;&#x41;&#X42;"), "AAB")
  assert_eq(
    decode_entities("&#xG;&#12a;&#0;&#999999999;&#;"),
    "&#xG;&#12a;&#0;&#999999999;&#;",
  )
  assert_eq(decode_entities("&unknown;&amp"), "&unknown;&amp")
  assert_eq(decode_entities("&"), "&")
  assert_eq(hex_val(48), 0)
  assert_eq(hex_val(57), 9)
  assert_eq(hex_val(65), 10)
  assert_eq(hex_val(70), 15)
  assert_eq(hex_val(97), 10)
  assert_eq(hex_val(102), 15)
  assert_eq(hex_val(71), -1)
  assert_eq(hex_val(103), -1)
}

///|
test "node interning grows its table past 64 nodes" {
  let sb = StringBuilder(capacity=4096)
  sb.write_string("flowchart TD\n")
  let mut i = 0
  while i < 120 {
    sb.write_string("n")
    sb.write_string(i.to_string())
    sb.write_string(" --> n")
    sb.write_string((i + 1).to_string())
    sb.write_string("\n")
    i += 1
  }
  let svg = render(sb.to_string())
  assert_eq(count_occurrences(svg, "class=\"node\""), 121)
}

///|
test "limit exceeded on too many edges" {
  let sb = StringBuilder(capacity=50000)
  sb.write_string("flowchart TD\n")
  let mut i = 0
  while i < 5001 {
    sb.write_string("A --> B\n")
    i += 1
  }
  let result : Result[String, MermaidError] = Ok(render(sb.to_string())) catch {
    e => Err(e)
  }
  match result {
    Err(LimitExceeded(msg)) => assert_true(msg.contains("5000"))
    _ => fail("expected LimitExceeded")
  }
}

///|
test "empty diagram body is rejected" {
  let result : Result[String, MermaidError] = Ok(render("flowchart TD")) catch {
    e => Err(e)
  }
  match result {
    Err(ParseError(msg)) => assert_true(msg.contains("no nodes"))
    _ => fail("expected ParseError")
  }
}

///|
test "malformed syntax reports parse errors" {
  let bad_inputs : Array[String] = [
    "flowchart TD\n A -->", "flowchart TD\n A -->|unterminated B", "flowchart TD\n A -- unterminated B",
    "flowchart TD\n A[", "flowchart TD\n A[\"unterminated]", "flowchart TD\n A ) B",
    "flowchart TD\n A[text] & ", "flowchart TD\n )",
  ]
  for src in bad_inputs {
    let result : Result[String, MermaidError] = Ok(render(src)) catch {
      e => Err(e)
    }
    assert_true(result is Err(_))
  }
  // An unknown diagram type is reported as UnsupportedDiagram.
  let r : Result[String, MermaidError] = Ok(render("pie\n \"a\": 1")) catch {
    e => Err(e)
  }
  match r {
    Err(UnsupportedDiagram(_)) => ()
    _ => fail("expected UnsupportedDiagram")
  }
}

///|
test "attribute blocks, inline comments and extra statements" {
  let src =
    #|flowchart TD
    #|  A@{ shape: rect, label: "x {y} z" } --> B %% trailing comment
    #|  accTitle: title here
    #|  accDescr: description here
    #|  direction LR
    #|  B --> C
  let svg = render(src)
  assert_true(svg.contains(">A</text>"))
  assert_true(svg.contains(">B</text>"))
  assert_true(svg.contains(">C</text>"))
  let svg2 = render(
    "flowchart TD\n subgraph \"Quoted Title\"\n A --> B\n end\n end\n",
  )
  assert_true(svg2.contains(">Quoted Title</text>"))
  let svg3 = render("flowchart TD\n A[\"say \\\"hi\\\"\"]\n B[/plain]\n")
  assert_true(svg3.contains("say"))
  assert_true(svg3.contains(">plain</text>"))
}

///|
test "edge markers, arrow lengths and dotted inline labels" {
  let svg = render(
    "flowchart LR\n A o--o B\n B x--x C\n C <-- D\n D ---> E\n E ------> F\n G ~~~ H\n",
  )
  assert_true(svg.contains("class=\"arrow\""))
  assert_true(svg.contains("<circle"))
  let svg2 = render("flowchart TD\n A -. multi dot .-.-> B")
  assert_true(svg2.contains(">multi dot</text>"))
  let svg3 = render("flowchart TD\n A ==> A\n A -.-> A")
  assert_true(svg3.contains("stroke-width=\"3\""))
  assert_true(svg3.contains("stroke-dasharray=\"4 4\""))
}

///|
test "reversed edges keep both arrow markers" {
  let svg = render("flowchart TD\n A --> B\n B <--> A\n B --> C\n C --> A")
  assert_true(svg.contains("class=\"arrow\""))
  assert_true(count_occurrences(svg, "class=\"node\"") == 3)
}

///|
test "dense cyclic graphs exercise crossing reduction and reversal" {
  let sb = StringBuilder(capacity=4096)
  sb.write_string("flowchart TD\n")
  let mut i = 0
  while i < 12 {
    let mut j = 0
    while j < 12 {
      if (i * 7 + j * 3) % 11 == 0 && i != j {
        sb.write_string("n")
        sb.write_string(i.to_string())
        sb.write_string(" --> n")
        sb.write_string(j.to_string())
        sb.write_string("\n")
      }
      j += 1
    }
    i += 1
  }
  let svg = render(sb.to_string())
  assert_true(svg.contains("class=\"node\""))
  // Disconnected components and parallel edges.
  let svg2 = render("flowchart TD\n A --> B\n A --> B\n C --> D\n E\n")
  assert_eq(count_occurrences(svg2, "class=\"edge\""), 3)
}

///|
test "nested subgraphs expand parent cluster bounds" {
  let src =
    #|flowchart TD
    #|  subgraph outer [Outer]
    #|    subgraph inner [Inner]
    #|      A --> B
    #|    end
    #|    C
    #|  end
    #|  D
  let svg = render(src)
  assert_true(svg.contains(">Outer</text>"))
  assert_true(svg.contains(">Inner</text>"))
  assert_eq(count_occurrences(svg, "class=\"cluster\""), 2)
}

///|
test "cylinder width clamps and text shape drawing" {
  let small = render("flowchart TD\n A[(x)]")
  let large = render("flowchart TD\n A[(a much wider database label here)]")
  assert_true(small.contains("<ellipse"))
  assert_true(large.contains("<ellipse"))
  let sb = StringBuilder(capacity=64)
  draw_shape(sb, SHAPE_TEXT, 10.0, 10.0)
  assert_eq(sb.to_string(), "")
  let sb2 = StringBuilder(capacity=64)
  draw_shape(sb2, SHAPE_TRAPEZOID_ALT, 40.0, 20.0)
  assert_true(sb2.to_string().contains("<polygon"))
}

///|
test "parser handles direction aliases, BOM, semicolons and comments" {
  let svg = render("\u{FEFF}graph TB; A --> B; B --> C")
  assert_true(svg.contains(">A</text>"))
  let svg2 = render("graph lr\n A --> B")
  assert_true(width_of(svg2) > height_of(svg2))
  let svg3 = render("graph bt\n A --> B")
  assert_true(svg3.contains("class=\"node\""))
  let svg4 = render("graph rl\n A --> B")
  assert_true(svg4.contains("class=\"node\""))
  let svg5 = render("graph\n A --> B")
  assert_true(svg5.contains("class=\"node\""))
  let svg6 = render(
    "%%{init: {'theme':'dark'}}%%\nflowchart TD\n A-1.2[ok] --> B",
  )
  assert_true(svg6.contains(">ok</text>"))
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
fn parse_double_prefix(s : String) -> Double {
  let n = s.length()
  let mut i = 0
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
  whole
}

///|
fn width_of(svg : String) -> Double {
  let key = "width=\""
  match svg.find(key) {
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
  match svg.find(key) {
    Some(pos) => {
      let rest = svg[pos + key.length():].to_owned()
      let end = rest.find("\"").unwrap_or(rest.length())
      parse_double_prefix(rest[0:end].to_owned())
    }
    None => 0.0
  }
}
