class_name SideStrength
extends RefCounted
## One player's strength as three totals (ADR 0069 section 2, plan row ADAPT2): what an Easy or
## Normal computer player reads of the human it adapts to, only to hold itself back (`AiAdapt`,
## ADAPT3), never to gain an advantage. It is read from the World, fog or not, at the tick of the
## seat's view (`AiDriver`), and holds totals only: no row, no cell, no type, so nothing in it says
## where the player is. Pure: no Node, no clock, no random number, no float, and it writes nothing
## to the World. Only `OpponentAi` (which holds it) and `AiAdapt` (which reads it) may name it in
## game/ai (a project scan test pins the list).

## The player the totals are of, and the World's tick they were read at.
var player: int = 0
var tick: int = 0
## The player's live combat units (a moving type with a weapon, harvesters aside), each at its cost
## scaled by its hit points (`AiIntel.value_at`'s rule): what its army is worth now.
var army_value: int = 0
## The player's complete buildings with a weapon (no site), by the same rule.
var defence_value: int = 0
## The player's live harvesters (a moving type with a cargo, `type_harvest` above 0).
var harvesters: int = 0


## The totals of `player` in `world` at its tick. A row with no hit points left is not counted.
static func of(world: World, player: int) -> SideStrength:
	var out: SideStrength = SideStrength.new()
	out.player = player
	out.tick = world.tick
	for row: int in world.unit_count():
		if world.owner[row] != player or world.hp[row] <= 0:
			continue
		var type: int = world.type_index[row]
		if world.type_foot_w[type] > 0:
			if world.build_left[row] == 0 and world.type_weapon[type] >= 0:
				out.defence_value += _value(world, type, world.hp[row])
			continue
		if world.type_speed[type] <= 0:
			continue
		if world.type_harvest[type] > 0:
			out.harvesters += 1
		elif world.type_weapon[type] >= 0:
			out.army_value += _value(world, type, world.hp[row])
	return out


## A row of `type` with `hp` hit points: its cost scaled by its share of the type's hit points.
@warning_ignore("integer_division")
static func _value(world: World, type: int, hp: int) -> int:
	var cost: int = world.type_cost[type]
	var max_hp: int = world.type_max_hp[type]
	if max_hp <= 0:
		return cost
	return cost * clampi(hp, 0, max_hp) / max_hp
