class_name Board
extends Node2D
## The 10x10 board: draws the cells, centres itself on screen and tells Battle
## which cell was tapped. It never decides the rules.

signal cell_tapped(cell: Vector2i)

const SIZE: int = 10          # the board is 10 x 10 cells
const CELL_SIZE: float = 60.0 # one cell on screen, in pixels (one cell = 5 ft)
const TOP_MARGIN: float = 80.0 # room for the title

const COLOR_CELL_LIGHT := Color(0.26, 0.28, 0.33)
const COLOR_CELL_DARK := Color(0.21, 0.23, 0.27)
const COLOR_REACHABLE := Color(0.35, 0.80, 0.45, 0.45)
const COLOR_ATTACK := Color(0.95, 0.25, 0.25, 0.65)

# All 8 directions: a unit can also step diagonally, like in DnD.
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

## Cells to paint green (cell -> true).
var highlighted_cells: Dictionary = {}
## Cells with an enemy that can be attacked (painted red).
var attack_cells: Dictionary = {}


func _ready() -> void:
	get_viewport().size_changed.connect(_center)
	_center()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.BOARD_TAP):
		# Use the tap's own position, so it stays right with several fingers later.
		var tap := make_input_local(event) as InputEventMouseButton
		cell_tapped.emit(cell_at(tap.position))


func set_highlighted(cells: Dictionary) -> void:
	highlighted_cells = cells
	queue_redraw()


func set_attack_cells(cells: Dictionary) -> void:
	attack_cells = cells
	queue_redraw()


## Which cell is under a point (in board coordinates).
func cell_at(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL_SIZE).floor())


func is_on_board(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE


## All cells a unit can walk to in `steps` steps. `blocked` holds cells that
## are occupied (cell -> true): you cannot walk through anyone.
func find_reachable_cells(start: Vector2i, steps: int, blocked: Dictionary) -> Dictionary:
	var result := {}
	var distance := {start: 0}
	var to_check: Array[Vector2i] = [start]

	while not to_check.is_empty():
		var current: Vector2i = to_check.pop_front()
		if distance[current] >= steps:
			continue
		for direction in DIRECTIONS:
			var next: Vector2i = current + direction
			if not is_on_board(next) or distance.has(next) or blocked.has(next):
				continue
			distance[next] = distance[current] + 1
			result[next] = true
			to_check.append(next)

	return result


func _center() -> void:
	var screen_size := get_viewport_rect().size
	var board_pixels := SIZE * CELL_SIZE
	position = Vector2(
		(screen_size.x - board_pixels) / 2.0,
		maxf(TOP_MARGIN, (screen_size.y - board_pixels) / 2.0 + 30.0)
	)


func _draw() -> void:
	for x in SIZE:
		for y in SIZE:
			var color := COLOR_CELL_LIGHT if (x + y) % 2 == 0 else COLOR_CELL_DARK
			draw_rect(Rect2(Vector2(x, y) * CELL_SIZE, Vector2.ONE * CELL_SIZE), color)
	for cell: Vector2i in highlighted_cells:
		draw_rect(Rect2(Vector2(cell) * CELL_SIZE, Vector2.ONE * CELL_SIZE), COLOR_REACHABLE)
	for cell: Vector2i in attack_cells:
		draw_rect(Rect2(Vector2(cell) * CELL_SIZE, Vector2.ONE * CELL_SIZE), COLOR_ATTACK)
