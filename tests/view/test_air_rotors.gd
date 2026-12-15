extends GdUnitTestSuite
## The spinning rotors (row 209, `docs/plans/2026-12-15-spinning-rotors.md`): `RotorSpin`'s ramps,
## angle, blur and pad test, and `AirLayer`'s rotor nodes on the shipped sheets of the Skyhauler
## (one five-blade rotor), the Ferrywing (one four-blade rotor) and the Hoist Crew (three two-blade
## rotors). View only: the spin runs on match time, so a frozen match stops it.

const Buildings: GDScript = preload("res://tests/view/support/building_rig.gd")
const SortedTextures: GDScript = preload("res://tests/view/support/sorted_textures.gd")
const LIFE: LifeSettings = preload("res://data/life_settings.tres")
const CRAFT: Dictionary[StringName, int] = {
	&"fossil_transport": 1, &"renew_transport": 1, &"fossil_drone": 3
}
const MODELS: Array[String] = [
	"res://assets/art/models/fossil/fossil_transport.tres",
	"res://assets/art/models/renew/renew_transport.tres",
	"res://assets/art/models/fossil/fossil_drone.tres",
]
const LOADED_FPS: float = 25.0  ## A slow frame of 40 ms: the strobe check's margin.
const MIN_SCREEN_PX: float = 2.0  ## The art lens: a blade at least 2 px wide at zoom 1.

var _runner: MatchRunner
var _layer: AirLayer


func before_test() -> void:
	var spawns: Array[SpawnDef] = [
		Buildings.spawn(1, "fossil_transport", 8, 8),
		Buildings.spawn(1, "fossil_drone", 12, 8),
		Buildings.spawn(2, "renew_transport", 16, 20),
	]
	_runner = auto_free(Buildings.runner(Buildings.scenario(spawns)))
	_layer = auto_free(AirLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true
	add_child(_layer)
	_layer.set_process(false)


func test_the_settings_turn_every_craft_under_its_strobe_limit_at_25_fps() -> void:
	# The degrees a frame at full speed against half the blade spacing, past which the blades seem
	# to turn backwards (the art lens's aliasing limit).
	var turn: float = LIFE.rotor_full_rev_s * 360.0 / LOADED_FPS
	for path: String in MODELS:
		var model: ArtModel = load(path)
		var blades: int = ArtRotor.blade_count(model)
		var limit: float = 360.0 / float(maxi(blades, 1)) / 2.0
		assert_int(blades).override_failure_message(path).is_greater(1)
		(
			assert_float(turn)
			. override_failure_message(
				"%s: %.1f degrees a frame at 25 fps, strobes from %.1f" % [path, turn, limit]
			)
			. is_less(limit)
		)
	assert_int(ArtRotor.blade_count(load(MODELS[0]))).is_equal(5)
	assert_int(ArtRotor.blade_count(load(MODELS[1]))).is_equal(4)
	assert_int(ArtRotor.blade_count(load(MODELS[2]))).is_equal(2)
	assert_float(LIFE.rotor_idle_rev_s).is_greater(0.0)  # Never a full stop while it flies.
	assert_float(LIFE.rotor_idle_rev_s).is_less(LIFE.rotor_full_rev_s)


func test_the_view_frames_are_the_generators() -> void:
	assert_int(RotorSpin.BLADES).is_equal(ArtRotor.BLADES)
	assert_int(RotorSpin.BLUR).is_equal(ArtRotor.BLUR)
	assert_str(String(AirLayer.ROTOR)).is_equal(String(ArtPrim.ROTOR))
	assert_str(String(AirLayer.ROTOR)).is_equal(String(ArtRotor.EMITTER))


func test_a_new_rotor_spins_up_from_still_and_eases_down_to_idle() -> void:
	var life: LifeSettings = LIFE
	var half_up: float = life.rotor_spinup_ms / 2.0
	assert_float(RotorSpin.eased(0.0, life.rotor_full_rev_s, half_up, life)).is_equal_approx(
		life.rotor_full_rev_s / 2.0, 1e-5
	)
	assert_float(RotorSpin.eased(0.0, life.rotor_full_rev_s, life.rotor_spinup_ms, life)).is_equal(
		life.rotor_full_rev_s
	)
	var down: float = RotorSpin.eased(life.rotor_full_rev_s, life.rotor_idle_rev_s, 100.0, life)
	var step: float = life.rotor_full_rev_s * 100.0 / life.rotor_spindown_ms
	assert_float(down).is_equal_approx(life.rotor_full_rev_s - step, 1e-5)
	assert_float(RotorSpin.eased(1.0, life.rotor_idle_rev_s, 1e6, life)).is_equal(
		life.rotor_idle_rev_s
	)
	assert_float(RotorSpin.eased(1.0, 1.0, 0.0, life)).is_equal(1.0)


func test_the_angle_follows_the_mean_speed_and_wraps() -> void:
	assert_float(RotorSpin.turned(0.0, 1.0, 1.0, 250.0)).is_equal_approx(TAU / 4.0, 1e-6)
	assert_float(RotorSpin.turned(0.0, 0.0, 2.0, 500.0)).is_equal_approx(TAU / 2.0, 1e-6)
	assert_float(RotorSpin.turned(TAU - 0.1, 1.0, 1.0, 0.0)).is_equal_approx(TAU - 0.1, 1e-6)
	var wrapped: float = RotorSpin.turned(1.0, 3.0, 3.0, 1000.0)
	assert_float(wrapped).is_equal_approx(1.0, 1e-4)
	assert_float(RotorSpin.turned(0.0, 2.5, 2.5, 0.0)).is_equal(0.0)  # A paused match: no turn.


func test_the_blur_disc_is_clear_at_idle_and_whole_at_full_speed() -> void:
	assert_float(RotorSpin.blur_alpha(0.0, LIFE)).is_equal(0.0)
	assert_float(RotorSpin.blur_alpha(LIFE.rotor_idle_rev_s, LIFE)).is_equal(0.0)
	assert_float(RotorSpin.blur_alpha(LIFE.rotor_full_rev_s, LIFE)).is_equal(1.0)
	var middle: float = (LIFE.rotor_idle_rev_s + LIFE.rotor_full_rev_s) / 2.0
	assert_float(RotorSpin.blur_alpha(middle, LIFE)).is_equal_approx(0.5, 1e-5)


func test_a_flyer_is_parked_only_still_and_over_its_built_home_airfield() -> void:
	# Row 0 a flyer of player 1 whose home is unit 2; row 1 that 3 x 2 airfield centred at
	# (10.5, 10) tiles, so its footprint covers x 9000 to 11999 and y 9000 to 10999 milli; type 1
	# has pads.
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.unit_id = PackedInt32Array([1, 2])
	snap.pos_x = PackedInt32Array([9000, 10500])
	snap.pos_y = PackedInt32Array([10999, 10000])
	snap.prev_pos_x = snap.pos_x.duplicate()
	snap.prev_pos_y = snap.pos_y.duplicate()
	snap.owner = PackedInt32Array([1, 1])
	snap.type_index = PackedInt32Array([0, 1])
	snap.type_pads = PackedInt32Array([0, 2])
	snap.type_foot_w = PackedInt32Array([0, 3])
	snap.type_foot_h = PackedInt32Array([0, 2])
	snap.type_layer_bit = PackedInt32Array([World.Layer.AIR, World.Layer.GROUND])
	snap.home = PackedInt32Array([2, 0])
	snap.build_left = PackedInt32Array([0, 0])
	var fields: PackedInt32Array = RotorSpin.airfields(snap)
	assert_array(Array(fields)).is_equal([1])
	assert_bool(RotorSpin.parked(snap, 0, fields)).is_true()  # The footprint's corner cell.
	snap.pos_y[0] = 11000
	snap.prev_pos_y[0] = 11000
	assert_bool(RotorSpin.parked(snap, 0, fields)).is_false()  # One milli past its edge.
	snap.pos_y[0] = 10000
	snap.prev_pos_y[0] = 9990
	assert_bool(RotorSpin.parked(snap, 0, fields)).is_false()  # It moved in the tick.
	snap.prev_pos_y[0] = 10000
	snap.home[0] = 0
	assert_bool(RotorSpin.parked(snap, 0, fields)).is_false()  # No home.
	snap.home[0] = 7
	assert_bool(RotorSpin.parked(snap, 0, fields)).is_false()  # Another airfield is its home.
	snap.home[0] = 2
	snap.build_left[1] = 30
	assert_bool(RotorSpin.parked(snap, 0, fields)).is_false()  # Its home is still a site.
	snap.build_left[1] = 0
	snap.type_layer_bit[0] = World.Layer.LOW_AIR
	assert_bool(RotorSpin.parked(snap, 0, fields)).is_false()  # A drone squad: never seated.
	snap.type_layer_bit[0] = World.Layer.AIR
	assert_float(RotorSpin.target_of(snap, 0, fields, LIFE)).is_equal(LIFE.rotor_idle_rev_s)
	snap.pos_x[0] = 20000
	snap.prev_pos_x[0] = 20000
	assert_float(RotorSpin.target_of(snap, 0, fields, LIFE)).is_equal(LIFE.rotor_full_rev_s)


func test_each_rotor_craft_has_a_squashed_rotor_per_hub_on_the_hulls_page() -> void:
	_layer._process(0.0)
	var page_two: Texture2D = _layer.world_sort.atlas.texture(IsoAtlas.PAGE_UNSORTED)
	var seen: int = 0
	for rig: AirLayer.Rig in _rigs():
		var hubs: int = CRAFT[rig.sheet.art_id]
		seen += 1
		assert_int(rig.hubs.size()).is_equal(hubs)
		for k: int in hubs:
			var node: Node2D = rig.rotors[k]
			assert_bool(node.visible).is_true()
			assert_that(node.scale).is_equal(RotorSpin.SQUASH)
			var hub: Vector2 = rig.sheet.emitter_point(rig.hubs[k], rig.frame)
			assert_vector(node.position).is_equal_approx(
				rig.hull.position + hub * WorldSort.ART_SCALE, Vector2.ONE * 1e-3
			)
			for sprite: Sprite2D in [rig.blurs[k], rig.blades[k]]:
				assert_object(sprite.texture).is_same(page_two)
				assert_object(sprite.material).is_null()
				assert_int(SortedTextures.resolved_z(sprite)).is_equal(AirLayer.Z_AIR)
			# A new rig starts at its target speed, and the blur follows it.
			assert_float(rig.blurs[k].modulate.a).is_equal(
				RotorSpin.blur_alpha(rig.spin_rev_s, LIFE)
			)
	assert_int(seen).is_equal(3)


func test_the_blades_turn_on_match_time_and_stop_when_it_is_frozen() -> void:
	_layer._process(0.0)
	var snap: MatchSnapshot = _runner.snapshot
	var rig: AirLayer.Rig = _rigs()[0]
	rig.spin_ms = 1000.0  # Still, and its last turn at 1000 ms.
	rig.spin_rev_s = 0.0
	_layer._place(snap, 1000.0, 0.0)
	var first: float = rig.blades[0].rotation
	_layer._place(snap, 1000.0, 0.016)  # The same match time: a paused match.
	assert_float(rig.blades[0].rotation).is_equal(first)
	_layer._place(snap, 1600.0, 0.016)
	assert_float(rig.spin_rev_s).is_equal_approx(
		RotorSpin.eased(0.0, LIFE.rotor_full_rev_s, 600.0, LIFE), 1e-5
	)
	assert_float(rig.blades[0].rotation).is_not_equal(first)
	_layer._place(snap, 1600.0 + LIFE.rotor_spinup_ms, 0.016)
	assert_float(rig.spin_rev_s).is_equal(LIFE.rotor_full_rev_s)  # In the air: full speed.
	assert_float(rig.blurs[0].modulate.a).is_equal(1.0)


func test_a_new_rig_starts_at_its_target_speed() -> void:
	# A flyer first seen out of the fog, or at a load, is already flying: no spin-up from 0.
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rigs()[0]
	rig.spin_ms = -1.0
	rig.spin_rev_s = 0.0
	_layer._place(_runner.snapshot, 500.0, 0.0)
	assert_float(rig.spin_rev_s).is_equal(LIFE.rotor_full_rev_s)
	assert_float(rig.blurs[0].modulate.a).is_equal(1.0)


func test_the_angle_is_pinned_per_unit_id_and_match_time() -> void:
	_layer._process(0.0)
	for rig: AirLayer.Rig in _rigs():
		rig.spin = deg_to_rad(float(LifeClock.pick(rig.id, AirLayer.SALT_ROTOR, 360)))
		rig.spin_ms = -1.0
		var start: float = rig.spin
		_layer._place(_runner.snapshot, 2000.0, 0.0)  # A new rig: at its target, not turned yet.
		_layer._place(_runner.snapshot, 2100.0, 0.016)  # 100 ms at full speed.
		var want: float = fposmod(start + TAU * LIFE.rotor_full_rev_s * 0.1, TAU)
		assert_float(rig.spin).is_equal_approx(want, 1e-4)
		for k: int in rig.hubs.size():
			var phase: int = LifeClock.pick(rig.id, AirLayer.SALT_ROTOR + k, 360) if k > 0 else 0
			assert_float(rig.blades[k].rotation).is_equal_approx(
				rig.spin + deg_to_rad(float(phase)) + RotorSpin.PLAN_TURN, 1e-4
			)


func test_a_squads_three_rotors_do_not_turn_in_lockstep() -> void:
	_layer._process(0.0)
	for rig: AirLayer.Rig in _rigs():
		if rig.hubs.size() < 3:
			continue
		_layer._place(_runner.snapshot, 500.0, 0.0)
		var angles: Dictionary[int, bool] = {}
		for k: int in rig.hubs.size():
			angles[roundi(rad_to_deg(fposmod(rig.blades[k].rotation, TAU)))] = true
		assert_int(angles.size()).is_equal(3)
		return
	fail("no Hoist Crew rig")


func test_a_fall_spins_the_rotors_down_towards_a_stop() -> void:
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rigs()[0]
	rig.spin_ms = 1000.0
	rig.spin_rev_s = LIFE.rotor_full_rev_s
	rig.born_ms = 1000.0
	rig.origin = rig.position
	rig.drift = Vector2.ZERO
	_layer._falling.append(rig)
	_layer._fall(1300.0)
	assert_float(rig.spin_rev_s).is_equal_approx(
		RotorSpin.eased(LIFE.rotor_full_rev_s, 0.0, 300.0, LIFE), 1e-5
	)
	assert_float(rig.spin_rev_s).is_less(LIFE.rotor_full_rev_s)
	assert_float(rig.blurs[0].modulate.a).is_less(1.0)


func test_the_hubs_follow_the_hull_when_it_turns() -> void:
	_layer._process(0.0)
	for rig: AirLayer.Rig in _rigs():
		var views: int = rig.views
		for step: int in [1, views / 2, views - 1]:
			rig.heading = TAU * float(step) / float(views)
			_layer._turn(rig)
			var dir: int = UnitLayer.frame_of(rig.heading, views)
			assert_int(rig.frame).is_equal(dir)
			for k: int in rig.hubs.size():
				var hub: Vector2 = rig.sheet.emitter_point(rig.hubs[k], dir) * WorldSort.ART_SCALE
				assert_vector(rig.rotors[k].position).is_equal_approx(
					rig.hull.position + hub, Vector2.ONE * 1e-3
				)


func test_a_pooled_rig_reused_for_another_craft_shows_only_its_hubs() -> void:
	_layer._process(0.0)
	var squad: AirLayer.Rig = null
	for rig: AirLayer.Rig in _rigs():
		if rig.hubs.size() == 3:
			squad = rig
	assert_object(squad).is_not_null()
	_layer._pool_rig(squad)
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = -1
	for at: int in snap.unit_id.size():
		if snap.type_ids[snap.type_index[at]] == &"fossil_transport":
			row = at
	var reused: AirLayer.Rig = _layer._new_rig(snap, row)
	assert_object(reused).is_same(squad)
	assert_int(reused.hubs.size()).is_equal(1)
	assert_int(reused.rotors.size()).is_equal(3)  # Kept with the rig, the extra two hidden.
	assert_bool(reused.rotors[0].visible).is_true()
	assert_bool(reused.rotors[1].visible).is_false()
	assert_bool(reused.rotors[2].visible).is_false()
	assert_object(reused.blades[0].texture).is_not_null()
	reused.heading = 0.3
	_layer._turn(reused)
	var hub: Vector2 = reused.sheet.emitter_point(reused.hubs[0], reused.frame)
	assert_vector(reused.rotors[0].position).is_equal_approx(
		reused.hull.position + hub * WorldSort.ART_SCALE, Vector2.ONE * 1e-3
	)


func test_spinning_frames_allocate_no_node_and_make_no_rig() -> void:
	_layer._process(0.0)
	var nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var made: int = _layer.rigs_made()
	for frame: int in 60:
		_layer._place(_runner.snapshot, 1000.0 + frame * 16.0, 0.016)
	assert_float(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)).is_equal(nodes)
	assert_int(_layer.rigs_made()).is_equal(made)


func test_every_blade_is_at_least_2_px_wide_on_screen_at_every_angle() -> void:
	# The plan frame at 2x, drawn at ART_SCALE and squashed (1, 0.5): a blade lying along screen x
	# (beta 0) keeps only half its width, the thinnest it gets.
	for path: String in MODELS:
		var model: ArtModel = load(path)
		var blades: Array[ArtRender.Poly] = ArtRotor.frame(model, ArtRotor.BLADES)
		assert_bool(blades.is_empty()).is_false()
		for poly: ArtRender.Poly in blades:
			if poly.points.size() != 4:
				continue  # The hub cap.
			var along: Vector2 = poly.points[1] - poly.points[0]
			var down: float = 0.0
			var top: float = INF
			for point: Vector2 in poly.points:
				var drawn: Vector2 = (
					point.rotated(-along.angle()) * WorldSort.ART_SCALE * RotorSpin.SQUASH
				)
				down = maxf(down, drawn.y)
				top = minf(top, drawn.y)
			(
				assert_float(down - top)
				. override_failure_message("%s: a blade %.2f px thin" % [path, down - top])
				. is_greater_equal(MIN_SCREEN_PX - 1e-4)
			)


func test_reduced_effects_keep_the_spin() -> void:
	var reduced: LifeSettings = LIFE.duplicate()
	reduced.reduced = true
	_layer.life = reduced
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rigs()[0]
	_layer._place(_runner.snapshot, 0.0, 0.0)
	var first: float = rig.blades[0].rotation
	_layer._place(_runner.snapshot, 700.0, 0.016)  # 1.75 turns at full speed: not a whole one.
	assert_float(rig.blades[0].rotation).is_not_equal(first)


func test_the_blades_drawn_turned_and_squashed_match_the_dimetric_frames() -> void:
	# A point (dx, dy) tiles from the hub is drawn at (dx, dy) x TILE_PX in the 2x plan frame; at
	# ART_SCALE, turned by the blade angle plus 45 degrees and squashed, it lies where the dimetric
	# projection puts the same point turned by the blade angle about the hub.
	for angle: float in [0.0, 0.7, 2.3, 4.0]:
		for point: Vector2 in [Vector2(0.5, 0.0), Vector2(0.1, -0.4), Vector2(-0.3, 0.25)]:
			var plan: Vector2 = point * ArtRender.TILE_PX * WorldSort.ART_SCALE
			var drawn: Vector2 = plan.rotated(angle + RotorSpin.PLAN_TURN) * RotorSpin.SQUASH
			var turned: Vector2 = point.rotated(angle)
			var dimetric: Vector2 = (
				ArtRender.project(Vector3(turned.x, turned.y, 0.0)) * WorldSort.ART_SCALE
			)
			assert_vector(drawn).is_equal_approx(dimetric, Vector2.ONE * 1e-3)


func test_a_pooled_rig_drops_its_rotor_textures_and_hides_them() -> void:
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rigs()[0]
	_layer._pool_rig(rig)
	for k: int in rig.rotors.size():
		assert_object(rig.blades[k].texture).is_null()
		assert_object(rig.blurs[k].texture).is_null()
		assert_bool(rig.rotors[k].visible).is_false()


func _rigs() -> Array[AirLayer.Rig]:
	var found: Array[AirLayer.Rig] = []
	for child: Node in _layer.get_children():
		if child is AirLayer.Rig:
			found.append(child)
	return found
