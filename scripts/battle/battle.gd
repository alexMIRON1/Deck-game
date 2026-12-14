extends Node2D
## The battle screen: a 10x10 board with units you can select and move.
## Click a unit to select it. Green cells show where it can go.
## Click a green cell to move there. Click anywhere else to cancel.

const BOARD_SIZE := 10        # the board is 10 x 10 cells
const CELL_SIZE := 60.0       # one cell on screen, in pixels (one cell = 5 ft)
const UNIT_SPEED := 4         # how many cells a unit can walk in one move
const UNIT_PADDING := 8.0     # space between a unit square and its cell edge

const COLOR_CELL_LIGHT := Color(0.26, 0.28, 0.33)
const COLOR_CELL_DARK := Color(0.21, 0.23, 0.27)
const COLOR_REACHABLE := Color(0.35, 0.80, 0.45, 0.45)
const COLOR_SELECTED := Color(1.0, 0.88, 0.3)
const TEAM_COLORS := {
	"blue": Color(0.25, 0.50, 0.95),
	"red": Color(0.90, 0.30, 0.30),
}

# All 8 directions: a unit can also step diagonally, like in DnD.
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

## Each unit is a small dictionary: {"team": "blue", "cell": Vector2i(3, 9)}
var units: Array[Dictionary] = []
## Index of the selected unit in `units`, or -1 if none is selected.
var selected_index := -1
## Cells the selected unit can move to (cell -> true).
var reachable_cells: Dictionary = {}
## Top-left corner of the board on screen.
var board_origin := Vector2.ZERO


func _ready() -> void:
	_place_units()
	get_viewport().size_changed.connect(_center_board)
	_center_board()


func _place_units() -> void:
	# Blue starts on the bottom row, red on the top row.
	units = [
		{"team": "blue", "cell": Vector2i(3, BOARD_SIZE - 1)},
		{"team": "blue", "cell": Vector2i(6, BOARD_SIZE - 1)},
		{"team": "red", "cell": Vector2i(3, 0)},
		{"team": "red", "cell": Vector2i(6, 0)},
	]


func _center_board() -> void:
	var screen_size := get_viewport_rect().size
	var board_pixels := BOARD_SIZE * CELL_SIZE
	# Leave room at the top for the title.
	board_origin = Vector2(
		(screen_size.x - board_pixels) / 2.0,
		maxf(80.0, (screen_size.y - board_pixels) / 2.0 + 30.0)
	)
	queue_redraw()


# ---------- Clicks ----------

func _unhandled_input(event: InputEvent) -> void:
	# A mouse click, or a finger tap on a phone (Godot turns taps into clicks).
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local_event := make_input_local(event) as InputEventMouseButton
		_on_board_clicked(_cell_at(local_event.position))


func _on_board_clicked(cell: Vector2i) -> void:
	var clicked_unit := _unit_index_at(cell)

	if clicked_unit != -1:
		# Clicked a unit: select it, or unselect it if it was already selected.
		if clicked_unit == selected_index:
			_clear_selection()
		else:
			_select_unit(clicked_unit)
	elif selected_index != -1 and reachable_cells.has(cell):
		# Clicked a green cell: move there.
		units[selected_index]["cell"] = cell
		_clear_selection()
	else:
		# Clicked somewhere else: cancel.
		_clear_selection()

	queue_redraw()


func _select_unit(index: int) -> void:
	selected_index = index
	reachable_cells = _find_reachable_cells(units[index]["cell"], UNIT_SPEED)


func _clear_selection() -> void:
	selected_index = -1
	reachable_cells.clear()


# ---------- Board helpers ----------

## Which cell is under a point on screen.
func _cell_at(point: Vector2) -> Vector2i:
	var relative := (point - board_origin) / CELL_SIZE
	return Vector2i(floori(relative.x), floori(relative.y))


func _is_on_board(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < BOARD_SIZE and cell.y < BOARD_SIZE


## Index of the unit standing on this cell, or -1 if the cell is empty.
func _unit_index_at(cell: Vector2i) -> int:
	for i in units.size():
		if units[i]["cell"] == cell:
			return i
	return -1


## All empty cells a unit can walk to in `steps` steps.
## Units block the way: you cannot walk through anyone.
func _find_reachable_cells(start: Vector2i, steps: int) -> Dictionary:
	var result := {}
	var distance := {start: 0}
	var to_check: Array[Vector2i] = [start]

	while not to_check.is_empty():
		var current: Vector2i = to_check.pop_front()
		if distance[current] >= steps:
			continue
		for direction in DIRECTIONS:
			var next: Vector2i = current + direction
			if not _is_on_board(next) or distance.has(next) or _unit_index_at(next) != -1:
				continue
			distance[next] = distance[current] + 1
			result[next] = true
			to_check.append(next)

	return result


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(board_origin + Vector2(cell) * CELL_SIZE, Vector2(CELL_SIZE, CELL_SIZE))


# ---------- Drawing ----------

func _draw() -> void:
	# Board cells in a checker pattern.
	for x in BOARD_SIZE:
		for y in BOARD_SIZE:
			var color := COLOR_CELL_LIGHT if (x + y) % 2 == 0 else COLOR_CELL_DARK
			draw_rect(_cell_rect(Vector2i(x, y)), color)

	# Green cells where the selected unit can go.
	for cell in reachable_cells:
		draw_rect(_cell_rect(cell), COLOR_REACHABLE)

	# Units as coloured squares.
	for i in units.size():
		var unit := units[i]
		var rect := _cell_rect(unit["cell"]).grow(-UNIT_PADDING)
		draw_rect(rect, TEAM_COLORS[unit["team"]])
		if i == selected_index:
			draw_rect(rect.grow(4.0), COLOR_SELECTED, false, 3.0)
