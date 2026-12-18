// Text measurement and small text utilities.
//
// Widths are estimated from the same Arial advance tables Pele uses (in
// thousandths of an em), so layout works without a DOM or canvas and is
// deterministic across native, wasm-gc and js.

///|
let arial_regular : FixedArray[Int32] = [
  278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278,
  556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556,
  1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778,
  667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556,
  333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556,
  556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584,
]

///|
let arial_bold : FixedArray[Int32] = [
  278, 333, 474, 556, 556, 889, 722, 238, 333, 333, 389, 584, 278, 333, 278, 278,
  556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 333, 333, 584, 584, 584, 611,
  975, 722, 722, 722, 722, 667, 611, 778, 722, 278, 556, 722, 611, 833, 722, 778,
  667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 333, 278, 333, 584, 556,
  333, 556, 611, 556, 611, 556, 333, 611, 611, 278, 278, 556, 278, 889, 611, 611,
  611, 611, 389, 556, 333, 611, 556, 778, 556, 556, 500, 389, 280, 389, 584,
]

///|
fn is_wide(c : Int32) -> Bool {
  (c >= 0x1100 && c <= 0x115F) ||
  (c >= 0x2E80 && c <= 0xA4CF) ||
  (c >= 0xAC00 && c <= 0xD7A3) ||
  (c >= 0xF900 && c <= 0xFAFF) ||
  (c >= 0xFE30 && c <= 0xFE4F) ||
  (c >= 0xFF00 && c <= 0xFF60) ||
  (c >= 0xFFE0 && c <= 0xFFE6)
}

///|
fn is_zero_width(c : Int32) -> Bool {
  c == 0xAD ||
  (c >= 0x300 && c <= 0x36F) ||
  (c >= 0x200B && c <= 0x200F) ||
  (c >= 0xDC00 && c <= 0xDFFF) ||
  (c >= 0xFE00 && c <= 0xFE0F) ||
  c == 0xFEFF
}

///|
/// Width of `text` in thousandths of an em.
fn text_units(text : String, bold : Bool) -> Int32 {
  let table = if bold { arial_bold } else { arial_regular }
  let n = text.length()
  let mut units = 0
  let mut i = 0
  while i < n {
    let c = text.unsafe_get(i).to_int()
    if c < 32 {
      i += 1
      continue
    }
    if c < 127 {
      units += table[c - 32]
    } else if is_zero_width(c) {
      // no advance
    } else if is_wide(c) {
      units += 1000
    } else if c >= 0xD800 && c <= 0xDBFF {
      // High surrogate: count the pair once as a wide glyph.
      units += 1000
      if i + 1 < n && text.unsafe_get(i + 1).to_int() >= 0xDC00 {
        i += 1
      }
    } else {
      units += 580
    }
    i += 1
  }
  units
}

///|
fn measure_width(text : String, font_size : Int32, bold : Bool) -> Double {
  text_units(text, bold).to_double() * font_size.to_double() / 1000.0
}

///|
/// Metrics of a label after `<br>` line splitting.
priv struct LabelMetrics {
  lines : Array[String]
  widths : Array[Double]
  width : Double
  height : Double
}

///|
fn match_br(s : String, i : Int32, n : Int32) -> Int32 {
  // Returns the index after `<br>` / `<br/>` / `<br />`, or -1.
  if i + 3 >= n || s.unsafe_get(i).to_int() != 60 {
    return -1
  }
  let c1 = s.unsafe_get(i + 1).to_int()
  let c2 = s.unsafe_get(i + 2).to_int()
  if (c1 != 98 && c1 != 66) || (c2 != 114 && c2 != 82) {
    return -1
  }
  let mut j = i + 3
  while j < n && s.unsafe_get(j).to_int() == 32 {
    j += 1
  }
  if j < n && s.unsafe_get(j).to_int() == 47 {
    j += 1
  }
  if j < n && s.unsafe_get(j).to_int() == 62 {
    return j + 1
  }
  -1
}

///|
fn split_lines(text : String) -> Array[String] {
  let lines : Array[String] = []
  let n = text.length()
  let mut start = 0
  let mut i = 0
  while i < n {
    let c = text.unsafe_get(i).to_int()
    if c == 10 {
      lines.push(text[start:i].to_owned())
      i += 1
      start = i
    } else if c == 60 {
      let next = match_br(text, i, n)
      if next >= 0 {
        lines.push(text[start:i].to_owned())
        i = next
        start = i
      } else {
        i += 1
      }
    } else {
      i += 1
    }
  }
  lines.push(text[start:n].to_owned())
  lines
}

///|
fn measure_label(text : String, font_size : Int32, bold : Bool) -> LabelMetrics {
  let lines = split_lines(text)
  let widths : Array[Double] = []
  let mut max_w = 0.0
  for line in lines {
    let w = measure_width(line, font_size, bold)
    widths.push(w)
    if w > max_w {
      max_w = w
    }
  }
  let line_height = font_size.to_double() * 1.25
  let height = line_height * lines.length().to_double()
  let _ = line_height
  { lines, widths, width: max_w, height, }
}

///|
/// Node box size for a shape and text metrics, matching Pele's padding.
fn shape_size(shape : Int32, tw : Double, th : Double) -> (Double, Double) {
  match shape {
    SHAPE_TEXT => (tw, th)
    SHAPE_CIRCLE => {
      let d = if tw + 36.0 > th + 24.0 { tw + 36.0 } else { th + 24.0 }
      let d = if d < 44.0 { 44.0 } else { d }
      (d, d)
    }
    SHAPE_DOUBLE_CIRCLE => {
      let d = if tw + 48.0 > th + 36.0 { tw + 48.0 } else { th + 36.0 }
      let d = if d < 52.0 { 52.0 } else { d }
      (d, d)
    }
    SHAPE_DIAMOND => {
      let w = if tw * 1.6 + 32.0 > 64.0 { tw * 1.6 + 32.0 } else { 64.0 }
      let h = if th * 1.6 + 24.0 > 56.0 { th * 1.6 + 24.0 } else { 56.0 }
      (w, h)
    }
    SHAPE_STADIUM => {
      let h = th + 24.0
      let w = tw + h * 0.5 + 28.0
      (if w < 56.0 { 56.0 } else { w }, h)
    }
    SHAPE_CYLINDER => {
      let w = if tw + 36.0 > 56.0 { tw + 36.0 } else { 56.0 }
      let ry = if w / 14.0 < 6.0 {
        6.0
      } else if w / 14.0 > 12.0 {
        12.0
      } else {
        w / 14.0
      }
      (w, th + 24.0 + 2.0 * ry)
    }
    SHAPE_HEXAGON =>
      (if tw + 48.0 > 64.0 { tw + 48.0 } else { 64.0 }, th + 24.0)
    SHAPE_FLAG => (if tw + 44.0 > 64.0 { tw + 44.0 } else { 64.0 }, th + 24.0)
    SHAPE_LEAN_RIGHT | SHAPE_LEAN_LEFT =>
      (if tw + 44.0 > 64.0 { tw + 44.0 } else { 64.0 }, th + 24.0)
    SHAPE_TRAPEZOID | SHAPE_TRAPEZOID_ALT =>
      (if tw + 52.0 > 72.0 { tw + 52.0 } else { 72.0 }, th + 24.0)
    SHAPE_SUBROUTINE => (tw + 52.0, th + 24.0)
    _ => {
      let w = if tw + 36.0 > 48.0 { tw + 36.0 } else { 48.0 }
      (w, th + 24.0)
    }
  }
}

///|
/// Format a coordinate with at most two decimal places, using integer
/// arithmetic to avoid slow double-to-string conversion.
fn fmt_num(v : Double) -> String {
  let n = (v * 100.0).round().to_int()
  if n == 0 {
    return "0"
  }
  let neg = n < 0
  let m = if neg { -n } else { n }
  let q = m / 100
  let r = m % 100
  let sign = if neg { "-" } else { "" }
  if r == 0 {
    sign + q.to_string()
  } else if r % 10 == 0 {
    sign + q.to_string() + "." + (r / 10).to_string()
  } else if r < 10 {
    sign + q.to_string() + ".0" + r.to_string()
  } else {
    sign + q.to_string() + "." + r.to_string()
  }
}

///|
/// Escape text for XML character data and attribute values.
fn escape_xml(s : String) -> String {
  let n = s.length()
  let mut needs = false
  let mut i = 0
  while i < n {
    let c = s.unsafe_get(i).to_int()
    if c == 38 || c == 60 || c == 62 || c == 34 {
      needs = true
      break
    }
    i += 1
  }
  if !needs {
    return s
  }
  let sb = StringBuilder(capacity=n + 8)
  let mut i = 0
  while i < n {
    let c = s.unsafe_get(i).to_int()
    if c == 38 {
      sb.write_string("&amp;")
    } else if c == 60 {
      sb.write_string("&lt;")
    } else if c == 62 {
      sb.write_string("&gt;")
    } else if c == 34 {
      sb.write_string("&quot;")
    } else {
      sb.write_char(c.unsafe_to_char())
    }
    i += 1
  }
  sb.to_string()
}

///|
fn hex_val(c : Int32) -> Int32 {
  if c >= 48 && c <= 57 {
    c - 48
  } else if c >= 65 && c <= 70 {
    c - 55
  } else if c >= 97 && c <= 102 {
    c - 87
  } else {
    -1
  }
}

///|
/// Decode the common HTML entities Mermaid accepts in labels.
fn decode_entities(s : String) -> String {
  if !s.contains("&") {
    return s
  }
  let n = s.length()
  let sb = StringBuilder(capacity=n)
  let mut i = 0
  while i < n {
    let c = s.unsafe_get(i).to_int()
    if c == 38 {
      // Find ';' within a short window.
      let mut j = i + 1
      let limit = if i + 12 < n { i + 12 } else { n }
      while j < limit && s.unsafe_get(j).to_int() != 59 {
        j += 1
      }
      if j < limit && s.unsafe_get(j).to_int() == 59 {
        let body = s[i + 1:j].to_owned()
        let mut handled = true
        if body == "amp" {
          sb.write_char('&')
        } else if body == "lt" {
          sb.write_char('<')
        } else if body == "gt" {
          sb.write_char('>')
        } else if body == "quot" {
          sb.write_char('"')
        } else if body == "apos" || body == "#39" {
          sb.write_char('\'')
        } else if body == "nbsp" {
          sb.write_char('\u{00A0}')
        } else if body.length() > 1 && body.unsafe_get(0).to_int() == 35 {
          // Numeric entity: &#123; or &#x1F;
          let mut val = 0
          let mut ok = true
          if body.length() > 2 &&
            (
              body.unsafe_get(1).to_int() == 120 ||
              body.unsafe_get(1).to_int() == 88
            ) {
            let mut k = 2
            while k < body.length() {
              let d = hex_val(body.unsafe_get(k).to_int())
              if d < 0 {
                ok = false
                break
              }
              val = val * 16 + d
              k += 1
            }
          } else {
            let mut k = 1
            while k < body.length() {
              let d = body.unsafe_get(k).to_int() - 48
              if d < 0 || d > 9 {
                ok = false
                break
              }
              val = val * 10 + d
              k += 1
            }
          }
          if ok && val > 0 && val <= 0x10FFFF {
            sb.write_char(val.unsafe_to_char())
          } else {
            handled = false
          }
        } else {
          handled = false
        }
        if handled {
          i = j + 1
          continue
        }
      }
    }
    sb.write_char(c.unsafe_to_char())
    i += 1
  }
  sb.to_string()
}
