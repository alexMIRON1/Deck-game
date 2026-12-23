extends Node
## Autoload: the only place that makes random numbers.
## A match number (the seed) always gives the same sequence, so a fight can be replayed.

const MAX_MATCH_SEED: int = 999999 # short enough to read out loud

var _generator := RandomNumberGenerator.new()


## Start the random sequence for a match and return its match number.
## 0 picks a new number; any other value is used as is and repeats that match.
func start_match(fixed_seed: int = 0) -> int:
	var match_seed := fixed_seed
	if match_seed == 0:
		_generator.randomize()
		match_seed = _generator.randi_range(1, MAX_MATCH_SEED)
	# Seeding after picking the number restarts the sequence, so a replay matches.
	_generator.seed = match_seed
	return match_seed


## Roll one die: a whole number from 1 to `sides`.
func roll_die(sides: int) -> int:
	return _generator.randi_range(1, sides)
