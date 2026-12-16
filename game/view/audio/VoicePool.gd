class_name VoicePool
extends Node
## The fixed set of players for battle and interface sounds (ADR 0041 section 3). The players are
## made once in `setup`; no player is created or freed while playing, and a play allocates nothing.
## A cue has a `priority` and `max_voices`: a new sound takes a free voice, or steals the oldest
## voice of lower priority, or is dropped. At most `voices_per_tick` new world voices start between
## two `begin_tick` calls; once the budget is spent only a higher-priority sound may still start, by
## stealing a lower-priority voice started in the same tick, so the budget drops by priority and not
## by arrival. `end_ticking` lifts the limit (play outside a tick loop is never blocked; before the
## first `begin_tick` there is none). Which sounds may play
## at all (mute reasons, volume steps) is `AudioService`'s decision, not the pool's.
##
## At most `voices_started_per_frame` world players start in one frame for each tick begun in it
## or in the frame before (at least one tick's worth; row 211, Michael, 2026-12-16): a player's
## stop, writes and play cost the frame far more than the bookkeeping, and a frame that catches up
## on several ticks starts that many ticks' share. The
## slot of every world voice is still picked when it is asked for, by the rules above, so what
## plays, what is stolen and what is dropped are decided as before; only the player calls of a
## voice over the frame's count wait, oldest first, for `pump` in the next frames, and whatever
## still waits when the next tick begins starts in `begin_tick`, so no voice waits past its own
## tick at any frame rate. A voice that takes a sounding slot stops the old voice at once, as
## before, and waits in silence. A held slot is busy, so the caps count it; a later voice that
## steals it is cut (as a started one would be), and the new voice joins the back of the queue.
## Each held voice holds a slot, so the queue is never longer than `world_voices`. `end_ticking`
## (match end, leaving the match), a mute and step 0 clear what waits; none of it starts.


## Bookkeeping of one voice. `busy` is cleared by the player's `finished` signal or by a steal, so
## the caps do not depend on the audio driver.
class Slot:
	var busy: bool = false
	var cue: StringName = &""
	var priority: int = 0
	var seq: int = 0
	## Started since the last `begin_tick` (world voices only).
	var fresh: bool = false
	## What a world player was last given (P211): a write the player already has is left out. NAN and
	## a NAN point never equal a value, so the first play writes all.
	var stream: AudioStream = null
	var at: Vector2 = Vector2(NAN, NAN)
	var reach: float = NAN
	var volume: float = NAN
	var pitch: float = NAN
	## Waits for `pump` (row 211), with what its player is to be given. `was_busy`: the slot was
	## busy when it was taken, so its player must be stopped first (`must_stop`).
	var held: bool = false
	var was_busy: bool = false
	var held_stream: AudioStream = null
	var held_at: Vector2 = Vector2.ZERO
	var held_volume: float = 0.0
	var held_pitch: float = 1.0


## Scales the world voices' `max_distance` (the camera zoom check of ADR 0041 section 3).
var distance_scale: float = 1.0
## `() -> int`: the frame count the per-frame start limit runs on. Tests replace it.
var frame_clock: Callable = Engine.get_process_frames

var _settings: AudioSettings
var _world: Array[AudioStreamPlayer2D] = []
var _world_slots: Array[Slot] = []
var _ui: Array[AudioStreamPlayer] = []
var _ui_slots: Array[Slot] = []
var _seq: int = 0
var _tick_left: int = -1
var _frame: int = -1
var _frame_left: int = 0
## Ticks begun in this frame and in the one before it (the frame's count of starts).
var _frame_ticks: int = 0
var _last_ticks: int = 0
var _held: int = 0


## Makes every player. Call once, from the owner's `_ready`.
func setup(settings: AudioSettings) -> void:
	_settings = settings
	set_process(false)  # Only while world voices wait (`pump`).
	for _i: int in settings.world_voices:
		var world: AudioStreamPlayer2D = AudioStreamPlayer2D.new()
		world.bus = &"Sfx"
		world.attenuation = settings.attenuation
		var world_slot: Slot = Slot.new()
		world.finished.connect(_on_finished.bind(world_slot))
		add_child(world)
		_world.append(world)
		_world_slots.append(world_slot)
	for _i: int in settings.ui_voices:
		var ui: AudioStreamPlayer = AudioStreamPlayer.new()
		ui.bus = &"Ui"
		var ui_slot: Slot = Slot.new()
		ui.finished.connect(_on_finished.bind(ui_slot))
		add_child(ui)
		_ui.append(ui)
		_ui_slots.append(ui_slot)


## Starts a new tick's budget of world voices (BattleSounds calls it once every sim tick). A second
## tick in a frame adds its share of starts. Every voice that still waits starts now, past the
## frame's count: none waits longer than one tick.
func begin_tick() -> void:
	_tick_left = _settings.voices_per_tick
	for slot: Slot in _world_slots:
		slot.fresh = false
	_roll_frame()
	var before: int = _frame_cap()
	_frame_ticks += 1
	_frame_left += _frame_cap() - before
	while _held > 0:
		_start_held(_oldest_held())


## Lifts the per-tick limit; the owner calls it when its tick loop stops (match end, leaving the
## match). The world voices that wait are dropped and their slots freed: none of a finished match
## starts later. Their old voices were stopped when they were taken, so no late `finished` is due.
func end_ticking() -> void:
	_tick_left = -1
	for slot: Slot in _world_slots:
		if slot.held:
			slot.busy = false
	_drop_held()


## Starts the waiting world voices, oldest first, while the frame's count allows.
func pump() -> void:
	_roll_frame()
	_start_waiting()
	if _held == 0:
		set_process(false)


## World voices that wait for a later frame.
func held_world() -> int:
	return _held


## Off until a voice waits (`setup` has run by then).
func _ready() -> void:
	set_process(false)


func _process(_delta: float) -> void:
	pump()


## Plays `stream` at `position` (world px). `max_voices` 0 means only the pool limits the cue.
## Returns whether a voice got a slot: it starts now, or in a later frame (`pump`).
func play_world(
	stream: AudioStream,
	position: Vector2,
	cue: StringName,
	priority: int = 0,
	max_voices: int = 0,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> bool:
	if stream == null:
		return false
	var index: int = -1
	if _tick_left == 0:
		index = _pick_fresh_victim(cue, priority, max_voices)
	else:
		index = _pick(_world_slots, cue, priority, max_voices)
	if index < 0:
		return false
	if _tick_left > 0:
		_tick_left -= 1
	var slot: Slot = _world_slots[index]
	var was_busy: bool = slot.busy
	var was_held: bool = slot.held
	if was_held:
		# Stolen before it started: the new voice takes its place, its stop rule stays.
		was_busy = slot.was_busy
		slot.held = false
		slot.held_stream = null
		_held -= 1
	_roll_frame()
	if _held == 0 and _frame_left > 0:
		var stop: bool = must_stop(was_busy, _world[index].playing)
		_claim(slot, cue, priority)
		_start(index, stream, position, volume_db, pitch_scale, stop)
		return true
	if not was_held and must_stop(was_busy, _world[index].playing):
		_world[index].stop()  # The old voice ends now, as a steal ends it; the new one waits.
	_claim(slot, cue, priority)
	slot.held = true
	slot.was_busy = was_busy
	slot.held_stream = stream
	slot.held_at = position
	slot.held_volume = volume_db
	slot.held_pitch = pitch_scale
	_held += 1
	set_process(true)
	return true


## The player calls of a world voice whose slot is claimed: the writes it does not have yet, then
## play. One of the frame's starts.
func _start(
	index: int,
	stream: AudioStream,
	position: Vector2,
	volume_db: float,
	pitch_scale: float,
	stop: bool
) -> void:
	var player: AudioStreamPlayer2D = _world[index]
	var slot: Slot = _world_slots[index]
	var reach: float = _settings.max_distance * distance_scale
	if stop:
		player.stop()
	if slot.stream != stream:
		slot.stream = stream
		player.stream = stream
	if slot.at != position:
		slot.at = position
		player.global_position = position
	if slot.reach != reach:
		slot.reach = reach
		player.max_distance = reach
	if slot.volume != volume_db:
		slot.volume = volume_db
		player.volume_db = volume_db
	if slot.pitch != pitch_scale:
		slot.pitch = pitch_scale
		player.pitch_scale = pitch_scale
	player.play()
	_frame_left = maxi(_frame_left - 1, 0)


## Starts the waiting voices, oldest first, while the frame's count allows.
func _start_waiting() -> void:
	while _held > 0 and _frame_left > 0:
		_start_held(_oldest_held())


## Starts the waiting voice of slot `index`.
func _start_held(index: int) -> void:
	var slot: Slot = _world_slots[index]
	slot.held = false
	_held -= 1
	var stop: bool = must_stop(slot.was_busy, _world[index].playing)
	var stream: AudioStream = slot.held_stream
	slot.held_stream = null
	_start(index, stream, slot.held_at, slot.held_volume, slot.held_pitch, stop)


## The waiting slot asked for first (the lowest `seq`), or -1.
func _oldest_held() -> int:
	var oldest: int = -1
	for i: int in _world_slots.size():
		var slot: Slot = _world_slots[i]
		if slot.held and (oldest < 0 or slot.seq < _world_slots[oldest].seq):
			oldest = i
	return oldest


## A new frame gets its count of starts again; the ticks of the frame before carry over once.
func _roll_frame() -> void:
	var frame: int = int(frame_clock.call())
	if frame != _frame:
		_last_ticks = _frame_ticks if frame == _frame + 1 else 0
		_frame = frame
		_frame_ticks = 0
		_frame_left = _frame_cap()


## The starts of this frame: the limit for each tick begun in it or in the frame before, at least
## one tick's worth.
func _frame_cap() -> int:
	return maxi(_settings.voices_started_per_frame, 1) * maxi(1, maxi(_frame_ticks, _last_ticks))


## Forgets the waiting world voices (their slots are freed by the caller).
func _drop_held() -> void:
	for slot: Slot in _world_slots:
		slot.held = false
		slot.held_stream = null
	_held = 0
	set_process(false)


## Whether a world player must be stopped before its slot plays again. A busy slot always is:
## its sound may have ended in the audio thread (`playing` false) before `finished` reached the
## slot, and that late `finished` would free the slot under the new voice. Only a free slot,
## whose `finished` has run, can skip the stop.
static func must_stop(busy: bool, playing: bool) -> bool:
	return busy or playing


## Plays `stream` on the interface bus. Returns whether a voice started.
func play_ui(
	stream: AudioStream,
	cue: StringName,
	priority: int = 0,
	max_voices: int = 0,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> bool:
	if stream == null:
		return false
	var index: int = _pick(_ui_slots, cue, priority, max_voices)
	if index < 0:
		return false
	var player: AudioStreamPlayer = _ui[index]
	player.stop()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	_claim(_ui_slots[index], cue, priority)
	player.play()
	return true


func active_world() -> int:
	return _count_busy(_world_slots)


func active_ui() -> int:
	return _count_busy(_ui_slots)


func world_capacity() -> int:
	return _world.size()


func ui_capacity() -> int:
	return _ui.size()


## Voices of `cue` that are playing now, in both sets.
func active_of(cue: StringName) -> int:
	var count: int = 0
	for slot: Slot in _world_slots:
		if slot.busy and slot.cue == cue:
			count += 1
	for slot: Slot in _ui_slots:
		if slot.busy and slot.cue == cue:
			count += 1
	return count


## Stops the voices that play on `bus` (Sfx: world voices, Ui: interface voices) and frees their
## slots, for a bus that was set to step 0.
func stop_voices(bus: StringName) -> void:
	if bus == &"Sfx":
		_drop_held()
		for i: int in _world.size():
			_world[i].stop()
			_world_slots[i].busy = false
	elif bus == &"Ui":
		for i: int in _ui.size():
			_ui[i].stop()
			_ui_slots[i].busy = false


func stop_all() -> void:
	_drop_held()
	for i: int in _world.size():
		_world[i].stop()
		_world_slots[i].busy = false
	for i: int in _ui.size():
		_ui[i].stop()
		_ui_slots[i].busy = false


## The slot to use for a new sound, or -1 to drop it. A cue at its `max_voices` replaces its own
## oldest voice of equal or lower priority; otherwise a free voice, else the oldest voice of
## strictly lower priority.
func _pick(slots: Array[Slot], cue: StringName, priority: int, max_voices: int) -> int:
	if max_voices > 0:
		var same: int = 0
		var oldest_same: int = -1
		for i: int in slots.size():
			var slot: Slot = slots[i]
			if not slot.busy or slot.cue != cue:
				continue
			same += 1
			if slot.priority <= priority and (oldest_same < 0 or slot.seq < slots[oldest_same].seq):
				oldest_same = i
		if same >= max_voices:
			return oldest_same
	var victim: int = -1
	for i: int in slots.size():
		var slot: Slot = slots[i]
		if not slot.busy:
			return i
		if slot.priority < priority and (victim < 0 or slot.seq < slots[victim].seq):
			victim = i
	return victim


## With the tick budget spent: the lowest-priority, then oldest, voice started this tick that is of
## lower priority than the new sound, or -1. A cue at its `max_voices` may only replace its own.
func _pick_fresh_victim(cue: StringName, priority: int, max_voices: int) -> int:
	var victim: int = -1
	var same: int = 0
	for i: int in _world_slots.size():
		var slot: Slot = _world_slots[i]
		if slot.busy and slot.cue == cue:
			same += 1
		if not slot.busy or not slot.fresh or slot.priority >= priority:
			continue
		if victim < 0:
			victim = i
			continue
		var best: Slot = _world_slots[victim]
		if (
			slot.priority < best.priority
			or (slot.priority == best.priority and slot.seq < best.seq)
		):
			victim = i
	if victim >= 0 and max_voices > 0 and same >= max_voices and _world_slots[victim].cue != cue:
		return -1
	return victim


func _claim(slot: Slot, cue: StringName, priority: int) -> void:
	_seq += 1
	slot.busy = true
	slot.cue = cue
	slot.priority = priority
	slot.seq = _seq
	slot.fresh = true


func _count_busy(slots: Array[Slot]) -> int:
	var count: int = 0
	for slot: Slot in slots:
		if slot.busy:
			count += 1
	return count


## A held slot's `finished` is its old voice's, late: the slot stays busy for the new one.
func _on_finished(slot: Slot) -> void:
	if slot.held:
		return
	slot.busy = false
