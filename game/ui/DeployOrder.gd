class_name DeployOrder
extends RefCounted
## The DEPLOY order's rules for the command bar (ADR 0063 section 8, plan P860), read from the
## snapshot only. The order shows while the selection holds an own HQ vehicle (a type with
## `type_deploys_to` >= 0) that is not setting up, and it acts on that one vehicle: a player owns at
## most one, the lowest id should there ever be more. A vehicle is setting up while it has a spot
## (`deploy_cell` above 0, which `Carry.release` zeroes with the mode, ADR 0063 section 2; the
## snapshot does not copy `carry_mode`) and a `ready_tick` above 0 (section 3), which is what
## `PlayerView._setting_up` means. The vehicle's chip then shows a ring of the set-up's progress,
## `progress`. The tap itself (the deploy aim) is P861's; no Command is sent from here. View state
## only.


## The row of the own deployer the order acts on: the lowest unit id among the selected own rows
## whose type deploys (alive, no removal mark), -1 for none.
static func target(snap: MatchSnapshot, ids: PackedInt32Array, player: int) -> int:
	if snap == null:
		return -1
	var best: int = -1
	for id: int in ids:
		var row: int = snap.index_of(id)
		if row < 0 or snap.owner[row] != player or snap.hp[row] <= 0 or snap.build_left[row] < 0:
			continue
		if snap.type_deploys_to[snap.type_index[row]] < 0:
			continue
		if best < 0 or id < snap.unit_id[best]:
			best = row
	return best


## Whether the vehicle in `row` stands on its spot and counts down.
static func is_setting_up(snap: MatchSnapshot, row: int) -> bool:
	return snap.deploy_cell[row] > 0 and snap.ready_tick[row] > 0


## Whether the DEPLOY button shows for the selection `ids`: an own deployer that is not setting up.
static func shows(snap: MatchSnapshot, ids: PackedInt32Array, player: int) -> bool:
	var row: int = target(snap, ids, player)
	return row >= 0 and not is_setting_up(snap, row)


## The set-up's progress of an own row in percent (0 to 100, from `ready_tick` and the type's
## `type_deploy_ticks` against the snapshot's tick, as `PlayerView.row_deploy_progress`), -1 for a
## row that is no own vehicle setting up (the chip shows no ring).
@warning_ignore("integer_division")
static func progress(snap: MatchSnapshot, row: int, player: int) -> int:
	if snap.owner[row] != player or not is_setting_up(snap, row):
		return -1
	var total: int = snap.type_deploy_ticks[snap.type_index[row]]
	if total < 1:
		return -1
	return clampi((total - (snap.ready_tick[row] - snap.tick)) * 100 / total, 0, 100)
