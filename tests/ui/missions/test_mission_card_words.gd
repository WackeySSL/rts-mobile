extends GdUnitTestSuite
## The objective card's words (plan row P710a, ADR 0056 section 14): per kind the progress in words,
## the state word, the "m:ss" timer of what is left and the tab's "n/N", on snapshots whose
## objective records are set by hand. The word table is the keys' English words.

const KIND: Dictionary = MissionObjectiveDef.Kind
const ACTIVE: int = MissionObjectiveDef.State.ACTIVE


func _words() -> Callable:
	var table: Dictionary[StringName, String] = MissionText.raw()
	return func(key: StringName) -> String: return table.get(key, String(key))


## A snapshot with one objective of `kind`: `count`, `ticks`, `amount` and `listed` set, its state
## and progress.
func _snap(
	kind: int, progress: int, count: int = 0, ticks: int = 0, amount: int = 0
) -> MatchSnapshot:
	var snap: MatchSnapshot = MatchSnapshot.new()
	var record: PackedInt32Array = PackedInt32Array()
	record.resize(MissionLoad.Obj.STRIDE)
	record[MissionLoad.Obj.KIND] = kind
	record[MissionLoad.Obj.COUNT] = count
	record[MissionLoad.Obj.TICKS] = ticks
	record[MissionLoad.Obj.AMOUNT] = amount
	record[MissionLoad.Obj.LIST_COUNT] = count
	snap.mission_objectives = record
	snap.mission_obj_state = PackedInt32Array([ACTIVE])
	snap.mission_obj_progress = PackedInt32Array([progress])
	return snap


func _progress(snap: MatchSnapshot) -> String:
	return MissionCardWords.progress_words(snap, 0, _words(), 1)


## Every counted kind reads "<word> n of m".
func test_the_counted_kinds() -> void:
	var cases: Array = [
		[KIND.RESCUE, 2, 4, "Rescued 2 of 4"],
		[KIND.DELIVER, 1, 2, "Delivered 1 of 2"],
		[KIND.PLANT, 1, 2, "Charges 1 of 2"],
		[KIND.CLAIM, 0, 1, "Claimed 0 of 1"],
		[KIND.BUILD, 1, 3, "Built 1 of 3"],
		[KIND.REACH_AREA, 3, 5, "3 of 5"],
	]
	for case: Array in cases:
		assert_str(_progress(_snap(case[0], case[1], case[2]))).is_equal(case[3])
	assert_str(_progress(_snap(KIND.VISIT, 0b101, 3))).is_equal("Points 2 of 3")
	assert_str(_progress(_snap(KIND.COLLECT, 600, 0, 0, 1500))).is_equal("600 of 1500 credits")


## KEEP_GROUP counts what is left; DESTROY_ALL shows no count (fog); UNSEEN and the timers.
func test_left_unseen_and_timers() -> void:
	assert_str(_progress(_snap(KIND.KEEP_GROUP, 3, 2))).is_equal("3 left")
	assert_str(_progress(_snap(KIND.DESTROY_ALL, 4))).is_equal("")
	assert_str(_progress(_snap(KIND.UNSEEN, 0))).is_equal("Unseen")
	assert_str(_progress(_snap(KIND.UNSEEN, 1))).is_equal("Seen")
	assert_str(_progress(_snap(KIND.SURVIVE, 15, 0, 15 * 252))).is_equal("4:11")
	assert_str(_progress(_snap(KIND.TIME_LIMIT, 1, 0, 15 * 60))).is_equal("1:00")
	assert_str(_progress(_snap(KIND.HOLD_AREA, 0, 0, 15 * 40))).is_equal("0:40")
	assert_str(_progress(_snap(KIND.AREA_LOST, 0, 0, 600))).is_equal("")
	assert_str(_progress(_snap(KIND.AREA_LOST, 300, 0, 600))).is_equal("0:20")


## DESTROY_GROUP counts only the living members the player sees or remembers: a seen unit and a
## fogged building with a last-seen record count; a fogged unit and a gone member without a record
## do not, and with none known there is no count.
func test_destroy_group_counts_only_what_the_fog_shows() -> void:
	var snap: MatchSnapshot = _snap(KIND.DESTROY_GROUP, 4)
	snap.mission_groups = PackedInt32Array([0, 0, 0, 4])  # OWNER, FLAGS, FIRST 0, CAP 4.
	snap.mission_group_size = PackedInt32Array([4])
	snap.mission_member_id = PackedInt32Array([10, 11, 12, 13])
	snap.map_cols = 4
	snap.map_rows = 4
	snap.unit_id = PackedInt32Array([10, 11, 12])
	snap.hp = PackedInt32Array([50, 50, 900])
	snap.type_index = PackedInt32Array([0, 0, 1])
	snap.type_foot_w = PackedInt32Array([0, 2])
	snap.type_foot_h = PackedInt32Array([0, 2])
	snap.pos_x = PackedInt32Array([500, 3500, 3000])
	snap.pos_y = PackedInt32Array([500, 3500, 1000])
	var fog: FogGrid = FogGrid.new()
	fog.cols = 4
	fog.rows = 4
	fog.cells = 16
	fog.player_count = 1
	fog.visible = PackedInt32Array()
	fog.visible.resize(16)
	fog.visible[0] = 1  # Only the cell of unit 10.
	snap.fog = fog
	snap.ghost_count = PackedInt32Array([0, 1])
	snap.ghost_id = PackedInt32Array([0, 0, 12, 0])
	assert_str(_progress(snap)).is_equal("2 left")
	snap.ghost_count = PackedInt32Array([0, 0])
	fog.visible[0] = 0
	assert_str(_progress(snap)).is_equal("")


## The timer rounds up to the second, so its text changes only when the second does.
func test_the_clock_changes_once_a_second() -> void:
	var seen: PackedStringArray = PackedStringArray()
	for left: int in range(30, 0, -1):
		var text: String = MissionCardWords.clock(left)
		if seen.is_empty() or seen[-1] != text:
			seen.append(text)
	assert_array(Array(seen)).is_equal(["0:02", "0:01"])
	assert_str(MissionCardWords.clock(-5)).is_equal("0:00")


## A settled objective has no progress words; its state word is DONE or FAILED, a bonus says BONUS.
func test_state_words() -> void:
	var snap: MatchSnapshot = _snap(KIND.RESCUE, 4, 4)
	assert_str(MissionCardWords.state_word(snap, 0, _words())).is_equal("")
	snap.mission_objectives[MissionLoad.Obj.ROLE] = MissionObjectiveDef.Role.BONUS
	assert_str(MissionCardWords.state_word(snap, 0, _words())).is_equal("BONUS")
	snap.mission_obj_state[0] = MissionObjectiveDef.State.DONE
	assert_str(MissionCardWords.state_word(snap, 0, _words())).is_equal("DONE")
	assert_str(_progress(snap)).is_equal("")
	snap.mission_obj_state[0] = MissionObjectiveDef.State.FAILED
	assert_str(MissionCardWords.state_word(snap, 0, _words())).is_equal("FAILED")


## The tab: PRIMARY objectives DONE of those shown; hidden ones and bonuses do not count.
func test_the_tab_counts_shown_primaries() -> void:
	var snap: MatchSnapshot = MatchSnapshot.new()
	var records: PackedInt32Array = PackedInt32Array()
	records.resize(MissionLoad.Obj.STRIDE * 4)
	records[2 * MissionLoad.Obj.STRIDE + MissionLoad.Obj.ROLE] = MissionObjectiveDef.Role.BONUS
	snap.mission_objectives = records
	var done: int = MissionObjectiveDef.State.DONE
	snap.mission_obj_state = PackedInt32Array(
		[done, ACTIVE, done, MissionObjectiveDef.State.HIDDEN]
	)
	assert_str(MissionCardWords.tab_words(snap)).is_equal("1/2")
