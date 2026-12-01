class_name MissionCardWords
extends RefCounted
## The objective card's words (ADR 0056 section 14, plan row P710a): per objective its state word
## and its progress in words, from the snapshot's objective records, states and progress. Pure
## static functions with a word table (`TranslationServer` keys `mission.card.*`, passed in), so
## they are tested without a node. A timer reads "m:ss" of what is left, rounded up to the second,
## so its text changes only when the second does.

const KIND: int = MissionLoad.Obj.KIND
const STATE: Dictionary[int, StringName] = {
	MissionObjectiveDef.State.DONE: &"mission.card.state.done",
	MissionObjectiveDef.State.FAILED: &"mission.card.state.failed",
}
const BONUS: StringName = &"mission.card.state.bonus"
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
const LEFT: Array[int] = [
	MissionObjectiveDef.Kind.DESTROY_ALL,
	MissionObjectiveDef.Kind.DESTROY_GROUP,
	MissionObjectiveDef.Kind.KEEP_GROUP,
]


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


## The progress of objective `objective` in words, empty when it has none to show (a settled
## objective, or AREA_LOST while the enemy holds nothing).
@warning_ignore("integer_division")
static func progress_words(snap: MatchSnapshot, objective: int, words: Callable) -> String:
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
## progress, joined by " · " (the card and the pause menu's checklist read the same line).
static func line(snap: MatchSnapshot, objective: int, text: String, words: Callable) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for part: String in [
		state_word(snap, objective, words), text, progress_words(snap, objective, words)
	]:
		if part != "":
			parts.append(part)
	return " · ".join(parts)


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
