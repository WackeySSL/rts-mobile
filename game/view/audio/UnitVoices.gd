class_name UnitVoices
extends Node
## The unit voice lines of ADR 0057 section 9: own units answer the local player with a short spoken
## line when the selection changes to them (a select line) and when they get a move, attack-move,
## attack or harvest order (an order line, or an attack line). It sits beside `UiSounds`, listens to
## `CommandQueue.submitted` and to `PlayerController.selection_changed`, plays through
## `AudioService.lines` (a `LinePlayer`) on the Voice bus and never writes the sim or a Command.
## Presentation only: `game/sim` never knows it exists.
##
## The rules (numbers in `res://data/audio_voice_settings.tres`, `UnitVoiceSettings`):
## - Only the local player's own units speak: an order of another player, a selection of a
##   building or of nothing, and a restore (`submit_logged` emits no `submitted`) stay silent.
## - The side that speaks is the lead unit's: the most numerous type of the units (the lowest type
##   index on a tie), its faction through the snapshot's `type_faction`, its set through the
##   settings' faction map.
## - A select line plays when the selection changes to own units, not when it is let go, and not
##   when it only lost units that left the map (died or boarded); no select line inside the select
##   cooldown (a re-tap of the same set included).
## - One order line per frame, whatever the number of Commands or units (an attack plus a medic's
##   attack-move in one tap is one line); none inside the order cooldown.
## - One line at a time: a new line is dropped while one plays, never cut in, except that an order
##   line replaces a select line that began less than `order_replaces_select_ms` ago. An alert,
##   low-power or ready chirp (`UiSounds.alert_played`) wins: it stops the line, and no line starts
##   while it plays. A line lowers the Sfx bus by `duck_db` and lets it back over
##   `duck_release_ms`.
## - The commander (ADR 0057 Amendment 1, `commander`) wins too: no unit line starts while a
##   commander line plays, and a commander line that starts (it only cuts in at the top priorities,
##   `CommanderQueue`) stops the unit line.
## - Each list plays its lines in turn (a fixed rotation, no random generator, ADR 0057 section 9),
##   so a line never plays twice in a row while a list has two or more.
## - Annoyed taps (UV1): the same own unit tapped again and again (`PlayerController.unit_tapped`),
##   each tap within `annoyed_window_ms` of the one before, answers from the
##   `annoyed_after_taps`-th tap on with the side's next annoyed line (its any list and the unit's
##   class list, vehicle or infantry, in one turn) instead of nothing; a longer pause, another unit,
##   a tap elsewhere or a new selection starts the count again. It skips the select cooldown and
##   keeps every other rule (one line at a time, an alert, the commander).
## - While the faction's set has no lines nothing plays, and `UiSounds` keeps the order chirp
##   (`speaks` tells it); selection stays silent as before.
##
## Times come from `clock` (ms), so a line counts as playing for its stream's length whatever the
## audio driver does. All connections live while the node is in the tree.

enum Kind { NONE, SELECT, ORDER }

const SETTINGS_PATH: String = "res://data/audio_voice_settings.tres"

@export var controller: PlayerController
@export var runner: MatchRunner
## Its alerts stop a line and keep one from starting.
@export var ui_sounds: UiSounds

## The commander's lines (`CommanderVoice`): none of ours over one, and one that starts stops
## ours. Untyped (`is_speaking()` and `line_started`), so tests may give a stand-in; null: none.
var commander: Node:
	set(value):
		if is_inside_tree() and commander != null:
			_link(false)
		commander = value
		if is_inside_tree():
			_link(true)

## Only this player's units speak. The match setup sets it from the scenario (`main_view`).
var local_player: int = -1
var settings: UnitVoiceSettings
## The sound service and the command queue; null means the autoload of that name. Untyped Node
## because the autoloads declare no class_name. Tests set them before the node enters the tree.
var audio: Node
var queue: Node
## The snapshot the units are read from; null means `runner.snapshot`. Tests set their own.
var snapshot: MatchSnapshot
## Milliseconds since some start; tests replace it.
var clock: Callable = Time.get_ticks_msec
## Lines that started, for the tests.
var lines_played: int = 0

var _kind: Kind = Kind.NONE  ## What plays now (while `_now() < _line_end`).
var _line_start: int = 0
var _line_end: int = 0
var _alert_end: int = 0
var _last_select: int = -1000000
var _last_order: int = -1000000
var _order_frame: int = -1  ## The process frame of the last local order a line answered.
var _prev: PackedInt32Array = PackedInt32Array()  ## The selection before the last change.
var _turn: Dictionary[Array, int] = {}  ## Per stream list (by identity), the next index.
var _counts: Dictionary[int, int] = {}  ## `_lead_faction`'s scratch: type -> units.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()  ## The pitch jitter only.
var _tap_id: int = -1  ## The unit the annoyed count is for, -1 for none.
var _taps: int = 0
var _tap_last: int = -1000000
## Per set and class (`[set, class]`), the any list and the class list as one turn, made once.
var _annoyed: Dictionary[Array, Array] = {}


func _enter_tree() -> void:
	if settings == null:
		settings = load(SETTINGS_PATH) as UnitVoiceSettings
		if settings == null:
			push_error("UnitVoices: cannot load %s; units stay silent" % SETTINGS_PATH)
	if audio == null:
		audio = get_node_or_null(^"/root/AudioService")
	if queue == null:
		queue = get_node_or_null(^"/root/CommandQueue")
	_link(true)


## The scene's node exports may be set after `_enter_tree`; linking again is a no-op.
func _ready() -> void:
	_link(true)


func _exit_tree() -> void:
	_link(false)


func _link(on: bool) -> void:
	if queue != null:
		_link_one(Signal(queue, &"submitted"), _on_submitted, on)
	if controller != null:
		_link_one(controller.selection_changed, _on_selection_changed, on)
		_link_one(controller.unit_tapped, _on_unit_tapped, on)
	if ui_sounds != null:
		_link_one(ui_sounds.alert_played, _on_alert, on)
	if commander != null and commander.has_signal(&"line_started"):
		_link_one(Signal(commander, &"line_started"), _on_commander_line, on)


func _link_one(source: Signal, target: Callable, on: bool) -> void:
	if on and not source.is_connected(target):
		source.connect(target)
	elif not on and source.is_connected(target):
		source.disconnect(target)


## Whether `command`'s order is answered by a line rather than the chirp: it is the local player's,
## of a speaking type, and its lead unit's set has lines for it (whether or not a cooldown lets one
## play now).
func speaks(command: Command) -> bool:
	if settings == null or command.player_id != local_player or local_player < 0:
		return false
	if not settings.order_commands.has(command.type):
		return false
	var lines: VoiceSetDef = settings.set_of(_lead_faction(command.unit_ids))
	return lines != null and lines.has_order_lines(_is_attack(command.type))


## Whether a line plays now.
func is_speaking() -> bool:
	return _kind != Kind.NONE and _now() < _line_end


func _on_submitted(command: Command) -> void:
	if not speaks(command):
		return
	var frame: int = Engine.get_process_frames()
	if frame == _order_frame:
		return  # One line per tap, however many Commands it sent.
	_order_frame = frame
	var now: int = _now()
	if now - _last_order < settings.order_cooldown_ms:
		return
	if not _may_start(Kind.ORDER, now):
		return
	var lines: VoiceSetDef = settings.set_of(_lead_faction(command.unit_ids))
	if _start(lines, lines.order_lines(_is_attack(command.type)), Kind.ORDER, now):
		_last_order = now


func _on_selection_changed(ids: PackedInt32Array) -> void:
	if ids.size() != 1 or ids[0] != _tap_id:
		_taps = 0  # A new choice: the annoyed count starts again.
	var prev: PackedInt32Array = _prev
	_prev = ids.duplicate()
	if settings == null or local_player < 0 or ids.is_empty():
		return  # Let go: silent.
	if _shrunk(prev, ids):
		return  # Units died or boarded: not the player's choice.
	var now: int = _now()
	if now - _last_select < settings.select_cooldown_ms:
		return
	var lines: VoiceSetDef = settings.set_of(_lead_faction(ids))
	if lines == null or lines.select_streams.is_empty() or not _may_start(Kind.SELECT, now):
		return
	if _start(lines, lines.select_streams, Kind.SELECT, now):
		_last_select = now


## A single tap: on own unit `id` (-1 for anything else). The `annoyed_after_taps`-th tap on the
## same unit in a row, each within the window, and every one after, plays an annoyed line.
func _on_unit_tapped(id: int) -> void:
	var now: int = _now()
	if settings == null or id < 0:
		_tap_id = -1
		_taps = 0
		return
	if id != _tap_id or now - _tap_last > settings.annoyed_window_ms:
		_tap_id = id
		_taps = 0
	_taps += 1
	_tap_last = now
	if _taps < settings.annoyed_after_taps or not _may_start(Kind.SELECT, now):
		return
	var snap: MatchSnapshot = _snapshot()
	var row: int = -1 if snap == null else snap.index_of(id)
	if row < 0 or snap.owner[row] != local_player:
		return
	var type: int = snap.type_index[row]
	if snap.type_foot_w[type] > 0:
		return  # A building has no voice.
	var lines: VoiceSetDef = settings.set_of(_lead_faction(PackedInt32Array([id])))
	var streams: Array[AudioStream] = _annoyed_lines(lines, _class_of(snap, type))
	if not streams.is_empty() and _start(lines, streams, Kind.SELECT, now):
		_last_select = now


## The unit class of `type` for the annoyed lists: 1 a vehicle (wheeled or tracked), 2 infantry
## (foot), 0 any other (aircraft).
func _class_of(snap: MatchSnapshot, type: int) -> int:
	var move: int = (
		snap.type_move_class[type] if type < snap.type_move_class.size() else World.MoveClass.AIR
	)
	if move == World.MoveClass.FOOT:
		return 2
	return 1 if move == World.MoveClass.WHEELED or move == World.MoveClass.TRACKED else 0


## The any list and `unit_class`'s list of `lines` as one turn (made once per set and class).
func _annoyed_lines(lines: VoiceSetDef, unit_class: int) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	if lines == null:
		return out
	var key: Array = [lines, unit_class]
	if _annoyed.has(key):
		var made: Array[AudioStream] = _annoyed[key]
		return made
	out.append_array(lines.annoyed_streams)
	if unit_class == 1:
		out.append_array(lines.annoyed_vehicle_streams)
	elif unit_class == 2:
		out.append_array(lines.annoyed_infantry_streams)
	_annoyed[key] = out
	return out


func _on_alert(seconds: float) -> void:
	var now: int = _now()
	_alert_end = maxi(_alert_end, now + roundi(seconds * 1000.0))
	if is_speaking():
		_kind = Kind.NONE
		var player: LinePlayer = _player()
		if player != null:
			player.stop_line()


## A commander line started (it cut in, or ours had ended): ours stops.
func _on_commander_line(_priority: int) -> void:
	if is_speaking():
		_kind = Kind.NONE
		var player: LinePlayer = _player()
		if player != null:
			player.stop_line()


## No line over an alert or a commander line; none over another line, except an order over a fresh
## select line.
func _may_start(kind: Kind, now: int) -> bool:
	if now < _alert_end:
		return false
	if commander != null and bool(commander.call(&"is_speaking")):
		return false
	if not is_speaking():
		return true
	return (
		kind == Kind.ORDER
		and _kind == Kind.SELECT
		and now - _line_start < settings.order_replaces_select_ms
	)


func _start(lines: VoiceSetDef, streams: Array[AudioStream], kind: Kind, now: int) -> bool:
	var player: LinePlayer = _player()
	if streams.is_empty() or player == null:
		return false
	var at: int = _turn.get(streams, 0) % streams.size()
	var stream: AudioStream = streams[at]
	var pitch: float = 1.0
	if lines.pitch_jitter > 0.0:
		pitch += _rng.randf_range(-lines.pitch_jitter, lines.pitch_jitter)
	var started: bool = player.play_line(
		stream, lines.volume_db, pitch, settings.duck_db, settings.duck_release_ms
	)
	if not started:
		return false  # Muted or Voices at 0: the turn stays, so the next line is this one.
	_turn[streams] = at + 1
	var length_ms: int = roundi(stream.get_length() * 1000.0 / pitch)
	_kind = kind
	_line_start = now
	_line_end = now + length_ms
	lines_played += 1
	return true


## Whether `ids` is `prev` less units that left the map (died, or boarded a carrier, which takes
## the row off too): the ids are sorted, as the selection keeps them. A tap on one unit of the group
## is a new choice (the others are still on the map) and speaks.
func _shrunk(prev: PackedInt32Array, ids: PackedInt32Array) -> bool:
	if ids.size() >= prev.size():
		return false
	var snap: MatchSnapshot = _snapshot()
	var kept: int = 0
	for id: int in prev:
		var at: int = ids.bsearch(id)
		if at < ids.size() and ids[at] == id:
			kept += 1
		elif snap != null and snap.index_of(id) >= 0:
			return false  # Let go while still on the map: the player chose.
	return kept == ids.size()


## The faction id of the most numerous own unit type among `ids` (the lowest type on a tie), or
## &"" when none of them is an own unit on the map.
func _lead_faction(ids: PackedInt32Array) -> StringName:
	var snap: MatchSnapshot = _snapshot()
	if snap == null:
		return &""
	_counts.clear()
	for id: int in ids:
		var row: int = snap.index_of(id)
		if row < 0 or snap.owner[row] != local_player:
			continue
		var type: int = snap.type_index[row]
		if WorldSort.is_building(snap, type):
			continue
		_counts[type] = _counts.get(type, 0) + 1
	var lead: int = -1
	for type: int in _counts:
		if (
			lead < 0
			or _counts[type] > _counts[lead]
			or (_counts[type] == _counts[lead] and type < lead)
		):
			lead = type
	if lead < 0 or lead >= snap.type_faction.size():
		return &""
	var faction: int = snap.type_faction[lead]
	if faction < 0 or faction >= snap.faction_ids.size():
		return &""
	return snap.faction_ids[faction]


func _snapshot() -> MatchSnapshot:
	if snapshot != null:
		return snapshot
	return null if runner == null else runner.snapshot


func _is_attack(type: int) -> bool:
	return settings.attack_commands.has(type)


func _player() -> LinePlayer:
	return null if audio == null else audio.get(&"lines") as LinePlayer


func _now() -> int:
	return int(clock.call())
