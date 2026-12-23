extends Node
## Automatic check of the dice and the round counter. Run it as a scene, so the autoloads
## exist: godot --headless --path . res://tests/dice_test.tscn
## Exit code 0 = pass, 1 = fail.

const ROLLS: int = 1000
const MATCHES: int = 200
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
