///|
fn main {
  @harness.run_benchmarks([
    @harness.Engine::new("justjavac/mermaid", fn(src) {
      @mine.render(src) catch {
        _ => ""
      }
    }),
    @harness.Engine::new("moonbit-community/mermaid", fn(src) {
      @community.render(src) catch {
        _ => ""
      }
    }),
  ])
}
