///| Shared timing and workload harness for comparing Mermaid renderers.
///
/// Per case, every engine warms up for ~20 ms, calibrates an iteration count
/// for a ~20 ms trial, and then runs 5 interleaved rounds (one trial per engine
/// per round) so transient machine load affects all engines similarly. The
/// fastest trial per engine is reported in µs per render. Rendered SVG lengths
/// are accumulated into a checksum so the compiler cannot drop the work.

///|
pub struct Engine {
  name : String
  render : (String) -> String
}

///|
pub fn Engine::new(name : String, render : (String) -> String) -> Engine {
  { name, render, }
}

///|
priv struct Case {
  name : String
  nodes : Int32
  edges : Int32
  source : String
}

///|
fn gen_tree(n : Int32, fan : Int32) -> String {
  let sb = StringBuilder(capacity=n * 40)
  sb.write_string("flowchart TD\n")
  let mut i = 1
  while i < n {
    let p = (i - 1) / fan
    sb.write_string("  n")
    sb.write_string(p.to_string())
    sb.write_string("[Node ")
    sb.write_string(p.to_string())
    sb.write_string("] --> n")
    sb.write_string(i.to_string())
    sb.write_string("[Node ")
    sb.write_string(i.to_string())
    sb.write_string("]\n")
    i += 1
  }
  sb.to_string()
}

///|
fn gen_mesh(n : Int32, extra : Int32, seed0 : Int32) -> String {
  let sb = StringBuilder(capacity=n * 32 + extra * 36)
  sb.write_string("flowchart TD\n")
  let mut seed = seed0
  let mut i = 1
  while i < n {
    seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
    let p = seed % i
    sb.write_string("  n")
    sb.write_string(p.to_string())
    sb.write_string(" --> n")
    sb.write_string(i.to_string())
    sb.write_string("\n")
    i += 1
  }
  let mut j = 0
  while j < extra {
    seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
    let a = seed % n
    seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
    let b = seed % n
    sb.write_string("  n")
    sb.write_string(a.to_string())
    sb.write_string(" -->|label ")
    sb.write_string(j.to_string())
    sb.write_string("| n")
    sb.write_string(b.to_string())
    sb.write_string("\n")
    j += 1
  }
  sb.to_string()
}

///|
fn gen_shapes() -> String {
  let text =
    #|flowchart LR
    #|  A[Start] --> B(Rounded)
    #|  B --> C([Stadium])
    #|  C --> D[[Subroutine]]
    #|  D --> E[(Database)]
    #|  E --> F((Circle))
    #|  F --> G{Decision}
    #|  G -->|yes| H{{Hexagon}}
    #|  G -.->|no| I[/Input/]
    #|  H ==> J[\Output\]
    #|  I --- J
    #|  J --> K>Flag]
    #|  K --o L(((Double)))
    #|  L --x M[/Trapezoid\]
    #|  M --> A
  text
}

///|
fn gen_realistic() -> String {
  let text =
    #|flowchart TD
    #|  subgraph client [Client]
    #|    U[User] --> UI[Web UI]
    #|    UI --> SDK[MoonBit SDK]
    #|  end
    #|  subgraph edge [Edge]
    #|    CDN[CDN Cache]
    #|    GW[API Gateway]
    #|  end
    #|  subgraph services [Services]
    #|    AUTH[Auth Service]
    #|    CART[Cart Service]
    #|    PAY[Payment Service]
    #|    DB[(Postgres)]
    #|  end
    #|  SDK --> CDN
    #|  CDN --> GW
    #|  GW -->|verify token| AUTH
    #|  GW -->|get cart| CART
    #|  CART -->|checkout| PAY
    #|  AUTH --> DB
    #|  CART --> DB
    #|  PAY -->|charge| STRIPE[Stripe]
    #|  STRIPE -.->|webhook| PAY
    #|  PAY -->|receipt| MQ[[Event Bus]]
    #|  MQ --> MAIL[Email Worker]
    #|  MQ --> ANALYTICS[Analytics]
    #|  MAIL --> U
    #|  ANALYTICS --> DASH[Dashboard]
    #|  DASH --> UI
  text
}

///|
fn workloads() -> Array[Case] {
  [
    { name: "tree-20", nodes: 20, edges: 19, source: gen_tree(20, 3), },
    { name: "tree-50", nodes: 50, edges: 49, source: gen_tree(50, 3), },
    { name: "tree-100", nodes: 100, edges: 99, source: gen_tree(100, 3), },
    { name: "tree-200", nodes: 200, edges: 199, source: gen_tree(200, 3), },
    {
      name: "mesh-50+20lbl",
      nodes: 50,
      edges: 69,
      source: gen_mesh(50, 20, 7),
    },
    {
      name: "mesh-100+50lbl",
      nodes: 100,
      edges: 149,
      source: gen_mesh(100, 50, 7),
    },
    { name: "shapes-13", nodes: 13, edges: 14, source: gen_shapes(), },
    { name: "realistic-17", nodes: 17, edges: 17, source: gen_realistic(), },
  ]
}

///|
fn bench_case(
  case : Case,
  engines : Array[Engine],
  times : Array[Double],
  offset : Int32,
) -> Unit {
  let src = case.source
  let n = engines.length()
  let svg_bytes = Array::make(n, 0)
  let iters = Array::make(n, 0)
  for ei, engine in engines {
    let wstart = @bench.monotonic_clock_start()
    let mut wn = 0
    let mut len = 0
    while @bench.monotonic_clock_end(wstart) < 20000.0 && wn < 100 {
      len = (engine.render)(src).length()
      wn += 1
      if len == 0 {
        break
      }
    }
    svg_bytes[ei] = len
    if len > 0 {
      let t0 = @bench.monotonic_clock_start()
      let _ = (engine.render)(src)
      let us1 = @bench.monotonic_clock_end(t0)
      let mut count = 1
      if us1 > 0.0 && us1 < 5000.0 {
        count = (20000.0 / us1).to_int()
        if count < 1 {
          count = 1
        }
        if count > 2000 {
          count = 2000
        }
      }
      iters[ei] = count
    }
  }
  let best_us = Array::make(n, -1.0)
  let best_ck = Array::make(n, 0)
  let n_rounds = 5
  for _ in 0..<n_rounds {
    for ei, engine in engines {
      let count = iters[ei]
      if count <= 0 {
        continue
      }
      let start = @bench.monotonic_clock_start()
      let mut ck = 0
      let mut it = 0
      while it < count {
        ck += (engine.render)(src).length()
        it += 1
      }
      let us = @bench.monotonic_clock_end(start)
      if best_us[ei] < 0.0 || us < best_us[ei] {
        best_us[ei] = us
        best_ck[ei] = ck
      }
    }
  }
  let src_bytes = src.length()
  for ei, engine in engines {
    if iters[ei] <= 0 {
      times[offset + ei] = -1.0
      println(
        "\{engine.name}|\{case.name}|\{case.nodes}|\{case.edges}|\{src_bytes}|SKIP|0|0|0",
      )
    } else {
      let per_op = best_us[ei] / iters[ei].to_double()
      times[offset + ei] = per_op
      println(
        "\{engine.name}|\{case.name}|\{case.nodes}|\{case.edges}|\{src_bytes}|\{iters[ei]}|\{per_op}|\{svg_bytes[ei]}|\{best_ck[ei] % 1000003}",
      )
    }
  }
}

///|
fn print_summary(
  cases : Array[Case],
  engines : Array[Engine],
  times : Array[Double],
) -> Unit {
  let n_engines = engines.length()
  let n_cases = cases.length()
  for ei, engine in engines {
    let mut sum_ln = 0.0
    let mut count = 0
    for ci in 0..<n_cases {
      let t = times[ci * n_engines + ei]
      if t > 0.0 {
        sum_ln += @math.ln(t)
        count += 1
      }
    }
    if count > 0 {
      let gm = @math.exp(sum_ln / count.to_double())
      println("#summary|engine|\{engine.name}|geomean_us|\{gm}")
    }
  }
  if n_engines > 1 {
    for ei in 1..<n_engines {
      let mut sum_ln = 0.0
      let mut count = 0
      for ci in 0..<n_cases {
        let base = times[ci * n_engines]
        let other = times[ci * n_engines + ei]
        if base > 0.0 && other > 0.0 {
          sum_ln += @math.ln(other / base)
          count += 1
        }
      }
      if count > 0 {
        let ratio = @math.exp(sum_ln / count.to_double())
        println(
          "#summary|speedup|\{engines[0].name}_over_\{engines[ei].name}|factor|\{ratio}",
        )
      }
    }
  }
}

///|
pub fn run_benchmarks(engines : Array[Engine]) -> Unit {
  if engines.is_empty() {
    return
  }
  let cases = workloads()
  let n_engines = engines.length()
  let times = Array::make(cases.length() * n_engines, -1.0)
  for ci, case in cases {
    bench_case(case, engines, times, ci * n_engines)
  }
  print_summary(cases, engines, times)
}
