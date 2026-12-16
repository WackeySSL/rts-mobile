# AudioService autoload (ADR 0041). Owns the buses' volume steps, the mute reasons, the voice
# pool, `lines`, the player of the unit voice lines on Voice (ADR 0057 section 9), and
# `commander_lines`, the player of the commander event lines on Commander (ADR 0057 Amendment 1).
# Presentation only: nothing in game/sim knows it exists. No class_name (an autoload script
# declares none, tests/project/test_autoloads.gd).
extends Node

## A mute reason was added or the last one cleared; MusicDeck (P501b) pauses its stream on it.
signal mute_changed(muted: bool)

const SETTINGS_PATH: String = "res://data/audio_settings.tres"
const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"Sfx"
const BUS_UI: StringName = &"Ui"
const BUS_VOICE: StringName = &"Voice"
const BUS_COMMANDER: StringName = &"Commander"
## The mute reasons of ADR 0041 section 5. Any other id works too; each is a set member.
const REASON_BACKGROUND: StringName = &"background"
const REASON_AD: StringName = &"ad"
const REASON_RESTORING: StringName = &"restoring"

var settings: AudioSettings
## The root child whose `ad_opened` and `ad_closed` signals mute the sound (Phase 6's autoload).
## Set it before the service enters the tree; tests use another name, so a real AdService is
## left alone.
var ad_service_name: StringName = &"AdService"
## The unit voice lines' player (`UnitVoices` plays through it), made at `_ready`.
var lines: LinePlayer
## The commander event lines' player (`CommanderVoice` plays through it), made at `_ready`.
var commander_lines: LinePlayer
## How far a playing line holds Sfx under its step (`LinePlayer` sets and releases it).
var sfx_duck_db: float = 0.0:
	set(value):
		sfx_duck_db = value
		_apply_volume(BUS_SFX)
## The player's "Commander voice" switch (ADR 0057 Amendment 1): off mutes the Commander bus,
## stops its line and keeps its step (the Commander slider is `set_step(BUS_COMMANDER, step)`).
var commander_enabled: bool = true:
	set(value):
		commander_enabled = value
		if not value and commander_lines != null:
			commander_lines.stop_line()
		if _steps.has(BUS_COMMANDER):
			set_step(BUS_COMMANDER, get_step(BUS_COMMANDER))
## How far a playing commander line holds Music under its step (`LinePlayer` sets and releases it;
## a bus offset, so MusicDeck's own fades and ducks are untouched).
var music_duck_db: float = 0.0:
	set(value):
		music_duck_db = value
		_apply_volume(BUS_MUSIC)

## The in-match music (plan row M4): the playlist's OFF tracks (`set_off`), the shuffle and the
## picker's PLAY. Made at `_ready`; `main_view` starts it with the first tick.
var match_music: MatchMusic

var _pool: VoicePool
var _music: MusicDeck
var _steps: Dictionary[StringName, int] = {}
var _reasons: Dictionary[StringName, bool] = {}
var _fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings == null:
		settings = load(SETTINGS_PATH) as AudioSettings
	_pool = VoicePool.new()
	_pool.name = "VoicePool"
	add_child(_pool)
	_pool.setup(settings)
	_music = MusicDeck.new()
	_music.name = "MusicDeck"
	add_child(_music)
	_music.setup(settings, self)
	match_music = MatchMusic.new()
	match_music.name = "MatchMusic"
	add_child(match_music)
	match_music.setup(_music, settings.match_catalog)
	lines = LinePlayer.new()
	lines.name = "LinePlayer"
	lines.service = self
	add_child(lines)
	commander_lines = LinePlayer.new()
	commander_lines.name = "CommanderLinePlayer"
	commander_lines.bus = BUS_COMMANDER
	commander_lines.service = self
	add_child(commander_lines)
	set_step(BUS_MUSIC, settings.default_music_step)
	set_step(BUS_SFX, settings.default_sfx_step)
	set_step(BUS_UI, settings.default_ui_step)
	set_step(BUS_VOICE, settings.default_voice_step)
	set_step(BUS_COMMANDER, settings.default_commander_step)
	# AdService is Phase 6's autoload; hook it now if it is already in the tree, else when it
	# appears, so the autoload order does not matter.
	var ads: Node = get_tree().root.get_node_or_null(NodePath(ad_service_name))
	if ads != null:
		connect_ad_service(ads)
	else:
		get_tree().node_added.connect(_on_node_added)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			add_mute_reason(REASON_BACKGROUND)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			clear_mute_reason(REASON_BACKGROUND)


## Sets the volume step of Music, Sfx, Ui, Voice or Commander (clamped to 0..steps); step 0 mutes
## that bus (Commander is also muted while its switch is off).
func set_step(bus: StringName, step: int) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0 or bus == BUS_MASTER:
		return
	var clamped: int = clampi(step, 0, settings.steps)
	_steps[bus] = clamped
	if clamped == 0:
		_pool.stop_voices(bus)
		if bus == BUS_VOICE and lines != null:
			lines.stop_line()
		if bus == BUS_COMMANDER and commander_lines != null:
			commander_lines.stop_line()
	AudioServer.set_bus_mute(
		index, clamped == 0 or (bus == BUS_COMMANDER and not commander_enabled)
	)
	_apply_volume(bus)


func get_step(bus: StringName) -> int:
	return _steps.get(bus, 0)


## The player's Sound setting: effects and interface together.
func set_sound_step(step: int) -> void:
	set_step(BUS_SFX, step)
	set_step(BUS_UI, step)


## The player's Voices setting: the unit voice lines (ADR 0057 section 9).
func set_voice_step(step: int) -> void:
	set_step(BUS_VOICE, step)


## The bus volume for its step, Sfx and Music minus their line ducks.
func _apply_volume(bus: StringName) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	var step: int = _steps.get(bus, 0)
	if index < 0 or step <= 0:
		return
	var duck: float = 0.0
	if bus == BUS_SFX:
		duck = sfx_duck_db
	elif bus == BUS_MUSIC:
		duck = music_duck_db
	AudioServer.set_bus_volume_db(index, linear_to_db(float(step) / settings.steps) - duck)


## Adds a reason to mute everything. Idempotent; the Master bus fades out unless the reason is
## `background`, where the engine may not run frames to finish a fade.
func add_mute_reason(reason: StringName) -> void:
	_set_reason(reason, true)


## Clears one reason; the sound returns when the last one is gone, whatever the order.
func clear_mute_reason(reason: StringName) -> void:
	_set_reason(reason, false)


func has_mute_reason(reason: StringName) -> bool:
	return _reasons.has(reason)


func is_muted() -> bool:
	return not _reasons.is_empty()


## Whether a sound on `bus` would be heard now: no mute reason and the bus step above 0 (and, for
## Commander, its switch on).
func can_play(bus: StringName) -> bool:
	if bus == BUS_COMMANDER and not commander_enabled:
		return false
	return _reasons.is_empty() and get_step(bus) > 0


## A battle sound at `position`, on Sfx. Returns whether a voice started.
func play_world(
	stream: AudioStream,
	position: Vector2,
	cue: StringName,
	priority: int = 0,
	max_voices: int = 0,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> bool:
	if not can_play(BUS_SFX):
		return false
	return _pool.play_world(stream, position, cue, priority, max_voices, volume_db, pitch_scale)


## An interface sound, on Ui. Returns whether a voice started.
func play_ui(
	stream: AudioStream,
	cue: StringName,
	priority: int = 0,
	max_voices: int = 0,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> bool:
	if not can_play(BUS_UI):
		return false
	return _pool.play_ui(stream, cue, priority, max_voices, volume_db, pitch_scale)


## Music (ADR 0041 section 5): crossfades to track `id` (`menu`, `battle`), or plays a sting
## (`victory`, `defeat`) over the fading loop. The same track again is a no-op. Returns whether
## the request was taken.
func play_music(id: StringName) -> bool:
	match_music.halt()
	return _music.play(id)


## Lowers the music for `duck_ms` (a strike landed).
func duck_music() -> void:
	_music.duck()


func stop_music() -> void:
	match_music.halt()
	_music.stop()


func get_music_for_tests() -> MusicDeck:
	return _music


## Lifts the per-tick limit when the tick loop stops, and starts the world voices that wait.
func end_ticking() -> void:
	_pool.end_ticking()


## Test-only: the voice pool, to count voices and call it directly.
func get_pool_for_tests() -> VoicePool:
	return _pool


## Starts a new sim tick's budget of world voices (`voices_per_tick`).
func begin_tick() -> void:
	_pool.begin_tick()


## Mutes while `ads` reports an ad open (`ad_opened(placement)`, `ad_closed(placement)`).
## Idempotent.
func connect_ad_service(ads: Node) -> void:
	if ads.has_signal(&"ad_opened") and not ads.is_connected(&"ad_opened", _on_ad_opened):
		ads.connect(&"ad_opened", _on_ad_opened)
	if ads.has_signal(&"ad_closed") and not ads.is_connected(&"ad_closed", _on_ad_closed):
		ads.connect(&"ad_closed", _on_ad_closed)


func disconnect_ad_service(ads: Node) -> void:
	if ads.has_signal(&"ad_opened") and ads.is_connected(&"ad_opened", _on_ad_opened):
		ads.disconnect(&"ad_opened", _on_ad_opened)
	if ads.has_signal(&"ad_closed") and ads.is_connected(&"ad_closed", _on_ad_closed):
		ads.disconnect(&"ad_closed", _on_ad_closed)
	clear_mute_reason(REASON_AD)


func _on_node_added(node: Node) -> void:
	if node.name == ad_service_name and node.get_parent() == get_tree().root:
		get_tree().node_added.disconnect(_on_node_added)
		connect_ad_service(node)


## `ad_opened` and `ad_closed` carry the placement; the mute does not need it.
func _on_ad_opened(_placement: StringName = &"") -> void:
	add_mute_reason(REASON_AD)


func _on_ad_closed(_placement: StringName = &"") -> void:
	clear_mute_reason(REASON_AD)


func _set_reason(reason: StringName, on: bool) -> void:
	var was_muted: bool = is_muted()
	if on:
		_reasons[reason] = true
	else:
		_reasons.erase(reason)
	var muted: bool = is_muted()
	# Going to the background mutes at once, also in the middle of another reason's fade.
	var instant: bool = on and reason == REASON_BACKGROUND
	if muted == was_muted and not instant:
		return
	if muted and not was_muted:
		_pool.stop_all()
		lines.stop_line()
		commander_lines.stop_line()
	_fade_master(muted, not instant)
	if muted != was_muted:
		mute_changed.emit(muted)


func _set_master_db(db: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_MASTER), db)


func _fade_master(muted: bool, fade: bool) -> void:
	var index: int = AudioServer.get_bus_index(BUS_MASTER)
	if _fade != null:
		_fade.kill()
	var seconds: float = settings.fade_ms / 1000.0
	var to_db: float = settings.mute_floor_db if muted else 0.0
	if not fade or seconds <= 0.0 or not is_inside_tree():
		AudioServer.set_bus_mute(index, muted)
		AudioServer.set_bus_volume_db(index, to_db)
		return
	if not muted:
		AudioServer.set_bus_mute(index, false)
	_fade = create_tween()
	_fade.tween_method(_set_master_db, AudioServer.get_bus_volume_db(index), to_db, seconds)
	if muted:
		_fade.tween_callback(AudioServer.set_bus_mute.bind(index, true))
