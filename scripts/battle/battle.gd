extends Node2D
## The battle referee. On your turn: click one of your units. Green cells show where it
## can move, red cells show enemies next to it that it can hit. Each unit gets one move
## and one attack per turn, in any order. Click "End turn" to hand over.
## An attack rolls a d20 plus the attack bonus against the target's armor, then damage.
## The fight ends when one team has no units left.

@export var unit_speed: int = 4     # how many cells a unit can walk in one move
## Added to the d20 when a unit attacks.
@export var attack_bonus: int = 3
## Sides of the damage die: 4 means a d4.
@export_range(2, 100) var damage_die: int = 4
## Added to the damage die on a hit.
@export_range(0, 100) var damage_bonus: int = 2
## Armor of every blue unit: d20 + attack bonus must reach it to hit them.
@export var blue_armor: int = 10
## Armor of every red unit: d20 + attack bonus must reach it to hit them.
@export var red_armor: int = 10
## Match number to play. 0 = a new fight every time, any other number repeats that fight.
@export var fixed_seed: int = 0

@onready var board: Board = %Board
@onready var turn_label: Label = %TurnLabel
@onready var end_turn_button: Button = %EndTurnButton
@onready var victory_panel: PanelContainer = %VictoryPanel
@onready var victory_label: Label = %VictoryLabel
@onready var play_again_button: Button = %PlayAgainButton
@onready var match_label: Label = %MatchLabel
@onready var attack_label: Label = %AttackLabel

var units: Array[Unit] = []
var selected_unit: Unit = null
## Cells the selected unit can move to (cell -> true). Kept here, not read from the
## board's paint, so highlights can never count as legal moves.
var reachable_cells: Dictionary = {}
## Enemy units the selected unit can hit right now.
var attackable_units: Array[Unit] = []
var game_over: bool = false


func _ready() -> void:
	board.cell_tapped.connect(_on_cell_tapped)
	end_turn_button.pressed.connect(MatchState.end_turn)
	play_again_button.pressed.connect(_on_play_again_pressed)
	MatchState.turn_changed.connect(_on_turn_changed)
	victory_panel.hide()
	_place_units()
	_start_match()


func _start_match() -> void:
	var match_seed: int = Rng.start_match(fixed_seed)
	# The starting side must stay the first roll, so a match number always gives the same one.
	var first_team: String = MatchState.TEAM_ORDER[Rng.roll_die(MatchState.TEAM_ORDER.size()) - 1]
	match_label.text = tr("Match %d") % match_seed
	MatchState.reset(first_team, match_seed)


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
		var armor: int = blue_armor if start[0] == "blue" else red_armor
		unit.setup(start[0], start[1], armor)
		unit.died.connect(_on_unit_died)
		board.add_child(unit)
		units.append(unit)


func _on_turn_changed(team: String, _round_number: int) -> void:
	_clear_selection()
	# Reset everyone: the team that starts gets its move and attack back, and the
	# other team stops looking grey while it waits.
	for unit in units:
		unit.reset_turn()
	# Literal tr() calls, so the translation tool can find these strings.
	turn_label.text = tr("Blue's turn") if team == "blue" else tr("Red's turn")
	turn_label.add_theme_color_override("font_color", Unit.TEAM_COLORS[team])


func _on_cell_tapped(cell: Vector2i) -> void:
	if game_over:
		return
	var tapped_unit := _unit_at(cell)

	if tapped_unit != null:
		if tapped_unit == selected_unit:
			_clear_selection()
		elif selected_unit != null and attackable_units.has(tapped_unit):
			_attack(selected_unit, tapped_unit)
		elif _can_pick(tapped_unit):
			_select(tapped_unit)
		else:
			_clear_selection()
	elif selected_unit != null and reachable_cells.has(cell):
		selected_unit.cell = cell
		selected_unit.has_moved = true
		_after_action()
	else:
		_clear_selection()


## Only the team whose turn it is can act, and a unit that used everything is done.
func _can_pick(unit: Unit) -> bool:
	return unit.team == MatchState.current_team and not unit.is_exhausted()


func _attack(attacker: Unit, target: Unit) -> void:
	attacker.has_acted = true # a miss uses up the attack too
	# Always roll both dice, d20 first, even on a miss. Then a change of armor never
	# shifts the later rolls of the same match number.
	var natural_roll: int = Rng.roll_die(AttackResult.ATTACK_DIE)
	var damage_roll: int = Rng.roll_die(damage_die)
	var result := AttackResult.resolve(
			natural_roll, attack_bonus, target.armor, damage_roll, damage_bonus)
	_show_attack(result)
	target.take_damage(result.damage)
	_after_action()


## Three short lines under the turn text. They stay until the next attack.
func _show_attack(result: AttackResult) -> void:
	# Literal tr() calls, so the translation tool can find these strings.
	var outcome_line: String = tr("Miss")
	match result.outcome:
		AttackResult.Outcome.HIT:
			outcome_line = tr("Hit for %d") % result.damage
		AttackResult.Outcome.CRITICAL:
			outcome_line = tr("Critical hit! %d damage") % result.damage
	attack_label.text = "\n".join([
		tr("Rolled %d + %d = %d") % [result.natural_roll, result.attack_bonus, result.total()],
		tr("Needed %d") % result.armor,
		outcome_line,
	])


## Keep the unit selected while it still has something left to do.
func _after_action() -> void:
	if game_over or selected_unit == null or selected_unit.is_exhausted():
		_clear_selection()
	else:
		_refresh_highlights()


func _select(unit: Unit) -> void:
	_clear_selection()
	selected_unit = unit
	unit.selected = true
	_refresh_highlights()


func _refresh_highlights() -> void:
	reachable_cells = {}
	attackable_units = []
	var attack_cells := {}
	if not selected_unit.has_moved:
		reachable_cells = board.find_reachable_cells(selected_unit.cell, unit_speed, _occupied_cells())
	if not selected_unit.has_acted:
		for unit in units:
			if unit.team != selected_unit.team and _is_adjacent(unit.cell, selected_unit.cell):
				attackable_units.append(unit)
				attack_cells[unit.cell] = true
	board.set_highlighted(reachable_cells)
	board.set_attack_cells(attack_cells)


func _clear_selection() -> void:
	if selected_unit != null and is_instance_valid(selected_unit):
		selected_unit.selected = false
	selected_unit = null
	reachable_cells = {}
	attackable_units = []
	board.set_highlighted({})
	board.set_attack_cells({})


## Next to each other, diagonals included (like moving).
func _is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return maxi(absi(a.x - b.x), absi(a.y - b.y)) == 1


func _on_unit_died(unit: Unit) -> void:
	units.erase(unit)
	attackable_units.erase(unit)
	unit.queue_free()
	_check_victory()


func _check_victory() -> void:
	var teams_alive: Array[String] = []
	for unit in units:
		if not teams_alive.has(unit.team):
			teams_alive.append(unit.team)
	if teams_alive.size() == 1:
		_show_victory(teams_alive[0])


func _show_victory(winner: String) -> void:
	game_over = true
	_clear_selection()
	end_turn_button.disabled = true
	victory_label.text = tr("Blue wins!") if winner == "blue" else tr("Red wins!")
	victory_label.add_theme_color_override("font_color", Unit.TEAM_COLORS[winner])
	victory_panel.show()


func _on_play_again_pressed() -> void:
	# A fresh Battle scene starts everything over (MatchState resets in its _ready).
	get_tree().reload_current_scene()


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
