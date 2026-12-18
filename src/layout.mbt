// Layered (Sugiyama-style) layout for flowcharts.
//
// The pipeline is:
//   1. measure labels and node boxes
//   2. break cycles by reversing DFS back edges
//   3. rank nodes by longest path (Kahn topological order)
//   4. split every edge into rank-to-rank segments with dummy nodes, placing
//      edge labels in the middle rank
//   5. reduce crossings with alternating barycenter sweeps, keeping the best
//   6. assign x coordinates with pooled-adjacent-violators compaction
//
// All hot data lives in flat arrays indexed by node id; no per-node objects
// or hash maps are allocated after parsing.

///|
priv struct Layout {
  dir : Int32
  n_real : Int32
  width : Double
  height : Double
  font_size : Int32
  edge_font_size : Int32
  line_height : Double
  node_lines : Array[Array[String]]
  edge_label_lines : Array[Array[String]]
  edge_label_w : Array[Double]
  edge_chain_start : Array[Int32]
  edge_chain : Array[Int32]
  edge_label_node : Array[Int32]
  edge_reversed : Array[Bool]
  sx : Array[Double]
  sy : Array[Double]
  dw : Array[Double]
  dh : Array[Double]
}

///|
fn count_crossings(
  layer_start : Array[Int32],
  layer_nodes : Array[Int32],
  pos : Array[Int32],
  succ_start : Array[Int32],
  succ_to : Array[Int32],
  max_rank : Int32,
  bit : Array[Int32],
  targets : Array[Int32],
) -> Int32 {
  let mut total = 0
  let mut r = 0
  while r < max_rank {
    let ns = layer_start[r + 1]
    let ne = layer_start[r + 2]
    let next_len = ne - ns
    if next_len >= 2 {
      let mut z = 0
      while z <= next_len {
        bit[z] = 0
        z += 1
      }
      let mut seen = 0
      let mut i = layer_start[r]
      while i < layer_start[r + 1] {
        let v = layer_nodes[i]
        let s0 = succ_start[v]
        let s1 = succ_start[v + 1]
        let deg = s1 - s0
        if deg > 0 {
          let mut k = s0
          let mut n_t = 0
          while k < s1 {
            targets[n_t] = pos[succ_to[k]] + 1
            n_t += 1
            k += 1
          }
          // Insertion sort: nodes rarely have many outgoing segments.
          let mut a = 1
          while a < n_t {
            let item = targets[a]
            let mut b = a - 1
            while b >= 0 && targets[b] > item {
              targets[b + 1] = targets[b]
              b -= 1
            }
            targets[b + 1] = item
            a += 1
          }
          let mut ti = 0
          while ti < n_t {
            let t = targets[ti]
            let mut q = 0
            let mut idx = t
            while idx > 0 {
              q += bit[idx]
              idx -= idx & -idx
            }
            total += seen - q
            let mut u = t
            while u <= next_len {
              bit[u] += 1
              u += u & -u
            }
            seen += 1
            ti += 1
          }
        }
        i += 1
      }
    }
    r += 1
  }
  total
}

///|
fn reorder_layer(
  layer_nodes : Array[Int32],
  start : Int32,
  end : Int32,
  adj_start : Array[Int32],
  adj_to : Array[Int32],
  pos : Array[Int32],
  bary : Array[Double],
  arr : Array[Int32],
) -> Unit {
  arr.clear()
  let mut i = start
  while i < end {
    let v = layer_nodes[i]
    let a0 = adj_start[v]
    let a1 = adj_start[v + 1]
    let deg = a1 - a0
    let mut key = pos[v].to_double()
    if deg > 0 {
      let mut sum = 0.0
      let mut k = a0
      while k < a1 {
        sum += pos[adj_to[k]].to_double()
        k += 1
      }
      key = sum / deg.to_double()
    }
    bary[v] = key
    arr.push(v)
    i += 1
  }
  arr.sort_by((a, b) => {
    let ka = bary[a]
    let kb = bary[b]
    if ka < kb {
      -1
    } else if ka > kb {
      1
    } else if pos[a] < pos[b] {
      -1
    } else if pos[a] > pos[b] {
      1
    } else {
      0
    }
  })
  let mut j = 0
  i = start
  while i < end {
    let v = arr[j]
    layer_nodes[i] = v
    pos[v] = i - start
    i += 1
    j += 1
  }
}

///|
fn relax_layer(
  layer_nodes : Array[Int32],
  start : Int32,
  end : Int32,
  nw : Array[Double],
  x : Array[Double],
  adj_start : Array[Int32],
  adj_to : Array[Int32],
  node_sep : Double,
  desired : Array[Double],
  bl : Array[Int32],
  br : Array[Int32],
  bcount : Array[Int32],
  bsum : Array[Double],
  brel_last : Array[Double],
  bfirst_w : Array[Double],
  blast_w : Array[Double],
) -> Unit {
  let mut top = -1
  let mut i = start
  while i < end {
    let v = layer_nodes[i]
    let a0 = adj_start[v]
    let a1 = adj_start[v + 1]
    let deg = a1 - a0
    let mut d = x[v]
    if deg > 0 {
      let mut sum = 0.0
      let mut k = a0
      while k < a1 {
        sum += x[adj_to[k]]
        k += 1
      }
      d = sum / deg.to_double()
    }
    desired[v] = d
    top += 1
    bl[top] = i
    br[top] = i
    bcount[top] = 1
    bsum[top] = d
    brel_last[top] = 0.0
    bfirst_w[top] = nw[v]
    blast_w[top] = nw[v]
    while top >= 1 {
      let a = top - 1
      let b = top
      let ca = bsum[a] / bcount[a].to_double()
      let cb = bsum[b] / bcount[b].to_double()
      let a_right = ca + brel_last[a] + blast_w[a] / 2.0
      let b_left = cb - bfirst_w[b] / 2.0
      if a_right + node_sep <= b_left {
        break
      }
      let shift = brel_last[a] + blast_w[a] / 2.0 + node_sep + bfirst_w[b] / 2.0
      bsum[a] = bsum[a] + bsum[b] - bcount[b].to_double() * shift
      bcount[a] += bcount[b]
      brel_last[a] = shift + brel_last[b]
      blast_w[a] = blast_w[b]
      br[a] = br[b]
      top -= 1
    }
    i += 1
  }
  let mut b = 0
  while b <= top {
    let c = bsum[b] / bcount[b].to_double()
    let mut rel = 0.0
    let mut j = bl[b]
    let first = layer_nodes[j]
    x[first] = c
    j += 1
    while j <= br[b] {
      let prev = layer_nodes[j - 1]
      let v = layer_nodes[j]
      rel += nw[prev] / 2.0 + node_sep + nw[v] / 2.0
      x[v] = c + rel
      j += 1
    }
    b += 1
  }
}

///|
fn compute_layout(g : Graph, opt : RenderOptions) -> Layout raise MermaidError {
  let real = g.node_ids.length()
  let m = g.edge_tail.length()
  let font = opt.font_size
  let bold = opt.bold
  let dir = g.direction
  let horizontal = dir == DIR_LR || dir == DIR_RL
  let line_height = font.to_double() * 1.25
  let edge_font = if font > 12 { font - 2 } else { font }
  // Measure real node labels.
  let node_lines : Array[Array[String]] = []
  let disp_w : Array[Double] = []
  let disp_h : Array[Double] = []
  let mut i = 0
  while i < real {
    let lm = measure_label(g.node_labels[i], font, bold)
    let (w, h) = shape_size(g.node_shapes[i], lm.width, lm.height)
    disp_w.push(w)
    disp_h.push(h)
    node_lines.push(lm.lines)
    i += 1
  }
  if real == 0 {
    raise ParseError("Diagram has no nodes")
  }
  // Measure edge labels and decide rank spacing step.
  let edge_label_w : Array[Double] = []
  let edge_label_h : Array[Double] = []
  let edge_label_lines : Array[Array[String]] = []
  let pair_keys : Array[Int32] = []
  let mut any_label = false
  i = 0
  while i < m {
    let lbl = g.edge_label[i]
    if lbl != "" {
      any_label = true
      let lm = measure_label(lbl, edge_font, bold)
      edge_label_w.push(lm.width)
      edge_label_h.push(lm.height)
      edge_label_lines.push(lm.lines)
    } else {
      edge_label_w.push(0.0)
      edge_label_h.push(0.0)
      edge_label_lines.push([])
    }
    let a = g.edge_tail[i]
    let b = g.edge_head[i]
    if a != b {
      pair_keys.push(if a < b { a * real + b } else { b * real + a })
    }
    i += 1
  }
  let sorted_keys = pair_keys.copy()
  sorted_keys.sort()
  let mut has_dup = false
  i = 1
  while i < sorted_keys.length() {
    if sorted_keys[i] == sorted_keys[i - 1] {
      has_dup = true
      break
    }
    i += 1
  }
  let step = if any_label || has_dup { 2 } else { 1 }
  // Build outgoing CSR for DFS cycle breaking.
  let out_deg = Array::make(real, 0)
  let mut non_self = 0
  i = 0
  while i < m {
    let a = g.edge_tail[i]
    if a != g.edge_head[i] {
      out_deg[a] += 1
      non_self += 1
    }
    i += 1
  }
  let out_start = Array::make(real + 1, 0)
  i = 0
  while i < real {
    out_start[i + 1] = out_start[i] + out_deg[i]
    i += 1
  }
  let out_e = Array::make(non_self, 0)
  let out_to = Array::make(non_self, 0)
  let cursor = out_start.copy()
  i = 0
  while i < m {
    let a = g.edge_tail[i]
    let b = g.edge_head[i]
    if a != b {
      let p = cursor[a]
      out_e[p] = i
      out_to[p] = b
      cursor[a] = p + 1
    }
    i += 1
  }
  // Iterative DFS: mark back edges to reverse.
  let reversed = Array::make(m, false)
  let color = Array::make(real, 0)
  let stack_v : Array[Int32] = []
  let stack_i : Array[Int32] = []
  let mut s = 0
  while s < real {
    if color[s] != 0 {
      s += 1
      continue
    }
    color[s] = 1
    stack_v.push(s)
    stack_i.push(out_start[s])
    while stack_v.length() > 0 {
      let top = stack_v.length() - 1
      let v = stack_v[top]
      let cur = stack_i[top]
      if cur < out_start[v + 1] {
        stack_i[top] = cur + 1
        let e = out_e[cur]
        let w = out_to[cur]
        if color[w] == 1 {
          reversed[e] = true
        } else if color[w] == 0 {
          color[w] = 1
          stack_v.push(w)
          stack_i.push(out_start[w])
        }
      } else {
        color[v] = 2
        let _ = stack_v.pop()
        let _ = stack_i.pop()
      }
    }
    s += 1
  }
  // Effective DAG edges for ranking and layout.
  let dag_from = Array::make(non_self, 0)
  let dag_to = Array::make(non_self, 0)
  let dag_e = Array::make(non_self, 0)
  let indeg = Array::make(real, 0)
  let dag_deg = Array::make(real, 0)
  let mut d = 0
  i = 0
  while i < m {
    let ta = g.edge_tail[i]
    let hb = g.edge_head[i]
    if ta != hb {
      let a = if reversed[i] { hb } else { ta }
      let b = if reversed[i] { ta } else { hb }
      dag_from[d] = a
      dag_to[d] = b
      dag_e[d] = i
      indeg[b] += 1
      dag_deg[a] += 1
      d += 1
    }
    i += 1
  }
  let dag_start = Array::make(real + 1, 0)
  i = 0
  while i < real {
    dag_start[i + 1] = dag_start[i] + dag_deg[i]
    i += 1
  }
  let dag_adj_to = Array::make(non_self, 0)
  let dag_adj_e = Array::make(non_self, 0)
  let dag_cur = dag_start.copy()
  d = 0
  while d < non_self {
    let a = dag_from[d]
    let p = dag_cur[a]
    dag_adj_to[p] = dag_to[d]
    dag_adj_e[p] = dag_e[d]
    dag_cur[a] = p + 1
    d += 1
  }
  // Longest-path ranking over topological order.
  let rank_real = Array::make(real, 0)
  let queue = Array::make(real, 0)
  let mut qh = 0
  let mut qt = 0
  i = 0
  while i < real {
    if indeg[i] == 0 {
      queue[qt] = i
      qt += 1
    }
    i += 1
  }
  while qh < qt {
    let u = queue[qh]
    qh += 1
    let p0 = dag_start[u]
    let p1 = dag_start[u + 1]
    let mut p = p0
    while p < p1 {
      let v = dag_adj_to[p]
      let e = dag_adj_e[p]
      let ml = g.edge_minlen[e] * step
      let cand = rank_real[u] + ml
      if cand > rank_real[v] {
        rank_real[v] = cand
      }
      indeg[v] -= 1
      if indeg[v] == 0 {
        queue[qt] = v
        qt += 1
      }
      p += 1
    }
  }
  // Allocate layout arrays, starting with real nodes.
  let nw : Array[Double] = []
  let nh : Array[Double] = []
  let kind : Array[Int32] = []
  let rank : Array[Int32] = []
  let x : Array[Double] = []
  i = 0
  while i < real {
    if horizontal {
      nw.push(disp_h[i])
      nh.push(disp_w[i])
    } else {
      nw.push(disp_w[i])
      nh.push(disp_h[i])
    }
    kind.push(KIND_NODE)
    rank.push(rank_real[i])
    x.push(0.0)
    i += 1
  }
  let mut max_rank = 0
  i = 0
  while i < real {
    if rank_real[i] > max_rank {
      max_rank = rank_real[i]
    }
    i += 1
  }
  // Build edge chains with dummies and label nodes.
  let edge_chain_start : Array[Int32] = []
  let edge_chain : Array[Int32] = []
  let edge_label_node = Array::make(m, -1)
  i = 0
  while i < m {
    edge_chain_start.push(edge_chain.length())
    let ta = g.edge_tail[i]
    let hb = g.edge_head[i]
    if ta == hb {
      edge_chain.push(ta)
    } else {
      let a = if reversed[i] { hb } else { ta }
      let b = if reversed[i] { ta } else { hb }
      let ra = rank[a]
      let rb = rank[b]
      edge_chain.push(a)
      let mut r = ra + 1
      while r < rb {
        let id = nw.length()
        let is_label = edge_label_w[i] > 0.0 && r == (ra + rb) / 2
        if is_label {
          let lw = edge_label_w[i]
          let lh = edge_label_h[i]
          if horizontal {
            nw.push(lh)
            nh.push(lw)
          } else {
            nw.push(lw)
            nh.push(lh)
          }
          kind.push(KIND_LABEL)
          edge_label_node[i] = id
        } else {
          nw.push(0.0)
          nh.push(0.0)
          kind.push(KIND_DUMMY)
        }
        rank.push(r)
        x.push(0.0)
        edge_chain.push(id)
        r += 1
      }
      edge_chain.push(b)
    }
    i += 1
  }
  edge_chain_start.push(edge_chain.length())
  let n = nw.length()
  // Build segment CSR from chains.
  let succ_deg = Array::make(n, 0)
  let pred_deg = Array::make(n, 0)
  let mut seg_count = 0
  i = 0
  while i < m {
    let c0 = edge_chain_start[i]
    let c1 = edge_chain_start[i + 1]
    let mut k = c0
    while k + 1 < c1 {
      let a = edge_chain[k]
      let b = edge_chain[k + 1]
      succ_deg[a] += 1
      pred_deg[b] += 1
      seg_count += 1
      k += 1
    }
    i += 1
  }
  let succ_start = Array::make(n + 1, 0)
  let pred_start = Array::make(n + 1, 0)
  i = 0
  while i < n {
    succ_start[i + 1] = succ_start[i] + succ_deg[i]
    pred_start[i + 1] = pred_start[i] + pred_deg[i]
    i += 1
  }
  let succ_to = Array::make(seg_count, 0)
  let pred_to = Array::make(seg_count, 0)
  let succ_cur = succ_start.copy()
  let pred_cur = pred_start.copy()
  i = 0
  while i < m {
    let c0 = edge_chain_start[i]
    let c1 = edge_chain_start[i + 1]
    let mut k = c0
    while k + 1 < c1 {
      let a = edge_chain[k]
      let b = edge_chain[k + 1]
      let ps = succ_cur[a]
      succ_to[ps] = b
      succ_cur[a] = ps + 1
      let pp = pred_cur[b]
      pred_to[pp] = a
      pred_cur[b] = pp + 1
      k += 1
    }
    i += 1
  }
  // Initial layer order: node index order.
  let layer_count = Array::make(max_rank + 1, 0)
  i = 0
  while i < n {
    layer_count[rank[i]] += 1
    i += 1
  }
  let layer_start = Array::make(max_rank + 2, 0)
  i = 0
  while i <= max_rank {
    layer_start[i + 1] = layer_start[i] + layer_count[i]
    i += 1
  }
  let layer_nodes = Array::make(n, 0)
  let layer_cur = layer_start.copy()
  let pos = Array::make(n, 0)
  i = 0
  while i < n {
    let r = rank[i]
    let p = layer_cur[r]
    layer_nodes[p] = i
    pos[i] = p - layer_start[r]
    layer_cur[r] = p + 1
    i += 1
  }
  // Crossing reduction: alternating barycenter sweeps, keep the best order.
  let bary = Array::make(n, 0.0)
  let best_order = layer_nodes.copy()
  let mut max_layer = 0
  i = 0
  while i <= max_rank {
    let len = layer_start[i + 1] - layer_start[i]
    if len > max_layer {
      max_layer = len
    }
    i += 1
  }
  let cross_bit = Array::make(max_layer + 1, 0)
  let cross_targets = Array::make(n, 0)
  let order_scratch : Array[Int32] = []
  let mut best_cross = count_crossings(
    layer_start, layer_nodes, pos, succ_start, succ_to, max_rank, cross_bit, cross_targets,
  )
  let mut iter = 0
  while iter < 6 && best_cross > 0 {
    if iter % 2 == 0 {
      let mut r = 1
      while r <= max_rank {
        reorder_layer(
          layer_nodes,
          layer_start[r],
          layer_start[r + 1],
          pred_start,
          pred_to,
          pos,
          bary,
          order_scratch,
        )
        r += 1
      }
    } else {
      let mut r = max_rank - 1
      while r >= 0 {
        reorder_layer(
          layer_nodes,
          layer_start[r],
          layer_start[r + 1],
          succ_start,
          succ_to,
          pos,
          bary,
          order_scratch,
        )
        r -= 1
      }
    }
    let c = count_crossings(
      layer_start, layer_nodes, pos, succ_start, succ_to, max_rank, cross_bit, cross_targets,
    )
    if c < best_cross {
      best_cross = c
      i = 0
      while i < n {
        best_order[i] = layer_nodes[i]
        i += 1
      }
    }
    iter += 1
  }
  // Restore the best order.
  i = 0
  while i < n {
    layer_nodes[i] = best_order[i]
    i += 1
  }
  i = 0
  while i < n {
    let r = rank[layer_nodes[i]]
    pos[layer_nodes[i]] = i - layer_start[r]
    i += 1
  }
  // y coordinates per rank.
  let rank_sep = opt.rank_sep.to_double()
  let y_rank = Array::make(max_rank + 1, 0.0)
  let mut cursor_y = 0.0
  let mut r = 0
  while r <= max_rank {
    let mut max_h = 0.0
    let mut k = layer_start[r]
    while k < layer_start[r + 1] {
      let v = layer_nodes[k]
      if nh[v] > max_h {
        max_h = nh[v]
      }
      k += 1
    }
    y_rank[r] = cursor_y + max_h / 2.0
    cursor_y += max_h + rank_sep
    r += 1
  }
  // Initial packed x coordinates per layer.
  r = 0
  while r <= max_rank {
    let s0 = layer_start[r]
    let s1 = layer_start[r + 1]
    let mut total_w = 0.0
    let mut k = s0
    while k < s1 {
      let v = layer_nodes[k]
      if k > s0 {
        total_w += opt.node_sep.to_double()
      }
      total_w += nw[v]
      k += 1
    }
    let mut cur = -total_w / 2.0
    k = s0
    while k < s1 {
      let v = layer_nodes[k]
      cur += nw[v] / 2.0
      x[v] = cur
      cur += nw[v] / 2.0 + opt.node_sep.to_double()
      k += 1
    }
    r += 1
  }
  // Iterative x relaxation with PAV compaction.
  let node_sep = opt.node_sep.to_double()
  let desired = Array::make(n, 0.0)
  let bl = Array::make(n, 0)
  let br = Array::make(n, 0)
  let bcount = Array::make(n, 0)
  let bsum = Array::make(n, 0.0)
  let brel_last = Array::make(n, 0.0)
  let bfirst_w = Array::make(n, 0.0)
  let blast_w = Array::make(n, 0.0)
  iter = 0
  while iter < 8 {
    if iter % 2 == 0 {
      let mut rr = 1
      while rr <= max_rank {
        relax_layer(
          layer_nodes,
          layer_start[rr],
          layer_start[rr + 1],
          nw,
          x,
          pred_start,
          pred_to,
          node_sep,
          desired,
          bl,
          br,
          bcount,
          bsum,
          brel_last,
          bfirst_w,
          blast_w,
        )
        rr += 1
      }
    } else {
      let mut rr = max_rank - 1
      while rr >= 0 {
        relax_layer(
          layer_nodes,
          layer_start[rr],
          layer_start[rr + 1],
          nw,
          x,
          succ_start,
          succ_to,
          node_sep,
          desired,
          bl,
          br,
          bcount,
          bsum,
          brel_last,
          bfirst_w,
          blast_w,
        )
        rr -= 1
      }
    }
    iter += 1
  }
  // Bounds over all nodes.
  let mut min_x = 1.0e300
  let mut max_x = -1.0e300
  let mut min_y = 1.0e300
  let mut max_y = -1.0e300
  i = 0
  while i < n {
    let lx0 = x[i] - nw[i] / 2.0
    let lx1 = x[i] + nw[i] / 2.0
    let cy = y_rank[rank[i]]
    let ly0 = cy - nh[i] / 2.0
    let ly1 = cy + nh[i] / 2.0
    if lx0 < min_x {
      min_x = lx0
    }
    if lx1 > max_x {
      max_x = lx1
    }
    if ly0 < min_y {
      min_y = ly0
    }
    if ly1 > max_y {
      max_y = ly1
    }
    i += 1
  }
  let pad = opt.padding.to_double()
  let content_h = max_y - min_y
  let total_h = content_h + 2.0 * pad
  let total_w = max_x - min_x + 2.0 * pad
  let sx = Array::make(n, 0.0)
  let sy = Array::make(n, 0.0)
  let dw = Array::make(n, 0.0)
  let dh = Array::make(n, 0.0)
  i = 0
  while i < n {
    let lx = x[i] - min_x + pad
    let ly = y_rank[rank[i]] - min_y + pad
    if dir == DIR_TD {
      sx[i] = lx
      sy[i] = ly
      dw[i] = nw[i]
      dh[i] = nh[i]
    } else if dir == DIR_BT {
      sx[i] = lx
      sy[i] = total_h - ly
      dw[i] = nw[i]
      dh[i] = nh[i]
    } else if dir == DIR_LR {
      sx[i] = ly
      sy[i] = lx
      dw[i] = nh[i]
      dh[i] = nw[i]
    } else {
      sx[i] = total_h - ly
      sy[i] = lx
      dw[i] = nh[i]
      dh[i] = nw[i]
    }
    i += 1
  }
  let svg_w = if horizontal { total_h } else { total_w }
  let svg_h = if horizontal { total_w } else { total_h }
  {
    dir,
    n_real: real,
    width: svg_w,
    height: svg_h,
    font_size: font,
    edge_font_size: edge_font,
    line_height,
    node_lines,
    edge_label_lines,
    edge_label_w,
    edge_chain_start,
    edge_chain,
    edge_label_node,
    edge_reversed: reversed,
    sx,
    sy,
    dw,
    dh,
  }
}
