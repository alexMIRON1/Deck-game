extends Node
## Autoload: match-level data only (whose turn it is, which round).
## Per-unit state (moved, health, ...) lives on the units, never here.

signal turn_changed(team: String, round_number: int)

const TEAM_ORDER: Array[String] = ["blue", "red"]

var current_team: String = TEAM_ORDER[0]
var round_number: int = 1


func reset() -> void:
	current_team = TEAM_ORDER[0]
	round_number = 1
	turn_changed.emit(current_team, round_number)


## Pass the turn to the other team. A new round starts when blue is up again.
func end_turn() -> void:
	var next_index := (TEAM_ORDER.find(current_team) + 1) % TEAM_ORDER.size()
	current_team = TEAM_ORDER[next_index]
	if next_index == 0:
		round_number += 1
	turn_changed.emit(current_team, round_number)
