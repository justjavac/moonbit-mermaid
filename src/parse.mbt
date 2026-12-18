// Hand-written single-pass parser for Mermaid flowcharts.
//
// It reads UTF-16 code units directly from the source string, interning node
// ids in an open-addressed table of parallel arrays. No regular expressions,
// token objects or maps are allocated on the hot path.

///|
priv struct Graph {
  mut direction : Int32
  node_ids : Array[String]
  node_labels : Array[String]
  node_shapes : Array[Int32]
  node_group : Array[Int32]
  group_titles : Array[String]
  group_parent : Array[Int32]
  edge_tail : Array[Int32]
  edge_head : Array[Int32]
  edge_label : Array[String]
  edge_style : Array[Int32]
  edge_arrow_start : Array[Int32]
  edge_arrow_end : Array[Int32]
  edge_minlen : Array[Int32]
  mut buckets : Array[Int32]
  mut current_group : Int32
}

///|
fn new_graph() -> Graph {
  {
    direction: DIR_TD,
    node_ids: Array(capacity=32),
    node_labels: Array(capacity=32),
    node_shapes: Array(capacity=32),
    node_group: Array(capacity=32),
    group_titles: Array(capacity=8),
    group_parent: Array(capacity=8),
    edge_tail: Array(capacity=32),
    edge_head: Array(capacity=32),
    edge_label: Array(capacity=32),
    edge_style: Array(capacity=32),
    edge_arrow_start: Array(capacity=32),
    edge_arrow_end: Array(capacity=32),
    edge_minlen: Array(capacity=32),
    buckets: Array::make(64, -1),
    current_group: -1,
  }
}

///|
fn str_hash_range(s : String, start : Int32, end : Int32) -> Int32 {
  let mut h = 0
  let mut i = start
  while i < end {
    h = h * 31 + s.unsafe_get(i).to_int()
    i += 1
  }
  h & 0x7FFFFFFF
}

///|
fn str_hash(s : String) -> Int32 {
  str_hash_range(s, 0, s.length())
}

///|
fn insert_bucket(
  buckets : Array[Int32],
  ids : Array[String],
  idx : Int32,
) -> Unit {
  let mask = buckets.length() - 1
  let mut slot = str_hash(ids[idx]) & mask
  while buckets[slot] >= 0 {
    slot = (slot + 1) & mask
  }
  buckets[slot] = idx
}

///|
fn intern_node_range(
  g : Graph,
  s : String,
  start : Int32,
  end : Int32,
) -> Int32 {
  let mask = g.buckets.length() - 1
  let view = s[start:end]
  let mut slot = str_hash_range(s, start, end) & mask
  while true {
    let idx = g.buckets[slot]
    if idx < 0 {
      break
    }
    if view.equal_to_string(g.node_ids[idx]) {
      return idx
    }
    slot = (slot + 1) & mask
  }
  let idx = g.node_ids.length()
  let id = view.to_owned()
  g.node_ids.push(id)
  g.node_labels.push(id)
  g.node_shapes.push(SHAPE_RECT)
  g.node_group.push(g.current_group)
  if (idx + 1) * 2 > g.buckets.length() {
    let old = g.buckets
    let next = Array::make(old.length() * 2, -1)
    g.buckets = next
    let mut k = 0
    while k <= idx {
      insert_bucket(next, g.node_ids, k)
      k += 1
    }
  } else {
    g.buckets[slot] = idx
  }
  idx
}

///|
fn add_edge(
  g : Graph,
  a : Int32,
  b : Int32,
  link : LinkInfo,
) -> Unit raise MermaidError {
  if g.edge_tail.length() >= 5000 {
    raise LimitExceeded("Diagram has more than 5000 edges")
  }
  g.edge_tail.push(a)
  g.edge_head.push(b)
  g.edge_label.push(link.label)
  g.edge_style.push(link.style)
  g.edge_arrow_start.push(link.arrow_start)
  g.edge_arrow_end.push(link.arrow_end)
  g.edge_minlen.push(link.minlen)
}

// ---------------------------------------------------------------------------
// Character classes
// ---------------------------------------------------------------------------

///|
fn code_at(s : String, i : Int32) -> Int32 {
  s.unsafe_get(i).to_int()
}

///|
fn is_blank_code(c : Int32) -> Bool {
  c == 32 || c == 9 || c == 13
}

///|
fn skip_inline_ws(s : String, start : Int32, n : Int32) -> Int32 {
  let mut i = start
  while i < n && is_blank_code(code_at(s, i)) {
    i += 1
  }
  i
}

///|
fn skip_ws_nl(s : String, start : Int32, n : Int32) -> Int32 {
  let mut i = start
  while i < n {
    let c = code_at(s, i)
    if c == 32 || c == 9 || c == 13 || c == 10 {
      i += 1
    } else if c == 37 && i + 1 < n && code_at(s, i + 1) == 37 {
      while i < n && code_at(s, i) != 10 {
        i += 1
      }
    } else {
      break
    }
  }
  i
}

///|
fn skip_to_line_end(s : String, start : Int32, n : Int32) -> Int32 {
  let mut i = start
  while i < n && code_at(s, i) != 10 {
    i += 1
  }
  i
}

///|
fn skip_statement_start(s : String, start : Int32, n : Int32) -> Int32 {
  let mut i = start
  while i < n {
    let c = code_at(s, i)
    if c == 32 || c == 9 || c == 13 || c == 10 || c == 59 {
      i += 1
    } else if c == 37 && i + 1 < n && code_at(s, i + 1) == 37 {
      if i + 2 < n && code_at(s, i + 2) == 123 {
        // Directive block %%{ ... }%%.
        let mut j = i + 3
        while j + 2 < n &&
              !(code_at(s, j) == 125 &&
              code_at(s, j + 1) == 37 &&
              code_at(s, j + 2) == 37) {
          j += 1
        }
        i = if j + 2 < n { j + 3 } else { n }
      } else {
        i = skip_to_line_end(s, i, n)
      }
    } else {
      break
    }
  }
  i
}

///|
fn match_keyword(s : String, i : Int32, kw : String, n : Int32) -> Bool {
  let k = kw.length()
  if i + k > n {
    return false
  }
  let mut j = 0
  while j < k {
    if code_at(s, i + j) != kw.unsafe_get(j).to_int() {
      return false
    }
    j += 1
  }
  if i + k == n {
    return true
  }
  let c = code_at(s, i + k)
  c == 32 || c == 9 || c == 10 || c == 13 || c == 59 || c == 58
}

///|
fn is_link_char(c : Int32) -> Bool {
  c == 45 || c == 46 || c == 61 || c == 126
}

///|
fn is_id_char(s : String, i : Int32, n : Int32) -> Bool {
  let c = code_at(s, i)
  if c == 32 || c == 9 || c == 10 || c == 13 || c == 59 {
    return false
  }
  if c == 91 ||
    c == 93 ||
    c == 40 ||
    c == 41 ||
    c == 123 ||
    c == 125 ||
    c == 60 ||
    c == 62 ||
    c == 124 ||
    c == 38 ||
    c == 58 ||
    c == 44 ||
    c == 34 ||
    c == 61 ||
    c == 126 {
    return false
  }
  if c == 45 {
    // Hyphen inside an id is allowed; a link run starts when followed by
    // another link character.
    if i + 1 < n {
      let d = code_at(s, i + 1)
      if d == 45 || d == 46 || d == 62 || d == 111 || d == 120 {
        return false
      }
    }
    return true
  }
  if c == 46 {
    if i + 1 < n {
      let d = code_at(s, i + 1)
      if d == 45 || d == 46 || d == 62 {
        return false
      }
    }
    return true
  }
  if c == 64 && i + 1 < n && code_at(s, i + 1) == 123 {
    return false
  }
  true
}

///|
fn trim_range(s : String, a : Int32, b : Int32) -> String {
  let mut lo = a
  let mut hi = b
  while lo < hi && is_blank_code(code_at(s, lo)) {
    lo += 1
  }
  while hi > lo && is_blank_code(code_at(s, hi - 1)) {
    hi -= 1
  }
  s[lo:hi].to_owned()
}

///|
fn clean_label(raw : String) -> String {
  let n = raw.length()
  let mut lo = 0
  let mut hi = n
  while lo < hi && is_blank_code(code_at(raw, lo)) {
    lo += 1
  }
  while hi > lo && is_blank_code(code_at(raw, hi - 1)) {
    hi -= 1
  }
  if hi - lo >= 2 && code_at(raw, lo) == 34 && code_at(raw, hi - 1) == 34 {
    lo += 1
    hi -= 1
  }
  if lo == 0 && hi == n {
    decode_entities(raw)
  } else {
    decode_entities(raw[lo:hi].to_owned())
  }
}

// ---------------------------------------------------------------------------
// Links and shapes
// ---------------------------------------------------------------------------

///|
priv struct LinkInfo {
  style : Int32
  arrow_start : Int32
  arrow_end : Int32
  minlen : Int32
  label : String
  next : Int32
}

///|
fn arrow_from_char(c : Int32) -> Int32 {
  if c == 62 {
    ARROW_POINT
  } else if c == 111 {
    ARROW_CIRCLE
  } else if c == 120 {
    ARROW_CROSS
  } else {
    ARROW_NONE
  }
}

///|
fn parse_link(
  s : String,
  start : Int32,
  n : Int32,
) -> LinkInfo raise MermaidError {
  let mut i = start
  let mut arrow_start = ARROW_NONE
  let c0 = code_at(s, i)
  if c0 == 60 && i + 1 < n && is_link_char(code_at(s, i + 1)) {
    arrow_start = ARROW_POINT
    i += 1
  } else if (c0 == 111 || c0 == 120) &&
    i + 1 < n &&
    is_link_char(code_at(s, i + 1)) {
    arrow_start = arrow_from_char(c0)
    i += 1
  }
  let run_start = i
  let mut has_eq = false
  let mut has_dot = false
  let mut has_tilde = false
  let mut dot_count = 0
  while i < n {
    let c = code_at(s, i)
    if !is_link_char(c) {
      break
    }
    if c == 61 {
      has_eq = true
    } else if c == 46 {
      has_dot = true
      dot_count += 1
    } else if c == 126 {
      has_tilde = true
    }
    i += 1
  }
  let run_len = i - run_start
  if run_len == 0 {
    raise ParseError("Expected an edge link")
  }
  let style = if has_tilde {
    STYLE_INVISIBLE
  } else if has_eq {
    STYLE_THICK
  } else if has_dot {
    STYLE_DOTTED
  } else {
    STYLE_NORMAL
  }
  let mut arrow_end = ARROW_NONE
  if i < n {
    let e = code_at(s, i)
    if e == 62 || e == 111 || e == 120 {
      arrow_end = arrow_from_char(e)
      i += 1
    }
  }
  // Pipe-delimited label: `-->|text|`.
  let j = skip_inline_ws(s, i, n)
  if j < n && code_at(s, j) == 124 {
    let lstart = j + 1
    let mut m = lstart
    while m < n && code_at(s, m) != 124 && code_at(s, m) != 10 {
      m += 1
    }
    if m >= n || code_at(s, m) != 124 {
      raise ParseError("Unterminated edge label")
    }
    let label = clean_label(trim_range(s, lstart, m))
    let minlen = minlen_of(style, run_len, dot_count)
    return { style, arrow_start, arrow_end, minlen, label, next: m + 1, }
  }
  // Inline label: `-- text -->`, `-. text .->`, `== text ==>`.
  if arrow_start == ARROW_NONE &&
    arrow_end == ARROW_NONE &&
    run_len == 2 &&
    j < n {
    let c = code_at(s, j)
    if c != 10 && c != 13 && c != 59 && c != 37 && c != 38 {
      let (close_at, close_len, close_arrow, close_run, close_dots) = find_inline_close(
        s, j, n, style,
      )
      let label = clean_label(trim_range(s, j, close_at))
      let minlen = minlen_of(style, close_run, close_dots)
      return {
        style,
        arrow_start,
        arrow_end: close_arrow,
        minlen,
        label,
        next: close_at + close_len,
      }
    }
  }
  let minlen = minlen_of(style, run_len, dot_count)
  { style, arrow_start, arrow_end, minlen, label: "", next: i, }
}

///|
fn minlen_of(style : Int32, run_len : Int32, dot_count : Int32) -> Int32 {
  let raw = if style == STYLE_DOTTED {
    dot_count
  } else if style == STYLE_INVISIBLE {
    1
  } else {
    run_len - 1
  }
  if raw < 1 {
    1
  } else if raw > 5 {
    5
  } else {
    raw
  }
}

///|
/// Find the closing link of an inline edge label. Returns
/// `(close_start, close_length, arrow_end, run_length, dot_count)`.
fn find_inline_close(
  s : String,
  from : Int32,
  n : Int32,
  style : Int32,
) -> (Int32, Int32, Int32, Int32, Int32) raise MermaidError {
  let mut k = from
  if style == STYLE_DOTTED {
    while k < n {
      if code_at(s, k) == 46 && k + 1 < n && code_at(s, k + 1) == 45 {
        let mut m = k + 1
        let mut dots = 1
        while m < n {
          let c = code_at(s, m)
          if c == 45 {
            m += 1
          } else if c == 46 {
            dots += 1
            m += 1
          } else {
            break
          }
        }
        let mut arrow = ARROW_NONE
        let mut len = m - k
        if m < n {
          let e = code_at(s, m)
          if e == 62 || e == 111 || e == 120 {
            arrow = arrow_from_char(e)
            len += 1
          }
        }
        return (k, len, arrow, dots, dots)
      }
      k += 1
    }
  } else {
    let target = if style == STYLE_THICK { 61 } else { 45 }
    while k < n {
      if code_at(s, k) == target {
        let mut m = k
        while m < n && code_at(s, m) == target {
          m += 1
        }
        let run = m - k
        if m < n {
          let e = code_at(s, m)
          if e == 62 || e == 111 || e == 120 {
            return (k, run + 1, arrow_from_char(e), run, 0)
          }
        }
        if run >= 3 {
          return (k, run, ARROW_NONE, run, 0)
        }
        k = m
      } else {
        k += 1
      }
    }
  }
  raise ParseError("Unterminated edge label")
}

///|
/// Parse a node shape starting at its opening bracket. Returns
/// `(shape, label, next_index)`.
fn parse_shape(
  s : String,
  start : Int32,
  n : Int32,
) -> (Int32, String, Int32) raise MermaidError {
  let c0 = code_at(s, start)
  let c1 = if start + 1 < n { code_at(s, start + 1) } else { 0 }
  let c2 = if start + 2 < n { code_at(s, start + 2) } else { 0 }
  let mut shape = SHAPE_RECT
  let mut content_start = start + 1
  let mut close_a = 93 // ']'
  let mut close_b = 0
  let mut close_c = 0
  let mut special_lean = 0 // 1: open '/', 2: open '\'
  if c0 == 91 {
    if c1 == 91 {
      shape = SHAPE_SUBROUTINE
      content_start = start + 2
      close_b = 93
    } else if c1 == 40 {
      shape = SHAPE_CYLINDER
      content_start = start + 2
      close_a = 41
      close_b = 93
    } else if c1 == 47 {
      shape = SHAPE_LEAN_RIGHT
      special_lean = 1
      content_start = start + 2
    } else if c1 == 92 {
      shape = SHAPE_LEAN_LEFT
      special_lean = 2
      content_start = start + 2
    } else {
      shape = SHAPE_RECT
      content_start = start + 1
    }
  } else if c0 == 40 {
    if c1 == 40 {
      if c2 == 40 {
        shape = SHAPE_DOUBLE_CIRCLE
        content_start = start + 3
        close_a = 41
        close_b = 41
        close_c = 41
      } else {
        shape = SHAPE_CIRCLE
        content_start = start + 2
        close_a = 41
        close_b = 41
      }
    } else if c1 == 91 {
      shape = SHAPE_STADIUM
      content_start = start + 2
      close_a = 93
      close_b = 41
    } else {
      shape = SHAPE_ROUNDED
      content_start = start + 1
      close_a = 41
    }
  } else if c0 == 123 {
    if c1 == 123 {
      shape = SHAPE_HEXAGON
      content_start = start + 2
      close_a = 125
      close_b = 125
    } else {
      shape = SHAPE_DIAMOND
      content_start = start + 1
      close_a = 125
    }
  } else if c0 == 62 {
    shape = SHAPE_FLAG
    content_start = start + 1
    close_a = 93
  } else {
    raise ParseError("Unexpected shape opener")
  }
  // Scan for the closing sequence, respecting double-quoted text.
  let mut i = content_start
  let mut in_quote = false
  let mut close_at = -1
  let mut close_len = 0
  while i < n {
    let c = code_at(s, i)
    if in_quote && c == 92 && i + 1 < n {
      i += 2
      continue
    }
    if c == 34 {
      in_quote = !in_quote
      i += 1
      continue
    }
    if !in_quote {
      if close_b == 0 {
        if c == close_a {
          close_at = i
          close_len = 1
          break
        }
      } else if close_c != 0 {
        if c == close_a &&
          i + 2 < n &&
          code_at(s, i + 1) == close_b &&
          code_at(s, i + 2) == close_c {
          close_at = i
          close_len = 3
          break
        }
      } else if c == close_a && i + 1 < n && code_at(s, i + 1) == close_b {
        close_at = i
        close_len = 2
        break
      }
    }
    i += 1
  }
  if close_at < 0 {
    raise ParseError("Unterminated node shape")
  }
  let mut raw = trim_range(s, content_start, close_at)
  if special_lean != 0 {
    let rn = raw.length()
    if rn > 0 {
      let last = code_at(raw, rn - 1)
      if special_lean == 1 {
        if last == 47 {
          shape = SHAPE_LEAN_RIGHT
          raw = raw[0:rn - 1].to_owned()
        } else if last == 92 {
          shape = SHAPE_TRAPEZOID
          raw = raw[0:rn - 1].to_owned()
        }
      } else if last == 92 {
        shape = SHAPE_LEAN_LEFT
        raw = raw[0:rn - 1].to_owned()
      } else if last == 47 {
        shape = SHAPE_TRAPEZOID_ALT
        raw = raw[0:rn - 1].to_owned()
      }
    }
  }
  let label = clean_label(raw)
  (shape, label, close_at + close_len)
}

///|
fn parse_node_ref(
  g : Graph,
  s : String,
  start : Int32,
  n : Int32,
) -> (Int32, Int32) raise MermaidError {
  let mut i = start
  let id_start = i
  while i < n && is_id_char(s, i, n) {
    i += 1
  }
  if i == id_start {
    raise ParseError("Expected a node id")
  }
  let node = intern_node_range(g, s, id_start, i)
  let j = skip_inline_ws(s, i, n)
  if j < n {
    let c = code_at(s, j)
    if c == 91 || c == 40 || c == 123 || c == 62 {
      let (shape, label, next) = parse_shape(s, j, n)
      g.node_shapes[node] = shape
      if label != "" {
        g.node_labels[node] = label
      }
      return (node, next)
    }
    if c == 64 && j + 1 < n && code_at(s, j + 1) == 123 {
      // `id@{ shape: ..., label: ... }`: skip the balanced attribute block.
      let mut depth = 1
      let mut k = j + 2
      let mut in_quote = false
      while k < n && depth > 0 {
        let d = code_at(s, k)
        if d == 34 {
          in_quote = !in_quote
        } else if !in_quote {
          if d == 123 {
            depth += 1
          } else if d == 125 {
            depth -= 1
          }
        }
        k += 1
      }
      return (node, k)
    }
  }
  (node, i)
}

///|
fn parse_term(
  g : Graph,
  s : String,
  start : Int32,
  n : Int32,
  out : Array[Int32],
) -> Int32 raise MermaidError {
  out.clear()
  let mut i = start
  while true {
    i = skip_inline_ws(s, i, n)
    let (node, next) = parse_node_ref(g, s, i, n)
    out.push(node)
    i = next
    let j = skip_inline_ws(s, i, n)
    if j < n && code_at(s, j) == 38 {
      i = skip_ws_nl(s, j + 1, n)
      continue
    }
    break
  }
  i
}

///|
fn parse_statement(
  g : Graph,
  s : String,
  start : Int32,
  n : Int32,
) -> Int32 raise MermaidError {
  let mut prev : Array[Int32] = []
  let mut next : Array[Int32] = []
  let mut i = parse_term(g, s, start, n, prev)
  while true {
    i = skip_inline_ws(s, i, n)
    if i >= n {
      break
    }
    let c = code_at(s, i)
    if c == 10 || c == 13 || c == 59 {
      break
    }
    if c == 37 && i + 1 < n && code_at(s, i + 1) == 37 {
      i = skip_to_line_end(s, i, n)
      break
    }
    let link = parse_link(s, i, n)
    i = skip_ws_nl(s, link.next, n)
    if i >= n {
      raise ParseError("Expected a node after edge link")
    }
    i = parse_term(g, s, i, n, next)
    for a in prev {
      for b in next {
        add_edge(g, a, b, link)
      }
    }
    let tmp = prev
    prev = next
    next = tmp
  }
  i
}

///|
fn parse_direction_word(s : String, start : Int32, n : Int32) -> (Int32, Int32) {
  let mut i = start
  let mut w = ""
  while i < n && i - start < 4 {
    let c = code_at(s, i)
    if (c >= 65 && c <= 90) || (c >= 97 && c <= 122) {
      i += 1
    } else {
      break
    }
  }
  w = s[start:i].to_owned()
  let dir = if w == "LR" || w == "lr" {
    DIR_LR
  } else if w == "RL" || w == "rl" {
    DIR_RL
  } else if w == "BT" || w == "bt" {
    DIR_BT
  } else {
    DIR_TD
  }
  (dir, i)
}

///|
fn parse_subgraph(g : Graph, s : String, start : Int32, n : Int32) -> Int32 {
  let end = skip_to_line_end(s, start, n)
  let raw = trim_range(s, start, end)
  let mut title = raw
  let rn = raw.length()
  // `subgraph id [title]` or `subgraph [title]`
  let mut open = -1
  let mut k = 0
  while k < rn {
    if code_at(raw, k) == 91 {
      open = k
      break
    }
    k += 1
  }
  if open >= 0 && rn > open + 1 && code_at(raw, rn - 1) == 93 {
    title = clean_label(raw[open + 1:rn - 1].to_owned())
  } else if rn >= 2 && code_at(raw, 0) == 34 && code_at(raw, rn - 1) == 34 {
    title = clean_label(raw)
  }
  let idx = g.group_titles.length()
  g.group_titles.push(title)
  g.group_parent.push(g.current_group)
  g.current_group = idx
  end
}

///|
fn parse_flowchart(src : String) -> Graph raise MermaidError {
  let n = src.length()
  let mut i = 0
  while i < n && code_at(src, i) == 0xFEFF {
    i += 1
  }
  i = skip_statement_start(src, i, n)
  if i >= n {
    raise UnsupportedDiagram("Empty diagram source")
  }
  let is_flow = match_keyword(src, i, "flowchart", n)
  let is_graph = match_keyword(src, i, "graph", n)
  if !is_flow && !is_graph {
    raise UnsupportedDiagram("Only flowchart and graph diagrams are supported")
  }
  i += if is_flow { 9 } else { 5 }
  i = skip_inline_ws(src, i, n)
  let (dir, next) = parse_direction_word(src, i, n)
  let g = new_graph()
  g.direction = dir
  let after = skip_inline_ws(src, next, n)
  i = if after < n && code_at(src, after) == 59 {
    after
  } else {
    skip_to_line_end(src, next, n)
  }
  while true {
    i = skip_statement_start(src, i, n)
    if i >= n {
      break
    }
    let first = code_at(src, i)
    if first == 115 {
      // 's': subgraph, style
      if match_keyword(src, i, "subgraph", n) {
        i = parse_subgraph(g, src, i + 8, n)
        continue
      }
      if match_keyword(src, i, "style", n) {
        i = skip_to_line_end(src, i, n)
        continue
      }
    } else if first == 101 {
      // 'e': end
      if match_keyword(src, i, "end", n) {
        let cur = g.current_group
        if cur >= 0 {
          g.current_group = g.group_parent[cur]
        }
        i += 3
        continue
      }
    } else if first == 100 {
      // 'd': direction
      if match_keyword(src, i, "direction", n) {
        i = skip_to_line_end(src, i, n)
        continue
      }
    } else if first == 99 {
      // 'c': classDef, class, click
      if match_keyword(src, i, "classDef", n) ||
        match_keyword(src, i, "class", n) ||
        match_keyword(src, i, "click", n) {
        i = skip_to_line_end(src, i, n)
        continue
      }
    } else if first == 108 {
      // 'l': linkStyle
      if match_keyword(src, i, "linkStyle", n) {
        i = skip_to_line_end(src, i, n)
        continue
      }
    } else if first == 97 {
      // 'a': accTitle, accDescr
      if match_keyword(src, i, "accTitle", n) ||
        match_keyword(src, i, "accDescr", n) {
        i = skip_to_line_end(src, i, n)
        continue
      }
    }
    i = parse_statement(g, src, i, n)
  }
  g
}
