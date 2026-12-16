class_name AiUnitControl
extends RefCounted
## Hard's unit control of the army manager (`step_back`, `focus`), moved out of `AiArmy` to make
## room in it (no behaviour change). The level's switches (`unit_retreat_hp`, `focus_fire`), the
## counters (`stepbacks`, `focuses`, `tests`) and the order helpers stay on the `AiArmy` passed in;
## this object keeps its scratch lists and the focus search's cap flag, and holds no reference to
## the army.

## Scratch for the swap of the withdrawn list of `step_back`.
var _kept: PackedInt32Array = PackedInt32Array()
## The ids under the step-back percent that have not stepped back yet (`step_back`).
var _low: PackedInt32Array = PackedInt32Array()
## Whether the last focus search ran into the test cap.
var _capped: bool = false


## Hard's step-back: an own combat unit under `unit_retreat_hp` percent of its type's hp that has
## not stepped back yet goes to the staging point with one `MOVE` (no fire on the way) and leaves
## its squad for the home squad. It is then left out of wave launches and joins only: it still takes
## the defence, the focus, the return, the shift order and the all-in. The sim has no healing, so it
## stays withdrawn until it dies. All or nothing: when the order is refused the units are asked
## again next think. No order from the all-in tick (no retreat then; the all-in takes the unit
## anyway). Walks the memory's unit list, no pass.
func step_back(army: AiArmy, view: PlayerView, memory: AiMemory, out: Array[Command]) -> void:
	if army.unit_retreat_hp == 0:
		return
	_low.clear()
	_kept.clear()
	for at: int in memory.unit_id.size():
		var id: int = memory.unit_id[at]
		var max_hp: int = view.type_max_hp[view.row_type(view.row_of(id))]
		if max_hp <= 0 or memory.unit_hp[at] * 100 >= max_hp * army.unit_retreat_hp:
			continue
		if army._withdrawn(memory, id):
			_kept.append(id)
		else:
			_low.append(id)
	if not _low.is_empty() and memory.has_staging() and not army._all_in_wave(view, memory):
		var stage: Vector2i = Vector2i(memory.staging_x, memory.staging_y)
		if army._order(view, memory, out, _low, stage, AiMemory.Owner.STAGING, AiArmy._at(stage)):
			for id: int in _low:
				memory.member_squad[memory.member_id.bsearch(id)] = AiArmy.HOME
			_kept.append_array(_low)
			_kept.sort()
			army.stepbacks += _low.size()
	var old: PackedInt32Array = memory.withdrawn_id
	memory.withdrawn_id = _kept
	_kept = old


## Hard's focus fire for `squad`: the weakest seen enemy combat unit (fewest hp, the lowest id on a
## tie) that a weapon of the group can hit (`weapon_targets` against the layer, P250) within the
## defence radius of the group's centre, at most `tests_max` tests a run (shared with the threat
## search). The group gets one `ATTACK` on it when it is a new target (the home
## squad also when a unit joined since); the target's tile is the squad's goal and the army goal.
## The key books the target's tile at order time: the sim re-keys each unit's `ATTACK` field toward
## the moving target, so for a few ticks two cells may be live while the books hold the order-time
## tile. The tests share the cap with the reads that ran first (see `tests`); a search the cap cut
## off before any candidate keeps a living target as the candidate (a joiner still gets the order).
## True while a target is in reach (sent, held or refused: the group's own order waits), false when
## none is, which also forgets the old target.
func focus(
	army: AiArmy, view: PlayerView, memory: AiMemory, out: Array[Command], squad: int
) -> bool:
	_capped = false
	var sum: Vector2i = Vector2i.ZERO
	var mask: int = 0
	var members: PackedInt32Array = army._members(memory, true, squad)
	for id: int in members:
		var row: int = view.row_of(id)
		sum += view.row_pos(row)
		mask |= AiEnemyScan.hit_mask(view, view.row_type(row))
	var best: int = -1
	if not members.is_empty():
		@warning_ignore("integer_division")
		var scan: Vector3i = AiEnemyScan.weakest(
			view,
			memory.seen_unit_id,
			sum / members.size(),
			army.defend_radius,
			mask,
			army.tests,
			army.tests_max
		)
		best = scan.x
		army.tests = scan.y
		_capped = scan.z == 1
	var kept: int = memory.squad_focus[squad]
	if best < 0 and _capped and kept != AiMemory.NONE:
		best = view.row_of(kept)
	if best < 0:
		memory.squad_focus[squad] = AiMemory.NONE
		return false
	var target: int = view.row_id(best)
	# `_fresh` holds home joiners only.
	var pending: bool = squad == AiArmy.HOME and not army._fresh.is_empty()
	if target == memory.squad_focus[squad] and not pending:
		return true
	var tile: Vector2i = view.row_pos(best) / PlayerView.MILLI_PER_TILE
	# Only a member that can hit the target's layer gets the `ATTACK`: a held gun that cannot would
	# stand idle (P298) for the whole focus.
	_hitters(view, members, best)
	if (
		members.is_empty()
		or not army._order(
			view, memory, out, members, tile, AiMemory.Owner.ARMY, AiArmy._at(tile), target
		)
	):
		return true
	memory.squad_focus[squad] = target
	memory.squad_goal_x[squad] = tile.x
	memory.squad_goal_y[squad] = tile.y
	if squad == AiArmy.HOME:
		memory.home_shifted = 0
		army._fresh.clear()
	army.focuses += 1
	return true


## Keeps in `ids` (in place) the units whose weapon may hit the layer of the type of row `target`.
func _hitters(view: PlayerView, ids: PackedInt32Array, target: int) -> void:
	var type: int = view.row_type(target)
	var layer: int = AiEnemyScan.ALL_LAYERS
	if type >= 0 and type < view.type_layer_bit.size():
		layer = view.type_layer_bit[type]
	var kept: int = 0
	for id: int in ids:
		if AiEnemyScan.hit_mask(view, view.row_type(view.row_of(id))) & layer != 0:
			ids[kept] = id
			kept += 1
	ids.resize(kept)
