extends GdUnitTestSuite
## P752 (ADR 0059): `EffectsLayer` runs on match time. A puff's and a burst's lifetimes are data
## (`LifeSettings.impact_life_ms` and `blast_life_ms`, 1600 and 2600 since P765, 500 and 1400
## since P894), the same
## tick and alpha give the same plan and the same looks (`LifeClock.mix` of the event), a pause
## freezes every effect over many frames, and the ring never holds more than its capacity however
## long the effects live. The layers here keep their default clock: the runner's published tick and
## alpha.

const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PATH: String = "res://data/life_settings.tres"
## Flash, tracer, puff, burst, fade (`EffectsLayer.Kind`): STYLE.md's lifetimes, but the puff's and
## the burst's are the flipbooks' (P765).
const LIFETIMES: Array[int] = [100, 120, 500, 1400, 700]

var _runners: Array[MatchRunner] = []
var _layers: Array[EffectsLayer] = []


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	_runners.clear()
	_layers.clear()


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_the_lifetimes_are_data_and_a_layer_reads_the_settings_it_is_given() -> void:
	for settings: LifeSettings in [LifeSettings.new(), load(PATH) as LifeSettings]:
		assert_int(settings.impact_life_ms).is_equal(LIFETIMES[EffectsLayer.Kind.PUFF])
		assert_int(settings.blast_life_ms).is_equal(LIFETIMES[EffectsLayer.Kind.BURST])
	var text: String = FileAccess.get_file_as_string(PATH)
	assert_str(text).contains("\nimpact_life_ms = ")
	assert_str(text).contains("\nblast_life_ms = ")
	var layer: EffectsLayer = _make(16)
	for kind: int in LIFETIMES.size():
		assert_int(layer.lifetime_ms(kind)).is_equal(LIFETIMES[kind])
	var tuned: LifeSettings = (load(PATH) as LifeSettings).duplicate()
	tuned.blast_life_ms = 900
	layer.life = tuned
	_deliver(0, Rig.died(Vector2i(5000, 5000), _type(0, &"light_tank")))
	_set_time(0, 100 + 13, 0.0)  # 867 ms after the burst's tick.
	assert_int(layer.active_count()).is_equal(1)
	_set_time(0, 100 + 14, 0.0)  # 934 ms: past the tuned 900.
	assert_int(layer.active_count()).is_equal(0)


func test_the_same_tick_and_alpha_give_the_same_plan_and_the_same_looks() -> void:
	for _copy: int in 2:
		_make(64)
	for index: int in 2:
		_deliver(index, _battle_events(index))
		_set_time(index, 100, 0.4)
		_layers[index]._process(0.0)
	var one: EffectsLayer = _layers[0]
	var two: EffectsLayer = _layers[1]
	assert_int(one.quad_count()).is_equal(2)  # The dust and the burst; the flashes are coded.
	# Two muzzle flashes and an impact's, two each, and the burst's fireball (P773).
	assert_int(one.flashes.count()).is_equal(7)
	assert_int(two.flashes.count()).is_equal(one.flashes.count())
	for coded: int in one.flashes.count():
		assert_object(two.flashes.code(coded)).is_equal(one.flashes.code(coded))
		assert_object(two.flashes.rect(coded)).is_equal(one.flashes.rect(coded))
		assert_object(two.flashes.origin(coded)).is_equal(one.flashes.origin(coded))
	assert_int(two.quad_count()).is_equal(one.quad_count())
	assert_int(two.line_count()).is_equal(one.line_count())
	var looks: Dictionary[int, bool] = {}
	for quad: int in one.quad_count():
		assert_object(two.quad_rect(quad)).is_equal(one.quad_rect(quad))
		assert_float(two.quad_alpha(quad)).is_equal(one.quad_alpha(quad))
		assert_int(two.quad_look(quad)).is_equal(one.quad_look(quad))
		looks[one.quad_look(quad)] = true
	assert_int(looks.size()).is_equal(one.quad_count())  # Each event and kind its own look.
	for line: int in one.line_count():
		assert_object(two.line_color(line)).is_equal(one.line_color(line))
	# A look is `LifeClock.mix` of the event's id, its tick and its kind.
	var shooter_id: int = _battle_events(0)[1]
	var salt: int = 100 * EffectsLayer.KINDS + EffectsLayer.Kind.MUZZLE
	# The muzzle flash's coded quads take the look's low byte as their seed (P888).
	assert_int(one.flashes.code(0).b8).is_equal(LifeClock.mix(shooter_id, salt) & 255)
	var puff_salt: int = 100 * EffectsLayer.KINDS + EffectsLayer.Kind.PUFF
	assert_int(one.quad_look(0)).is_equal(LifeClock.mix(1, puff_salt))  # The impact's id is 1.


func test_a_pause_freezes_a_hit_and_a_blast_over_60_frames() -> void:
	var layer: EffectsLayer = _make(64)
	var runner: MatchRunner = _runners[0]
	_deliver(0, _battle_events(0))
	_set_time(0, 104, 0.25)  # 283 ms: the puff and the burst are alive, the flashes gone.
	layer._process(0.0)
	var count: int = layer.quad_count()
	var alphas: PackedFloat32Array = _alphas(layer)
	assert_int(count).is_greater(0)
	runner.paused = true
	for _frame: int in 60:
		runner._process(1.0 / 60.0)  # A paused runner plays no tick and keeps its alpha.
		OS.delay_msec(2)  # The frame clock moves on.
		layer._process(0.0)
		assert_int(layer.quad_count()).is_equal(count)
		assert_array(Array(_alphas(layer))).is_equal(Array(alphas))
	assert_int(runner.snapshot.tick).is_equal(104)
	_set_time(0, 100 + 39, 0.0)  # 2600 ms after the tick of the blast (life 1400): it is gone.
	layer._process(0.0)
	assert_int(layer.active_count()).is_equal(0)


func test_the_ring_never_holds_more_than_its_capacity_while_effects_linger() -> void:
	var layer: EffectsLayer = _make(8)
	var died: PackedInt32Array = Rig.died(Vector2i(5000, 5000), _type(0, &"light_tank"))
	for step: int in 30:  # A burst a tick: 30 alive at once if the ring did not cap them.
		_deliver(0, died)
		_set_time(0, 100 + step, 0.0)
		layer._process(0.0)
		assert_int(layer.active_count()).is_less_equal(8)
		assert_int(layer.quad_count()).is_less_equal(8)
	assert_int(layer.active_count()).is_equal(8)
	assert_int(layer._kind.size()).is_equal(8)
	assert_int(layer._quad_rect.size()).is_equal(8 * 4)


## A runner started on the battle scenario and an EffectsLayer of `slots` slots on its default
## clock, out of the frame loop.
func _make(slots: int) -> EffectsLayer:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = Rig.battle()
	runner.start()
	runner.snapshot.tick = 100
	var layer: EffectsLayer = auto_free(EffectsLayer.new())
	layer.capacity = slots
	layer.runner = runner
	layer.reveal_enemies = true  # The effects are the subject, not the fog.
	add_child(layer)
	layer.set_process(false)
	_runners.append(runner)
	_layers.append(layer)
	return layer


## A shot of the cannon, a rifle shot (flash and tracer), an impact and a vehicle death at tick
## 100, in runner `index`'s tables.
func _battle_events(index: int) -> PackedInt32Array:
	var cannon: int = _weapon(index, &"tank_cannon")
	var events: PackedInt32Array = Rig.shot(Vector2i(4000, 4000), Vector2i(9000, 4000), cannon)
	events.append_array(
		Rig.shot(Vector2i(4000, 6000), Vector2i(9000, 6000), _weapon(index, &"rifle"), 7)
	)
	events.append_array(Rig.impact(Vector2i(9000, 4000), cannon))
	events.append_array(Rig.died(Vector2i(9000, 6000), _type(index, &"light_tank")))
	return events


## Delivers `events` as the events of runner `index`'s published tick.
func _deliver(index: int, events: PackedInt32Array) -> void:
	var runner: MatchRunner = _runners[index]
	runner.snapshot.events = events
	runner.ticked.emit(runner.snapshot.tick)


## Puts runner `index` at `tick` and `alpha`: match time is `LifeClock.ms` of the two.
func _set_time(index: int, tick: int, alpha: float) -> void:
	_runners[index].snapshot.tick = tick
	_runners[index]._micro_ticks = roundi(alpha * float(MatchRunner.MICRO_TICKS_PER_TICK))


func _alphas(layer: EffectsLayer) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for quad: int in layer.quad_count():
		out.append(layer.quad_alpha(quad))
	return out


func _weapon(index: int, weapon_id: StringName) -> int:
	return _runners[index].snapshot.weapon_ids.find(weapon_id)


func _type(index: int, type_id: StringName) -> int:
	return _runners[index].snapshot.type_ids.find(type_id)
