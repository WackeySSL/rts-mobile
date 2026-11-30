extends GdUnitTestSuite
## CommanderVoice (ADR 0057 Amendment 1, plan 2026-11-30-commander-voice section 3, row CV5b):
## a local QUEUE names its event by tab and another player's stays silent; the quiet start; one line
## at a time through the Commander player with both ducks; offers dropped while the bus cannot play;
## the speech lock with UnitVoices (no unit line under a commander line; only a cutting event cuts a
## unit line); a refused card that cannot be paid, the low-power and attack cues and the strike
## button's first building; an empty side plays nothing. The service, the queue, the clock and the
## streams are the test's own (short AudioStreamWAVs made here, not shipped assets); `_process` is
## called by hand, so no frame and no audio driver decides anything.

const SERVICE_SCRIPT: String = "res://game/view/audio/audio_service.gd"
const QUEUE_SCRIPT: String = "res://game/core/command_queue_service.gd"
const AUDIO_SETTINGS: String = "res://data/audio_settings.tres"
const VOICE_SETTINGS: String = "res://data/audio_voice_settings.tres"
const E: GDScript = preload("res://game/view/audio/CommanderEventDef.gd")
const LOCAL: int = 1
const ENEMY: int = 2
## Types: 0 a structure, 1 a vehicle, 2 an upgrade (research), all fossil.
const TABS: PackedInt32Array = [World.Tab.STRUCTURES, World.Tab.VEHICLES, World.Tab.RESEARCH]

var _service: Node
var _queue: Node
var _voice: CommanderVoice
var _units: UnitVoices
var _now: Array[int] = [100000]
var _streams: Dictionary[StringName, AudioStream] = {}


## A mono 8-bit clip of `seconds` at 1000 Hz (its length is exact).
func _clip(seconds: float) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 1000
	var data: PackedByteArray = PackedByteArray()
	data.resize(roundi(seconds * 1000.0))
	wav.data = data
	return wav


func _snapshot(serial: int = 1) -> MatchSnapshot:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.match_serial = serial
	snap.unit_id = PackedInt32Array([1, 10])
	snap.owner = PackedInt32Array([LOCAL, ENEMY])
	snap.type_index = PackedInt32Array([1, 1])
	snap.type_tab = TABS
	snap.type_foot_w = PackedInt32Array([2, 0, 0])
	snap.type_faction = PackedInt32Array([0, 0, 0])
	snap.faction_ids = [&"fossil", &"renew"]
	return snap


func _commander_settings(filled: bool) -> CommanderVoiceSettings:
	var settings: CommanderVoiceSettings = (
		(load("res://data/audio_commander_settings.tres") as CommanderVoiceSettings).duplicate()
	)
	var lines: CommanderLineSet = CommanderLineSet.new()
	if filled:
		for id: StringName in E.IDS:
			var list: CommanderLineList = CommanderLineList.new()
			list.event = id
			_streams[id] = _clip(1.0)
			list.streams = [_streams[id]]
			lines.lists.append(list)
	settings.sets = {&"fossil": lines, &"renew": lines}
	return settings


func before_test() -> void:
	_now[0] = 100000
	var audio_settings: AudioSettings = (load(AUDIO_SETTINGS) as AudioSettings).duplicate()
	audio_settings.fade_ms = 0
	_service = (load(SERVICE_SCRIPT) as GDScript).new()
	_service.set("settings", audio_settings)
	add_child(_service)
	_queue = auto_free((load(QUEUE_SCRIPT) as GDScript).new())
	_make(true)


func _make(filled: bool) -> void:
	_units = UnitVoices.new()
	var unit_settings: UnitVoiceSettings = (load(VOICE_SETTINGS) as UnitVoiceSettings).duplicate()
	var unit_lines: VoiceSetDef = VoiceSetDef.new()
	unit_lines.select_streams = [_clip(0.5)]
	unit_lines.order_streams = [_clip(0.5)]
	unit_settings.sets = {&"fossil": unit_lines, &"renew": unit_lines}
	_units.settings = unit_settings
	_units.audio = _service
	_units.queue = _queue
	_units.snapshot = _snapshot()
	_units.local_player = LOCAL
	_units.clock = func() -> int: return _now[0]
	_voice = CommanderVoice.new()
	_voice.settings = _commander_settings(filled)
	_voice.audio = _service
	_voice.queue = _queue
	_voice.snapshot = _snapshot()
	_voice.local_player = LOCAL
	_voice.unit_voices = _units
	_voice.clock = func() -> int: return _now[0]
	_units.commander = _voice
	add_child(_voice)
	add_child(_units)
	_voice._on_ticked(1)  # The first tick: the quiet start begins now.
	_now[0] += 2000  # Past the quiet start.


func after_test() -> void:
	_units.free()
	_voice.free()
	_service.set(&"commander_enabled", true)
	_service.free()


## One frame of the voice at `ms` from now.
func _step(ms: int = 0) -> void:
	_now[0] += ms
	_voice._process(0.0)


## The playing commander line (1 s) ends, and the gap passes.
func _finish() -> void:
	_step(1000)
	_step(300)


## A unit order in a frame of its own (UnitVoices answers one tap per frame).
func _move() -> void:
	await get_tree().process_frame
	_queue.call(&"submit", Command.move(LOCAL, PackedInt32Array([1]), 0, 0))


func _queue_order(player: int, type: int) -> void:
	_queue.call(&"submit", Command.queue(player, type))


func _commander_player() -> LinePlayer:
	return _service.get(&"commander_lines") as LinePlayer


func test_a_local_queue_names_its_event_by_tab_and_one_line_plays_at_a_time() -> void:
	_queue_order(ENEMY, 0)
	_step()
	assert_int(_voice.lines_played).is_equal(0)
	_queue_order(LOCAL, 1)  # A vehicle.
	_queue_order(LOCAL, 2)  # Research: same priority, younger, waits.
	_step()
	assert_int(_voice.lines_played).is_equal(1)
	assert_object(_commander_player().stream).is_same(_streams[E.QUEUED_UNIT])
	assert_bool(_voice.is_speaking()).is_true()
	_step(500)
	assert_int(_voice.lines_played).is_equal(1)  # One at a time, and the research line is stale.
	_step(600)
	_step(400)
	assert_int(_voice.lines_played).is_equal(1)
	_queue_order(LOCAL, 0)
	_step()
	assert_object(_commander_player().stream).is_same(_streams[E.QUEUED_STRUCTURE])


func test_nothing_is_taken_in_the_quiet_start_of_a_new_match() -> void:
	_voice.snapshot = _snapshot(2)
	_voice._on_ticked(5)
	_now[0] += 1999
	_queue_order(LOCAL, 0)  # 1 ms inside the quiet start: dropped.
	_step()
	assert_int(_voice.lines_played).is_equal(0)
	_now[0] += 1
	_queue_order(LOCAL, 0)
	_step()
	assert_int(_voice.lines_played).is_equal(1)


func test_a_line_ducks_music_and_effects() -> void:
	_voice._on_low_power()
	_step()
	assert_float(float(_service.get(&"music_duck_db"))).is_equal(8.0)
	assert_float(float(_service.get(&"sfx_duck_db"))).is_equal(6.0)


func test_offers_are_dropped_while_the_bus_cannot_play() -> void:
	_service.set(&"commander_enabled", false)
	_voice._on_low_power()
	_step()
	_service.set(&"commander_enabled", true)
	_step()
	assert_int(_voice.lines_played).is_equal(0)
	_service.call(&"add_mute_reason", &"ad")
	assert_bool(_voice.offer(E.LOW_POWER)).is_false()
	_service.call(&"clear_mute_reason", &"ad")
	assert_bool(_voice.offer(E.LOW_POWER)).is_true()


func test_no_unit_line_starts_under_a_commander_line() -> void:
	_voice._on_low_power()
	_step()
	await _move()
	assert_int(_units.lines_played).is_equal(0)
	_step(1100)  # The commander line ended.
	await _move()
	assert_int(_units.lines_played).is_equal(1)


func test_only_a_cutting_event_cuts_a_unit_line() -> void:
	await _move()
	assert_bool(_units.is_speaking()).is_true()
	_voice._on_low_power()  # Priority 4, does not cut.
	_step()
	assert_int(_voice.lines_played).is_equal(0)
	assert_bool(_units.is_speaking()).is_true()
	var cues: AttackCues = auto_free(AttackCues.new())
	_voice.attack_cues = cues
	cues.active = true
	cues.on_building = true
	_voice._on_attack_cue()  # The base: cuts in.
	_step()
	assert_int(_voice.lines_played).is_equal(1)
	assert_object(_commander_player().stream).is_same(_streams[E.BASE_ATTACKED])
	assert_bool(_units.is_speaking()).is_false()
	_finish()  # Low power still waits, inside its stale time, after the gap.
	assert_object(_commander_player().stream).is_same(_streams[E.LOW_POWER])


func test_the_cards_cues_and_strike_button_offer_their_events() -> void:
	_voice._on_refused(0, ItemTile.State.LOCKED)
	_step()
	assert_int(_voice.lines_played).is_equal(0)
	_voice._on_refused(0, ItemTile.State.UNAFFORDABLE)
	_step()
	assert_object(_commander_player().stream).is_same(_streams[E.CANT_AFFORD])
	var cues: AttackCues = auto_free(AttackCues.new())
	_voice.attack_cues = cues
	cues.active = true
	cues.on_building = false
	_voice._on_attack_cue()
	_finish()
	assert_object(_commander_player().stream).is_same(_streams[E.UNITS_ATTACKED])
	var aim: StrikeAim = auto_free(StrikeAim.new())
	_voice.strike_aim = aim
	aim.sweep_bound = true
	aim.building_id = 7
	_voice._on_strike_changed()
	_finish()
	assert_int(_voice.lines_played).is_equal(2)  # The sweep says nothing.
	aim.building_id = 0
	_voice._on_strike_changed()
	aim.sweep_bound = false
	aim.building_id = 9
	_voice._on_strike_changed()
	_voice._on_strike_changed()  # Still 9: no second offer.
	_step()
	assert_object(_commander_player().stream).is_same(_streams[E.STRIKE_READY])
	assert_int(_voice.lines_played).is_equal(3)


## The watch's counts become offers per tick (row CV4): an upgrade bit that turns on between two
## ticks of the match is research done; the same tick read again offers nothing.
func test_the_watch_offers_what_a_tick_holds() -> void:
	var snap: MatchSnapshot = _snapshot()
	snap.upgrades = PackedInt32Array([0, 0, 0])
	snap.tick = 10
	_voice.snapshot = snap
	_voice._on_ticked(10)
	_step()
	assert_int(_voice.lines_played).is_equal(0)
	snap.upgrades = PackedInt32Array([0, 1, 0])
	snap.tick = 11
	_voice._on_ticked(11)
	_voice._on_ticked(11)
	_step()
	assert_int(_voice.lines_played).is_equal(1)
	assert_object(_commander_player().stream).is_same(_streams[E.RESEARCH_DONE])


func test_a_side_without_lines_plays_nothing() -> void:
	_units.free()
	_voice.free()
	_make(false)
	_voice._on_low_power()
	_queue_order(LOCAL, 0)
	_step()
	assert_int(_voice.lines_played).is_equal(0)
	assert_bool(_voice.is_speaking()).is_false()
