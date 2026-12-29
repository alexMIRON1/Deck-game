extends Node
## Autoload: match-level data only (match number, who started, whose turn it is, which round).
## Per-unit state (moved, health, ...) lives on the units, never here.

signal turn_changed(team: String, round_number: int)

const TEAM_ORDER: Array[String] = ["blue", "red"]

var match_seed: int = 0
var first_team: String = TEAM_ORDER[0]
var current_team: String = TEAM_ORDER[0]
var round_number: int = 1


## Start a new match: `new_first_team` takes the first turn of every round.
func reset(new_first_team: String, new_match_seed: int) -> void:
	match_seed = new_match_seed
	first_team = new_first_team
	current_team = first_team
	round_number = 1
	turn_changed.emit(current_team, round_number)


## Pass the turn to the other team. A new round starts when the first team is up again.
func end_turn() -> void:
	var next_index := (TEAM_ORDER.find(current_team) + 1) % TEAM_ORDER.size()
	current_team = TEAM_ORDER[next_index]
	if current_team == first_team:
		round_number += 1
	turn_changed.emit(current_team, round_number)
