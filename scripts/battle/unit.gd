class_name Unit
extends Node2D
## One coloured square on the board. It knows its team and cell and draws itself.
## It sits inside the Board, so it moves with the board when the window is resized.

const PADDING := 8.0  # space between the square and its cell edge
const COLOR_SELECTED := Color(1.0, 0.88, 0.3)
const COLOR_DONE := Color(0.45, 0.45, 0.48)
const TEAM_COLORS := {
	"blue": Color(0.25, 0.50, 0.95),
	"red": Color(0.90, 0.30, 0.30),
}

var team: String = "blue"
var cell: Vector2i = Vector2i.ZERO:
	set(value):
		cell = value
		position = Vector2(value) * Board.CELL_SIZE
## One move per turn. (Part 3 adds an attack per turn; then the unit greys out
## only when both are used.)
var has_moved: bool = false:
	set(value):
		has_moved = value
		queue_redraw()
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()


## Call right after creating the unit, before adding it to the board.
func setup(new_team: String, start_cell: Vector2i) -> void:
	team = new_team
	cell = start_cell
	queue_redraw()


## Give the unit its move back at the start of its team's turn.
func reset_turn() -> void:
	has_moved = false


func _draw() -> void:
	var rect := Rect2(Vector2.ONE * PADDING, Vector2.ONE * (Board.CELL_SIZE - PADDING * 2.0))
	draw_rect(rect, COLOR_DONE if has_moved else TEAM_COLORS[team])
	if selected:
		draw_rect(rect.grow(4.0), COLOR_SELECTED, false, 3.0)
