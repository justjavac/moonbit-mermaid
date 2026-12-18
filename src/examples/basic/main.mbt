///|
/// Basic usage of `justjavac/mermaid`.
fn main {
  let src =
    #|flowchart TD
    #|  A[Start] --> B{Is it working?}
    #|  B -->|Yes| C[Ship it]
    #|  B -->|No| D[Fix it]
    #|  D --> A
  let svg = @mermaid.render(src) catch { e => "error: " + e.message() }
  println(svg)
}
