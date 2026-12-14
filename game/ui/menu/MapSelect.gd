class_name MapSelect
extends MenuScreen
## The Skirmish screen (ADR 0043 section 5, ADR 0066, plan row NS13; the parked redo folded in):
## three steppers, SIDE, MAP and LEVEL, each `word  ‹ value ›`. The arrows (48 x 48 dp) step round
## the values (they wrap); the value is a target too: a tap opens a `SkirmishPicker` level (NS13b).
## A map or level above the player's rank (ADR 0045, read through `Progression`) can be stepped to
## but not started: its value shows dim with a lock and "RANK n", the picture is dimmed and START is
## off. The one filled button is START BATTLE, in the footer bar (P897): it builds a
## `MatchSetup` and awaits `MenuFlow.start_match`; a second tap while it runs does nothing, and a
## refused start (ERR_BUSY or another error) is reported with `push_warning` and leaves the button
## live. The computer plays the other side. Where the measured width holds two panes (`PANES_DP`,
## never the orientation) the title, the map's picture (P666b, `MapPreview`: its terrain in the
## minimap's colours and each side's start in its team colour) and a one-line summary stand on the
## left and the steppers with the offer on the right; else one column in that order. The picture
## takes the height the rest leaves, so nothing scrolls. The slot under the steppers holds Phase 6's
## `StartCreditsOffer` (P433), which owns every ad call; none lives here. It is a menu: no Command,
## no sim.
## Each map row is a landscape type (ADR 0055 section 13, P695b), while
## `GeneratedMatch.skirmish_enabled` is on (off until P698): the screen draws one map seed when
## it opens (from the flow's `seed_source`, outside the sim), the picture shows the map of that seed
## for the chosen landscape (`MapPreview.texture_for_spec`), and START plays that same map (the spec
## goes into the `MatchSetup`; the match seed is drawn by `MenuFlow.start_match`). A landscape with
## no preset or a refused spec starts the fixed scenario. The map code label, the size choice and
## "New map" are P698's.

const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const FlowScript: GDScript = preload("res://game/ui/menu/menu_flow_service.gd")
const EMBLEMS: Dictionary[StringName, Texture2D] = {
	&"fossil": preload("res://assets/art/svg/icons/emblem_fossil.svg"),
	&"renew": preload("res://assets/art/svg/icons/emblem_renew.svg"),
}
## A side's main tank (`CardArt`) and its team colour (an index into `WorldSort.TRIADS`).
const TANKS: Dictionary[StringName, String] = {FOSSIL: "heavy_tank", RENEW: "renew_tank"}
const TRIAD_OF: Dictionary[StringName, int] = {FOSSIL: 0, RENEW: 3}
const PANES_DP: float = 500.0  ## The room at which the two panes stand side by side,
const PANES_MAX_DP: float = 760.0  ## taking at most this width.
const LEFT_SHARE: float = 0.36  ## The left pane's share of the width, between these two.
const LEFT_MIN_DP: float = 176.0
const LEFT_MAX_DP: float = 320.0
const PREVIEW_MIN_DP: float = 96.0  ## The picture's side: at least, at most.
const PREVIEW_MAX_DP: float = 320.0
const OPPONENT_PATH: String = "res://data/ai/opponent_%s.tres"
const LEVEL_PATH: String = "res://data/ai/difficulty/%s.tres"
const KIND_MAP: StringName = &"map"
const KIND_LEVEL: StringName = &"level"
const FOSSIL: StringName = &"fossil"
const RENEW: StringName = &"renew"
const SIDES: Array[StringName] = [FOSSIL, RENEW]
const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]
const SIDE_TEXT: Dictionary[StringName, StringName] = {
	FOSSIL: MapSelectText.SIDE_FOSSIL, RENEW: MapSelectText.SIDE_RENEW
}
const LEVEL_TEXT: Dictionary[StringName, StringName] = {
	&"easy": MapSelectText.EASY, &"normal": MapSelectText.NORMAL, &"hard": MapSelectText.HARD
}
const CAPTIONS: Dictionary[StringName, StringName] = {
	&"side": MapSelectText.CAP_SIDE,
	&"map": MapSelectText.CAP_MAP,
	&"level": MapSelectText.CAP_LEVEL,
}

## Tests inject these before the screen is pushed; null means the autoloads and the data file.
var progression: ProgressionScript = null
var flow: FlowScript = null
var catalog: MapCatalog = null
## The starting-credits offer in the slot (game/ui/ads/); it owns every ad call, this screen none.
var offer: StartCreditsOffer

var map_id: StringName = &""
var side: StringName = FOSSIL
var level: StringName = &"normal"

var _progression: ProgressionScript
var _flow: FlowScript
var _steppers: Dictionary[StringName, MenuStepper] = {}  ## &"side", &"map", &"level".
var _map_seed: int = 0  ## Drawn when the screen opens: the map START plays and the preview shows.
var _title: Label
var _summary: Label
var _slot: PanelContainer
var _preview: TextureRect
var _preview_dim: Panel
var _aspect: float = 1.0
var _start: Button
var _starting: bool = false
var _two: bool = false
var _body: BoxContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _rows: VBoxContainer


func _ready() -> void:
	super()
	MapSelectText.register()
	_progression = progression if progression != null else (Progression as ProgressionScript)
	_flow = flow if flow != null else (MenuFlow as FlowScript)
	if GeneratedMatch.skirmish_enabled:
		_map_seed = int(_flow.seed_source.call()) & MapCode.SEED_MAX
	if catalog == null:
		catalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	_body = BoxContainer.new()
	column.add_child(_body)
	_left = VBoxContainer.new()
	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(_left)
	_body.add_child(_right)
	_title = share_top_row(_label(_left, tr(MapSelectText.TITLE), &"CapsTitle")) as Label
	_build_preview(_left)
	_summary = _label(_left, "", &"MenuLockNote")
	_rows = VBoxContainer.new()
	_right.add_child(_rows)
	for key: StringName in CAPTIONS:
		var row: MenuStepper = MenuStepper.make(tr(CAPTIONS[key]))
		row.stepped.connect(_step.bind(key))
		row.value_pressed.connect(_open_picker.bind(key))
		_rows.add_child(row)
		_steppers[key] = row
	offer = StartCreditsOffer.new()
	OfferSlot.add_to(_right, self).add_child(offer)
	_start = Button.new()
	_start.name = &"StartButton"
	_start.theme_type_variation = &"MenuPrimary"
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = BUTTON_DP
	_start.add_child(floor_dp)
	_start.pressed.connect(_on_start)
	use_footer()  # The back link: the web has no back event (P672a).
	hint_label.visible = false  # START takes the bar's free width.
	footer_row.add_child(_start)
	_apply()
	_progression_defaults()
	_progression.xp_changed.connect(_refresh)
	scroll.resized.connect(_fit_later)
	_right.minimum_size_changed.connect(_fit_later)
	_refresh()


## A pushed picker detaches this screen and Back re-adds it with no `_ready`: follow the rank again
## and show what it unlocked meanwhile. Before the first `_ready` there is nothing to connect.
func _enter_tree() -> void:
	if _progression == null or _start == null:
		return
	if not _progression.xp_changed.is_connected(_refresh):
		_progression.xp_changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	if _progression != null and _progression.xp_changed.is_connected(_refresh):
		_progression.xp_changed.disconnect(_refresh)


## The setup START would send, or null when the choice has no scenario or a def is missing.
func build_setup() -> MatchSetup:
	return make_setup(catalog, map_id, side, level, map_spec())


## The setup of a skirmish of `map` for `player_side` at `level` (the one START and the tutorial's
## first-match step share), or null when there is no scenario or a def is missing.
static func make_setup(
	maps: MapCatalog, map: StringName, player_side: StringName, level_id: StringName, spec: MapSpec
) -> MatchSetup:
	var opponent_side: StringName = RENEW if player_side == FOSSIL else FOSSIL
	var path: String = maps.scenario_path(map, player_side, opponent_side)
	var opponent: AiDef = load(OPPONENT_PATH % opponent_side) as AiDef
	var difficulty: AiDifficultyDef = load(LEVEL_PATH % level_id) as AiDifficultyDef
	if path.is_empty() or opponent == null or difficulty == null:
		return null
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = path
	setup.opponents.append(opponent)
	setup.opponent_levels.append(difficulty)
	setup.map_id = map
	setup.map_spec = spec
	return setup


## The generated map of the chosen landscape (the preset's middle size), or null while generated
## skirmishes are off, or when the choice has no preset or the spec is refused: the fixed scenario
## is played then.
func map_spec() -> MapSpec:
	return spec_for(map_id, _map_seed)


static func spec_for(map: StringName, map_seed: int) -> MapSpec:
	if not GeneratedMatch.skirmish_enabled:
		return null
	var spec: MapSpec = GeneratedMatch.default_spec(map, map_seed)
	return spec if spec != null and GeneratedMatch.problems(spec).is_empty() else null


## Whether the player's rank opens `id` of `kind` (ADR 0045); everything but a map or level is open.
func is_open(kind: StringName, id: StringName) -> bool:
	return _progression.is_unlocked(kind, id)


## The first open map (&"" when none is open or the catalog is empty) and Normal (the first level
## of `ProgressionDef` for a player with no finished skirmish: Easy), or the first open level when
## that one is closed.
func _progression_defaults() -> void:
	for id: StringName in catalog.map_ids():
		if is_open(KIND_MAP, id):
			map_id = id
			break
	level = StartLevel.pick(_progression, level)
	if not is_open(KIND_LEVEL, level):
		for id: StringName in LEVELS:
			if is_open(KIND_LEVEL, id):
				level = id
				break


func _can_start() -> bool:
	return map_id != &"" and is_open(KIND_MAP, map_id) and is_open(KIND_LEVEL, level)


## Back does nothing while the match starts: a pop would leave the flow to start it from the menu.
func on_back() -> bool:
	return _starting


func screen_name() -> String:
	return tr(MapSelectText.TITLE)


func _on_start() -> void:
	if _starting or not _can_start() or offer.is_running():
		return  # Not while the credits ad runs: START could not tell its result yet.
	var setup: MatchSetup = build_setup()
	if setup == null:
		push_warning("MapSelect: no scenario for %s / %s / %s" % [map_id, side, level])
		return
	_starting = true
	_refresh()
	var error: Error = await _flow.start_match(setup)
	if error != OK:
		push_warning("MapSelect: the match did not start (%s)" % error_string(error))
		_starting = false
		_refresh()


## One step of a stepper: the next value (`delta` 1) or the one before, wrapping round the ends. A
## locked value is stepped to like any other; it only keeps START off.
func _step(delta: int, key: StringName) -> void:
	var ids: Array[StringName] = _ids(key)
	if ids.size() < 2:
		return
	var at: int = ids.find(_current(key))
	if at < 0:  # A value not in the list: step onto the first or the last.
		at = 0 if delta < 0 else -1
	var to: StringName = ids[posmod(at + delta, ids.size())]
	_choose(key, to)
	_refresh()


## Pushes the picker of one stepper: a card per value (a locked one disabled, with its rank), the
## current one marked. A pick sets the value and pops back here.
func _open_picker(key: StringName) -> void:
	var stack: MenuStack = get_parent() as MenuStack
	if stack == null:
		return
	var picker: SkirmishPicker = SkirmishPicker.new()
	picker.heading = tr(CAPTIONS[key])
	picker.help = tr(MapSelectText.HELP[key])
	picker.current = _current(key)
	for id: StringName in _ids(key):
		picker.options.append(_option(key, id))
	picker.picked.connect(_on_picked.bind(key, stack))
	stack.push(picker)


## The tile of one value: its picture (a side's emblem and tank on its team wash, a map's
## preview, a level's pips), its info line and the rank note of a locked one.
func _option(key: StringName, id: StringName) -> SkirmishPicker.Option:
	var kind: StringName = KIND_MAP if key == &"map" else KIND_LEVEL
	var option: SkirmishPicker.Option = SkirmishPicker.Option.make(
		id, _word(key, id), "" if key == &"side" else _lock_note(kind, id)
	)
	option.info = MapSelectText.info(id)
	match key:
		&"side":
			option.art = EMBLEMS[id]
			option.icon = CardArt.of(TANKS[id])
			option.team = TRIAD_OF[id]
		&"map":
			var opponent: StringName = RENEW if side == FOSSIL else FOSSIL
			var path: String = catalog.scenario_path(id, side, opponent)
			option.art = (
				MapPreview.texture_for_spec(path, spec_for(id, _map_seed)) if path != "" else null
			)
		_:
			option.pips = LEVELS.find(id) + 1
	return option


func _on_picked(id: StringName, key: StringName, stack: MenuStack) -> void:
	_choose(key, id)
	_refresh()
	stack.pop()


func _word(key: StringName, id: StringName) -> String:
	match key:
		&"side":
			return tr(SIDE_TEXT[id])
		&"map":
			return catalog.title(id).to_upper()
	return tr(LEVEL_TEXT[id])


func _choose(key: StringName, to: StringName) -> void:
	match key:
		&"side":
			side = to
		&"map":
			map_id = to
		_:
			level = to


func _ids(key: StringName) -> Array[StringName]:
	match key:
		&"side":
			return SIDES
		&"map":
			return catalog.map_ids()
	return LEVELS


func _current(key: StringName) -> StringName:
	return side if key == &"side" else (map_id if key == &"map" else level)


## Two panes where the measured room holds both, else one column; the gaps and the stepper rows
## follow the scale, and the picture is fitted once the layout has run.
func _apply() -> void:
	super()
	if _body == null or not is_inside_tree():
		return
	var room: float = column_room_px()
	_two = room >= UiScale.dp(PANES_DP)
	_body.vertical = not _two
	if _two:
		column.custom_minimum_size.x = minf(room, UiScale.dp(PANES_MAX_DP))
	var gap: int = roundi(UiScale.dp(GAP_DP))
	for box: BoxContainer in [_body, _left, _right, _rows]:
		box.add_theme_constant_override("separation", gap)
	_left.custom_minimum_size.x = _left_width() if _two else 0.0
	_left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if _two else Control.SIZE_EXPAND_FILL
	var caption_px: float = 0.0
	for row: MenuStepper in _steppers.values():
		row.fit()
		var font: Font = row.caption.get_theme_font("font")
		var size: int = row.caption.get_theme_font_size("font_size")
		caption_px = maxf(
			caption_px,
			font.get_string_size(row.caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
		)
	for row: MenuStepper in _steppers.values():
		row.caption.custom_minimum_size.x = caption_px + gap  # The three words share one width.
	_fit_later()


func _left_width() -> float:
	var width: float = column.custom_minimum_size.x * LEFT_SHARE
	return clampf(width, UiScale.dp(LEFT_MIN_DP), UiScale.dp(LEFT_MAX_DP))


func _fit_later() -> void:
	_fit.call_deferred()


## The picture takes the height the rest of its pane leaves (the summary's lines are measured at
## the pane's width), at most as wide as the pane; where the steppers stand under it they come off.
func _fit() -> void:
	if _preview == null or not is_inside_tree():
		return
	var gap: float = UiScale.dp(GAP_DP)
	var wide: float = _left_width() if _two else column.custom_minimum_size.x
	var font: Font = _summary.get_theme_font("font")
	var size: int = _summary.get_theme_font_size("font_size")
	var block: float = (
		font.get_multiline_string_size(_summary.text, HORIZONTAL_ALIGNMENT_LEFT, wide, size).y
	)
	var count: float = roundf(block / font.get_height(size))
	var lines: float = block + (count - 1.0) * _summary.get_theme_constant("line_spacing")
	_summary.custom_minimum_size.y = lines
	var others: float = column_px(_title) + lines + gap  # P897: 0 for a title in the top bar.
	if not _two:
		others += _right.get_combined_minimum_size().y + gap
	var frame: Vector2 = _slot.get_combined_minimum_size() - _preview.custom_minimum_size
	var high: float = page_room_px().y - others - frame.y
	high = minf(minf(high, (wide - frame.x) / _aspect), UiScale.dp(PREVIEW_MAX_DP))
	high = maxf(high, UiScale.dp(PREVIEW_MIN_DP))
	var want: Vector2 = Vector2(high * _aspect, high)
	if not want.is_equal_approx(_preview.custom_minimum_size):
		_preview.custom_minimum_size = want


## The map's picture: a framed panel holding the image, a dimming layer (shown for a locked map).
## The frame is as wide as the picture. It takes no touch.
func _build_preview(parent: Control) -> void:
	_slot = PanelContainer.new()
	_slot.name = &"MapPreviewSlot"
	_slot.theme_type_variation = &"MenuMapPreview"
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # The frame hugs the picture.
	parent.add_child(_slot)
	_preview = TextureRect.new()
	_preview.name = &"MapPreview"
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot.add_child(_preview)
	_preview_dim = Panel.new()
	_preview_dim.theme_type_variation = &"MenuMapPreviewDim"
	_preview_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot.add_child(_preview_dim)


## Shows the picture of the chosen map for the chosen side (the team colours follow the side).
func _show_preview() -> void:
	var opponent_side: StringName = RENEW if side == FOSSIL else FOSSIL
	var path: String = catalog.scenario_path(map_id, side, opponent_side)
	var texture: ImageTexture = (
		MapPreview.texture_for_spec(path, map_spec()) if not path.is_empty() else null
	)
	_preview.texture = texture
	_aspect = 1.0 if texture == null else float(texture.get_width()) / texture.get_height()
	_preview_dim.visible = map_id != &"" and not _can_start()  # A locked map or level.
	_fit_later()


func _refresh() -> void:
	if _start == null:
		return
	var side_word: String = _word(&"side", side)
	var map_word: String = _word(&"map", map_id)
	var level_word: String = _word(&"level", level)
	_steppers[&"side"].show_value(side_word, "", EMBLEMS[side])
	_steppers[&"map"].show_value(map_word, _lock_note(KIND_MAP, map_id))
	_steppers[&"level"].show_value(level_word, _lock_note(KIND_LEVEL, level))
	for key: StringName in _steppers:
		_steppers[key].set_count(_ids(key).size())
	_show_preview()
	_summary.text = tr(MapSelectText.SUMMARY) % [side_word, map_word, level_word]
	_start.disabled = _starting or not _can_start()
	UiWait.hold(_start, _starting)
	_start.text = tr(MapSelectText.STARTING if _starting else MapSelectText.START)


## "RANK n" for a locked value, "" for an open one (and for no map at all).
func _lock_note(kind: StringName, id: StringName) -> String:
	if id == &"" or is_open(kind, id):
		return ""
	return tr(MapSelectText.LOCK_NOTE) % _progression.unlock_rank(kind, id)


func _label(parent: Control, text: String, look: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = look
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label
