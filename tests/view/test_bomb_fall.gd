extends GdUnitTestSuite
## The falling bomb (P887, `BombFall`, plan `docs/plans/2026-12-01-projectile-look.md` section 2,
## point 7): a bomber's hitscan SHOT drops the baked bomb body in `EffectsLayer` instead of its
## tracer, drawn only between the release and the impact (`bomb_fall_ms`), at the heading of its
## ground track, falling from the bomber's height to the target's ground point, and only where the
## local player sees the target's tile. The frame path makes no array (`test_life_frames.gd` scans
## `BombFall`, `test_effects_layer_frames.gd` the layer's `_add_bomb`).

const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const DEFAULTS: LifeSettings = preload("res://data/life_settings.tres")
const BOMBERS: Array[String] = [
	"res://data/units/fossil_bomber.tres",
	"res://data/units/renew_bomber.tres",
]
const TANK: String = "res://data/units/light_tank.tres"
const SHOOTER: Vector2i = Vector2i(10500, 8500)

var _runner: MatchRunner
var _layer: EffectsLayer
var _now_ms: int = 0


func before_test() -> void:
	MenuRig.begin()
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	_now_ms = 0
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _scenario()
	_runner.start()
	_layer = auto_free(EffectsLayer.new())
	_layer.capacity = 64
	_layer.runner = _runner
	_layer.reveal_enemies = true  # The fog has its own case.
	_layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	add_child(_layer)
	_layer.set_process(false)


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


func test_the_data_drops_the_bomb_from_both_bombers_hitscan_weapons() -> void:
	assert_dict(DEFAULTS.bomb_kind).is_equal(
		{&"drillhead_bombs": &"bomb", &"sunfall_bombs": &"bomb"}
	)
	assert_int(DEFAULTS.bomb_fall_ms).is_equal(450)
	assert_float(DEFAULTS.bomb_tumble_deg).is_equal(6.0)
	assert_float(DEFAULTS.bomb_drop_power).is_equal(1.5)
	assert_float(DEFAULTS.proj_px[&"bomb"]).is_equal(22.0)
	assert_str(String(FxPage.PROJ_FACTION[&"bomb"])).is_equal("fossil")
	for weapon: StringName in DEFAULTS.bomb_kind:
		var def: WeaponDef = load("res://data/weapons/%s.tres" % weapon) as WeaponDef
		assert_int(def.projectile_speed).override_failure_message(weapon).is_equal(0)
	for kind: StringName in DEFAULTS.bomb_kind.values():
		assert_int(BombFall.new().kind_index(kind)).is_greater_equal(0)  # All 16 frames are there.


func test_a_bomber_shot_drops_a_bomb_and_no_tracer_and_keeps_its_flash() -> void:
	for weapon_id: StringName in [&"drillhead_bombs", &"sunfall_bombs"]:
		_layer._empty()
		_deliver(Rig.shot(SHOOTER, Vector2i(12500, 8500), _weapon(weapon_id), _bomber_id()))
		_layer._plan()
		assert_int(_layer.bombs().count()).override_failure_message(weapon_id).is_equal(1)
		assert_int(_layer.line_count()).is_equal(0)  # No tracer.
		assert_int(_layer.quad_count()).is_equal(0)  # The flash is coded (P888), not a quad.
		assert_int(_layer.flashes.count()).is_equal(2)  # The flash at the bomber: halo and core.
		assert_vector(_layer.bombs().size(0)).is_equal_approx(
			Vector2(22.0, _layer.bombs().size(0).y), Vector2(0.001, 0.0)
		)
	# Any other hitscan weapon keeps its tracer and drops nothing.
	_layer._empty()
	_deliver(Rig.shot(SHOOTER, Vector2i(12500, 8500), _weapon(&"tank_cannon")))
	_layer._plan()
	assert_int(_layer.bombs().count()).is_equal(0)


func test_the_bomb_is_drawn_only_between_the_release_and_the_impact() -> void:
	var target: Vector2i = Vector2i(12500, 8500)
	_deliver(Rig.shot(SHOOTER, target, _weapon(&"drillhead_bombs"), _bomber_id()))
	var drop: float = _release_px()
	var release: Vector2 = _ground(_release_at(SHOOTER, target, &"drillhead_bombs"))
	var impact: Vector2 = _ground(Vector2(target))
	_layer._plan()
	assert_vector(_layer.bombs().position(0)).is_equal_approx(
		release - Vector2(0.0, drop), Vector2(0.01, 0.01)
	)
	_now_ms = DEFAULTS.bomb_fall_ms / 2  # Half the time, 0.35 of the drop: slow at first.
	_layer._plan()
	var half: Vector2 = (
		release.lerp(impact, 0.5) - Vector2(0.0, drop * (1.0 - pow(0.5, DEFAULTS.bomb_drop_power)))
	)
	assert_vector(_layer.bombs().position(0)).is_equal_approx(half, Vector2(0.01, 0.01))
	_now_ms = DEFAULTS.bomb_fall_ms - 1
	_layer._plan()
	assert_int(_layer.bombs().count()).is_equal(1)
	assert_float(_layer.bombs().position(0).distance_to(impact)).is_less(1.0)
	_now_ms = DEFAULTS.bomb_fall_ms  # The impact: gone.
	_layer._plan()
	assert_int(_layer.bombs().count()).is_equal(0)


func test_the_bomb_shows_the_frame_of_its_ground_track_and_turns_at_most_a_tumble_more() -> void:
	var tumble: float = deg_to_rad(DEFAULTS.bomb_tumble_deg)
	var tracks: Array[Vector2i] = [
		Vector2i(2000, 0), Vector2i(0, 2000), Vector2i(-1500, 400), Vector2i(700, -1800)
	]
	for track: Vector2i in tracks:
		_layer._empty()
		_deliver(Rig.shot(SHOOTER, SHOOTER + track, _weapon(&"drillhead_bombs"), _bomber_id()))
		var want: int = UnitLayer.frame_of(atan2(track.y, track.x), FxPage.PROJ_FRAMES)
		var grid: float = float(want - UnitLayer.D_EAST) * TAU / FxPage.PROJ_FRAMES
		var rest: float = angle_difference(
			IsoProjection.screen_angle(cos(grid), sin(grid)),
			IsoProjection.screen_angle(track.x, track.y)
		)
		for step: int in 5:
			_now_ms = step * DEFAULTS.bomb_fall_ms / 5
			_layer._plan()
			assert_int(_layer.bombs().frame(0)).override_failure_message(str(track)).is_equal(want)
			assert_float(absf(_layer.bombs().turn(0) - rest)).is_less_equal(tumble + 0.0001)
		_now_ms = 0
	# A drop straight down faces d06.
	_layer._empty()
	_deliver(Rig.shot(SHOOTER, SHOOTER, _weapon(&"drillhead_bombs"), _bomber_id()))
	_layer._plan()
	assert_int(_layer.bombs().frame(0)).is_equal(UnitLayer.D_EAST)


func test_the_fog_hides_a_bomb_on_a_target_the_player_does_not_see() -> void:
	_layer.reveal_enemies = false
	var snap: MatchSnapshot = _runner.snapshot
	var target: Vector2i = Vector2i(12500, 8500)
	var bomb: PackedInt32Array = Rig.shot(
		SHOOTER, target, _weapon(&"drillhead_bombs"), _bomber_id()
	)
	snap.fog.visible.fill(0)
	snap.fog.visible[snap.cell_of(SHOOTER.x, SHOOTER.y)] = 1  # The bomber is seen, the target not.
	_deliver(bomb)
	_layer._plan()
	assert_int(_layer.bombs().count()).is_equal(0)
	assert_int(_layer.line_count()).is_equal(0)  # Nor a tracer in its place.
	snap.fog.visible[snap.cell_of(target.x, target.y)] = 1
	_deliver(bomb)
	_layer._plan()
	assert_int(_layer.bombs().count()).is_equal(1)


func test_a_bombed_vehicles_burst_starts_at_the_landing_and_a_shell_kill_bursts_at_once() -> void:
	var target: Vector2i = Vector2i(12500, 8500)
	for weapon_id: StringName in [&"drillhead_bombs", &"sunfall_bombs", &"tank_cannon"]:
		_layer._empty()
		_now_ms = 0
		var shot: PackedInt32Array = Rig.shot(SHOOTER, target, _weapon(weapon_id), _bomber_id(), 77)
		_deliver(shot + _died(77, target, &"light_tank"))
		var delay: int = DEFAULTS.bomb_fall_ms if weapon_id != &"tank_cannon" else 0
		assert_int(BombFall.delay_ms(_runner.snapshot, _weapon(weapon_id), null)).is_equal(delay)
		if delay > 0:
			_now_ms = delay - 1  # The bomb is still falling: no burst yet.
			_layer._plan()
			assert_int(_bursts()).override_failure_message(weapon_id).is_equal(0)
		_now_ms = delay  # The landing (or at once for the cannon): the burst.
		_layer._plan()
		assert_int(_bursts()).override_failure_message(weapon_id).is_equal(1)
	# The puff of a hit that starts later is not drawn before it starts (FxRing, HitFx's ring).
	var ring: FxRing = FxRing.new()
	ring.setup([&"hit_flash"], 1)
	ring.size_to(4)
	ring.set_style(0, 0, 100.0, 0.0, 0.0, Vector2.ONE, 1.0, 0.0)
	ring.add(0, Vector2.ZERO, 500.0, 1)
	ring.plan(499.0)
	assert_int(ring.quad_count()).is_equal(0)
	ring.plan(500.0)
	assert_int(ring.quad_count()).is_equal(1)


func test_draw_paints_each_planned_bomb_from_the_page_and_nothing_after_the_fall() -> void:
	_deliver(Rig.shot(SHOOTER, Vector2i(12500, 8500), _weapon(&"sunfall_bombs"), _bomber_id()))
	_layer._plan()
	_layer.queue_redraw()
	await get_tree().process_frame
	assert_int(_layer.bombs().drawn()).is_equal(1)
	_now_ms = DEFAULTS.bomb_fall_ms
	_layer._plan()
	_layer.queue_redraw()
	await get_tree().process_frame
	assert_int(_layer.bombs().drawn()).is_equal(0)


# --- Helpers ---


func _scenario() -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(24, 24)
	scenario.rules = load(Rig.RULES)
	for path: String in BOMBERS + [TANK]:
		scenario.roster.append(load(path))
	scenario.spawns.append(Rig._spawn(1, BOMBERS[0], 1, Vector2i(10, 8), 1))
	return scenario


func _deliver(events: PackedInt32Array) -> void:
	_runner.snapshot.events = events
	_runner.ticked.emit(_runner.snapshot.tick)


## [DIED, id, x, y, type, owner 2, flag 0, 0]: a kill of the target at `at`.
func _died(id: int, at: Vector2i, type_id: StringName) -> PackedInt32Array:
	var type: int = _runner.snapshot.type_ids.find(type_id)
	return PackedInt32Array([World.Event.DIED, id, at.x, at.y, type, 2, 0, 0])


## The burst quads (the `explosion_smoke` flipbook) of the layer's plan.
func _bursts() -> int:
	var found: int = 0
	for index: int in _layer.quad_count():
		found += int(Rig.is_smoke(_layer, index))
	return found


func _weapon(weapon_id: StringName) -> int:
	return _runner.snapshot.weapon_ids.find(weapon_id)


## The id of the spawned bomber (row 0).
func _bomber_id() -> int:
	return _runner.snapshot.unit_id[0]


## The release height: the layer has no sorted world, so `AirLayer`'s default.
func _release_px() -> float:
	return BombFall.release_px(_runner.snapshot, null, 0)


## Where the bomb leaves the bomber, milli-tiles: the muzzle's share of the way to the target.
func _release_at(shooter: Vector2i, target: Vector2i, weapon_id: StringName) -> Vector2:
	var reach: float = _layer.muzzle_px.get(weapon_id, EffectsLayer.MUZZLE_DEFAULT_PX)
	var lift: float = SpriteLift.muzzle_lift_px(_runner.snapshot.weapon_ids, _weapon(weapon_id))
	var from: Vector2 = _ground(Vector2(shooter)) - Vector2(0.0, lift)
	var to: Vector2 = _ground(Vector2(target)) - Vector2(0.0, lift)
	var span: float = from.distance_to(to)
	var along: float = 1.0 if span <= reach else reach / span
	return Vector2(shooter).lerp(Vector2(target), along)


func _ground(at: Vector2) -> Vector2:
	return IsoProjection.ground_to_px(roundi(at.x), roundi(at.y))
