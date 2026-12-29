class_name Unit
extends Node2D
## One coloured square on the board. It knows its team, cell and health and draws itself.
## It sits inside the Board, so it moves with the board when the window is resized.

signal died(unit: Unit)

const PADDING := 8.0  # space between the square and its cell edge
const BAR_HEIGHT := 5.0
const COLOR_SELECTED := Color(1.0, 0.88, 0.3)
const COLOR_DONE := Color(0.45, 0.45, 0.48)
const COLOR_BAR_BACK := Color(0.1, 0.1, 0.12)
const COLOR_BAR_FILL := Color(0.35, 0.80, 0.45)
const TEAM_COLORS := {
	"blue": Color(0.25, 0.50, 0.95),
	"red": Color(0.90, 0.30, 0.30),
}

@export var max_health: int = 10

var team: String = "blue"
var health: int = max_health
## An attack hits this unit when d20 + attack bonus is equal to or above it.
var armor: int = 0
var cell: Vector2i = Vector2i.ZERO:
	set(value):
		cell = value
		position = Vector2(value) * Board.CELL_SIZE
## One move and one action (attack) per turn, in any order.
var has_moved: bool = false:
	set(value):
		has_moved = value
		queue_redraw()
var has_acted: bool = false:
	set(value):
		has_acted = value
		queue_redraw()
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()


## Call right after creating the unit, before adding it to the board.
func setup(new_team: String, start_cell: Vector2i, new_armor: int) -> void:
	team = new_team
	armor = new_armor
	cell = start_cell
	health = max_health
	queue_redraw()


## Give the unit its move and action back at the start of a turn.
func reset_turn() -> void:
	has_moved = false
	has_acted = false


## A unit that used both its move and its action is done for this turn.
func is_exhausted() -> bool:
	return has_moved and has_acted


func take_damage(amount: int) -> void:
	health = maxi(health - amount, 0)
	queue_redraw()
	if health == 0:
		died.emit(self)


func _draw() -> void:
	var rect := Rect2(Vector2.ONE * PADDING, Vector2.ONE * (Board.CELL_SIZE - PADDING * 2.0))
	draw_rect(rect, COLOR_DONE if is_exhausted() else TEAM_COLORS[team])
	if selected:
		draw_rect(rect.grow(4.0), COLOR_SELECTED, false, 3.0)

	# Health bar in the strip above the square, and the number inside it.
	var bar := Rect2(Vector2(PADDING, 1.0), Vector2(rect.size.x, BAR_HEIGHT))
	draw_rect(bar, COLOR_BAR_BACK)
	var filled := Rect2(bar.position, Vector2(bar.size.x * float(health) / max_health, BAR_HEIGHT))
	draw_rect(filled, COLOR_BAR_FILL)
	draw_string(ThemeDB.fallback_font, Vector2(0.0, Board.CELL_SIZE * 0.5 + 8.0), str(health),
			HORIZONTAL_ALIGNMENT_CENTER, Board.CELL_SIZE, 22, Color.WHITE)
