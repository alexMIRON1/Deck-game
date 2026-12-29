extends "res://tools/demo_player.gd"
## Example demo: walk, hit, and end the turn. Copy it for a new pull request and show
## the part that changed.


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

	await caption("Attack: tap the red cell")
	var health_before: int = fighter.health
	await tap_cell(fighter.cell)
	check(target.has_acted, "the enemy used its attack")
	# Once attacks can miss (dice), give the demo a fixed seed so that this one hits.
	check(fighter.health < health_before, "the hit took health: %d -> %d" % [health_before, fighter.health])
