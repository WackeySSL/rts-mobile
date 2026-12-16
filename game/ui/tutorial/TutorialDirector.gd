class_name TutorialDirector
extends Node
## Plays a tutorial lesson's beats (ADR 0044 section 2, plan row P541). Node-side presentation: it
## reads the published snapshot, the selection, `HudState`, the camera and the drawer, and never
## writes the sim and sends no Command (the player's actions go through the controller as always).
## Between prompts it may pause the match the way the pause menu does, `MatchRunner.paused`.
##
## One beat at a time, in the lesson's order: a GAP (`delay_ticks` of match time, and the scripted
## opponent's `after_ai_step` when the beat names one), then SHOWING (the prompt is up and the
## beat's condition, `TutorialConditions`, is checked every frame), then the next beat. The lesson
## ends with `lesson_done` (its id goes into section `tutorial` of `SaveService`) or
## `lesson_skipped`.
##
## What `CoachMark` (P542) and the tutorial screen (P544) use: the signals `beat_shown`,
## `beat_done`, `lesson_done`, `lesson_skipped`; `current` (the beat on show, null in a gap),
## `can_next()`, `next()`, `skip()`, `stalled()`, `progress()` and `running()`; the static
## `lessons_done()`, `is_done()` and `mark_done()`.
##
## Chained targets (ADR 0048 section 5): `active_target()` is the step of the beat's chain the
## player is on (`TutorialChain.active`, re-evaluated every frame, also on a paused beat), and
## `target_changed` fires once when it moves to another step. At `beat_shown` the step is already
## set, with no signal of its own.
##
## Pause: a beat with `pause` holds `runner.paused` from its prompt to its end. The pause menu
## unpauses when it closes, so the director pauses again on the next frame (a held beat stays held);
## it never unpauses while the pause menu is open, and it unpauses only what it paused.
##
## The scripted opponent is read only in `_on_ticked`, after `runner.wait_idle()` (ADR 0038 section
## 2): the main thread never reads a controller while a batch runs. The director asks the runner for
## it (`controller_of` the seat `first_opponent`) at that moment and keeps nothing: the next match,
## and `start()`, have new controllers. Nothing hands it a `TutorialAi` from outside. It also tells
## the script which beats are done (`note_beat`, for a step that waits for the player's progress):
## the beat's id and the published tick, queued by `_complete` and sent at the next `ticked`.

## The prompt of a beat is up (`current` is that beat).
signal beat_shown(beat: TutorialBeatDef)
## A beat's condition held, or the player tapped Next.
signal beat_done(beat: TutorialBeatDef)
## The last beat was done; the lesson is marked done in the save.
signal lesson_done(lesson_id: StringName)
## The lesson was skipped, or a new match began under it. Nothing is saved.
signal lesson_skipped(lesson_id: StringName)
## The active step of the beat's chain moved to another step (`active_target()` is the new one).
signal target_changed(target: TutorialLeadInDef)

enum Phase { IDLE, GAP, SHOWING }

const SECTION: StringName = &"tutorial"
const KEY_DONE: String = "done"

var runner: MatchRunner
var selection: SelectionModel
var hud: HudState
var camera: RtsCamera
var sidebar: BuildSidebar
var placement: PlacementController
var strike_aim: StrikeAim
## The beat on show; null in a gap and when no lesson runs.
var current: TutorialBeatDef = null
var lesson: TutorialLessonDef = null

var _phase: Phase = Phase.IDLE
var _index: int = 0
var _serial: int = -1
var _gap_from: int = 0
var _shown_at: int = 0
## The player has given the order the shown beat waits on (`TutorialConditions.is_action_for`).
var _acted: bool = false
var _gate_open: bool = true
var _holding: bool = false
var _start: TutorialContext = null
## The beat's own anchor as the chain's last step, built once per beat; and the active step's index.
var _final: TutorialLeadInDef = null
var _step: int = -1
var _ctx: TutorialContext = TutorialContext.new()  ## Refilled each frame, never reallocated.
## The tick and match of the snapshot a tick-driven condition was last checked on (-1: none): it is
## checked again on a new one only. Numbers, not the snapshot: the director must not keep a
## published snapshot alive past the frame (PR 2: the last reference would free it on the main
## thread instead of the worker).
var _checked_tick: int = -1
var _checked_serial: int = -1
## Beats done and the tick each was, not yet told to the scripted opponent (next published tick).
var _notes: Array[StringName] = []
var _note_ticks: PackedInt32Array = PackedInt32Array()


## Before the runner in each frame, so a re-pause lands before the runner's tick can run.
func _init() -> void:
	process_priority = -1000


## The ids of the lessons the player finished.
static func lessons_done() -> PackedStringArray:
	var saved: Variant = SaveService.get_section(SECTION).get(KEY_DONE, PackedStringArray())
	return saved if saved is PackedStringArray else PackedStringArray()


static func is_done(lesson_id: StringName) -> bool:
	return lessons_done().has(String(lesson_id))


## Records the lesson as done (once). False when the save refused it.
static func mark_done(lesson_id: StringName) -> bool:
	var done: PackedStringArray = lessons_done()
	if done.has(String(lesson_id)):
		return true
	done.append(String(lesson_id))
	var values: Dictionary = SaveService.get_section(SECTION)  # The other keys stay.
	values[KEY_DONE] = done
	return SaveService.set_section(SECTION, values)


## Starts `def` on the running match. A lesson that is running is dropped without a signal.
func start(def: TutorialLessonDef) -> void:
	TutorialText.register()  # The prompts are English keys; the card calls tr() on them.
	_stop_quietly()
	lesson = def
	_index = 0
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	_serial = snap.match_serial if snap != null else -1
	_gap_from = snap.tick if snap != null else 0
	if runner != null and not runner.ticked.is_connected(_on_ticked):
		runner.ticked.connect(_on_ticked)
	if not CommandQueue.submitted.is_connected(_on_submitted):
		CommandQueue.submitted.connect(_on_submitted)
	if def == null or def.beats.is_empty():
		lesson = null
		return
	_enter_gap()


func running() -> bool:
	return _phase != Phase.IDLE


## (beats done, beats in the lesson), for a progress line.
func progress() -> Vector2i:
	return Vector2i(_index, lesson.beats.size() if lesson != null else 0)


## Whether the prompt on show ends by the player's Next (a read-only beat).
func can_next() -> bool:
	return _phase == Phase.SHOWING and current.kind == TutorialConditions.Kind.NEXT


## The player's Next: ends a read-only beat. False when the beat on show asks for an action.
func next() -> bool:
	if not can_next():
		return false
	_complete()
	return true


## Whether the beat on show has run past its budget in match time, so the card may offer more help.
## Not while the player has done the beat's action and the game is finishing it.
func stalled() -> bool:
	if _phase != Phase.SHOWING or current.budget_s <= 0 or _acted:
		return false
	return _tick() - _shown_at >= current.budget_s * Sim.TICK_RATE


## Ends the lesson at once: the pause is released and `lesson_skipped` fires.
func skip() -> void:
	if running():
		var id: StringName = lesson.id
		_stop_quietly()
		lesson_skipped.emit(id)


func _process(_delta: float) -> void:
	advance()


## One look at the beat: shows the next prompt when it is due, ends the one on show when its
## condition holds. `_process` calls it each frame; a test calls it directly.
func advance() -> void:
	if not running():
		return
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap != null and _serial < 0:
		_serial = snap.match_serial  # Started before the first snapshot: this is the match.
		_gap_from = snap.tick
	if snap != null and snap.match_serial != _serial:
		skip()  # A new match began under the lesson.
		return
	_keep_pause()
	if _phase == Phase.GAP:
		if _gate_open and _tick() - _gap_from >= current_beat().delay_ticks:
			_show()
	else:
		var ctx: TutorialContext = _fill()
		var step: int = TutorialChain.active(current, ctx)
		if step != _step:
			_step = step
			target_changed.emit(active_target())
		if TutorialConditions.needs_ticks(current.kind) and _seen(snap):
			_ctx.snapshot = null
			return
		if TutorialConditions.check(current, ctx, _start):
			_complete()
		_ctx.snapshot = null  # Not kept across frames (see `_checked_tick`).


## Whether a tick-driven condition was already checked on `snap` (null: the state after `_show`);
## otherwise remembers it.
func _seen(snap: MatchSnapshot) -> bool:
	var tick: int = snap.tick if snap != null else -1
	var serial: int = snap.match_serial if snap != null else -1
	if tick == _checked_tick and serial == _checked_serial:
		return true
	_checked_tick = tick
	_checked_serial = serial
	return false


## The step of the beat's chain the player is on: a lead-in, or the beat's own anchor as a step.
## Null in a gap and when no lesson runs.
func active_target() -> TutorialLeadInDef:
	if _phase != Phase.SHOWING or _step < 0:
		return null
	return current.lead_in[_step] if _step < current.lead_in.size() else _final


func current_beat() -> TutorialBeatDef:
	return lesson.beats[_index]


func _tick() -> int:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	return snap.tick if snap != null else 0


## A tick was published: the one moment the scripted opponent may be read or told something
## (nothing is in flight after `wait_idle()`). It tells the script the beats done since the last
## tick (`TutorialAi.note_beat`, with the tick they were done on) and, in a gap that waits for a
## step, reads whether it fired.
func _on_ticked(_tick_number: int) -> void:
	var waiting: bool = _phase == Phase.GAP and not _gate_open
	if (not waiting and _notes.is_empty()) or not runner.wait_idle():
		return
	var ai: TutorialAi = runner.controller_of(runner.first_opponent) as TutorialAi
	if ai == null:
		_notes.clear()
		_note_ticks.clear()
		if waiting:
			push_warning(
				(
					"TutorialDirector: beat %s waits for the opponent, none is seated"
					% current_beat().id
				)
			)
			_gate_open = true
		return
	for index: int in _notes.size():
		ai.note_beat(_notes[index], _note_ticks[index])
	_notes.clear()
	_note_ticks.clear()
	if waiting:
		_gate_open = ai.has_fired(current_beat().after_ai_step)


func _enter_gap() -> void:
	_phase = Phase.GAP
	current = null
	_gate_open = current_beat().after_ai_step == &""


func _show() -> void:
	_phase = Phase.SHOWING
	current = current_beat()
	_shown_at = _tick()
	_acted = false
	var ctx: TutorialContext = _fill()
	_start = ctx.baseline()
	_final = TutorialChain.final_step(current)
	_step = TutorialChain.active(current, ctx)
	_checked_tick = -1
	_checked_serial = -1
	_ctx.snapshot = null
	if current.pause and runner != null:
		runner.paused = true
		_holding = true
	beat_shown.emit(current)


func _complete() -> void:
	var done: TutorialBeatDef = current
	# Queued for the opponent at the next published tick. The lesson's last beat is queued too and
	# dropped at once by `_stop_quietly` below: nothing waits for the end of a lesson, so no step
	# loses a word it could use.
	_notes.append(done.id)
	_note_ticks.append(_tick())
	_release_pause()
	_step = -1
	_index += 1
	_gap_from = _tick()
	if _index >= lesson.beats.size():
		var id: StringName = lesson.id
		_stop_quietly()
		mark_done(id)
		beat_done.emit(done)
		lesson_done.emit(id)
		return
	_enter_gap()
	beat_done.emit(done)


func _stop_quietly() -> void:
	_release_pause()
	_phase = Phase.IDLE
	current = null
	lesson = null
	_notes.clear()  # Nothing is told after a lesson's end, a skip or a restart: the match is over.
	_note_ticks.clear()
	_start = null
	_final = null
	_step = -1
	if runner != null and runner.ticked.is_connected(_on_ticked):
		runner.ticked.disconnect(_on_ticked)
	if CommandQueue.submitted.is_connected(_on_submitted):
		CommandQueue.submitted.disconnect(_on_submitted)


## A SURRENDER from the pause menu closes PAUSE and then queues its Command: the lesson ends here,
## before the director could pause the match again and keep the Command from ever ticking.
func _on_submitted(command: Command) -> void:
	if command.type == Command.Type.SURRENDER:
		skip()
		return
	if (
		_phase == Phase.SHOWING
		and command.player_id == _fill().local_player
		and TutorialConditions.is_action_for(current.kind, command.type)
	):
		_acted = true
	_ctx.snapshot = null  # `_fill` set it: not kept across frames (see `_checked_tick`).


## Pauses again after the pause menu's Resume took the match's pause away from a held beat.
func _keep_pause() -> void:
	if _holding and runner != null and not runner.paused and not _pause_menu_open():
		runner.paused = true


func _release_pause() -> void:
	if _holding and runner != null and not _pause_menu_open():
		runner.paused = false
	_holding = false


func _pause_menu_open() -> bool:
	return hud != null and hud.is_open(HudState.Unfold.PAUSE)


## Refills the one context from the nodes that were set (a missing one leaves its default).
func _fill() -> TutorialContext:
	var ctx: TutorialContext = _ctx
	if runner != null:
		ctx.snapshot = runner.snapshot
		if runner.scenario != null:
			ctx.local_player = runner.scenario.local_player
	ctx.selection = selection
	ctx.hud = hud
	if camera != null:
		ctx.zoom_level = camera.zoom_level_index()
		ctx.camera_zoom = camera.zoom.x
		ctx.camera_centre = camera.position
	if sidebar != null:
		ctx.drawer_tab = sidebar.tab
	ctx.placement_type = placement.type_index if placement != null and placement.active else -1
	ctx.strike_aiming = strike_aim != null and strike_aim.active
	ctx.strike_has_point = strike_aim != null and strike_aim.has_point
	return ctx
