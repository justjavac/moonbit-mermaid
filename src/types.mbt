///|
/// Errors raised while parsing or rendering a diagram.
#derive(Eq, Debug)
pub suberror MermaidError {
  /// The source is empty or does not start with a supported diagram header.
  UnsupportedDiagram(String)
  /// The source contains syntax that could not be parsed.
  ParseError(String)
  /// A size or edge-count limit was exceeded.
  LimitExceeded(String)
}

///|
/// Layout direction of a flowchart, matching Mermaid's `TD`, `LR`, `RL` and `BT`.
#derive(Eq, Debug)
pub(all) enum Direction {
  TopDown
  LeftRight
  RightLeft
  BottomUp
}

///|
/// Rendering options. All fields have defaults suitable for typical diagrams.
#derive(Eq, Debug)
pub struct RenderOptions {
  font_size : Int32
  padding : Int32
  node_sep : Int32
  rank_sep : Int32
  edge_sep : Int32
  bold : Bool
}

///|
/// Create rendering options. Every argument is optional and labelled.
///
/// - `font_size`: font size in SVG user units, default `16`.
/// - `padding`: blank margin around the drawing, default `8`.
/// - `node_sep`: minimum horizontal gap between nodes in one rank, default `40`.
/// - `rank_sep`: gap between consecutive ranks, default `48`.
/// - `edge_sep`: unused spacing hint kept for API symmetry, default `16`.
/// - `bold`: measure and draw labels with bold advances, default `false`.
pub fn RenderOptions::new(
  font_size~ : Int32 = 16,
  padding~ : Int32 = 8,
  node_sep~ : Int32 = 40,
  rank_sep~ : Int32 = 48,
  edge_sep~ : Int32 = 16,
  bold~ : Bool = false,
) -> RenderOptions {
  { font_size, padding, node_sep, rank_sep, edge_sep, bold, }
}

// ---------------------------------------------------------------------------
// Internal constants
// ---------------------------------------------------------------------------

///|
const DIR_TD : Int32 = 0

///|
const DIR_LR : Int32 = 1

///|
const DIR_RL : Int32 = 2

///|
const DIR_BT : Int32 = 3

///|
const SHAPE_RECT : Int32 = 0

///|
const SHAPE_ROUNDED : Int32 = 1

///|
const SHAPE_STADIUM : Int32 = 2

///|
const SHAPE_SUBROUTINE : Int32 = 3

///|
const SHAPE_CYLINDER : Int32 = 4

///|
const SHAPE_CIRCLE : Int32 = 5

///|
const SHAPE_DOUBLE_CIRCLE : Int32 = 6

///|
const SHAPE_DIAMOND : Int32 = 7

///|
const SHAPE_HEXAGON : Int32 = 8

///|
const SHAPE_FLAG : Int32 = 9

///|
const SHAPE_LEAN_RIGHT : Int32 = 10

///|
const SHAPE_LEAN_LEFT : Int32 = 11

///|
const SHAPE_TRAPEZOID : Int32 = 12

///|
const SHAPE_TRAPEZOID_ALT : Int32 = 13

///|
const SHAPE_TEXT : Int32 = 14

///|
const STYLE_NORMAL : Int32 = 0

///|
const STYLE_THICK : Int32 = 1

///|
const STYLE_DOTTED : Int32 = 2

///|
const STYLE_INVISIBLE : Int32 = 3

///|
const ARROW_NONE : Int32 = 0

///|
const ARROW_POINT : Int32 = 1

///|
const ARROW_CIRCLE : Int32 = 2

///|
const ARROW_CROSS : Int32 = 3

///|
const KIND_NODE : Int32 = 0

///|
const KIND_DUMMY : Int32 = 1

///|
const KIND_LABEL : Int32 = 2

///|
/// Human-readable message for an error.
pub fn MermaidError::message(self : MermaidError) -> String {
  match self {
    UnsupportedDiagram(m) => m
    ParseError(m) => m
    LimitExceeded(m) => m
  }
}
