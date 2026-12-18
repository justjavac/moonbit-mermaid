// SVG rendering for the laid-out flowchart.
//
// Shapes are drawn in local coordinates inside a translated group, edges are
// cubic Beziers through rank dummy points, and arrowheads are explicit paths
// so the output needs no <defs> or marker ids and stays self-contained.

///|
const ROOT_STYLE : String = "max-width:100%;height:auto;font-family:var(--mermaid-font,'trebuchet ms',verdana,arial,sans-serif);--mm-bg:var(--mermaid-bg,#ffffff);--mm-fg:var(--mermaid-fg,#333333);--mm-line:var(--mermaid-line,#333333);--mm-node-fill:var(--mermaid-node-fill,#ECECFF);--mm-node-border:var(--mermaid-node-border,#9370DB);--mm-label-bg:var(--mermaid-label-bg,#e8e8e8);--mm-cluster-fill:var(--mermaid-cluster-fill,#ffffde);--mm-cluster-border:var(--mermaid-cluster-border,#aaaa33);"

///|
const DIGIT_PAIRS : String = "00010203040506070809101112131415161718192021222324252627282930313233343536373839404142434445464748495051525354555657585960616263646566676869707172737475767778798081828384858687888990919293949596979899"

///|
fn write_two(sb : StringBuilder, n : Int32) -> Unit {
  let i = n * 2
  sb.write_char(DIGIT_PAIRS.unsafe_get(i).to_int().unsafe_to_char())
  sb.write_char(DIGIT_PAIRS.unsafe_get(i + 1).to_int().unsafe_to_char())
}

///|
fn write_uint(sb : StringBuilder, n : Int32) -> Unit {
  if n >= 10000 {
    write_uint(sb, n / 10000)
    let r = n % 10000
    write_two(sb, r / 100)
    write_two(sb, r % 100)
  } else if n >= 100 {
    write_uint(sb, n / 100)
    write_two(sb, n % 100)
  } else if n >= 10 {
    write_two(sb, n)
  } else {
    sb.write_char((48 + n).unsafe_to_char())
  }
}

///|
fn write_num(sb : StringBuilder, v : Double) -> Unit {
  let n = (v * 100.0).round().to_int()
  if n == 0 {
    sb.write_char('0')
    return
  }
  let mut m = n
  if m < 0 {
    sb.write_char('-')
    m = -m
  }
  let q = m / 100
  let r = m % 100
  if q > 0 {
    write_uint(sb, q)
  } else if r != 0 {
    sb.write_char('0')
  }
  if r != 0 {
    sb.write_char('.')
    if r < 10 {
      sb.write_char('0')
    }
    let tens = r / 10
    if tens > 0 {
      sb.write_char((48 + tens).unsafe_to_char())
    }
    let ones = r % 10
    if ones != 0 {
      sb.write_char((48 + ones).unsafe_to_char())
    }
  }
}

///|
fn write_xy(sb : StringBuilder, x : Double, y : Double) -> Unit {
  write_num(sb, x)
  sb.write_string(",")
  write_num(sb, y)
}

///|
fn draw_arrow(
  sb : StringBuilder,
  marker : Int32,
  tip_x : Double,
  tip_y : Double,
  dir_x : Double,
  dir_y : Double,
) -> Unit {
  if marker == ARROW_NONE {
    return
  }
  let nx = -dir_y
  let ny = dir_x
  if marker == ARROW_POINT {
    let bx = tip_x - dir_x * 9.0
    let by = tip_y - dir_y * 9.0
    let b1x = bx + nx * 4.5
    let b1y = by + ny * 4.5
    let b2x = bx - nx * 4.5
    let b2y = by - ny * 4.5
    sb.write_string("<path class=\"arrow\" d=\"M")
    write_xy(sb, tip_x, tip_y)
    sb.write_string(" L")
    write_xy(sb, b1x, b1y)
    sb.write_string(" L")
    write_xy(sb, b2x, b2y)
    sb.write_string(" Z\" fill=\"var(--mm-line,#333333)\"/>")
  } else if marker == ARROW_CIRCLE {
    let cx = tip_x - dir_x * 5.0
    let cy = tip_y - dir_y * 5.0
    sb.write_string("<circle class=\"arrow\" cx=\"")
    write_num(sb, cx)
    sb.write_string("\" cy=\"")
    write_num(sb, cy)
    sb.write_string(
      "\" r=\"4\" fill=\"var(--mm-bg,#ffffff)\" stroke=\"var(--mm-line,#333333)\" stroke-width=\"1.5\"/>",
    )
  } else if marker == ARROW_CROSS {
    let cx = tip_x - dir_x * 5.0
    let cy = tip_y - dir_y * 5.0
    let ax = cx - nx * 4.0
    let ay = cy - ny * 4.0
    let bx = cx + nx * 4.0
    let by = cy + ny * 4.0
    sb.write_string("<path class=\"arrow\" d=\"M")
    write_xy(sb, ax, ay)
    sb.write_string(" L")
    write_xy(sb, bx, by)
    let cx2 = cx - dir_x * 4.0
    let cy2 = cy - dir_y * 4.0
    let dx2 = cx + dir_x * 4.0
    let dy2 = cy + dir_y * 4.0
    sb.write_string(" M")
    write_xy(sb, cx2, cy2)
    sb.write_string(" L")
    write_xy(sb, dx2, dy2)
    sb.write_string(
      "\" fill=\"none\" stroke=\"var(--mm-line,#333333)\" stroke-width=\"1.5\"/>",
    )
  }
}

///|
fn draw_label_box(
  sb : StringBuilder,
  lines : Array[String],
  max_w : Double,
  cx : Double,
  cy : Double,
  font_size : Int32,
  line_height : Double,
  pad_x : Double,
  pad_y : Double,
  with_border : Bool,
) -> Unit {
  let box_w = max_w + 2.0 * pad_x
  let box_h = lines.length().to_double() * line_height + 2.0 * pad_y
  let rx = cx - box_w / 2.0
  let ry = cy - box_h / 2.0
  sb.write_string("<rect x=\"")
  write_num(sb, rx)
  sb.write_string("\" y=\"")
  write_num(sb, ry)
  sb.write_string("\" width=\"")
  write_num(sb, box_w)
  sb.write_string("\" height=\"")
  write_num(sb, box_h)
  sb.write_string("\" rx=\"2\" fill=\"var(--mm-label-bg,#e8e8e8)\"")
  if with_border {
    sb.write_string(
      " stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1\"",
    )
  }
  sb.write_string("/>")
  let top = cy - box_h / 2.0 + pad_y
  let shift = font_size.to_double() * 0.35
  let font_str = font_size.to_string()
  let mut i = 0
  while i < lines.length() {
    let y = top + line_height * (i.to_double() + 0.5) + shift
    sb.write_string("<text class=\"edgeLabelText\" x=\"")
    write_num(sb, cx)
    sb.write_string("\" y=\"")
    write_num(sb, y)
    sb.write_string("\" text-anchor=\"middle\" font-size=\"")
    sb.write_string(font_str)
    sb.write_string("\" fill=\"var(--mm-fg,#333333)\">")
    sb.write_string(escape_xml(lines[i]))
    sb.write_string("</text>")
    i += 1
  }
}

///|
fn draw_edge_label(
  sb : StringBuilder,
  lay : Layout,
  e : Int32,
  cx : Double,
  cy : Double,
) -> Unit {
  let lines = lay.edge_label_lines[e]
  if lines.length() == 0 {
    return
  }
  let lh = lay.edge_font_size.to_double() * 1.25
  draw_label_box(
    sb,
    lines,
    lay.edge_label_w[e],
    cx,
    cy,
    lay.edge_font_size,
    lh,
    6.0,
    2.0,
    false,
  )
}

///|
fn draw_self_loop(
  sb : StringBuilder,
  g : Graph,
  lay : Layout,
  e : Int32,
) -> Unit {
  let v = g.edge_tail[e]
  let cx = lay.sx[v]
  let cy = lay.sy[v]
  let w = lay.dw[v]
  let h = lay.dh[v]
  let x0 = cx + w / 2.0
  let y0 = cy - (if h / 4.0 < 10.0 { h / 4.0 } else { 10.0 })
  let y1 = cy + (if h / 4.0 < 10.0 { h / 4.0 } else { 10.0 })
  let reach = 30.0
  let style = g.edge_style[e]
  let marker = g.edge_arrow_end[e]
  let trim = if marker != ARROW_NONE { 8.0 } else { 0.0 }
  let ex = x0 + trim
  sb.write_string("<path class=\"edge\" d=\"M")
  write_xy(sb, x0, y0)
  sb.write_string(" C")
  write_xy(sb, x0 + reach, y0 - reach * 0.6)
  sb.write_string(" ")
  write_xy(sb, ex + reach, y1 + reach * 0.6)
  sb.write_string(" ")
  write_xy(sb, ex, y1)
  sb.write_string(
    "\" fill=\"none\" stroke=\"var(--mm-line,#333333)\" stroke-width=\"",
  )
  if style == STYLE_THICK {
    sb.write_string("3")
  } else {
    sb.write_string("1.5")
  }
  sb.write_string("\"")
  if style == STYLE_DOTTED {
    sb.write_string(" stroke-dasharray=\"4 4\"")
  }
  sb.write_string("/>")
  if marker != ARROW_NONE {
    draw_arrow(sb, marker, x0, y1, -1.0, 0.0)
  }
  if g.edge_label[e] != "" {
    draw_edge_label(sb, lay, e, cx + w / 2.0 + reach + 16.0, cy)
  }
}

///|
fn draw_edges(sb : StringBuilder, g : Graph, lay : Layout) -> Unit {
  let m = g.edge_tail.length()
  let mut max_pts = 2
  let mut e = 0
  while e < m {
    let len = lay.edge_chain_start[e + 1] - lay.edge_chain_start[e]
    if len > max_pts {
      max_pts = len
    }
    e += 1
  }
  let px = Array::make(max_pts + 1, 0.0)
  let py = Array::make(max_pts + 1, 0.0)
  let dir = lay.dir
  let horiz = dir == DIR_LR || dir == DIR_RL
  let mut fdx = 0.0
  let mut fdy = 0.0
  if dir == DIR_TD {
    fdy = 1.0
  } else if dir == DIR_BT {
    fdy = -1.0
  } else if dir == DIR_LR {
    fdx = 1.0
  } else {
    fdx = -1.0
  }
  e = 0
  while e < m {
    let style = g.edge_style[e]
    if style == STYLE_INVISIBLE {
      e += 1
      continue
    }
    let ta = g.edge_tail[e]
    let hb = g.edge_head[e]
    if ta == hb {
      draw_self_loop(sb, g, lay, e)
      e += 1
      continue
    }
    let c0 = lay.edge_chain_start[e]
    let c1 = lay.edge_chain_start[e + 1]
    let first = lay.edge_chain[c0]
    let last = lay.edge_chain[c1 - 1]
    let mut cnt = 0
    // Start boundary: exit the first node along the flow direction.
    let half0 = if horiz { lay.dw[first] / 2.0 } else { lay.dh[first] / 2.0 }
    px[0] = lay.sx[first] + fdx * half0
    py[0] = lay.sy[first] + fdy * half0
    cnt = 1
    let mut k = c0 + 1
    while k < c1 - 1 {
      let v = lay.edge_chain[k]
      px[cnt] = lay.sx[v]
      py[cnt] = lay.sy[v]
      cnt += 1
      k += 1
    }
    // End boundary: enter the last node from the flow side.
    let half1 = if horiz { lay.dw[last] / 2.0 } else { lay.dh[last] / 2.0 }
    px[cnt] = lay.sx[last] - fdx * half1
    py[cnt] = lay.sy[last] - fdy * half1
    cnt += 1
    let rev = lay.edge_reversed[e]
    let marker_start = if rev {
      g.edge_arrow_end[e]
    } else {
      g.edge_arrow_start[e]
    }
    let marker_end = if rev {
      g.edge_arrow_start[e]
    } else {
      g.edge_arrow_end[e]
    }
    let start_tip_x = px[0]
    let start_tip_y = py[0]
    let end_tip_x = px[cnt - 1]
    let end_tip_y = py[cnt - 1]
    if marker_start != ARROW_NONE {
      px[0] += fdx * 8.0
      py[0] += fdy * 8.0
    }
    if marker_end != ARROW_NONE {
      px[cnt - 1] -= fdx * 8.0
      py[cnt - 1] -= fdy * 8.0
    }
    sb.write_string("<path class=\"edge\" d=\"M")
    write_xy(sb, px[0], py[0])
    let mut seg = 1
    while seg < cnt {
      let ax = px[seg - 1]
      let ay = py[seg - 1]
      let bx = px[seg]
      let by = py[seg]
      let mut c1x = ax
      let mut c1y = ay
      let mut c2x = bx
      let mut c2y = by
      if horiz {
        let dx = (bx - ax) * 0.5
        c1x = ax + dx
        c2x = bx - dx
      } else {
        let dy = (by - ay) * 0.5
        c1y = ay + dy
        c2y = by - dy
      }
      sb.write_string(" C")
      write_xy(sb, c1x, c1y)
      sb.write_string(" ")
      write_xy(sb, c2x, c2y)
      sb.write_string(" ")
      write_xy(sb, bx, by)
      seg += 1
    }
    sb.write_string(
      "\" fill=\"none\" stroke=\"var(--mm-line,#333333)\" stroke-width=\"",
    )
    if style == STYLE_THICK {
      sb.write_string("3")
    } else {
      sb.write_string("1.5")
    }
    sb.write_string("\"")
    if style == STYLE_DOTTED {
      sb.write_string(" stroke-dasharray=\"4 4\"")
    }
    sb.write_string("/>")
    if marker_start != ARROW_NONE {
      draw_arrow(sb, marker_start, start_tip_x, start_tip_y, -fdx, -fdy)
    }
    if marker_end != ARROW_NONE {
      draw_arrow(sb, marker_end, end_tip_x, end_tip_y, fdx, fdy)
    }
    e += 1
  }
}

///|
fn draw_shape(
  sb : StringBuilder,
  shape : Int32,
  w : Double,
  h : Double,
) -> Unit {
  let hw = w / 2.0
  let hh = h / 2.0
  if shape == SHAPE_TEXT {
    return
  }
  if shape == SHAPE_RECT || shape == SHAPE_ROUNDED || shape == SHAPE_STADIUM {
    let rx = if shape == SHAPE_STADIUM {
      hh
    } else if shape == SHAPE_ROUNDED {
      if hh < 12.0 {
        hh
      } else {
        12.0
      }
    } else {
      4.0
    }
    sb.write_string("<rect x=\"")
    write_num(sb, -hw)
    sb.write_string("\" y=\"")
    write_num(sb, -hh)
    sb.write_string("\" width=\"")
    write_num(sb, w)
    sb.write_string("\" height=\"")
    write_num(sb, h)
    sb.write_string("\" rx=\"")
    write_num(sb, rx)
    sb.write_string(
      "\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
  } else if shape == SHAPE_SUBROUTINE {
    sb.write_string("<rect x=\"")
    write_num(sb, -hw)
    sb.write_string("\" y=\"")
    write_num(sb, -hh)
    sb.write_string("\" width=\"")
    write_num(sb, w)
    sb.write_string("\" height=\"")
    write_num(sb, h)
    sb.write_string(
      "\" rx=\"4\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
    let ix = hw - 8.0
    sb.write_string("<path d=\"M")
    write_xy(sb, -ix, -hh)
    sb.write_string(" V")
    write_num(sb, hh)
    sb.write_string(" M")
    write_xy(sb, ix, -hh)
    sb.write_string(" V")
    write_num(sb, hh)
    sb.write_string(
      "\" fill=\"none\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
  } else if shape == SHAPE_CYLINDER {
    let ry = w / 14.0
    let ry = if ry < 6.0 { 6.0 } else if ry > 12.0 { 12.0 } else { ry }
    let top = -hh + ry
    let bot = hh - ry
    sb.write_string("<path d=\"M")
    write_xy(sb, -hw, top)
    sb.write_string(" L")
    write_xy(sb, -hw, bot)
    sb.write_string(" A")
    write_num(sb, hw)
    sb.write_string(",")
    write_num(sb, ry)
    sb.write_string(" 0 0 0 ")
    write_xy(sb, hw, bot)
    sb.write_string(" L")
    write_xy(sb, hw, top)
    sb.write_string(
      " Z\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
    sb.write_string("<ellipse cx=\"0\" cy=\"")
    write_num(sb, top)
    sb.write_string("\" rx=\"")
    write_num(sb, hw)
    sb.write_string("\" ry=\"")
    write_num(sb, ry)
    sb.write_string(
      "\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
  } else if shape == SHAPE_CIRCLE || shape == SHAPE_DOUBLE_CIRCLE {
    sb.write_string("<circle cx=\"0\" cy=\"0\" r=\"")
    write_num(sb, hw)
    sb.write_string(
      "\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
    if shape == SHAPE_DOUBLE_CIRCLE {
      sb.write_string("<circle cx=\"0\" cy=\"0\" r=\"")
      write_num(sb, hw - 4.0)
      sb.write_string(
        "\" fill=\"none\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
      )
    }
  } else if shape == SHAPE_DIAMOND {
    sb.write_string("<polygon points=\"")
    write_xy(sb, 0.0, -hh)
    sb.write_string(" ")
    write_xy(sb, hw, 0.0)
    sb.write_string(" ")
    write_xy(sb, 0.0, hh)
    sb.write_string(" ")
    write_xy(sb, -hw, 0.0)
    sb.write_string(
      "\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
  } else if shape == SHAPE_HEXAGON {
    let inset = if hw * 0.3 < 16.0 { hw * 0.3 } else { 16.0 }
    sb.write_string("<polygon points=\"")
    write_xy(sb, -hw + inset, -hh)
    sb.write_string(" ")
    write_xy(sb, hw - inset, -hh)
    sb.write_string(" ")
    write_xy(sb, hw, 0.0)
    sb.write_string(" ")
    write_xy(sb, hw - inset, hh)
    sb.write_string(" ")
    write_xy(sb, -hw + inset, hh)
    sb.write_string(" ")
    write_xy(sb, -hw, 0.0)
    sb.write_string(
      "\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
  } else if shape == SHAPE_FLAG {
    sb.write_string("<polygon points=\"")
    write_xy(sb, -hw, -hh)
    sb.write_string(" ")
    write_xy(sb, hw, -hh)
    sb.write_string(" ")
    write_xy(sb, hw - 14.0, 0.0)
    sb.write_string(" ")
    write_xy(sb, hw, hh)
    sb.write_string(" ")
    write_xy(sb, -hw, hh)
    sb.write_string(
      "\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
  } else if shape == SHAPE_LEAN_RIGHT || shape == SHAPE_LEAN_LEFT {
    let off = if hh * 0.4 < 16.0 { hh * 0.4 } else { 16.0 }
    sb.write_string("<polygon points=\"")
    if shape == SHAPE_LEAN_RIGHT {
      write_xy(sb, -hw + off, -hh)
      sb.write_string(" ")
      write_xy(sb, hw, -hh)
      sb.write_string(" ")
      write_xy(sb, hw - off, hh)
      sb.write_string(" ")
      write_xy(sb, -hw, hh)
    } else {
      write_xy(sb, -hw, -hh)
      sb.write_string(" ")
      write_xy(sb, hw - off, -hh)
      sb.write_string(" ")
      write_xy(sb, hw, hh)
      sb.write_string(" ")
      write_xy(sb, -hw + off, hh)
    }
    sb.write_string(
      "\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
  } else {
    // Trapezoids.
    let off = if hw * 0.35 < 18.0 { hw * 0.35 } else { 18.0 }
    sb.write_string("<polygon points=\"")
    if shape == SHAPE_TRAPEZOID {
      write_xy(sb, -hw + off, -hh)
      sb.write_string(" ")
      write_xy(sb, hw - off, -hh)
      sb.write_string(" ")
      write_xy(sb, hw, hh)
      sb.write_string(" ")
      write_xy(sb, -hw, hh)
    } else {
      write_xy(sb, -hw, -hh)
      sb.write_string(" ")
      write_xy(sb, hw, -hh)
      sb.write_string(" ")
      write_xy(sb, hw - off, hh)
      sb.write_string(" ")
      write_xy(sb, -hw + off, hh)
    }
    sb.write_string(
      "\" fill=\"var(--mm-node-fill,#ECECFF)\" stroke=\"var(--mm-node-border,#9370DB)\" stroke-width=\"1.5\"/>",
    )
  }
}

///|
fn draw_nodes(sb : StringBuilder, g : Graph, lay : Layout) -> Unit {
  let font = lay.font_size
  let shift = font.to_double() * 0.35
  let font_str = font.to_string()
  let mut i = 0
  let real = lay.n_real
  while i < real {
    let cx = lay.sx[i]
    let cy = lay.sy[i]
    let w = lay.dw[i]
    let h = lay.dh[i]
    sb.write_string("<g class=\"node\" id=\"flowchart-")
    sb.write_string(escape_xml(g.node_ids[i]))
    sb.write_string("-")
    write_uint(sb, i)
    sb.write_string("\" transform=\"translate(")
    write_num(sb, cx)
    sb.write_string(",")
    write_num(sb, cy)
    sb.write_string(")\">")
    draw_shape(sb, g.node_shapes[i], w, h)
    let lines = lay.node_lines[i]
    let top = -h / 2.0
    let mut li = 0
    while li < lines.length() {
      let y = top + lay.line_height * (li.to_double() + 0.5) + shift
      sb.write_string("<text class=\"nodeLabel\" x=\"0\" y=\"")
      write_num(sb, y)
      sb.write_string("\" text-anchor=\"middle\" font-size=\"")
      sb.write_string(font_str)
      sb.write_string("\" fill=\"var(--mm-fg,#333333)\">")
      sb.write_string(escape_xml(lines[li]))
      sb.write_string("</text>")
      li += 1
    }
    sb.write_string("</g>")
    i += 1
  }
}

///|
fn draw_clusters(sb : StringBuilder, g : Graph, lay : Layout) -> Unit {
  let ng = g.group_titles.length()
  if ng == 0 {
    return
  }
  let min_x = Array::make(ng, 1.0e300)
  let min_y = Array::make(ng, 1.0e300)
  let max_x = Array::make(ng, -1.0e300)
  let max_y = Array::make(ng, -1.0e300)
  let mut i = 0
  while i < lay.n_real {
    let grp = g.node_group[i]
    if grp >= 0 {
      let x0 = lay.sx[i] - lay.dw[i] / 2.0
      let x1 = lay.sx[i] + lay.dw[i] / 2.0
      let y0 = lay.sy[i] - lay.dh[i] / 2.0
      let y1 = lay.sy[i] + lay.dh[i] / 2.0
      if x0 < min_x[grp] {
        min_x[grp] = x0
      }
      if x1 > max_x[grp] {
        max_x[grp] = x1
      }
      if y0 < min_y[grp] {
        min_y[grp] = y0
      }
      if y1 > max_y[grp] {
        max_y[grp] = y1
      }
    }
    i += 1
  }
  // Expand parents with their children's boxes.
  let mut gi = ng - 1
  while gi >= 0 {
    let parent = g.group_parent[gi]
    if parent >= 0 && max_x[gi] > min_x[gi] {
      if min_x[gi] < min_x[parent] {
        min_x[parent] = min_x[gi]
      }
      if max_x[gi] > max_x[parent] {
        max_x[parent] = max_x[gi]
      }
      if min_y[gi] < min_y[parent] {
        min_y[parent] = min_y[gi]
      }
      if max_y[gi] > max_y[parent] {
        max_y[parent] = max_y[gi]
      }
    }
    gi -= 1
  }
  let pad = 14.0
  let title_h = lay.line_height
  let font = lay.font_size
  let shift = font.to_double() * 0.35
  let font_str = font.to_string()
  gi = 0
  while gi < ng {
    if max_x[gi] > min_x[gi] {
      let x0 = min_x[gi] - pad
      let y0 = min_y[gi] - pad - title_h - 4.0
      let x1 = max_x[gi] + pad
      let y1 = max_y[gi] + pad
      sb.write_string("<g class=\"cluster\"><rect x=\"")
      write_num(sb, x0)
      sb.write_string("\" y=\"")
      write_num(sb, y0)
      sb.write_string("\" width=\"")
      write_num(sb, x1 - x0)
      sb.write_string("\" height=\"")
      write_num(sb, y1 - y0)
      sb.write_string(
        "\" rx=\"6\" fill=\"var(--mm-cluster-fill,#ffffde)\" stroke=\"var(--mm-cluster-border,#aaaa33)\" stroke-width=\"1\"/>",
      )
      let title = g.group_titles[gi]
      if title != "" {
        sb.write_string("<text class=\"clusterLabel\" x=\"")
        write_num(sb, x0 + 10.0)
        sb.write_string("\" y=\"")
        write_num(sb, y0 + 10.0 + title_h / 2.0 + shift)
        sb.write_string("\" font-size=\"")
        sb.write_string(font_str)
        sb.write_string("\" fill=\"var(--mm-fg,#333333)\">")
        sb.write_string(escape_xml(title))
        sb.write_string("</text>")
      }
      sb.write_string("</g>")
    }
    gi += 1
  }
}

///|
fn draw_svg(g : Graph, lay : Layout, _opt : RenderOptions) -> String {
  let m = g.edge_tail.length()
  let ng = g.group_titles.length()
  let sb = StringBuilder(capacity=1024 + (lay.n_real + m) * 420 + ng * 400)
  sb.write_string(
    "<svg xmlns=\"http://www.w3.org/2000/svg\" class=\"mermaid\" viewBox=\"0 0 ",
  )
  write_num(sb, lay.width)
  sb.write_string(" ")
  write_num(sb, lay.height)
  sb.write_string("\" width=\"")
  write_num(sb, lay.width)
  sb.write_string("\" height=\"")
  write_num(sb, lay.height)
  sb.write_string("\" style=\"")
  sb.write_string(ROOT_STYLE)
  sb.write_string(
    "\" role=\"graphics-document document\" aria-roledescription=\"flowchart-v2\">",
  )
  sb.write_string(
    "<rect width=\"100%\" height=\"100%\" fill=\"var(--mm-bg,#ffffff)\"/>",
  )
  draw_clusters(sb, g, lay)
  draw_edges(sb, g, lay)
  draw_nodes(sb, g, lay)
  // Edge labels on top of everything.
  let mut e = 0
  while e < m {
    let style = g.edge_style[e]
    if style != STYLE_INVISIBLE {
      let node = lay.edge_label_node[e]
      if node >= 0 {
        draw_edge_label(sb, lay, e, lay.sx[node], lay.sy[node])
      } else if g.edge_tail[e] == g.edge_head[e] {
        // Self-loop labels are drawn inside draw_self_loop.
      }
    }
    e += 1
  }
  sb.write_string("</svg>")
  sb.to_string()
}

///|
/// Parse `text` as a Mermaid flowchart and render it to an SVG document.
///
/// Raises `MermaidError` when the source is not a supported diagram or has
/// malformed syntax.
pub fn render(text : String) -> String raise MermaidError {
  render_with(text, RenderOptions::new())
}

///|
/// Render `text` with custom layout options.
pub fn render_with(
  text : String,
  options : RenderOptions,
) -> String raise MermaidError {
  let g = parse_flowchart(text)
  let lay = compute_layout(g, options)
  draw_svg(g, lay, options)
}
