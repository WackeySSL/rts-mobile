class_name MissionCardWords
extends RefCounted
## The objective card's words (ADR 0056 section 14, plan row P710a): per objective its state word
## and its progress in words, from the snapshot's objective records, states and progress. Pure
## static functions with a word table (`TranslationServer` keys `mission.card.*`, passed in), so
## they are tested without a node. A timer reads "m:ss" of what is left, rounded up to the second,
## so its text changes only when the second does. The fog holds: DESTROY_ALL shows no count (the
## enemy's unseen buildings would show in it), and DESTROY_GROUP counts only the living members
## the player sees, or remembers (a building's last-seen record), and no count while none is known.

const KIND: int = MissionLoad.Obj.KIND
const STATE: Dictionary[int, StringName] = {
	MissionObjectiveDef.State.DONE: &"mission.card.state.done",
	MissionObjectiveDef.State.FAILED: &"mission.card.state.failed",
}
const BONUS: StringName = &"mission.card.state.bonus"
const SEPARATOR: StringName = &"mission.card.separator"
## The "x of y" kinds and their key; the count is `count` but for COLLECT (`amount`) and VISIT (the
## listed areas).
const COUNTED: Dictionary[int, StringName] = {
	MissionObjectiveDef.Kind.REACH_AREA: &"mission.card.of",
	MissionObjectiveDef.Kind.BUILD: &"mission.card.built",
	MissionObjectiveDef.Kind.COLLECT: &"mission.card.collected",
	MissionObjectiveDef.Kind.RESCUE: &"mission.card.rescued",
	MissionObjectiveDef.Kind.DELIVER: &"mission.card.delivered",
	MissionObjectiveDef.Kind.VISIT: &"mission.card.points",
	MissionObjectiveDef.Kind.PLANT: &"mission.card.charges",
	MissionObjectiveDef.Kind.CLAIM: &"mission.card.claimed",
}
const TIMED: Array[int] = [
	MissionObjectiveDef.Kind.SURVIVE,
	MissionObjectiveDef.Kind.TIME_LIMIT,
	MissionObjectiveDef.Kind.HOLD_AREA,
	MissionObjectiveDef.Kind.AREA_LOST,
]
const LEFT: Array[int] = [MissionObjectiveDef.Kind.KEEP_GROUP]


## The state word of objective `objective`: DONE or FAILED once settled, else BONUS for a bonus,
## else empty (an open primary or fail objective says nothing).
static func state_word(snap: MatchSnapshot, objective: int, words: Callable) -> String:
	var state: int = snap.mission_obj_state[objective]
	if STATE.has(state):
		return words.call(STATE[state])
	var role: int = snap.mission_objectives[
		objective * MissionLoad.Obj.STRIDE + MissionLoad.Obj.ROLE
	]
	return words.call(BONUS) if role == MissionObjectiveDef.Role.BONUS else ""


## The progress of objective `objective` in words, as `player` may know it; empty when it has none
## to show (a settled objective, DESTROY_ALL, a DESTROY_GROUP with no known member left, or
## AREA_LOST while the enemy holds nothing).
@warning_ignore("integer_division")
static func progress_words(
	snap: MatchSnapshot, objective: int, words: Callable, player: int
) -> String:
	if snap.mission_obj_state[objective] != MissionObjectiveDef.State.ACTIVE:
		return ""
	var at: int = objective * MissionLoad.Obj.STRIDE
	var record: PackedInt32Array = snap.mission_objectives
	var kind: int = record[at + KIND]
	var done: int = snap.mission_obj_progress[objective]
	if COUNTED.has(kind):
		var total: int = record[at + MissionLoad.Obj.COUNT]
		if kind == MissionObjectiveDef.Kind.COLLECT:
			total = record[at + MissionLoad.Obj.AMOUNT]
		elif kind == MissionObjectiveDef.Kind.VISIT:
			total = record[at + MissionLoad.Obj.LIST_COUNT]
			done = _bits(done)
		return (words.call(COUNTED[kind]) as String).format([done, total])
	if kind == MissionObjectiveDef.Kind.DESTROY_GROUP:
		done = known_left(snap, record[at + MissionLoad.Obj.GROUP], player)
		return (words.call(&"mission.card.left") as String).format([done]) if done > 0 else ""
	if LEFT.has(kind):
		return (words.call(&"mission.card.left") as String).format([done])
	if kind == MissionObjectiveDef.Kind.UNSEEN:
		return words.call(&"mission.card.seen" if done > 0 else &"mission.card.unseen")
	if TIMED.has(kind):
		if kind == MissionObjectiveDef.Kind.AREA_LOST and done == 0:
			return ""
		return clock(record[at + MissionLoad.Obj.TICKS] - done)
	return ""


## "m:ss" of `ticks` left, rounded up to the second (never below 0:00).
@warning_ignore("integer_division")
static func clock(ticks: int) -> String:
	var seconds: int = (maxi(ticks, 0) + Sim.TICK_RATE - 1) / Sim.TICK_RATE
	return "%d:%02d" % [seconds / 60, seconds % 60]


## A whole line of objective `objective`: its state word, `text` (its words, translated) and its
## progress, joined by the separator (the card and the pause menu's checklist read the same line).
static func line(
	snap: MatchSnapshot, objective: int, text: String, words: Callable, player: int
) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for part: String in [
		state_word(snap, objective, words), text, progress_words(snap, objective, words, player)
	]:
		if part != "":
			parts.append(part)
	return (words.call(SEPARATOR) as String).join(parts)


## The glyph of objective `objective` (`assets/art/svg/icons/<name>.svg`): a check when DONE, a
## cross when FAILED, a star for an open bonus, else the objective's mark.
static func glyph(snap: MatchSnapshot, objective: int) -> StringName:
	match snap.mission_obj_state[objective]:
		MissionObjectiveDef.State.DONE:
			return &"glyph_check"
		MissionObjectiveDef.State.FAILED:
			return &"glyph_cross"
	var role: int = snap.mission_objectives[
		objective * MissionLoad.Obj.STRIDE + MissionLoad.Obj.ROLE
	]
	return &"glyph_star" if role == MissionObjectiveDef.Role.BONUS else &"glyph_objective"


## A number that changes whenever objective `objective`'s line would (its state, and what its
## progress shows: the second for a timer, the known members for DESTROY_GROUP), so the card writes
## a line only then.
@warning_ignore("integer_division")
static func change_key(snap: MatchSnapshot, objective: int, player: int) -> int:
	var at: int = objective * MissionLoad.Obj.STRIDE
	var kind: int = snap.mission_objectives[at + KIND]
	var shown: int = snap.mission_obj_progress[objective]
	if TIMED.has(kind):
		var left: int = maxi(snap.mission_objectives[at + MissionLoad.Obj.TICKS] - shown, 0)
		shown = (left + Sim.TICK_RATE - 1) / Sim.TICK_RATE + int(shown == 0) * (1 << 30)
	elif kind == MissionObjectiveDef.Kind.DESTROY_GROUP:
		shown = known_left(snap, snap.mission_objectives[at + MissionLoad.Obj.GROUP], player)
	elif kind == MissionObjectiveDef.Kind.DESTROY_ALL:
		shown = 0
	return snap.mission_obj_state[objective] * (1 << 32) + (shown & 0xFFFFFFFF)


## The living members of group `group` that `player` sees (a unit's cell, any cell of a building) or
## remembers (a building's last-seen record); every member when the fog does not cover the player.
@warning_ignore("integer_division")
static func known_left(snap: MatchSnapshot, group: int, player: int) -> int:
	if group < 0 or group >= snap.mission_group_size.size():
		return 0
	var first: int = snap.mission_groups[group * MissionLoad.Group.STRIDE + MissionLoad.Group.FIRST]
	var known: int = 0
	for slot: int in range(first, first + snap.mission_group_size[group]):
		var id: int = snap.mission_member_id[slot]
		var row: int = snap.index_of(id)
		if row >= 0 and snap.hp[row] > 0:
			var building: bool = snap.type_foot_w[snap.type_index[row]] > 0
			if building and BuildingLayer.is_seen(snap, player, row):
				known += 1
				continue
			if not building and FogLayer.is_seen(snap, player, snap.pos_x[row], snap.pos_y[row]):
				known += 1
				continue
		known += int(_remembered(snap, player, id))
	return known


## Whether `player` keeps a last-seen record of building `id` (the snapshot's `ghost_*`).
@warning_ignore("integer_division")
static func _remembered(snap: MatchSnapshot, player: int, id: int) -> bool:
	if player < 0 or player >= snap.ghost_count.size():
		return false
	var cap: int = snap.ghost_id.size() / maxi(snap.ghost_count.size(), 1)
	for record: int in snap.ghost_count[player]:
		if snap.ghost_id[player * cap + record] == id:
			return true
	return false


## The tab's "n/N": the PRIMARY objectives DONE of those shown (not HIDDEN).
static func tab_words(snap: MatchSnapshot) -> String:
	var shown: int = 0
	var done: int = 0
	for objective: int in snap.mission_obj_state.size():
		var at: int = objective * MissionLoad.Obj.STRIDE + MissionLoad.Obj.ROLE
		var state: int = snap.mission_obj_state[objective]
		if snap.mission_objectives[at] != MissionObjectiveDef.Role.PRIMARY:
			continue
		if state == MissionObjectiveDef.State.HIDDEN:
			continue
		shown += 1
		done += int(state == MissionObjectiveDef.State.DONE)
	return "%d/%d" % [done, shown]


static func _bits(mask: int) -> int:
	var count: int = 0
	while mask != 0:
		count += mask & 1
		mask >>= 1
	return count
