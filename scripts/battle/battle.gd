extends Node2D
## The battle referee. Click a unit to select it, green cells show where it can go,
## click a green cell to move there, click anywhere else to cancel.

const UNIT_SPEED: int = 4 # how many cells a unit can walk in one move

@onready var board: Board = %Board

var units: Array[Unit] = []
var selected_unit: Unit = null
## Cells the selected unit can move to (cell -> true). Kept here, not read from the
## board's paint, so later highlights (attacks) cannot count as moves.
var reachable_cells: Dictionary = {}


func _ready() -> void:
	board.cell_tapped.connect(_on_cell_tapped)
	_place_units()


func _place_units() -> void:
	# Blue starts on the bottom row, red on the top row.
	var starts := [
		["blue", Vector2i(3, Board.SIZE - 1)],
		["blue", Vector2i(6, Board.SIZE - 1)],
		["red", Vector2i(3, 0)],
		["red", Vector2i(6, 0)],
	]
	for start in starts:
		var unit := Unit.new()
		unit.setup(start[0], start[1])
		board.add_child(unit)
		units.append(unit)


func _on_cell_tapped(cell: Vector2i) -> void:
	var tapped_unit := _unit_at(cell)

	if tapped_unit != null:
		# Tapped a unit: select it, or unselect it if it was already selected.
		if tapped_unit == selected_unit:
			_clear_selection()
		else:
			_select(tapped_unit)
	elif selected_unit != null and reachable_cells.has(cell):
		selected_unit.cell = cell
		_clear_selection()
	else:
		_clear_selection()


func _select(unit: Unit) -> void:
	_clear_selection()
	selected_unit = unit
	unit.selected = true
	reachable_cells = board.find_reachable_cells(unit.cell, UNIT_SPEED, _occupied_cells())
	board.set_highlighted(reachable_cells)


func _clear_selection() -> void:
	if selected_unit != null:
		selected_unit.selected = false
	selected_unit = null
	reachable_cells = {}
	board.set_highlighted({})


func _unit_at(cell: Vector2i) -> Unit:
	for unit in units:
		if unit.cell == cell:
			return unit
	return null


func _occupied_cells() -> Dictionary:
	var result := {}
	for unit in units:
		result[unit.cell] = true
	return result
