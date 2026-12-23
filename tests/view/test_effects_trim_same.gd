extends GdUnitTestSuite
## Row 274: `EffectsLayer` lets the effects at the old end of its ring go when they lived out, so a
## frame no longer reads every slot that was ever used. What it plans must be what the whole ring
## gave (`tests/support/scanning_effects.gd`): each perf arena is played twice, four frames to a
## tick, and every line, quad, flash and falling bomb is compared after every frame, with reduced
## effects on for a while and a new match on the way. The slots read are pinned in a count.

const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const ScanningEffects: GDScript = preload("res://tests/support/scanning_effects.gd")
const TICKS: int = 900  ## The perf card's run.
const FRAMES: int = 4
const FRAME_S: float = 1.0 / 60.0
const KEPT: Array[StringName] = [
	&"capacity", &"runner", &"world_sort", &"life", &"reveal_enemies", &"decals", &"projectiles"
]

var _arena: Node2D = null
var _calls: Array[String] = []
var _read: int = 0  ## Slots the plans of the last run read.
var _used: int = 0  ## Slots the whole ring's plans read.
var _alive: int = 0  ## Effects alive, over the frames of the last run.
var _data: LifeSettings = load("res://data/life_settings.tres")  ## The one the arenas share.


func after_test() -> void:
	_close()
	_data.reduced = false
	CommandQueue.clear()


func test_the_air_arena_plans_the_same() -> void:
	_same(PerfHud.ARENA_AIR, 0.5)


func test_the_bases_arena_plans_the_same() -> void:
	_same(PerfHud.ARENA_BASES, 0.5)


func test_the_support_arena_plans_the_same() -> void:
	_same(PerfHud.ARENA_SUPPORT, 0.5)


func test_the_ai_arena_plans_the_same() -> void:
	_same(PerfHud.ARENA_AI_4B, 0.5)


## Plays arena `kind` with the whole ring and the trimmed one, which reads at most the part `most`
## of the slots.
func _same(kind: String, most: float) -> void:
	var want: Array[int] = _play(kind, true)
	_close()
	var got: Array[int] = _play(kind, false)
	assert_int(got.size()).is_equal(want.size())
	for frame: int in got.size():
		if got[frame] != want[frame]:
			fail("%s: frame %d does not plan the whole ring's" % [kind, frame])
			return
	assert_int(_read).is_greater_equal(_alive)
	assert_float(float(_read) / float(_used)).is_less(most)
	print("SLOTS READ %s: %d of %d, %d alive" % [kind, _read, _used, _alive])


func _play(kind: String, old: bool) -> Array[int]:
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = kind
	# No sounds: the audio server frees one that is cut off later, in the next suite's object count.
	_arena.get_node(^"BattleSounds").free()
	var layer: EffectsLayer = _arena.effects_layer
	if old:
		var kept: Dictionary = {}
		for property: StringName in KEPT:
			kept[property] = layer.get(property)
		kept[&"unit_layer"] = layer.get(&"unit_layer")
		layer.set_script(ScanningEffects)
		for property: StringName in kept:
			layer.set(property, kept[property])
	add_child(_arena)
	var runner: MatchRunner = _arena.runner
	runner.paused = true
	_arena.wall_layer._process(FRAME_S)  # The match's relief: without it every map is flat.
	assert_bool(_arena.world_sort.relief.flat()).is_equal(kind == PerfHud.ARENA_AIR)
	if old:
		_used = 0
	_alive = 0
	var shown: Array[int] = []
	for tick: int in TICKS:
		_data.reduced = tick >= 300 and tick < 360
		if tick == 600:
			runner.start()
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		for frame: int in FRAMES:
			runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK * frame / FRAMES
			_arena.unit_layer._process(FRAME_S)
			_arena.air_layer._process(FRAME_S)
			_arena.projectile_layer._process(FRAME_S)
			layer._process(FRAME_S)
			_arena.wall_layer._process(FRAME_S)  # After the layers, as in the scene.
			if old:
				_used += layer._count
			_alive += layer.active_count()
			shown.append(hash(_picture(layer)))
	if not old:
		_read = layer.slots_read
	return shown


## The frame's whole plan as bytes.
func _picture(layer: EffectsLayer) -> PackedByteArray:
	var lines: int = layer._lines
	var quads: int = layer._quads
	var all: Array = [lines, quads, layer.active_count()]
	all.append(layer._line_points.slice(0, lines * 4))
	all.append(layer._line_width.slice(0, lines))
	all.append(layer._line_color.slice(0, lines))
	all.append(layer._quad_rect.slice(0, quads * 4))
	all.append(layer._quad_region.slice(0, quads))
	all.append(layer._quad_frame.slice(0, quads))
	all.append(layer._quad_alpha.slice(0, quads))
	all.append(layer._quad_look.slice(0, quads))
	for part: Object in [layer.flashes, layer.bombs()]:
		all.append(part.call(&"count"))
		for property: Dictionary in part.get_property_list():
			var value: Variant = part.get(property["name"])
			if typeof(value) >= TYPE_PACKED_BYTE_ARRAY:
				all.append(value)
	return var_to_bytes(all)


func _close() -> void:
	if is_instance_valid(_arena):
		ArenaRig.close(self, _arena)
	_arena = null
