extends Node
## Automatic check of the dice, the attack rules and the round counter. Run it as a scene, so the autoloads
## exist: godot --headless --path . res://tests/dice_test.tscn
## Exit code 0 = pass, 1 = fail.

const ROLLS: int = 1000
const MATCHES: int = 200
const ATTACK_ROLLS: int = 100000
const DISTRIBUTION_SEED: int = 4242
const ATTACKS_PER_MATCH: int = 12
const TEST_BLUE_ARMOR: int = 8
const TEST_RED_ARMOR: int = 14
const BATTLE_SCENE_PATH: String = "res://scenes/battle/battle.tscn"

var _failures: Array[String] = []


func _ready() -> void:
	_test_same_seed_repeats()
	_test_different_seeds_differ()
	_test_die_range()
	_test_new_match_number()
	_test_both_sides_can_start()
	_test_round_counter()
	_test_battle_uses_match_number()
	_test_attack_rules()
	_test_attack_distribution()
	_test_battle_attacks_use_the_dice()
	_test_killing_the_last_enemy_wins()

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
		var result := AttackResult.resolve(natural_roll, 3, 10, Rng.roll_die(4), 2)
		counts[result.outcome] += 1
		damages[result.damage] = true

	_check_share(counts[AttackResult.Outcome.MISS], 0.30, 0.01, "misses")
	_check_share(counts[AttackResult.Outcome.HIT], 0.65, 0.01, "normal hits")
	_check_share(counts[AttackResult.Outcome.CRITICAL], 0.05, 0.005, "criticals")
	var seen: Array = damages.keys()
	seen.sort()
	# 0 = miss, 3-6 = hit, 6, 8, 10, 12 = critical.
	_check(seen == [0, 3, 4, 5, 6, 8, 10, 12], "unexpected damage numbers: %s" % str(seen))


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
			var damage_roll: int = Rng.roll_die(4)
			expected.append(AttackResult.resolve(natural_roll, 3, target_armor, damage_roll, 2))

		var battle := battle_scene.instantiate()
		battle.set("fixed_seed", number)
		battle.set("blue_armor", TEST_BLUE_ARMOR)
		battle.set("red_armor", TEST_RED_ARMOR)
		# The predictions above use these, whatever is tuned in battle.tscn.
		battle.set("attack_bonus", 3)
		battle.set("damage_die", 4)
		battle.set("damage_bonus", 2)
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
			var lines := label.text.split("\n")
			_check(lines.size() == 3, "%s: the label must have three lines" % where)
			if lines.size() == 3:
				_check(lines[0] == "Rolled %d + 3 = %d" % [wanted.natural_roll, wanted.total()],
						"%s: wrong roll line '%s'" % [where, lines[0]])
				_check(lines[1] == "Needed %d" % target_armor,
						"%s: wrong armor line '%s'" % [where, lines[1]])
				var third: String = [
					"Miss",
					"Hit for %d" % wanted.damage,
					"Critical hit! %d damage" % wanted.damage,
				][wanted.outcome]
				_check(lines[2] == third, "%s: '%s', expected '%s'" % [where, lines[2], third])
			outcomes_seen[wanted.outcome] = true
		battle.free()
	_check(outcomes_seen.size() == 3, "these matches must include a miss, a hit and a critical")
	_check(targets_seen.size() == 2, "these matches must attack both sides")


## Damage from the dice can be more than the health left; the last kill still ends the fight.
func _test_killing_the_last_enemy_wins() -> void:
	var battle_scene: PackedScene = load(BATTLE_SCENE_PATH)
	var battle := battle_scene.instantiate()
	battle.set("fixed_seed", 1)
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
