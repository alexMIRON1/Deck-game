extends Node
## Automatic check of the dice, the attack rules, the round counter and the roll on screen.
## Run it as a scene, so the autoloads exist: godot --headless --path . res://tests/dice_test.tscn
## Exit code 0 = pass, 1 = fail.

const ROLLS: int = 1000
const MATCHES: int = 200
const ATTACK_ROLLS: int = 100000
const DISTRIBUTION_SEED: int = 4242
const ATTACKS_PER_MATCH: int = 12
const TEST_BLUE_ARMOR: int = 8
const TEST_RED_ARMOR: int = 14
const BATTLE_SCENE_PATH: String = "res://scenes/battle/battle.tscn"
# Short timings keep the whole run well inside check_rules.sh's time limit.
const SHORT_FLICKER: float = 0.2
const TINY_FLICKER: float = 0.06
const SHORT_VICTORY_DELAY: float = 0.3
const WAIT_LIMIT_MSEC: int = 3000
const FULL_HEALTH: int = 10
const ATTACKER_CELL := Vector2i(4, 5)
const TARGET_CELL := Vector2i(4, 4)
const FREE_CELL := Vector2i(3, 5) # next to the attacker, so it can walk there


## A battle with one unit of the first team next to one enemy.
class Duel:
	var battle: Node
	var board: Board
	var attacker: Unit
	var target: Unit
	var other_enemy: Unit

	func attack() -> void:
		board.cell_tapped.emit(attacker.cell)
		board.cell_tapped.emit(target.cell)

var _failures: Array[String] = []


func _ready() -> void:
	_test_same_seed_repeats()
	_test_different_seeds_differ()
	_test_die_range()
	_test_new_match_number()
	_test_both_sides_can_start()
	_test_round_counter()
	_test_scene_dice_defaults()
	await _test_bonuses_fly_into_the_dice()
	_test_dice_land_on_the_roll()
	await _test_no_bonus_animation()
	_test_battle_uses_match_number()
	_test_attack_rules()
	_test_attack_distribution()
	_test_battle_attacks_use_the_dice()
	_test_killing_the_last_enemy_wins()
	# Everything above ran inside one long frame. Let it pass, or the first timed test
	# would see its whole flicker go by in one step.
	for i in 2:
		await get_tree().process_frame
	await _test_roll_blocks_taps_until_it_ends()
	await _test_flicker_keeps_the_same_dice()
	await _test_floating_miss_and_critical()
	await _test_victory_waits_for_the_roll()
	await _test_freeing_during_a_roll()

	for failure in _failures:
		print("FAIL: " + failure)
	if _failures.is_empty():
		print("PASS: dice tests")
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _roll_many(sides: int, count: int) -> Array[int]:
	var result: Array[int] = []
	for i in count:
		result.append(Rng.roll_die(sides))
	return result


func _test_same_seed_repeats() -> void:
	_check(Rng.start_match(12345) == 12345, "start_match(12345) must return 12345")
	var first := _roll_many(20, ROLLS)
	Rng.start_match(0) # play some other match in between
	_roll_many(20, 7)
	Rng.start_match(12345)
	_check(_roll_many(20, ROLLS) == first, "the same seed must give the same sequence")


func _test_different_seeds_differ() -> void:
	Rng.start_match(1)
	var first := _roll_many(20, 50)
	Rng.start_match(2)
	_check(_roll_many(20, 50) != first, "different seeds must give different sequences")


func _test_die_range() -> void:
	Rng.start_match(777)
	for sides: int in [2, 6, 20]:
		var rolls := _roll_many(sides, ROLLS)
		_check(rolls.min() == 1, "d%d: lowest roll must be 1, got %d" % [sides, rolls.min()])
		_check(rolls.max() == sides, "d%d: highest roll must be %d, got %d" % [sides, sides, rolls.max()])


func _test_new_match_number() -> void:
	var numbers := {}
	for i in MATCHES:
		var number: int = Rng.start_match(0)
		numbers[number] = true
		_check(number >= 1 and number <= Rng.MAX_MATCH_SEED, "match number %d out of range" % number)
	_check(numbers.size() > 1, "start_match(0) must not always give the same number")

	# The number on screen must be enough to replay a fight that started as new.
	var shown: int = Rng.start_match(0)
	var played := _roll_many(20, 50)
	Rng.start_match(shown)
	_check(_roll_many(20, 50) == played, "replaying a new match number must repeat it")


func _test_both_sides_can_start() -> void:
	var sides_seen := {}
	for number in range(1, MATCHES + 1):
		Rng.start_match(number)
		sides_seen[Rng.roll_die(MatchState.TEAM_ORDER.size())] = true
	_check(sides_seen.size() == MatchState.TEAM_ORDER.size(), "both sides must be able to start")


func _test_round_counter() -> void:
	for first: String in MatchState.TEAM_ORDER:
		MatchState.reset(first, 42)
		_check(MatchState.match_seed == 42, "reset must store the match number")
		_check(MatchState.first_team == first, "reset must store the first team")
		# Six turns: each round is the first team, then the other one.
		for turn in 6:
			var expected_round := floori(turn / 2.0) + 1
			_check((MatchState.current_team == first) == (turn % 2 == 0),
					"%s starts, turn %d: wrong team" % [first, turn])
			_check(MatchState.round_number == expected_round,
					"%s starts, turn %d: round %d, expected %d"
					% [first, turn, MatchState.round_number, expected_round])
			MatchState.end_turn()


## The real battle scene must use the fixed seed, and roll the starting side first.
func _test_battle_uses_match_number() -> void:
	# load(), not preload(): the per-file check in check_rules.sh does not know the autoloads.
	var battle_scene: PackedScene = load(BATTLE_SCENE_PATH)
	var sides_seen := {}
	for number in range(1, 9):
		Rng.start_match(number)
		var expected: String = MatchState.TEAM_ORDER[Rng.roll_die(MatchState.TEAM_ORDER.size()) - 1]
		sides_seen[expected] = true

		var battle := battle_scene.instantiate()
		battle.set("fixed_seed", number)
		add_child(battle)
		var label: Label = battle.get_node("%MatchLabel")
		_check(MatchState.match_seed == number, "battle must use fixed_seed %d" % number)
		_check(MatchState.first_team == expected, "match %d: %s must start" % [number, expected])
		_check(label.text.contains(str(number)), "match %d: the label must show it" % number)
		battle.free()
	_check(sides_seen.size() == MatchState.TEAM_ORDER.size(), "these matches must cover both sides")


## Every case is resolve(d20, attack bonus, armor, damage die, damage bonus).
func _test_attack_rules() -> void:
	var exact := AttackResult.resolve(7, 3, 10, 4, 2)
	_check(exact.outcome == AttackResult.Outcome.HIT, "a total equal to armor must hit")
	_check(exact.damage == 6, "a hit with 4 on the die must do 6, got %d" % exact.damage)
	_check(exact.natural_roll == 7 and exact.total() == 10 and exact.armor == 10,
			"the result must keep the roll, the bonus and the armor")
	_check(AttackResult.resolve(7, 3, 10, 1, 2).damage == 3, "a hit with 1 on the die must do 3")

	var short := AttackResult.resolve(6, 3, 10, 4, 2)
	_check(short.outcome == AttackResult.Outcome.MISS, "a total one below armor must miss")
	_check(short.damage == 0, "a miss must do no damage")

	var natural_20 := AttackResult.resolve(20, 3, 100, 4, 2)
	_check(natural_20.outcome == AttackResult.Outcome.CRITICAL,
			"a natural 20 must be a critical, even against huge armor")
	_check(natural_20.damage == 12, "a critical must double die + bonus: 12, got %d" % natural_20.damage)

	var natural_1 := AttackResult.resolve(1, 3, 0, 4, 2)
	_check(natural_1.outcome == AttackResult.Outcome.MISS, "a natural 1 must miss, even against armor 0")
	_check(natural_1.damage == 0, "a natural 1 must do no damage")

	var negative := AttackResult.resolve(10, 3, 10, 1, -5)
	_check(negative.damage == 0, "a negative damage bonus must not heal")


## Bonus 3 against armor 10: the d20 misses on 1-6, hits on 7-19, is critical on 20.
func _test_attack_distribution() -> void:
	Rng.start_match(DISTRIBUTION_SEED)
	var counts := {
		AttackResult.Outcome.MISS: 0,
		AttackResult.Outcome.HIT: 0,
		AttackResult.Outcome.CRITICAL: 0,
	}
	var damages := {}
	for i in ATTACK_ROLLS:
		var natural_roll: int = Rng.roll_die(AttackResult.ATTACK_DIE)
		var damage_roll: int = Rng.roll_die(8)
		var result := AttackResult.resolve(natural_roll, 3, 10, damage_roll, 2)
		counts[result.outcome] += 1
		damages[result.damage] = true

	_check_share(counts[AttackResult.Outcome.MISS], 0.30, 0.01, "misses")
	_check_share(counts[AttackResult.Outcome.HIT], 0.65, 0.01, "normal hits")
	_check_share(counts[AttackResult.Outcome.CRITICAL], 0.05, 0.005, "criticals")
	var seen: Array = damages.keys()
	seen.sort()
	# 0 = miss, 3-10 = hit, the even numbers from 6 to 20 = critical.
	_check(seen == [0, 3, 4, 5, 6, 7, 8, 9, 10, 12, 14, 16, 18, 20], "unexpected damage numbers: %s" % str(seen))


func _check_share(count: int, expected: float, tolerance: float, what: String) -> void:
	var share := float(count) / ATTACK_ROLLS
	_check(absf(share - expected) <= tolerance,
			"%s: %.3f of the attacks, expected about %.2f" % [what, share, expected])


## Taps real attacks in the battle scene and compares them with a prediction made from
## Rng and AttackResult alone. Misses are included, so a die that is skipped on a miss
## would shift the later rolls and fail here.
func _test_battle_attacks_use_the_dice() -> void:
	var battle_scene: PackedScene = load(BATTLE_SCENE_PATH)
	var outcomes_seen := {}
	var targets_seen := {}
	for number in range(1, 9):
		var armor_of := {"blue": TEST_BLUE_ARMOR, "red": TEST_RED_ARMOR}
		# Predict first: the battle restarts the same sequence when it loads.
		Rng.start_match(number)
		var first_team: String = MatchState.TEAM_ORDER[Rng.roll_die(MatchState.TEAM_ORDER.size()) - 1]
		var target_armor: int = armor_of["red" if first_team == "blue" else "blue"]
		var expected: Array[AttackResult] = []
		for i in ATTACKS_PER_MATCH:
			var natural_roll: int = Rng.roll_die(20)
			var damage_roll: int = Rng.roll_die(8)
			expected.append(AttackResult.resolve(natural_roll, 3, target_armor, damage_roll, 2))

		var battle := battle_scene.instantiate()
		battle.set("fixed_seed", number)
		battle.set("blue_armor", TEST_BLUE_ARMOR)
		battle.set("red_armor", TEST_RED_ARMOR)
		# The predictions above use these, whatever is tuned in battle.tscn.
		battle.set("attack_bonus", 3)
		battle.set("damage_die", 8)
		battle.set("damage_bonus", 2)
		battle.set("flicker_duration", 0.0)
		add_child(battle)
		var units: Array = battle.get("units")
		for unit: Unit in units:
			_check(unit.armor == armor_of[unit.team], "a %s unit must get its side's armor" % unit.team)
		var label: Label = battle.get_node("%AttackLabel")
		_check(label.text.is_empty(), "no attack text before the first attack")

		var attacker: Unit = units.filter(func(u: Unit) -> bool: return u.team == first_team)[0]
		var target: Unit = units.filter(func(u: Unit) -> bool: return u.team != first_team)[0]
		attacker.cell = Vector2i(4, 5)
		target.cell = Vector2i(4, 4)
		targets_seen[target.team] = true
		var board: Board = battle.get_node("%Board")

		for i in ATTACKS_PER_MATCH:
			var wanted := expected[i]
			var where := "match %d, attack %d" % [number, i + 1]
			# Give the attack back and keep the target alive, then tap like a player.
			if battle.get("selected_unit") != null:
				board.cell_tapped.emit(attacker.cell)
			attacker.has_acted = false
			target.health = 100
			board.cell_tapped.emit(attacker.cell)
			board.cell_tapped.emit(target.cell)

			_check(100 - target.health == wanted.damage,
					"%s: %d damage, expected %d" % [where, 100 - target.health, wanted.damage])
			_check(attacker.has_acted, "%s: the attack must be used up, even on a miss" % where)
			_check(label.text == "Needed %d" % target_armor,
					"%s: wrong text '%s'" % [where, label.text])
			var d20: DieView = battle.get_node("%AttackDie")
			var d8: DieView = battle.get_node("%DamageDie")
			var missed := wanted.outcome == AttackResult.Outcome.MISS
			var critical := wanted.outcome == AttackResult.Outcome.CRITICAL
			_check(d20.face_text == str(wanted.total()), "%s: the d20 shows %s" % [where, d20.face_text])
			_check(d20.visible and d8.visible != missed, "%s: the d8 shows only on a hit" % where)
			_check(missed or d8.face_text == str(wanted.damage),
					"%s: the d8 shows %s" % [where, d8.face_text])
			_check(d20.highlighted == critical and (d8.visible and d8.highlighted) == critical,
					"%s: the dice are gold only on a critical" % where)
			outcomes_seen[wanted.outcome] = true
		battle.free()
	_check(outcomes_seen.size() == 3, "these matches must include a miss, a hit and a critical")
	_check(targets_seen.size() == 2, "these matches must attack both sides")


## Damage from the dice can be more than the health left; the last kill still ends the fight.
func _test_killing_the_last_enemy_wins() -> void:
	var battle_scene: PackedScene = load(BATTLE_SCENE_PATH)
	var battle := battle_scene.instantiate()
	battle.set("fixed_seed", 1)
	battle.set("flicker_duration", 0.0)
	battle.set("victory_delay", 0.0)
	add_child(battle)
	var units: Array = battle.get("units")
	var team: String = MatchState.current_team
	var attacker: Unit = units.filter(func(u: Unit) -> bool: return u.team == team)[0]
	var enemies: Array = units.filter(func(u: Unit) -> bool: return u.team != team)
	var target: Unit = enemies[0]
	enemies[1].take_damage(100)
	attacker.cell = Vector2i(4, 5)
	target.cell = Vector2i(4, 4)
	target.health = 1
	target.armor = 0
	var board: Board = battle.get_node("%Board")
	# Seed 1's first d20 is not a natural 1, so against armor 0 the attack must land.
	board.cell_tapped.emit(attacker.cell)
	board.cell_tapped.emit(target.cell)
	_check(battle.get("game_over"), "killing the last enemy must end the fight")
	_check(battle.get_node("%VictoryPanel").visible, "the Victory panel must show")
	battle.free()


func _start_duel(flicker: float, number: int = 1) -> Duel:
	var battle_scene: PackedScene = load(BATTLE_SCENE_PATH)
	var duel := Duel.new()
	duel.battle = battle_scene.instantiate()
	duel.battle.set("fixed_seed", number)
	duel.battle.set("flicker_duration", flicker)
	duel.battle.set("victory_delay", SHORT_VICTORY_DELAY)
	duel.battle.set("attack_bonus", 3)
	duel.battle.set("damage_die", 8)
	duel.battle.set("damage_bonus", 2)
	duel.battle.set("bonus_duration", flicker)
	add_child(duel.battle)
	duel.board = duel.battle.get_node("%Board")
	var units: Array = duel.battle.get("units")
	var team: String = MatchState.current_team
	var enemies: Array = units.filter(func(u: Unit) -> bool: return u.team != team)
	duel.attacker = units.filter(func(u: Unit) -> bool: return u.team == team)[0]
	duel.target = enemies[0]
	duel.other_enemy = enemies[1]
	duel.attacker.cell = ATTACKER_CELL
	duel.target.cell = TARGET_CELL
	return duel


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Wait for the die to stop, but never for ever.
func _wait_for_roll(battle: Node) -> void:
	var deadline := Time.get_ticks_msec() + WAIT_LIMIT_MSEC
	while battle.get("is_rolling") and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(not battle.get("is_rolling"), "the roll must end")


func _floating_texts(board: Board) -> Array[Node]:
	return board.get_children().filter(func(n: Node) -> bool: return n is FloatingText)


func _test_roll_blocks_taps_until_it_ends() -> void:
	# What the d20 of match 1 gives: it comes right after the starting side.
	Rng.start_match(1)
	Rng.roll_die(MatchState.TEAM_ORDER.size())
	var natural_roll: int = Rng.roll_die(AttackResult.ATTACK_DIE)
	var duel := _start_duel(SHORT_FLICKER)
	duel.target.armor = 0 # seed 1's first d20 is not a natural 1, so this is a hit
	var label: Label = duel.battle.get_node("%AttackLabel")
	var button: Button = duel.battle.get_node("%EndTurnButton")
	var team: String = MatchState.current_team

	duel.attack()
	_check(duel.battle.get("is_rolling"), "a tapped attack must start the roll")
	var d20: DieView = duel.battle.get_node("%AttackDie")
	var d8: DieView = duel.battle.get_node("%DamageDie")
	_check(d20.visible and not d8.visible, "only the d20 is thrown at first")
	_check(label.text.is_empty(), "no words while the dice roll")
	_check(button.disabled, "End turn must be disabled during the roll")
	_check(duel.board.attack_cells.is_empty(), "red cells must go when the roll starts")
	var first_turn := d20.orientation
	while duel.battle.get("is_rolling") and d20.orientation.is_equal_approx(first_turn):
		await get_tree().process_frame
	_check(duel.battle.get("is_rolling") and d20.spin != 0.0
			and not d20.orientation.is_equal_approx(first_turn), "the d20 must tumble")

	# Give everything back, so that only the roll itself can stop these taps.
	duel.attacker.has_acted = false
	# The free cell first: the attacker is still selected, so only the roll blocks the move.
	duel.board.cell_tapped.emit(FREE_CELL)
	duel.board.cell_tapped.emit(duel.target.cell)
	duel.board.cell_tapped.emit(duel.attacker.cell)
	button.pressed.emit()
	_check(not duel.attacker.has_acted, "a second tap must not attack again")
	_check(duel.attacker.cell == ATTACKER_CELL, "a tap during the roll must not move")
	_check(duel.battle.get("selected_unit") == duel.attacker,
			"a tap during the roll must not change the selection")
	_check(MatchState.current_team == team, "End turn must do nothing during the roll")
	_check(duel.target.health == FULL_HEALTH, "no damage before the die stops")
	_check(_floating_texts(duel.board).is_empty(), "no floating number before the die stops")
	duel.attacker.has_acted = true

	while duel.battle.get("is_rolling") and not d8.visible:
		await get_tree().process_frame
	_check(duel.battle.get("is_rolling") and d8.visible, "the d8 must be thrown after the d20")
	_check(d20.spin == 0.0 and d20.hop == 0.0, "the d20 must have landed before the d8")
	var shown_before_d8 := d20.face_text # must already be the real roll

	await _wait_for_roll(duel.battle)
	var damage := FULL_HEALTH - duel.target.health
	_check(damage > 0, "the hit must take health after the roll")
	_check(d8.face_text == str(damage),
			"the d8 must end on the damage %d, got %s" % [damage, d8.face_text])
	_check(shown_before_d8 == str(natural_roll + 3),
			"the d20 must show roll + 3 before the d8 is thrown, got %s" % shown_before_d8)
	_check(label.text == "Needed 0", "only the needed number must show, got '%s'" % label.text)
	_check(not button.disabled, "End turn must work again after the roll")
	_check(duel.battle.get("selected_unit") == duel.attacker,
			"a unit that can still move must stay selected")
	_check(not duel.battle.get("reachable_cells").is_empty(), "its green cells must be back")

	var texts := _floating_texts(duel.board)
	_check(texts.size() == 1, "one floating number under the Board, got %d" % texts.size())
	if texts.size() == 1:
		var floating: FloatingText = texts[0]
		_check(floating.text == "-%d" % damage, "the number must be -%d, got %s" % [damage, floating.text])
		_check(floating.mouse_filter == Control.MOUSE_FILTER_IGNORE, "it must not catch taps")
		await _seconds(FloatingText.SHOW_TIME + 0.2)
		_check(not is_instance_valid(floating), "the floating number must remove itself")
	_check(d20.visible and d8.visible, "both dice stay until the turn ends")
	button.pressed.emit()
	_check(not d20.visible and not d8.visible, "End turn must put both dice away")
	_check(label.text.is_empty(), "End turn must put the text away with the dice")
	duel.battle.free()


## Plays several attacks and returns everything the dice decided, plus the next roll.
func _play_attacks(flicker: float, number: int) -> Array:
	var duel := _start_duel(flicker, number)
	var label: Label = duel.battle.get_node("%AttackLabel")
	var record: Array = []
	for i in 3:
		if duel.battle.get("selected_unit") != null:
			duel.board.cell_tapped.emit(duel.attacker.cell)
		duel.attacker.has_acted = false
		duel.target.health = 100
		duel.attack()
		await _wait_for_roll(duel.battle)
		var d20: DieView = duel.battle.get_node("%AttackDie")
		var d8: DieView = duel.battle.get_node("%DamageDie")
		record.append([duel.target.health, label.text, d20.face_text, d8.visible, d8.face_text if d8.visible else ""])
	record.append(Rng.roll_die(1000000))
	duel.battle.free()
	return record


func _test_flicker_keeps_the_same_dice() -> void:
	for number in range(1, 4):
		var instant: Array = await _play_attacks(0.0, number)
		var flickered: Array = await _play_attacks(TINY_FLICKER, number)
		_check(instant == flickered,
				"match %d: the flicker changed the dice: %s, expected %s" % [number, flickered, instant])


func _test_floating_miss_and_critical() -> void:
	var duel := _start_duel(TINY_FLICKER)
	duel.target.armor = 100
	var d20: DieView = duel.battle.get_node("%AttackDie")
	var d8: DieView = duel.battle.get_node("%DamageDie")
	duel.attack()
	var d8_seen := d8.visible
	while duel.battle.get("is_rolling"):
		await get_tree().process_frame
		d8_seen = d8_seen or d8.visible
	_check(not d8_seen, "a miss must never throw the d8")
	_check(d20.visible, "the d20 must stay to be read")
	var texts := _floating_texts(duel.board)
	_check(texts.size() == 1 and (texts[0] as Label).text == "Miss", "a miss must float 'Miss'")
	duel.battle.get_node("%EndTurnButton").pressed.emit()
	_check(not d20.visible and not d8.visible, "End turn must put the dice away")
	duel.battle.free()

	# The first match number whose first attack is a natural 20.
	var number := 0
	var found := false
	while not found and number < MATCHES:
		number += 1
		Rng.start_match(number)
		Rng.roll_die(MatchState.TEAM_ORDER.size())
		found = Rng.roll_die(AttackResult.ATTACK_DIE) == AttackResult.NATURAL_CRITICAL
	_check(found, "no natural 20 found to test with")
	duel = _start_duel(TINY_FLICKER, number)
	duel.target.health = 100
	duel.attack()
	await _wait_for_roll(duel.battle)
	texts = _floating_texts(duel.board)
	_check(texts.size() == 1, "a critical must float a number")
	if texts.size() == 1:
		var floating: Label = texts[0]
		_check(floating.text == "-%d" % (100 - duel.target.health), "wrong critical number")
		_check(floating.get_theme_color("font_color") == Color(1.0, 0.80, 0.2),
				"a critical must be gold")
		_check(floating.get_theme_font_size("font_size") > 28, "a critical must be larger")
	duel.battle.free()


func _test_victory_waits_for_the_roll() -> void:
	var duel := _start_duel(TINY_FLICKER)
	duel.other_enemy.take_damage(100)
	duel.target.health = 1
	duel.target.armor = 0
	var panel: PanelContainer = duel.battle.get_node("%VictoryPanel")
	var button: Button = duel.battle.get_node("%EndTurnButton")

	duel.attack()
	_check(not duel.battle.get("game_over"), "the fight must not end before the die stops")
	await _wait_for_roll(duel.battle)
	var killed_at := Time.get_ticks_msec()
	_check(duel.battle.get("game_over"), "game_over must be set at once")
	_check(not panel.visible, "the Victory panel must wait")
	_check(button.disabled, "End turn must stay disabled after the last kill")
	_check(_floating_texts(duel.board).size() == 1, "the number must stay after the unit dies")
	duel.board.cell_tapped.emit(duel.attacker.cell)
	_check(duel.battle.get("selected_unit") == null, "nothing can be picked after the last kill")

	while not panel.visible and Time.get_ticks_msec() < killed_at + WAIT_LIMIT_MSEC:
		await get_tree().process_frame
	var waited := (Time.get_ticks_msec() - killed_at) / 1000.0
	_check(panel.visible, "the Victory panel must show after the delay")
	_check(waited >= SHORT_VICTORY_DELAY * 0.5, "the Victory panel came too early: %.2f s" % waited)
	duel.battle.free()


## Errors from a timer that outlives its nodes show up in the log, which check_rules.sh reads.
func _test_freeing_during_a_roll() -> void:
	# The whole scene, mid-roll.
	var duel := _start_duel(SHORT_FLICKER)
	duel.attack()
	duel.battle.free()
	await _seconds(SHORT_FLICKER * 5 + 0.1) # longer than the whole roll would have taken

	# The whole scene, while the Victory panel is waiting.
	duel = _start_duel(0.0)
	duel.other_enemy.take_damage(100)
	duel.target.health = 1
	duel.target.armor = 0
	duel.attack()
	_check(duel.battle.get("game_over"), "the last enemy must be dead")
	duel.battle.free()
	await _seconds(SHORT_VICTORY_DELAY + 0.1)

	# Only the target.
	duel = _start_duel(TINY_FLICKER)
	duel.attack()
	duel.target.free()
	await _wait_for_roll(duel.battle)
	_check(_floating_texts(duel.board).is_empty(), "no number for a target that is gone")
	_check(not (duel.battle.get_node("%EndTurnButton") as Button).disabled,
			"End turn must work after the target vanished")
	duel.battle.free()

	# Only the attacker: the dice were already rolled, so the damage still lands.
	duel = _start_duel(TINY_FLICKER)
	duel.target.armor = 0
	duel.attack()
	duel.attacker.free()
	await _wait_for_roll(duel.battle)
	_check(duel.target.health < FULL_HEALTH, "the damage must land without the attacker")
	_check(duel.battle.get("selected_unit") == null, "a unit that is gone cannot stay selected")
	duel.battle.free()


## The game as shipped: +3 to hit, damage is one d8 + 2, and no dice before a roll.
func _test_scene_dice_defaults() -> void:
	var battle_scene: PackedScene = load(BATTLE_SCENE_PATH)
	var battle := battle_scene.instantiate()
	add_child(battle)
	_check(battle.get("damage_die") == 8, "the damage die must be a d8")
	_check(battle.get("damage_bonus") == 2, "the damage bonus must be 2")
	_check(battle.get("attack_bonus") == 3, "the attack bonus must be 3")
	var d20: DieView = battle.get_node("%AttackDie")
	var d8: DieView = battle.get_node("%DamageDie")
	_check(d20.sides == 20 and d8.sides == 8, "the screen must show a d20 and a d8")
	_check(not d20.visible and not d8.visible, "no dice before anything is rolled")
	battle.free()


## Watches a hit and a critical frame by frame: each die lands on the bare roll, the bonus
## appears beside it, and only then does the number change.
func _test_bonuses_fly_into_the_dice() -> void:
	for critical: bool in [false, true]:
		var number := 0
		var natural_roll := 0
		var damage_roll := 0
		var found := false
		while not found and number < MATCHES:
			number += 1
			Rng.start_match(number)
			Rng.roll_die(MatchState.TEAM_ORDER.size())
			natural_roll = Rng.roll_die(AttackResult.ATTACK_DIE)
			damage_roll = Rng.roll_die(8)
			found = (natural_roll == 20) if critical else (natural_roll >= 7 and natural_roll < 20)
		var duel := _start_duel(SHORT_FLICKER, number)
		duel.target.health = 100
		var d20: DieView = duel.battle.get_node("%AttackDie")
		var d8: DieView = duel.battle.get_node("%DamageDie")
		duel.attack()
		# Every new "die:number:bonus" seen once the die has stopped tumbling.
		var seen: Array[String] = []
		# Every "die:number" that swells right after a bonus lands.
		var landed: Array[String] = []
		var d20_rest := Basis.IDENTITY
		while duel.battle.get("is_rolling"):
			await get_tree().process_frame
			for die: DieView in [d20, d8]:
				var state := "%d:%s:%s" % [die.sides, die.face_text, die.bonus_text]
				if die.visible and not die.bonus_text.is_empty() and not seen.has(state):
					seen.append(state)
					if die == d20:
						d20_rest = d20.orientation
				var total := "%d:%s" % [die.sides, die.face_text]
				if die.visible and die.number_scale > 1.0 and not landed.has(total):
					landed.append(total)
		var expected: Array[String] = [
			"20:%d:+3" % natural_roll,
			"8:%d:+2" % damage_roll,
		]
		if critical:
			expected.append("8:%d:x2" % (damage_roll + 2))
		_check(seen == expected, "bonuses seen %s, expected %s" % [seen, expected])
		var damage := (damage_roll + 2) * (2 if critical else 1)
		var totals: Array[String] = ["20:%d" % (natural_roll + 3), "8:%d" % (damage_roll + 2)]
		if critical:
			totals.append("8:%d" % damage)
		_check(landed == totals, "totals seen %s, expected %s" % [landed, totals])
		_check(d20.orientation.is_equal_approx(d20_rest), "a landed die must not move again")
		_check(d20.face_text == str(natural_roll + 3), "the d20 must end on the total")
		_check(d8.face_text == str(damage), "the d8 must end on %d, got %s" % [damage, d8.face_text])
		_check(d20.bonus_text.is_empty() and d8.bonus_text.is_empty(), "no bonus left over")
		duel.battle.free()


## Every number must be on the die once, and a landed die must turn that face to the player.
func _test_dice_land_on_the_roll() -> void:
	# 6 and 12 have no shape of their own, but the roll must still be what is shown.
	for sides: int in [20, 8, 6, 12]:
		var die := DieView.new()
		die.sides = sides
		add_child(die)
		var landed_on := {}
		for value in range(1, sides + 1):
			die.show_face(value)
			_check(die.front_offset().length() < 0.001,
					"d%d: the number %d must sit in the middle of the die" % [sides, value])
			_check(die.front_number() == value,
					"d%d shows the face %d, not %d" % [sides, die.front_number(), value])
			# The end of the tumble is the same place, so nothing jumps on landing.
			die.animate(1.0, value)
			_check(die.front_number() == value, "d%d must tumble onto %d" % [sides, value])
			landed_on[die.front_number()] = true
		_check(landed_on.size() == sides, "d%d must show %d different numbers" % [sides, sides])
		die.free()


## With the bonus animation off, or nothing to add, the totals still show and nothing flies.
func _test_no_bonus_animation() -> void:
	for attack_bonus: int in [3, 0]:
		var duel := _start_duel(TINY_FLICKER)
		duel.battle.set("bonus_duration", 0.0 if attack_bonus == 3 else TINY_FLICKER)
		duel.battle.set("attack_bonus", attack_bonus)
		duel.target.armor = 0
		Rng.start_match(1)
		Rng.roll_die(MatchState.TEAM_ORDER.size())
		var wanted := str(Rng.roll_die(AttackResult.ATTACK_DIE) + attack_bonus)
		Rng.start_match(1)
		Rng.roll_die(MatchState.TEAM_ORDER.size())
		var d20: DieView = duel.battle.get_node("%AttackDie")
		var d8: DieView = duel.battle.get_node("%DamageDie")
		duel.attack()
		var flew := false
		while duel.battle.get("is_rolling") and not d8.visible:
			await get_tree().process_frame
			flew = flew or not d20.bonus_text.is_empty()
		_check(duel.battle.get("is_rolling") and d20.face_text == wanted,
				"bonus %d: the d20 must show %s before the d8, got %s"
				% [attack_bonus, wanted, d20.face_text])
		_check(not flew, "bonus %d: nothing must fly into the d20" % attack_bonus)
		await _wait_for_roll(duel.battle)
		duel.battle.free()
