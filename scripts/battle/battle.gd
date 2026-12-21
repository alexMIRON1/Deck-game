extends Node2D
## The battle referee. On your turn: click one of your units, green cells show where
## it can go, click a green cell to move there. Each unit moves once per turn.
## Click "End turn" to hand over to the other team.

const UNIT_SPEED: int = 4 # how many cells a unit can walk in one move

@onready var board: Board = %Board
@onready var turn_label: Label = %TurnLabel
@onready var end_turn_button: Button = %EndTurnButton

var units: Array[Unit] = []
var selected_unit: Unit = null
## Cells the selected unit can move to (cell -> true). Kept here, not read from the
## board's paint, so later highlights (attacks) cannot count as moves.
var reachable_cells: Dictionary = {}


func _ready() -> void:
	board.cell_tapped.connect(_on_cell_tapped)
	end_turn_button.pressed.connect(MatchState.end_turn)
	MatchState.turn_changed.connect(_on_turn_changed)
	_place_units()
	MatchState.reset()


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


func _on_turn_changed(team: String, _round_number: int) -> void:
	_clear_selection()
	# Reset everyone: the team that starts gets its moves back, and the other team
	# stops looking grey while it waits.
	for unit in units:
		unit.reset_turn()
	# Literal tr() calls, so the translation tool can find these strings.
	turn_label.text = tr("Blue's turn") if team == "blue" else tr("Red's turn")
	turn_label.add_theme_color_override("font_color", Unit.TEAM_COLORS[team])


func _on_cell_tapped(cell: Vector2i) -> void:
	var tapped_unit := _unit_at(cell)

	if tapped_unit != null:
		# Tapped a unit: select it, or unselect it if it was already selected.
		if tapped_unit == selected_unit:
			_clear_selection()
		elif _can_move(tapped_unit):
			_select(tapped_unit)
		else:
			# Enemy unit, or a unit that already moved: nothing to pick.
			_clear_selection()
	elif selected_unit != null and reachable_cells.has(cell):
		selected_unit.cell = cell
		selected_unit.has_moved = true
		_clear_selection()
	else:
		_clear_selection()


## Only the team whose turn it is can move, and each unit only once.
func _can_move(unit: Unit) -> bool:
	return unit.team == MatchState.current_team and not unit.has_moved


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
