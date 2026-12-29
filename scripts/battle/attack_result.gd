class_name AttackResult
extends RefCounted
## The outcome of one attack, worked out from dice that were already rolled.
## It rolls nothing itself, so any numbers can be tested.

enum Outcome { MISS, HIT, CRITICAL }

const ATTACK_DIE: int = 20
const NATURAL_MISS: int = 1      # always misses, whatever the numbers
const NATURAL_CRITICAL: int = 20 # always hits, and hurts more
const CRITICAL_MULTIPLIER: int = 2

var natural_roll: int = 0 # what the d20 showed, before the bonus
var attack_bonus: int = 0
var armor: int = 0        # the target's armor: the total needed to hit
var outcome: Outcome = Outcome.MISS
var damage_roll: int = 0  # what the damage die showed
var damage_bonus: int = 0
var damage: int = 0


static func resolve(
		new_natural_roll: int,
		new_attack_bonus: int,
		target_armor: int,
		new_damage_roll: int,
		new_damage_bonus: int) -> AttackResult:
	var result := AttackResult.new()
	result.natural_roll = new_natural_roll
	result.attack_bonus = new_attack_bonus
	result.armor = target_armor
	result.damage_roll = new_damage_roll
	result.damage_bonus = new_damage_bonus

	if new_natural_roll == NATURAL_CRITICAL:
		result.outcome = Outcome.CRITICAL
		result.damage = (new_damage_roll + new_damage_bonus) * CRITICAL_MULTIPLIER
	elif new_natural_roll != NATURAL_MISS and result.total() >= target_armor:
		result.outcome = Outcome.HIT
		result.damage = new_damage_roll + new_damage_bonus
	# A negative setting must never heal the target.
	result.damage = maxi(result.damage, 0)
	return result


## The d20 plus the attack bonus, the number that is compared with armor.
func total() -> int:
	return natural_roll + attack_bonus
