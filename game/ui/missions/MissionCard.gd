class_name MissionCard
extends Control
## The objective card in battle (ADR 0056 section 14, plan row P710a): docked where the tutorial's
## card docks (`MissionDock`, `GuideDock.place`), so it never covers a corner. A 48 dp tab
## (`GuideTab`) shows "n/N", the PRIMARY objectives DONE of those shown, and folds or opens the
## card. The card unfolds on the mission's start, a new or changed objective state and a message,
## and folds again after it has stood `card_fold_ms` (`data/missions/hud_settings.tres`) in sight
## of a running match (the count stops while the match is paused or the card is hidden) or a tap
## on the tab. It stands under every other HUD control and modal (MissionHost), and hides while
## the pause menu is open and once the match has ended.
## Each shown objective is a line: its state as a glyph and a word (DONE, FAILED, BONUS; never
## colour alone), its words, and its progress in words (`MissionCardWords`). The newest message is
## the top line, signed with the side's commander. A line is written only when its state or what
## its progress shows changes (`MissionCardWords.change_key`), and no node is made after the first
## snapshot. A tap on a convoy row puts the convoy's line on the top line until the card folds
## (P710b). Lines that do not fit the dock are clipped at the dock's foot. The body passes touches
## through (`MOUSE_FILTER_PASS`); only the tab takes a tap. Reduced effects: no slide.
## Looks from `theme.tres`: PauseCard for the card, PauseButton for the tab, no colour literal.

const THEME_PATH: String = "res://game/ui/theme.tres"
const GLYPHS: String = "res://assets/art/svg/icons/"
const GLYPH_DP: float = 20.0
const GAP_DP: float = 6.0
const SLIDE_DP: float = 12.0  ## How far the card slides down as it unfolds.
const CONVOY: StringName = &"mission.card.convoy"

var runner: MatchRunner
var settings: MissionHudSettingsDef = preload("res://data/missions/hud_settings.tres")
var dock: MissionDock = MissionDock.new()
## The side's commander name key (`mission.commander.<side>.name`), set by MissionHost.
var commander_key: StringName = &""
## Milliseconds now (only differences are read): the match's CoverClock (`now_ms`, B22), which
## MissionHost sets, so the fold count runs at match speed and stands while the full map or the
## pause menu hides the battle; the wall clock without one; a test swaps a fake clock in.
var clock: Callable = Time.get_ticks_msec
## The player's taps (`unit_tapped`), for the convoy's line; set by MissionHost.
var controller: PlayerController:
	set(value):
		if controller != null and controller.unit_tapped.is_connected(_on_unit_tapped):
			controller.unit_tapped.disconnect(_on_unit_tapped)
		controller = value
		if controller != null:
			controller.unit_tapped.connect(_on_unit_tapped)
var reduced: bool = false
var writes: int = 0  ## Label writes, for the tests (text only on change).
var builds: int = 0  ## Lines worked out again, for the tests (only when their key changed).

var _tab: GuideTab
var _card: PanelContainer
var _clip: Control  ## Holds the lines at their height and clips them at the dock's.
var _rows: VBoxContainer
var _tween: Tween
var _keys: PackedInt64Array = PackedInt64Array()  ## Per line: the change key last written.
var _words: Callable
var _message: Label
var _glyphs: Array[TextureRect] = []
var _texts: Array[Label] = []
var _art: Dictionary[StringName, Texture2D] = {}
var _open: bool = true
var _left_ms: int = 0  ## The open card's time left before it folds.
var _last_ms: int = -1  ## The clock at the last refresh.
var _states: PackedInt32Array = PackedInt32Array()
var _message_key: int = -2
var _signed: String = ""  ## The newest message as signed ("" for none).
var _noted: bool = false  ## The top line shows the convoy's line, not `_signed`.
var _tick: int = -1
var _dp: float = 1.0
var _safe: Rect2 = Rect2()


func _init() -> void:
	dock.settings = settings
	name = "MissionCard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = PanelContainer.new()
	_card.name = "Card"
	_card.theme_type_variation = &"PauseCard"
	_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_words = func(key: StringName) -> String: return tr(String(key))
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows = VBoxContainer.new()
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message = Label.new()
	_message.name = "Message"
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.visible = false
	_rows.add_child(_message)
	_clip.add_child(_rows)
	_card.add_child(_clip)
	add_child(_card)
	# Wrapped lines measure only once the width is set: fit the height whenever they settle.
	_rows.minimum_size_changed.connect(_fit_height, CONNECT_DEFERRED)
	_tab = GuideTab.new()
	_tab.pressed.connect(_on_tab)
	add_child(_tab)
	for key: StringName in [&"glyph_objective", &"glyph_check", &"glyph_cross", &"glyph_star"]:
		_art[key] = load(GLYPHS + String(key) + ".svg")


func _ready() -> void:
	MissionText.register()  # The card's words (`mission.card.*`) and the commanders' names.
	get_viewport().size_changed.connect(_apply_metrics)
	_apply_metrics()


func _process(_delta: float) -> void:
	refresh()


## Brings the card up to the runner's snapshot (what each frame does).
func refresh() -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	var now: int = int(clock.call())
	var step: int = now - _last_ms if _last_ms >= 0 else 0
	_last_ms = now
	var paused: bool = dock.hud != null and dock.hud.is_open(HudState.Unfold.PAUSE)
	if snap == null or snap.mission_period == 0 or paused or snap.match_end_tick > 0:
		visible = false
		return
	visible = true
	if _texts.is_empty():
		_build_lines(snap)
	var portrait: bool = HudLayout.is_portrait()
	var moved: bool = dock.refresh(_safe, _dp, portrait)
	if snap.tick != _tick:
		_tick = snap.tick
		_read(snap)
	if _open and _card.visible and not runner.paused:
		_left_ms -= step
		if _left_ms <= 0:
			_set_open(false)
	if moved:
		_lay_out()


func is_open() -> bool:
	return _open and _card.visible


func tab_text() -> String:
	return _tab.counter.text


## The text and glyph of line `index` (the shown objectives in their order), for the tests.
func line_text(index: int) -> String:
	return _texts[index].text


func line_glyph(index: int) -> Texture2D:
	return _glyphs[index].texture


func message_text() -> String:
	return _message.text if _message.visible else ""


func card_rect() -> Rect2:
	return Rect2(_card.global_position, _card.size) if _card.visible else Rect2()


func tab_rect() -> Rect2:
	return Rect2(_tab.global_position, _tab.size) if _tab.visible else Rect2()


## One line per objective, made once per match (hidden while its objective is HIDDEN).
func _build_lines(snap: MatchSnapshot) -> void:
	for objective: int in snap.mission_obj_state.size():
		var line: HBoxContainer = HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glyph: TextureRect = TextureRect.new()
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.custom_minimum_size = Vector2(GLYPH_DP, GLYPH_DP) * _dp
		var text: Label = Label.new()
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(glyph)
		line.add_child(text)
		_rows.add_child(line)
		_glyphs.append(glyph)
		_texts.append(text)
	_states.resize(snap.mission_obj_state.size())
	_states.fill(-1)
	_keys.resize(snap.mission_obj_state.size())
	_keys.fill(-1)


## The lines, the tab and the message from `snap`; a start, a state change or a new message opens
## the card.
func _read(snap: MatchSnapshot) -> void:
	var changed: bool = false
	var player: int = FogLayer.local_player_of(runner)
	var defs: Array[MissionObjectiveDef] = _defs()
	for objective: int in _texts.size():
		var state: int = snap.mission_obj_state[objective]
		changed = changed or state != _states[objective]
		_states[objective] = state
		var key: int = MissionCardWords.change_key(snap, objective, player)
		if key == _keys[objective]:
			continue
		_keys[objective] = key
		builds += 1
		var line: Control = _texts[objective].get_parent() as Control
		line.visible = state != MissionObjectiveDef.State.HIDDEN
		var text: String = tr(String(defs[objective].text_key)) if objective < defs.size() else ""
		_write(_texts[objective], MissionCardWords.line(snap, objective, text, _words, player))
		var art: Texture2D = _art[MissionCardWords.glyph(snap, objective)]
		if _glyphs[objective].texture != art:
			_glyphs[objective].texture = art
	_write(_tab.counter, MissionCardWords.tab_words(snap))
	changed = _read_message(snap) or changed
	if changed:
		_set_open(true)


## The newest message of the ring, signed with the commander; whether it is new.
func _read_message(snap: MatchSnapshot) -> bool:
	var newest: int = -1
	var at_tick: int = -1
	for slot: int in snap.mission_msg_id.size():
		if snap.mission_msg_id[slot] >= 0:
			newest = snap.mission_msg_id[slot]
			at_tick = snap.mission_msg_tick[slot]
	var key: int = newest * 1000003 + at_tick if newest >= 0 else -1
	if key == _message_key:
		return false
	_message_key = key
	var messages: Array[StringName] = []
	if runner.scenario != null and runner.scenario.mission != null:
		messages = runner.scenario.mission.messages
	_signed = ""
	if newest >= 0 and newest < messages.size():
		var signed: String = tr("mission.card.signed")
		_signed = signed.format([tr(String(commander_key)), tr(String(messages[newest]))])
	_noted = false
	_show_message(_signed)
	return newest >= 0


func _show_message(text: String) -> void:
	_message.visible = text != ""
	_write(_message, text)


## A tap on a row of the mission's convoy (`mission_locked_ids`, which the selection never takes)
## shows the convoy's line on the card's top line and opens it; the newest message comes back when
## the card folds (ADR 0056 section 14).
func _on_unit_tapped(id: int) -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if id < 0 or snap == null or not visible:
		return
	var locked: PackedInt32Array = snap.mission_locked_ids
	var at: int = locked.bsearch(id)
	if at >= locked.size() or locked[at] != id:
		return
	_noted = true
	_show_message(tr(String(CONVOY)))
	_set_open(true)


func _defs() -> Array[MissionObjectiveDef]:
	if runner.scenario != null and runner.scenario.mission != null:
		return runner.scenario.mission.objectives
	return []


func _write(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text
		writes += 1


func _set_open(open: bool) -> void:
	if open:
		_left_ms = settings.card_fold_ms
	if open == _open:
		return
	_open = open
	if not open and _noted:
		_noted = false
		_show_message(_signed)
	_lay_out()
	if open and not reduced and settings.card_slide_ms > 0 and _card.visible:
		_tween = create_tween()  # A short slide down into the dock.
		var rest: float = _card.position.y
		_card.position.y = rest - SLIDE_DP * _dp
		_tween.tween_property(_card, "position:y", rest, settings.card_slide_ms / 1000.0)


func _on_tab() -> void:
	if _open:
		_set_open(false)
	else:
		_set_open(true)


## The card in the dock (open and roomy), the tab at its corner or in its own slot.
func _lay_out() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()  # A dock that moved mid-slide: the card stands at its new place at once.
	_tween = null
	var roomy: bool = dock.roomy
	_tab.visible = roomy or dock.tab_slot.has_area()
	_tab.place(roomy, dock.dock, dock.tab_slot, dock.mirror, _dp)
	_tab.show_open(_open)
	_card.visible = _open and roomy
	if _card.visible:
		var gap: float = GAP_DP * _dp
		var width: float = dock.dock.size.x - _tab.size.x - gap
		_card.global_position = dock.dock.position
		if dock.mirror:
			_card.global_position.x += _tab.size.x + gap
		_card.custom_minimum_size = Vector2(width, 0.0)
		_card.size = Vector2(width, 0.0)
		_fit_height.call_deferred()


## The card as tall as its lines at its width, at most the dock's height: the lines stand in the
## clip at their own height and the clip is cut at the dock's (wrapped lines measure only once the
## width is set, so this runs after the layout and again when they settle).
func _fit_height() -> void:
	if not _card.visible:
		return
	var pad: Vector2 = (
		_card.get_theme_stylebox(&"panel", _card.theme_type_variation).get_minimum_size()
	)
	var inner: float = maxf(_card.size.x - pad.x, 0.0)
	if not is_equal_approx(_rows.size.x, inner):
		_rows.size = Vector2(inner, _rows.size.y)  # Its wrap measures again: this runs once more.
	var tall: float = _rows.get_combined_minimum_size().y
	var room: float = maxf(dock.dock.size.y - pad.y, 0.0)
	_rows.position = Vector2.ZERO
	_rows.size = Vector2(inner, tall)
	_clip.custom_minimum_size = Vector2(0.0, minf(tall, room))
	_card.size = Vector2(_card.size.x, minf(tall, room) + pad.y)


func _apply_metrics() -> void:
	_dp = UiScale.base_px_per_dp()
	var full: Rect2 = get_viewport().get_visible_rect()
	_safe = SafeAreaMargin.rect_inside(full, SafeAreaMargin.DEFAULT_MARGIN_DP)
	theme = HudTheme.scaled(load(THEME_PATH), _dp)
	_tab.apply_metrics(_dp)
	for glyph: TextureRect in _glyphs:
		glyph.custom_minimum_size = Vector2(GLYPH_DP, GLYPH_DP) * _dp
	dock.stale()
