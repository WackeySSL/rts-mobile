extends GdUnitTestSuite
## P753 (ADR 0059 section 6, plan row P753): a bomb blasts and craters at its landing, a shell
## scorches the ground. A SHOT of a weapon with an `impact_px` row draws, at the bomb's landing
## (`bomb_fall_ms` after the SHOT), a burst `impact_px` wide (P773's fireball over P765's smoke)
## whose base stands on the target's ground point, and leaves a crater there in `DecalLayer`'s
## pooled ring of `bomb_crater_slots`; it draws no tracer, a rifle keeps its tracer. A shell's
## IMPACT on the ground leaves the sheet's shell scorch in a ring of `scorch_slots` (48); flak and a
## hit on a flyer leave none. A ring fades its oldest `scorch_fade_marks` by rank, so a replaced
## mark is faint at any rate of fire, and a bomb's crater takes its slot only at the landing. A mark
## on relief goes to a lifted ring in the sorted world. Both obey the fog of their shot.

const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const SourceScan: GDScript = preload("res://tests/view/support/source_scan.gd")
const Frames: GDScript = preload("res://tests/view/test_effects_layer_frames.gd")
const LIFE: String = "res://data/life_settings.tres"
const UNITS: Array[String] = [
	"res://data/units/fossil_bomber.tres",
	"res://data/units/renew_bomber.tres",
	"res://data/units/light_tank.tres",
	"res://data/units/rifle_squad.tres",
	"res://data/units/renew_aa.tres",
	"res://data/units/rocket_squad.tres",
]
const SHOOTER: Vector2i = Vector2i(10500, 8500)
const TARGET: Vector2i = Vector2i(12500, 8500)

var _runner: MatchRunner
var _layer: EffectsLayer
var _decals: DecalLayer
var _now_ms: int = 0


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	_now_ms = 0
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(24, 24)
	scenario.rules = load(Rig.RULES)
	for path: String in UNITS:
		scenario.roster.append(load(path))
	scenario.spawns.append(Rig._spawn(1, UNITS[0], 1, Vector2i(10, 8), 1))
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = scenario
	_runner.start()
	_decals = auto_free(DecalLayer.new())
	add_child(_decals)
	_layer = auto_free(EffectsLayer.new())
	_layer.runner = _runner
	_layer.decals = _decals
	_layer.life = (load(LIFE) as LifeSettings).duplicate()
	_layer.reveal_enemies = true  # The fog has its own case.
	_layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	add_child(_layer)
	_layer.set_process(false)


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_the_rows_are_the_pinned_data_and_the_defaults() -> void:
	var data: LifeSettings = load(LIFE) as LifeSettings
	var fresh: LifeSettings = LifeSettings.new()
	assert_dict(data.impact_px).is_equal({&"drillhead_bombs": 96.0, &"sunfall_bombs": 96.0})
	assert_int(data.bomb_crater_milli).is_equal(600)
	assert_int(data.bomb_crater_slots).is_equal(16)
	assert_int(data.scorch_slots).is_equal(48)
	assert_int(data.scorch_fade_marks).is_equal(8)
	assert_dict(fresh.impact_px).is_equal(data.impact_px)
	assert_int(fresh.bomb_crater_milli).is_equal(data.bomb_crater_milli)
	assert_int(fresh.bomb_crater_slots).is_equal(data.bomb_crater_slots)
	assert_int(fresh.scorch_slots).is_equal(data.scorch_slots)
	assert_int(fresh.scorch_fade_marks).is_equal(data.scorch_fade_marks)
	for weapon: StringName in data.impact_px:
		assert_bool(data.bomb_kind.has(weapon)).override_failure_message(weapon).is_true()


func test_a_bomb_blasts_and_craters_at_its_landing_and_draws_no_tracer() -> void:
	var life: LifeSettings = _layer.life
	var ground: Vector2 = IsoProjection.ground_to_px(TARGET.x, TARGET.y)
	for weapon_id: StringName in [&"drillhead_bombs", &"sunfall_bombs"]:
		_later()
		_deliver(Rig.shot(SHOOTER, TARGET, _weapon(weapon_id), _bomber_id()))
		var craters: GroundMarks = _decals.bomb_craters()
		var placed: int = craters.count()
		_at(life.bomb_fall_ms - 1)  # Still falling: no blast, the crater queued, not placed.
		assert_int(_smokes()).override_failure_message(weapon_id).is_equal(0)
		assert_int(_fireballs()).override_failure_message(weapon_id).is_equal(0)
		assert_int(craters.count()).override_failure_message(weapon_id).is_equal(placed)
		assert_int(craters.waiting()).override_failure_message(weapon_id).is_equal(1)
		var slot: int = craters.head()
		assert_int(_layer.line_count()).override_failure_message(weapon_id).is_equal(0)
		_at(life.bomb_fall_ms)  # The landing.
		assert_int(_smokes()).override_failure_message(weapon_id).is_equal(1)
		assert_int(_fireballs()).override_failure_message(weapon_id).is_equal(1)
		var smoke: int = _smoke_index()
		assert_float(Rig.target_width(_layer, smoke)).is_equal_approx(
			life.impact_px[weapon_id], 0.01
		)
		assert_float(Rig.base_of(_layer, smoke).distance_to(ground)).is_less(1.0)
		var ball: Vector2 = _layer.flashes.origin(_fireball_index())  # It rises from the ground.
		assert_float(ball.x).is_equal_approx(ground.x, 0.01)
		assert_float(ball.y).is_less(ground.y)
		assert_bool(craters.shown(slot)).override_failure_message(weapon_id).is_true()
		assert_float(craters.alpha_of(slot)).is_equal(1.0)
		var variant: StringName = &""
		for id: StringName in CraterRegions.CRATERS:
			if craters.mark_region(slot) == Rect2(CraterRegions.region(id)):
				variant = id
		assert_str(String(variant)).override_failure_message(weapon_id).is_not_empty()
		var scale: float = CraterRegions.draw_scale(variant, life.bomb_crater_milli)
		assert_float(_scale_of(craters, slot)).is_equal_approx(scale, 0.0001)
		assert_float(_ground_of(craters, slot, variant).distance_to(ground)).is_less(0.001)
		assert_int(_layer.line_count()).override_failure_message(weapon_id).is_equal(0)
	assert_int(_decals.bomb_craters().count()).is_equal(2)
	assert_int(_decals.scorches().count()).is_equal(0)  # A bomb lands no IMPACT.


func test_a_rifle_keeps_its_tracer_and_leaves_no_mark() -> void:
	_deliver(Rig.shot(SHOOTER, TARGET, _weapon(&"rifle")))
	_at(0)
	assert_int(_layer.line_count()).is_greater(0)
	assert_int(_smokes()).is_equal(0)
	assert_int(_decals.bomb_craters().count() + _decals.scorches().count()).is_equal(0)


func test_a_bomb_weapon_without_an_impact_row_draws_no_blast_and_no_crater() -> void:
	_layer.life.impact_px = {}
	_deliver(Rig.shot(SHOOTER, TARGET, _weapon(&"drillhead_bombs"), _bomber_id()))
	_at(0)
	assert_int(_layer.bombs().count()).is_equal(1)  # The bomb still falls.
	_at(_layer.life.bomb_fall_ms)
	assert_int(_smokes()).is_equal(0)
	assert_int(_decals.bomb_craters().count()).is_equal(0)


func test_the_fog_hides_a_blast_and_its_crater_and_a_scorch() -> void:
	_layer.reveal_enemies = false
	var snap: MatchSnapshot = _runner.snapshot
	snap.fog.visible.fill(0)
	snap.fog.visible[snap.cell_of(SHOOTER.x, SHOOTER.y)] = 1  # The shooter is seen, the target not.
	_deliver(Rig.shot(SHOOTER, TARGET, _weapon(&"drillhead_bombs"), _bomber_id()))
	_deliver(Rig.impact(TARGET, _weapon(&"tank_cannon")))
	_at(_layer.life.bomb_fall_ms)
	assert_int(_smokes()).is_equal(0)
	assert_int(_decals.bomb_craters().count()).is_equal(0)
	assert_int(_decals.scorches().count()).is_equal(0)
	snap.fog.visible[snap.cell_of(TARGET.x, TARGET.y)] = 1
	_deliver(Rig.shot(SHOOTER, TARGET, _weapon(&"drillhead_bombs"), _bomber_id()))
	_deliver(Rig.impact(TARGET, _weapon(&"tank_cannon")))
	assert_int(_decals.bomb_craters().waiting()).is_equal(1)
	assert_int(_decals.scorches().waiting()).is_equal(1)


func test_a_shells_impact_leaves_the_shell_scorch_on_the_ground_point() -> void:
	_deliver(Rig.impact(TARGET, _weapon(&"tank_cannon")))
	_at(0)
	var scorches: GroundMarks = _decals.scorches()
	assert_int(scorches.count()).is_equal(1)
	assert_int(scorches.slots()).is_equal(48)
	var ground: Vector2 = IsoProjection.ground_to_px(TARGET.x, TARGET.y)
	assert_bool(scorches.shown(0)).is_true()
	assert_that(scorches.mark_region(0)).is_equal(Rect2(CraterRegions.region(CraterRegions.SCORCH)))
	assert_float(_scale_of(scorches, 0)).is_equal_approx(CraterRegions.ART_SCALE, 0.0001)
	assert_float(_ground_of(scorches, 0, CraterRegions.SCORCH).distance_to(ground)).is_less(0.001)
	assert_that(scorches.texture).is_same(_decals.crater_texture)


func test_the_scorches_never_pass_48_and_the_oldest_fade_by_rank() -> void:
	var fade: int = _layer.life.scorch_fade_marks
	var scorches: GroundMarks = _decals.scorches()
	for shell: int in 48:
		_deliver(Rig.impact(TARGET + Vector2i(shell * 10, 0), _weapon(&"tank_cannon"), shell + 1))
		_at(0)
	assert_int(scorches.count()).is_equal(48)
	# Slot 0 is the oldest (rank 47): 1 / (F + 1); rank 47 - F + 1 is the faintest whole one's
	# neighbour; the newest 48 - F are whole.
	for slot: int in 48:
		var rank: int = 47 - slot
		var expected: float = minf(1.0, float(48 - rank) / float(fade + 1))
		var note: String = "slot %d" % slot
		assert_float(scorches.alpha_of(slot)).override_failure_message(note).is_equal_approx(
			expected, 0.0001
		)
	_deliver(Rig.impact(TARGET, _weapon(&"tank_cannon"), 49))
	_at(0)
	assert_int(scorches.count()).is_equal(48)
	assert_float(scorches.alpha_of(0)).is_equal(1.0)  # The 49th in the oldest's slot.
	assert_float(scorches.alpha_of(1)).is_equal_approx(1.0 / float(fade + 1), 0.0001)
	assert_int(scorches.get_child_count()).is_equal(0)  # A flat ring draws itself: no sprite.


func test_fast_fire_never_takes_a_slot_whose_mark_is_still_strong() -> void:
	var marks: GroundMarks = auto_free(GroundMarks.new())
	marks.texture = _decals.crater_texture
	var weakest: float = 1.0 / float(_layer.life.scorch_fade_marks + 1)
	for shot: int in 400:  # Every 100 ms, many times round the ring.
		var now: int = shot * 100
		if marks.count() == 48:
			var note: String = "shot %d" % shot
			assert_float(marks.alpha_of(marks.head())).override_failure_message(note).is_less_equal(
				weakest + 0.0001
			)
		marks.add(CraterRegions.SCORCH, Vector2.ZERO, 340, now, 48, _layer.life.scorch_fade_marks)
		marks.follow(now)
	assert_int(marks.get_child_count()).is_equal(0)  # Flat: it draws itself, no sprite.


func test_a_bomb_crater_takes_its_slot_at_the_landing_not_the_shot() -> void:
	var life: LifeSettings = _layer.life
	var craters: GroundMarks = _decals.bomb_craters()
	for bomb: int in life.bomb_crater_slots:
		_later()
		_deliver(Rig.shot(SHOOTER, TARGET, _weapon(&"drillhead_bombs"), _bomber_id()))
		_at(life.bomb_fall_ms)
	assert_int(craters.count()).is_equal(life.bomb_crater_slots)
	var oldest: int = craters.head()
	var before: Rect2 = craters.mark_rect(oldest)
	_later()
	_deliver(
		Rig.shot(SHOOTER, TARGET + Vector2i(2000, 0), _weapon(&"drillhead_bombs"), _bomber_id())
	)
	_at(life.bomb_fall_ms - 1)  # Falling: the oldest crater is still there, where it was.
	assert_bool(craters.shown(oldest)).is_true()
	assert_that(craters.mark_rect(oldest)).is_equal(before)
	_at(life.bomb_fall_ms)  # Landed: the new crater takes the slot.
	var moved: Vector2i = TARGET + Vector2i(2000, 0)
	var moved_px: Vector2 = IsoProjection.ground_to_px(moved.x, moved.y)
	var shift: Vector2 = moved_px - IsoProjection.ground_to_px(TARGET.x, TARGET.y)
	var now_at: Rect2 = craters.mark_rect(oldest)
	assert_float(now_at.position.distance_to(before.position + shift)).is_less(0.001)


func test_a_pause_holds_a_queued_crater() -> void:
	_deliver(Rig.shot(SHOOTER, TARGET, _weapon(&"drillhead_bombs"), _bomber_id()))
	_at(100)
	for _frame: int in 30:
		_layer._process(0.0)  # Match time does not move in a pause.
	assert_int(_decals.bomb_craters().waiting()).is_equal(1)
	assert_int(_decals.bomb_craters().count()).is_equal(0)


func test_flak_and_a_hit_on_a_flyer_leave_no_scorch() -> void:
	_deliver(Rig.impact(TARGET, _weapon(&"sky_needle_gun")))  # Air only: its IMPACT is the plane's.
	_deliver(Rig.impact(TARGET, _weapon(&"tank_cannon"), 2, _bomber_id()))  # A flyer was hit.
	_at(0)
	assert_int(_decals.scorches().count() + _decals.scorches().waiting()).is_equal(0)
	var snap: MatchSnapshot = _runner.snapshot
	assert_bool(DecalLayer.scorches_ground(snap, 0, _weapon(&"sky_needle_gun"))).is_false()
	assert_bool(DecalLayer.scorches_ground(snap, _bomber_id(), _weapon(&"tank_cannon"))).is_false()
	assert_bool(DecalLayer.scorches_ground(snap, 0, _weapon(&"tank_cannon"))).is_true()
	_deliver(Rig.impact(TARGET, _weapon(&"tank_cannon"), 3))  # The ground: a scorch.
	_at(0)
	assert_int(_decals.scorches().count()).is_equal(1)


func test_a_mark_on_relief_is_y_sorted_in_the_world_with_a_lifted_craters_key() -> void:
	var world: Node2D = auto_free(Node2D.new())
	world.y_sort_enabled = true
	add_child(world)
	var at: Vector2 = Vector2(300.0, 200.0)
	_decals.add_scorch(at, 0, _layer.life, 24, world)
	_decals.add_bomb_crater(at, 5, 0, _layer.life, 24, world)
	_decals.follow_marks(0)
	assert_int(_decals.scorches().count() + _decals.bomb_craters().count()).is_equal(0)
	for ring: GroundMarks in [_decals.lifted_scorches(), _decals.lifted_bomb_craters()]:
		assert_object(ring.get_parent()).is_same(world)
		assert_bool(ring.y_sort_enabled).is_true()
		assert_int(ring.count()).is_equal(1)
	var scorch: Sprite2D = _decals.lifted_scorches().sprite(0)
	var key: float = DecalLayer.lifted_key(24, CraterRegions.GROUND[CraterRegions.SCORCH])
	assert_float(scorch.position.y).is_equal_approx(at.y + key, 0.001)
	# The picture stays where it was: the offset takes the key back, in sprite px.
	var drawn: float = scorch.position.y + scorch.offset.y * scorch.scale.y
	var flat: float = at.y - CraterRegions.anchor(CraterRegions.SCORCH).y * scorch.scale.y
	assert_float(drawn).is_equal_approx(flat, 0.001)
	var crater: Sprite2D = _decals.lifted_bomb_craters().sprite(0)
	var crater_key: float = DecalLayer.lifted_key(24, _layer.life.bomb_crater_milli)
	assert_float(crater.position.y).is_equal_approx(at.y + crater_key, 0.001)
	_decals.clear()
	assert_int(_decals.lifted_scorches().count()).is_equal(0)


func test_the_marks_frame_path_makes_no_array_and_no_node() -> void:
	for spot: Array in [
		["res://game/view/GroundMarks.gd", "follow"],
		["res://game/view/GroundMarks.gd", "alpha_of"],
		["res://game/view/GroundMarks.gd", "add"],
		["res://game/view/GroundMarks.gd", "_place"],
		["res://game/view/DecalLayer.gd", "follow_marks"],
		["res://game/view/DecalLayer.gd", "add_scorch"],
		["res://game/view/DecalLayer.gd", "add_bomb_crater"],
	]:
		var code: String = SourceScan.function(spot[0], spot[1])
		assert_int(code.count("\n")).override_failure_message(spot[1]).is_greater(1)
		for token: String in Frames.ALLOCATING + [".new("]:
			var note: String = "%s makes an array or a node with %s" % [spot[1], token]
			assert_bool(code.contains(token)).override_failure_message(note).is_false()


func test_a_flyer_killed_by_a_ground_and_air_weapon_leaves_no_scorch() -> void:
	# The kill takes the flyer's row out of the tick's snapshot: its DIED record has its type.
	var snap: MatchSnapshot = _runner.snapshot
	var rocket: int = _weapon(&"rocket")
	assert_int(snap.weapon_targets[rocket] & World.Layer.GROUND).is_not_equal(0)
	assert_int(snap.weapon_targets[rocket] & World.Layer.AIR).is_not_equal(0)
	var bomber: int = snap.type_ids.find(&"fossil_bomber")
	var tank: int = snap.type_ids.find(&"light_tank")
	assert_bool(WorldSort.is_flyer(snap, bomber)).is_true()
	var died: Array = [World.Event.DIED, 77, TARGET.x, TARGET.y, bomber, 2, 0, 0]
	_deliver(Rig.impact(TARGET, rocket, 5, 77) + PackedInt32Array(died))
	_at(0)
	assert_int(_decals.scorches().count() + _decals.scorches().waiting()).is_equal(0)
	_later()
	died[4] = tank  # A tank the rocket killed: its scorch stays.
	_deliver(Rig.impact(TARGET, rocket, 6, 77) + PackedInt32Array(died))
	_at(0)
	assert_int(_decals.scorches().count()).is_equal(1)


func test_a_freed_lifted_ring_is_made_again_and_clear_skips_it() -> void:
	var world: Node2D = auto_free(Node2D.new())
	add_child(world)
	_decals.add_scorch(Vector2(10.0, 10.0), 0, _layer.life, 24, world)
	_decals.add_bomb_crater(Vector2(10.0, 10.0), 3, 0, _layer.life, 24, world)
	_decals.lifted_scorches().free()
	_decals.lifted_bomb_craters().free()
	_decals.clear()  # Freed rings: nothing to clear, no error.
	_decals.follow_marks(0)
	_decals.add_scorch(Vector2(10.0, 10.0), 0, _layer.life, 24, world)
	_decals.add_bomb_crater(Vector2(10.0, 10.0), 3, 0, _layer.life, 24, world)
	_decals.follow_marks(0)
	assert_object(_decals.lifted_scorches().get_parent()).is_same(world)
	assert_int(_decals.lifted_scorches().count()).is_equal(1)
	assert_int(_decals.lifted_bomb_craters().count()).is_equal(1)


func test_a_flat_ring_is_one_canvas_item_whatever_the_alphas() -> void:
	# The Compatibility renderer breaks a sprite batch at every change of modulate (P780): the flat
	# ring draws its marks itself, so 48 scorches at 9 alphas stay one item and one call.
	for shell: int in 48:
		_deliver(Rig.impact(TARGET + Vector2i(shell * 10, 0), _weapon(&"tank_cannon"), shell + 1))
		_at(0)
	var scorches: GroundMarks = _decals.scorches()
	assert_int(scorches.get_child_count()).is_equal(0)
	assert_bool(scorches.y_sort_enabled).is_false()
	assert_object(scorches.sprite(0)).is_null()
	var alphas: Dictionary[float, bool] = {}
	for slot: int in 48:
		alphas[scorches.alpha_of(slot)] = true
	assert_int(alphas.size()).is_equal(_layer.life.scorch_fade_marks + 1)
	var drawn: Array[Rect2] = []
	for slot: int in 48:
		if scorches.shown(slot):
			drawn.append(scorches.mark_rect(slot))
	assert_int(drawn.size()).is_equal(48)
	var lifted: Node2D = auto_free(Node2D.new())
	add_child(lifted)
	_decals.add_scorch(Vector2.ZERO, 0, _layer.life, 24, lifted)
	assert_int(_decals.lifted_scorches().get_child_count()).is_equal(48)  # Sorted: sprites.


# --- Helpers ---


func _deliver(events: PackedInt32Array) -> void:
	_runner.snapshot.events = events
	_runner.ticked.emit(_runner.snapshot.tick)


## The layer's frame `age` ms after the last tick's effects were born.
func _at(age: int) -> void:
	_now_ms = age
	_layer._process(0.0)


## The drawn scale of the mark in `slot` of `ring`: its rect over its region.
func _scale_of(ring: GroundMarks, slot: int) -> float:
	return ring.mark_rect(slot).size.x / ring.mark_region(slot).size.x


## The ground point the mark in `slot` of `ring` stands on: its region `id`'s anchor in its rect.
func _ground_of(ring: GroundMarks, slot: int, id: StringName) -> Vector2:
	return ring.mark_rect(slot).position + CraterRegions.anchor(id) * _scale_of(ring, slot)


func _clock() -> int:
	return int(_layer.clock.call())


## Four seconds of match time on: the effects before are gone.
func _later() -> void:
	_runner.snapshot.tick += 60
	_now_ms = 0


func _smokes() -> int:
	var found: int = 0
	for index: int in _layer.quad_count():
		found += int(Rig.is_smoke(_layer, index))
	return found


func _smoke_index() -> int:
	for index: int in _layer.quad_count():
		if Rig.is_smoke(_layer, index):
			return index
	return -1


func _fireball_index() -> int:
	for index: int in _layer.flashes.count():
		if FxShade.mode_of(_layer.flashes.code(index)) == FxShade.Mode.FIREBALL:
			return index
	return -1


func _fireballs() -> int:
	var found: int = 0
	for index: int in _layer.flashes.count():
		found += int(FxShade.mode_of(_layer.flashes.code(index)) == FxShade.Mode.FIREBALL)
	return found


func _weapon(weapon_id: StringName) -> int:
	return _runner.snapshot.weapon_ids.find(weapon_id)


func _bomber_id() -> int:
	return _runner.snapshot.unit_id[0]
