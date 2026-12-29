extends "res://tools/demo_player.gd"
## Example demo: walk, hit, and end the turn. Copy it for a new pull request and show
## the part that changed.

## Dice sequence: a miss (d20 3), a hit (d20 17, d8 3) and a critical (d20 20, d8 2).
const DICE_SEED: int = 8526


func play() -> void:
	var match_state := autoload("MatchState")
	# Either side may start, so ask the game instead of assuming blue.
	var team: String = match_state.current_team
	var mine: Array = current_scene.units.filter(func(unit: Node2D) -> bool: return unit.team == team)
	var enemies: Array = current_scene.units.filter(func(unit: Node2D) -> bool: return unit.team != team)
	var fighter: Node2D = mine[0]
	var target: Node2D = enemies[0]
	var forward := Vector2i(0, signi(target.cell.y - fighter.cell.y))

	await caption("Walk: tap a unit, then a green cell")
	var goal: Vector2i = fighter.cell + forward * 4
	await tap_cell(fighter.cell)
	await tap_cell(goal)
	check(fighter.cell == goal, "the unit walked 4 cells")

	await caption("End turn: the other side plays")
	await tap_button("EndTurnButton")
	check(match_state.current_team != team, "the turn passed to the other side")

	await caption("The enemy walks next to our unit")
	goal = fighter.cell + forward
	await tap_cell(target.cell)
	await tap_cell(goal)
	check(target.cell == goal, "the enemy walked next to our unit")

	var d20: Control = ui("AttackDie")
	var d8: Control = ui("DamageDie")
	# Attacks can miss, so restart the dice at a sequence with all three results.
	autoload("Rng").start_match(DICE_SEED)

	check(not d20.visible and not d8.visible, "no dice before anything is rolled")

	await caption("The enemy attacks: +3 flies into the d20, still a miss")
	await tap_cell(fighter.cell)
	await wait_for_roll()
	check(d20.face_text == "6" and not d8.visible, "3 + 3 on the d20, no d8 on a miss")
	check(fighter.health == 10, "a miss takes no health")

	await tap_button("EndTurnButton")
	check(not d20.visible, "End turn put the dice away")
	await caption("We attack: +3 on the d20, then +2 on the d8")
	await tap_cell(fighter.cell)
	await tap_cell(target.cell)
	await wait_for_roll()
	check(d20.face_text == "20" and d8.face_text == "5", "17 + 3 and 3 + 2 on the dice")
	check(target.health == 5, "3 + 2 took 5 health")
	check(ui("AttackLabel").text == "Needed 10", "only the needed number is written")

	await tap_button("EndTurnButton")
	await caption("A natural 20: +2 on the d8, then x2")
	await tap_cell(target.cell)
	await tap_cell(fighter.cell)
	await wait_for_roll()
	check(d20.face_text == "23" and d8.face_text == "8", "20 + 3 and (2 + 2) x 2 on the dice")
	check(fighter.health == 2, "(2 + 2) x 2 took 8 health: %d left" % fighter.health)
	await caption("The dice stay until the turn ends")
	await tap_button("EndTurnButton")
	check(not d20.visible and not d8.visible, "End turn put the dice away")
	await caption("Gone until the next roll")
