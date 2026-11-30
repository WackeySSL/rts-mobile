class_name DemoCommand
extends Resource
## One scripted order of a demo (plan row V1, ADR 0058 section 6): at `tick` the seat `player` gives
## it, through CommandQueue like any player (CLAUDE.md rule 4). The units or the building it names
## are found in the world just before that tick, so a script names types and cells, never ids.
## Tools only: nothing in the game loads it.

const KIND_ATTACK_MOVE: StringName = &"attack_move"
const KIND_MOVE: StringName = &"move"
const KIND_SELL: StringName = &"sell"
const KIND_SUPERWEAPON: StringName = &"superweapon"
const KINDS: Array[StringName] = [KIND_ATTACK_MOVE, KIND_MOVE, KIND_SELL, KIND_SUPERWEAPON]

## The tick the order is played on (1 or later).
@export var tick: int = 1
@export var player: int = 1
@export var kind: StringName = KIND_ATTACK_MOVE
## The target tile (attack-move, move, superweapon).
@export var cell: Vector2i = Vector2i.ZERO
## attack-move and move: only the player's mobile units of this type; empty is all of them.
@export var unit_type: StringName = &""
## sell and superweapon: the player's building of this type (the lowest id when there are more).
@export var building_type: StringName = &""


## What makes the order unplayable; empty when it is fine.
func problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if tick < 1:
		found.append("command tick %d is before tick 1" % tick)
	if player < 1 or player > 2:
		found.append("command at tick %d names player %d" % [tick, player])
	if not KINDS.has(kind):
		found.append("command at tick %d has kind %s" % [tick, kind])
	if kind in [KIND_SELL, KIND_SUPERWEAPON] and building_type.is_empty():
		found.append("command at tick %d needs a building_type" % tick)
	return found


## The Command for `world` as it is now, or null when nothing of the player's matches.
func build(world: World) -> Command:
	var x: int = cell.x * 1000 + 500
	var y: int = cell.y * 1000 + 500
	if kind == KIND_SELL or kind == KIND_SUPERWEAPON:
		var building: int = _building_id(world)
		if building == 0:
			return null
		if kind == KIND_SELL:
			return Command.sell(player, building)
		return Command.superweapon(player, building, x, y)
	var ids: PackedInt32Array = _unit_ids(world)
	if ids.is_empty():
		return null
	if kind == KIND_MOVE:
		return Command.move(player, ids, x, y)
	return Command.attack_move(player, ids, x, y)


func _unit_ids(world: World) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for row: int in world.unit_id.size():
		if world.owner[row] != player or world.hp[row] <= 0:
			continue
		var type: int = world.type_index[row]
		if world.type_foot_w[type] > 0:
			continue
		if not unit_type.is_empty() and world.type_ids[type] != unit_type:
			continue
		ids.append(world.unit_id[row])
		if ids.size() == Command.MAX_UNITS:
			break
	return ids


func _building_id(world: World) -> int:
	var best: int = 0
	for row: int in world.unit_id.size():
		var type: int = world.type_index[row]
		if world.owner[row] != player or world.hp[row] <= 0 or world.type_foot_w[type] == 0:
			continue
		if world.type_ids[type] != building_type:
			continue
		if best == 0 or world.unit_id[row] < best:
			best = world.unit_id[row]
	return best
