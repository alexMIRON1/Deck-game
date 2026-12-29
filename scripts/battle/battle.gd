extends Node2D
## The battle referee. On your turn: click one of your units. Green cells show where it
## can move, red cells show enemies next to it that it can hit. Each unit gets one move
## and one attack per turn, in any order. Click "End turn" to hand over.
## An attack rolls a d20 plus the attack bonus against the target's armor, then damage.
## The fight ends when one team has no units left.

## Pause between the d20 landing and the damage die, as a share of one roll.
const DIE_PAUSE_SHARE: float = 0.5

const COLOR_FLOAT_HIT := Color.WHITE
const COLOR_FLOAT_MISS := Color(0.75, 0.77, 0.82)
const COLOR_FLOAT_CRITICAL := Color(1.0, 0.80, 0.2)
const FLOAT_FONT_SIZE: int = 28
const FLOAT_CRITICAL_FONT_SIZE: int = 40

@export var unit_speed: int = 4     # how many cells a unit can walk in one move
## Added to the d20 when a unit attacks.
@export var attack_bonus: int = 3
## Sides of the damage die: 8 means a d8.
@export_range(2, 100) var damage_die: int = 8
## Added to the damage die on a hit.
@export_range(0, 100) var damage_bonus: int = 2
## Armor of every blue unit: d20 + attack bonus must reach it to hit them.
@export var blue_armor: int = 10
## Armor of every red unit: d20 + attack bonus must reach it to hit them.
@export var red_armor: int = 10
## Seconds each die tumbles before it lands. 0 = no animation.
@export_range(0.0, 3.0, 0.05) var flicker_duration: float = 0.6
## Seconds a bonus ("+3", "x2") takes to fly into a landed die. 0 = show the total at once.
@export_range(0.0, 3.0, 0.05) var bonus_duration: float = 0.6
## Seconds between the last kill and the Victory panel, to see the winning roll. 0 = at once.
@export_range(0.0, 5.0, 0.1) var victory_delay: float = 1.0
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
@onready var attack_die_view: DieView = %AttackDie
@onready var damage_die_view: DieView = %DamageDie

var units: Array[Unit] = []
var selected_unit: Unit = null
## Cells the selected unit can move to (cell -> true). Kept here, not read from the
## board's paint, so highlights can never count as legal moves.
var reachable_cells: Dictionary = {}
## Enemy units the selected unit can hit right now.
var attackable_units: Array[Unit] = []
var game_over: bool = false
## True while the dice tumble: the board and End turn ignore taps.
var is_rolling: bool = false


func _ready() -> void:
	board.cell_tapped.connect(_on_cell_tapped)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	play_again_button.pressed.connect(_on_play_again_pressed)
	MatchState.turn_changed.connect(_on_turn_changed)
	victory_panel.hide()
	attack_die_view.sides = AttackResult.ATTACK_DIE
	damage_die_view.sides = damage_die
	_hide_roll()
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
	_hide_roll() # nothing is being rolled any more
	# Reset everyone: the team that starts gets its move and attack back, and the
	# other team stops looking grey while it waits.
	for unit in units:
		unit.reset_turn()
	# Literal tr() calls, so the translation tool can find these strings.
	turn_label.text = tr("Blue's turn") if team == "blue" else tr("Red's turn")
	turn_label.add_theme_color_override("font_color", Unit.TEAM_COLORS[team])


func _on_cell_tapped(cell: Vector2i) -> void:
	if game_over or is_rolling:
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
	# The result is decided now; the animation only delays showing it. The target travels as
	# an id, which stays safe to look up even if the unit is freed in the meantime.
	var target_id: int = target.get_instance_id()
	_hide_roll() # the last attack's dice leave before new ones are thrown
	if flicker_duration <= 0.0:
		_finish_attack(target_id, result)
		return

	is_rolling = true
	end_turn_button.disabled = true
	# The attack is used up, so the red cells go at once.
	attackable_units = []
	board.set_attack_cells({})
	attack_die_view.animate(0.0, result.natural_roll)
	# A tween made by this node stops with it, so reloading mid-roll is safe.
	var tween := create_tween()
	tween.tween_method(
			attack_die_view.animate.bind(result.natural_roll), 0.0, 1.0, flicker_duration)
	tween.tween_callback(_land_attack_die.bind(result))
	if result.attack_bonus != 0:
		_tween_bonus(tween, attack_die_view, tr("%+d") % result.attack_bonus,
				result.natural_roll, result.total())
	# The damage die is only thrown when the attack lands.
	if result.outcome != AttackResult.Outcome.MISS:
		tween.tween_interval(flicker_duration * DIE_PAUSE_SHARE)
		tween.tween_method(
				damage_die_view.animate.bind(result.damage_roll), 0.0, 1.0, flicker_duration)
		tween.tween_callback(_land_damage_die.bind(result))
		_tween_damage_bonuses(tween, result)
	tween.tween_callback(_finish_attack.bind(target_id, result))


## The d20 as it lands, before the bonus is added.
func _land_attack_die(result: AttackResult) -> void:
	attack_die_view.show_face(
			result.natural_roll, result.outcome == AttackResult.Outcome.CRITICAL)


func _land_damage_die(result: AttackResult) -> void:
	damage_die_view.show_face(
			result.damage_roll, result.outcome == AttackResult.Outcome.CRITICAL)


## The damage bonus flies in first, then the doubling of a critical. The die ends on the
## damage the target takes.
func _tween_damage_bonuses(tween: Tween, result: AttackResult) -> void:
	var with_bonus: int = maxi(result.damage_roll + result.damage_bonus, 0)
	if result.damage_bonus != 0:
		_tween_bonus(tween, damage_die_view, tr("%+d") % result.damage_bonus,
				result.damage_roll, with_bonus)
	if result.outcome == AttackResult.Outcome.CRITICAL:
		_tween_bonus(tween, damage_die_view, tr("x%d") % AttackResult.CRITICAL_MULTIPLIER,
				with_bonus, result.damage)


func _tween_bonus(
		tween: Tween, die: DieView, label: String, from_value: int, to_value: int) -> void:
	if bonus_duration <= 0.0:
		tween.tween_callback(die.show_total.bind(to_value))
		return
	tween.tween_method(
			die.animate_bonus.bind(label, from_value, to_value), 0.0, 1.0, bonus_duration)


## Put away the dice and their text.
func _hide_roll() -> void:
	attack_label.text = ""
	attack_die_view.hide()
	damage_die_view.hide()


## The dice have landed: show the roll and apply the damage.
func _finish_attack(target_id: int, result: AttackResult) -> void:
	is_rolling = false
	end_turn_button.disabled = game_over
	_forget_freed_units()
	_show_attack(result)
	var target := instance_from_id(target_id) as Unit
	if target != null and units.has(target):
		# Before the damage, while the target is sure to be there.
		_show_floating_text(result, target.cell)
		target.take_damage(result.damage)
	_after_action()


## A unit removed without dying (during a roll) must not stay in the list.
func _forget_freed_units() -> void:
	for i in range(units.size() - 1, -1, -1):
		if not is_instance_valid(units[i]):
			units.remove_at(i)


## "-4", "Miss" or a big gold number over the attacked unit.
func _show_floating_text(result: AttackResult, cell: Vector2i) -> void:
	var text: String = tr("Miss")
	var color: Color = COLOR_FLOAT_MISS
	var font_size: int = FLOAT_FONT_SIZE
	match result.outcome:
		AttackResult.Outcome.HIT:
			text = tr("-%d") % result.damage
			color = COLOR_FLOAT_HIT
		AttackResult.Outcome.CRITICAL:
			text = tr("-%d") % result.damage
			color = COLOR_FLOAT_CRITICAL
			font_size = FLOAT_CRITICAL_FONT_SIZE
	var floating := FloatingText.new()
	floating.setup(text, color, font_size, cell)
	# On the board, not the unit: a killed unit is freed at once.
	board.add_child(floating)


## The dice with their bonuses added, and the number the d20 had to reach.
func _show_attack(result: AttackResult) -> void:
	var is_critical := result.outcome == AttackResult.Outcome.CRITICAL
	# Turn to the roll, then write the total on it, so a landed die never moves again.
	_land_attack_die(result)
	attack_die_view.show_total(result.total())
	if result.outcome != AttackResult.Outcome.MISS:
		_land_damage_die(result)
		damage_die_view.show_total(result.damage)
	attack_label.text = tr("Needed %d") % result.armor


## Keep the unit selected while it still has something left to do.
func _after_action() -> void:
	if game_over or not is_instance_valid(selected_unit) or selected_unit.is_exhausted():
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
	if victory_delay <= 0.0:
		victory_panel.show()
		return
	# game_over is already set, so nothing can happen while the player looks at the roll.
	var tween := create_tween()
	tween.tween_interval(victory_delay)
	tween.tween_callback(victory_panel.show)


## The button is also disabled then; this guards a press that was already on its way.
func _on_end_turn_pressed() -> void:
	if game_over or is_rolling:
		return
	MatchState.end_turn()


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
