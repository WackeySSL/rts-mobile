extends GdUnitTestSuite
## A squad run over (row 255 CRUSH2, ADR 0070 section 5) on hand-made event arrays: a CRUSHED
## record plays the squashed fade and the dust puff in `CrushFx` and silences the victim's DIED in
## `EffectsLayer`; any other DIED still fades. Fog as for a death, reduced effects drop the dust,
## the ring is fixed and makes no node, and `BattleSounds` plays the crush cue under the same
## rules. On controls_test: player 1 sees tile (8, 18) and not tile (40, 40).

const Fog: GDScript = preload("res://tests/view/support/fog_rig.gd")
const AudioSpy: GDScript = preload("res://tests/view/audio/support/audio_spy.gd")
const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const SEEN: Vector2i = Vector2i(8500, 18500)
const DARK: Vector2i = Vector2i(40500, 40500)
const EVERYWHERE: Rect2 = Rect2(-100000, -100000, 200000, 200000)
const ENEMY: int = 2

var _now_ms: int = 0
var _tick: int = 0
var _runner: MatchRunner
var _layer: EffectsLayer
var _squad: int = 0


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	_now_ms = 0
	_tick = 0
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Fog.scenario(1)
	_runner.start()
	_squad = _runner.snapshot.type_ids.find(&"light_tank")
	_runner.snapshot.type_armour[_squad] = World.Armour.INFANTRY
	_layer = auto_free(EffectsLayer.new())
	_layer.runner = _runner
	_layer.life = (load("res://data/life_settings.tres") as LifeSettings).duplicate()
	_layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	add_child(_layer)
	_layer.set_process(false)
	_layer.crush.set_process(false)


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


## [CRUSHED, victim id, x, y, type, victim owner, crusher id, crusher owner] (ADR 0070 section 5).
func _crushed(at: Vector2i, victim: int, owner_id: int = ENEMY) -> PackedInt32Array:
	return PackedInt32Array(
		[CrushFx.CRUSHED_EVENT, victim, at.x, at.y, _squad, owner_id, 900, 3 - owner_id]
	)


## One tick's events, delivered as the runner does, then both layers plan the frame.
func _deliver(events: PackedInt32Array) -> void:
	_tick += 1
	_runner.snapshot.events = events
	_runner.ticked.emit(_tick)
	_layer._process(0.0)
	_layer.crush.plan()


## The contract's number is the sim's once CRUSH1 has added `World.Event.CRUSHED`.
func test_the_event_number_is_the_contracts() -> void:
	assert_int(CrushFx.CRUSHED_EVENT).is_equal(13)
	var sim: int = int(World.Event.get("CRUSHED", CrushFx.CRUSHED_EVENT))
	assert_int(sim).is_equal(CrushFx.CRUSHED_EVENT)
	for kind: int in World.Event.values():
		if kind != sim:
			assert_int(kind).is_not_equal(CrushFx.CRUSHED_EVENT)


## A seen crush: the squashed fade (wider than tall, its foot on the ground point) and the dust
## puff, and the victim's DIED of the same tick (after the CRUSHED) adds no infantry fade. Another
## squad's DIED in that tick still fades.
func test_a_crush_replaces_the_squads_fade_and_other_deaths_stay() -> void:
	var events: PackedInt32Array = _crushed(SEEN, 7)
	events.append_array(Rig.died(SEEN, _squad, 7, ENEMY))
	_deliver(events)
	assert_int(_layer.crush.quad_count()).is_equal(2)
	var squash: Rect2 = _layer.crush.quad_rect(0)
	assert_float(squash.size.x).is_greater(2.0 * squash.size.y)
	var ground: Vector2 = IsoProjection.ground_to_px(SEEN.x, SEEN.y)
	assert_float(squash.end.y).is_equal_approx(ground.y, 0.01)
	assert_float(squash.get_center().x).is_equal_approx(ground.x, 0.01)
	assert_int(_layer.quad_count()).is_equal(0)  # No plain fade for the crushed squad.
	_deliver(Rig.died(SEEN, _squad, 8, ENEMY))
	assert_int(_layer.quad_count()).is_equal(1)
	assert_int(_layer.newest_kind()).is_equal(EffectsLayer.Kind.FADE)


## An enemy crush on a tile the fog hides shows nothing, and its DIED stays silent too; a crush of
## the viewer's own squad shows in the dark, as its death would.
func test_the_fog_hides_an_enemy_crush_and_never_an_own_one() -> void:
	assert_bool(FogLayer.is_seen(_runner.snapshot, 1, DARK.x, DARK.y)).is_false()
	var events: PackedInt32Array = _crushed(DARK, 7)
	events.append_array(Rig.died(DARK, _squad, 7, ENEMY))
	_deliver(events)
	assert_int(_layer.crush.quad_count()).is_equal(0)
	assert_int(_layer.quad_count()).is_equal(0)
	_deliver(_crushed(DARK, 9, 1))
	assert_int(_layer.crush.quad_count()).is_equal(2)


## Reduced effects keep the squashed fade and drop the dust.
func test_reduced_effects_drop_the_dust() -> void:
	_layer.life.reduced = true
	_deliver(_crushed(SEEN, 7))
	assert_int(_layer.crush.quad_count()).is_equal(1)


## The fade runs out at SQUASH_MS and the dust before it; then the ring is empty.
func test_a_crush_fades_and_the_ring_empties() -> void:
	_deliver(_crushed(SEEN, 7))
	var start: float = _layer.crush.quad_alpha(0)
	_now_ms = CrushFx.DUST_MS
	_layer.crush.plan()
	assert_int(_layer.crush.quad_count()).is_equal(1)  # The dust is gone.
	assert_float(_layer.crush.quad_alpha(0)).is_less(start)
	_now_ms = CrushFx.SQUASH_MS
	_layer.crush.plan()
	assert_int(_layer.crush.quad_count()).is_equal(0)
	assert_int(_layer.crush.active_count()).is_equal(0)


## A new match on the same runner starts with an empty ring, before its first tick: the last
## match's crushes do not stay on screen.
func test_a_new_match_drops_the_last_matchs_crushes() -> void:
	_deliver(_crushed(SEEN, 7))
	assert_int(_layer.crush.quad_count()).is_equal(2)
	_runner.snapshot.match_serial += 1
	_layer.crush.plan()
	assert_int(_layer.crush.quad_count()).is_equal(0)
	assert_int(_layer.crush.active_count()).is_equal(0)


## More crushes in one tick than the ring holds: the oldest are overwritten, no node is added and
## the planned quads stay within two a slot.
func test_the_ring_is_fixed_and_adds_no_node() -> void:
	var children: int = _layer.get_child_count()
	var crush_children: int = _layer.crush.get_child_count()
	var events: PackedInt32Array = PackedInt32Array()
	for victim: int in CrushFx.CAPACITY + 6:
		events.append_array(_crushed(SEEN + Vector2i(victim * 10, 0), 100 + victim))
	_deliver(events)
	assert_int(_layer.crush.active_count()).is_equal(CrushFx.CAPACITY)
	assert_int(_layer.crush.quad_count()).is_equal(2 * CrushFx.CAPACITY)
	# The oldest left is the seventh crush: the first six were overwritten.
	var seventh: Vector2 = IsoProjection.ground_to_px(SEEN.x + 60, SEEN.y)
	assert_float(_layer.crush.point(0).x).is_equal_approx(seventh.x, 0.01)
	assert_int(_layer.get_child_count()).is_equal(children)
	assert_int(_layer.crush.get_child_count()).is_equal(crush_children)


## BattleSounds: a seen crush plays the crush cue (the squad's death cue comes from its DIED), an
## unseen enemy one is silent, an own one sounds in the dark.
func test_the_crush_cue_follows_the_death_rules() -> void:
	var spy: AudioSpy = auto_free(AudioSpy.new())
	spy.settings = load("res://data/audio_settings.tres") as AudioSettings
	var sounds: BattleSounds = BattleSounds.new()
	sounds.runner = _runner
	sounds.audio = spy
	sounds.clock = func() -> int: return _now_ms
	sounds.view_rect = func() -> Rect2: return EVERYWHERE
	add_child(auto_free(sounds))
	_now_ms = 1000
	_deliver(_crushed(DARK, 7))
	assert_int(spy.plays).is_equal(0)
	var events: PackedInt32Array = _crushed(SEEN, 7)
	events.append_array(Rig.died(SEEN, _squad, 7, ENEMY))
	_deliver(events)
	assert_array(spy.cues).contains([&"crush"])
	assert_int(spy.plays).is_equal(2)  # The crush over the squad's death.
	_now_ms += 5000
	_deliver(_crushed(DARK, 9, 1))
	assert_int(spy.plays).is_equal(3)
	assert_str(String(spy.cues[2])).is_equal("crush")
	var table: AudioCueTable = load("res://data/audio_cues.tres") as AudioCueTable
	var cue: AudioCueDef = table.cues[table.index_of(table.crush)]
	var heavy: AudioCueDef = table.cues[table.index_of(&"impact_heavy")]
	assert_array(cue.streams).is_equal(heavy.streams)  # Already credited, no new asset.
