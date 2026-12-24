extends GdUnitTestSuite
## Row 283: `ProjectileLayer` reads the tables of the settings once a match and when `reduced`
## switches, not in every frame with a projectile. What it plans must stay the same: each perf
## arena is played twice, four frames to a tick, once with the tables read in every frame, and all
## the layer, its trail, exhaust, arc and streaks hold is compared after every frame, with reduced
## effects on for a while and a new match on the way. The reads are pinned in a count.

const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const TICKS: int = 450
const FRAMES: int = 4
const FRAME_S: float = 1.0 / 60.0
const NOT_COMPARED: String = "_read"  ## The properties that say when the tables were read.

var _arena: Node2D = null
var _calls: Array[String] = []
var _most: int = 0  ## The most quads of a frame of the last run.
var _data: LifeSettings = load("res://data/life_settings.tres")  ## The one the arenas share.


func after_test() -> void:
	if is_instance_valid(_arena):
		ArenaRig.close(self, _arena)
	_arena = null
	_data.reduced = false
	CommandQueue.clear()


func test_the_air_arena_plans_the_same() -> void:
	_same(PerfHud.ARENA_AIR)


func test_the_bases_arena_plans_the_same() -> void:
	_same(PerfHud.ARENA_BASES)


func test_the_support_arena_plans_the_same() -> void:
	_same(PerfHud.ARENA_SUPPORT)


func test_the_ai_arena_plans_the_same() -> void:
	_same(PerfHud.ARENA_AI_4B)


## Whatever a table is made from has them read again: the settings, `reduced`, a new match (a
## mission with other data) and other weapons.
func test_new_settings_a_new_match_and_other_weapons_are_read() -> void:
	_open(PerfHud.ARENA_BASES)
	var layer: ProjectileLayer = _arena.projectile_layer
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.weapon_ids = [&"rocket", &"tank_cannon"] as Array[StringName]
	var look: LifeSettings = _data.duplicate() as LifeSettings
	layer._sync_tables(_data, snap)
	var before: int = layer._reads
	layer._sync_tables(_data, snap)
	assert_int(layer._reads).is_equal(before)
	var rocket: int = layer._weapon_kind[0]
	assert_int(rocket).is_not_equal(layer._shell)
	assert_int(layer._weapon_kind[1]).is_equal(layer._shell)
	snap.weapon_ids = [&"tank_cannon", &"rocket"] as Array[StringName]
	layer._sync_tables(_data, snap)
	assert_int(layer._reads).is_equal(before + 1)
	assert_int(layer._weapon_kind[0]).is_equal(layer._shell)
	assert_int(layer._weapon_kind[1]).is_equal(rocket)
	snap.match_serial += 1
	layer._sync_tables(_data, snap)
	assert_int(layer._reads).is_equal(before + 2)
	look.proj_kind = {}
	layer._sync_tables(look, snap)
	assert_int(layer._reads).is_equal(before + 3)
	assert_int(layer._weapon_kind[1]).is_equal(layer._shell)
	var whole: int = layer.trail()._use
	look.reduced = true
	layer._sync_tables(look, snap)
	assert_int(layer._reads).is_equal(before + 4)
	assert_int(layer.trail()._use).is_less(whole)


func _same(kind: String) -> void:
	var want: Array[int] = _play(kind, true)
	var before: int = _arena.projectile_layer._reads
	ArenaRig.close(self, _arena)
	var got: Array[int] = _play(kind, false)
	for frame: int in got.size():
		if got[frame] != want[frame]:
			fail("%s: frame %d does not plan what it did" % [kind, frame])
			return
	print("TABLES READ %s: %d times, before %d" % [kind, _arena.projectile_layer._reads, before])
	assert_int(_most).is_greater(3)
	assert_int(_arena.projectile_layer._reads).is_between(1, 5)  # The start, twice `reduced`, a match.


func _open(kind: String) -> void:
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = kind
	# No sounds: the audio server frees one that is cut off later, in the next suite's object count.
	_arena.get_node(^"BattleSounds").free()
	add_child(_arena)
	_arena.runner.paused = true
	_arena.wall_layer._process(FRAME_S)  # The match's relief: without it every map is flat.
	assert_bool(_arena.world_sort.relief.flat()).is_equal(kind == PerfHud.ARENA_AIR)


func _play(kind: String, every_frame: bool) -> Array[int]:
	_open(kind)
	_most = 0
	var layer: ProjectileLayer = _arena.projectile_layer
	var runner: MatchRunner = _arena.runner
	var shown: Array[int] = []
	for tick: int in TICKS:
		_data.reduced = tick >= 100 and tick < 140
		if tick == 300:
			runner.start()
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		for frame: int in FRAMES:
			runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK * frame / FRAMES
			_arena.unit_layer._process(FRAME_S)
			if every_frame:
				layer._read_anew()
			layer._process(FRAME_S)
			_arena.wall_layer._process(FRAME_S)  # After the layers, as in the scene.
			_most = maxi(_most, layer.active_count())
			shown.append(hash(_picture(layer)))
	return shown


## Every number and packed array the layer and its parts hold, as bytes.
func _picture(layer: ProjectileLayer) -> PackedByteArray:
	var all: Array = []
	for part: Object in [layer, layer.trail(), layer.exhaust(), layer.shells, layer._arc]:
		for property: Dictionary in part.get_property_list():
			var named: String = property["name"]
			if (
				property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE == 0
				or named.begins_with(NOT_COMPARED)
			):
				continue
			var value: Variant = part.get(named)
			if typeof(value) >= TYPE_PACKED_BYTE_ARRAY or typeof(value) <= TYPE_COLOR:
				all.append(value)
			elif named == "_rects":
				all.append(value)
	return var_to_bytes(all)
