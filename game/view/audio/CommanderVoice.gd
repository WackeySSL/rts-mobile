class_name CommanderVoice
extends Node
## The commander of the local player's side (ADR 0057 Amendment 1, plan 2026-11-30-commander-voice
## sections 2 and 3): short spoken reports of the player's own match, one at a time, through
## `AudioService.commander_lines` on the Commander bus. It sits beside `UnitVoices`, never writes
## the sim or a Command, and `game/sim` never knows it exists.
##
## Its offers (numbers in `res://data/audio_commander_settings.tres`):
## - E1 production ordered: `CommandQueue.submitted`, a local QUEUE, by the type's tab;
## - E2-E4, E8, E9 from the snapshot, per tick, through `CommanderWatch` (plan row CV4);
## - E5 can't afford: `BuildSidebar.refused` on an UNAFFORDABLE card;
## - E6 low power: `EconomyPill.low_power_started`;
## - E7 under attack: `AttackCues.cue_changed` while a cue is up, base or units by `on_building`;
## - E10 strike ready: `StrikeAim.changed` when its `building_id` turns from 0, never for the sweep.
## `CommanderQueue` decides what plays: nothing for another player, a restore (`submit_logged`
## emits no `submitted`; a new `match_serial` is a baseline) or the quiet start; while the Commander
## bus cannot play (an ad, the background, a restore, step 0, the switch off) offers are dropped.
## A line plays only while no unit line does, unless its event cuts in; `line_started` tells
## `UnitVoices`, which then stops its own line and starts none until this one ends. While the side
## has no lines (`CommanderLineSet.is_empty`) nothing plays and the old chirps stay (`UiSounds`).
## Times come from `clock` (ms).

## A commander line started, of `priority` (1-5).
signal line_started(priority: int)

const SETTINGS_PATH: String = "res://data/audio_commander_settings.tres"

@export var runner: MatchRunner
@export var unit_voices: UnitVoices
@export var sidebar: BuildSidebar
@export var economy_pill: EconomyPill
@export var attack_cues: AttackCues
@export var strike_aim: StrikeAim

## Only this player's events speak. The match setup sets it from the scenario (`main_view`).
var local_player: int = -1
var settings: CommanderVoiceSettings
## The sound service and the command queue; null means the autoload of that name. Untyped Node
## because the autoloads declare no class_name. Tests set them before the node enters the tree.
var audio: Node
var queue: Node
## The snapshot read per tick; null means `runner.snapshot`. Tests set their own.
var snapshot: MatchSnapshot
## Milliseconds since some start; tests replace it.
var clock: Callable = Time.get_ticks_msec
## Lines that started, for the tests.
var lines_played: int = 0

var _queue: CommanderQueue
var _slots: Dictionary[StringName, int] = {}
var _serial: int = -1
var _side: StringName = &""
var _lines: CommanderLineSet
var _priority: int = CommanderQueue.NONE  ## Of the line that plays now (while `_now() < _end`).
var _end: int = 0
var _unit_was_speaking: bool = false
var _strike_building: int = 0


func _enter_tree() -> void:
	if settings == null:
		settings = load(SETTINGS_PATH) as CommanderVoiceSettings
		if settings == null:
			push_error("CommanderVoice: cannot load %s; the commander stays silent" % SETTINGS_PATH)
			return
	if _queue == null:
		_queue = CommanderQueue.make(settings)
		for id: StringName in CommanderEventDef.IDS:
			_slots[id] = _queue.index_of(id)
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
	if runner != null:
		_link_one(runner.ticked, _on_ticked, on)
	if sidebar != null:
		_link_one(sidebar.refused, _on_refused, on)
	if economy_pill != null:
		_link_one(economy_pill.low_power_started, _on_low_power, on)
	if attack_cues != null:
		_link_one(attack_cues.cue_changed, _on_attack_cue, on)
	if strike_aim != null:
		_link_one(strike_aim.changed, _on_strike_changed, on)


func _link_one(source: Signal, target: Callable, on: bool) -> void:
	if on and not source.is_connected(target):
		source.connect(target)
	elif not on and source.is_connected(target):
		source.disconnect(target)


## Whether a commander line plays now.
func is_speaking() -> bool:
	return _priority != CommanderQueue.NONE and _now() < _end


## Offers `count` of event `id` now; dropped while the Commander bus cannot play.
func offer(id: StringName, count: int = 1) -> bool:
	if _queue == null or not _can_play():
		return false
	return _queue.offer(_slots.get(id, CommanderQueue.NONE), _now(), count)


## A tick: a new match (a new `match_serial`) starts the quiet and forgets the last one; the
## watch's counts become offers (plan row CV4).
func _on_ticked(_tick: int) -> void:
	var snap: MatchSnapshot = _snapshot()
	if snap == null or _queue == null:
		return
	if snap.match_serial != _serial:
		_serial = snap.match_serial
		_queue.begin(_now())
		_side = &""
		_strike_building = strike_aim.building_id if strike_aim != null else 0
	_read_side(snap)


## E1: the local player ordered production; the tab of the type names the event.
func _on_submitted(command: Command) -> void:
	if command.type != Command.Type.QUEUE or command.player_id != local_player or local_player < 0:
		return
	var snap: MatchSnapshot = _snapshot()
	if snap == null or command.payload.is_empty():
		return
	var type: int = command.payload[0]
	if type < 0 or type >= snap.type_tab.size():
		return
	match snap.type_tab[type]:
		World.Tab.STRUCTURES:
			offer(CommanderEventDef.QUEUED_STRUCTURE)
		World.Tab.RESEARCH:
			offer(CommanderEventDef.QUEUED_RESEARCH)
		_:
			offer(CommanderEventDef.QUEUED_UNIT)


## E5: a tap on a card the player cannot pay for.
func _on_refused(_type: int, state: int) -> void:
	if state == ItemTile.State.UNAFFORDABLE:
		offer(CommanderEventDef.CANT_AFFORD)


## E6.
func _on_low_power() -> void:
	offer(CommanderEventDef.LOW_POWER)


## E7: a cue was raised (not dismissed or run out).
func _on_attack_cue() -> void:
	if attack_cues == null or not attack_cues.active:
		return
	offer(
		(
			CommanderEventDef.BASE_ATTACKED
			if attack_cues.on_building
			else CommanderEventDef.UNITS_ATTACKED
		)
	)


## E10: the strike button got a building to fire from; never the standing sweep.
func _on_strike_changed() -> void:
	var now_building: int = strike_aim.building_id
	var was: int = _strike_building
	_strike_building = now_building
	if was == 0 and now_building != 0 and not strike_aim.sweep_bound:
		offer(CommanderEventDef.STRIKE_READY)


## The end of a line (ours or a unit's) starts the gap; then the queue names the next line, which
## may cut a unit line only when its event cuts in.
func _process(_delta: float) -> void:
	if _queue == null:
		return
	var now: int = _now()
	if _priority != CommanderQueue.NONE and now >= _end:
		_priority = CommanderQueue.NONE
		_queue.line_ended(now)
	var unit_speaking: bool = unit_voices != null and unit_voices.is_speaking()
	if _unit_was_speaking and not unit_speaking:
		_queue.line_ended(now)
	_unit_was_speaking = unit_speaking
	if not _can_play():
		_queue.clear()
		return
	var playing: int = _priority
	if playing == CommanderQueue.NONE and unit_speaking:
		playing = CommanderQueue.UNIT_LINE
	var slot: int = _queue.pick(now, playing)
	if slot != CommanderQueue.NONE:
		_play(slot, now)


func _play(slot: int, now: int) -> void:
	var player: LinePlayer = audio.get(&"commander_lines") as LinePlayer if audio != null else null
	var stream: AudioStream = _queue.next_line(_lines, slot, _queue.picked_count())
	if player == null or stream == null:
		return  # No lines for it yet: the old chirps still speak for the side.
	if not player.play_line(
		stream,
		_lines.volume_db,
		1.0,
		settings.sfx_duck_db,
		settings.duck_release_ms,
		settings.music_duck_db
	):
		return
	_priority = _queue.priority_of(slot)
	_end = now + roundi(stream.get_length() * 1000.0)
	lines_played += 1
	line_started.emit(_priority)


## The side of the local player's own rows (BuildButton's rule), and its lines.
func _read_side(snap: MatchSnapshot) -> void:
	if _side != &"":
		return
	for row: int in snap.unit_id.size():
		if snap.owner[row] != local_player:
			continue
		var index: int = snap.type_faction[snap.type_index[row]]
		if index >= 0 and index < snap.faction_ids.size():
			_side = snap.faction_ids[index]
			break
	if _side == &"":
		return
	_lines = settings.set_of(_side)


func _can_play() -> bool:
	return audio != null and bool(audio.call(&"can_play", &"Commander"))


func _snapshot() -> MatchSnapshot:
	if snapshot != null:
		return snapshot
	return null if runner == null else runner.snapshot


func _now() -> int:
	return int(clock.call())
