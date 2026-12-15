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
## live. The computer plays the other side. Where the measured width holds two panes (`PANES_DP`)
## and the page is not taller than it is wide, the title, the map's picture (P666b, `MapPreview`:
## its terrain in the minimap's colours and each side's start in its team colour) and a one-line
## summary stand on the left and the steppers with the offer on the right; else one column (plan
## row 180a: an upright tablet too), the picture large on top (up to `STACKED_MAX_DP`), the code
## with the map's size ("K56-0000-16JDW · MEDIUM", Michael's (b), 2026-12-15) and no summary line,
## since the steppers name the side, map and level. The picture takes the height the rest leaves,
## so nothing scrolls. The slot under the steppers holds Phase 6's
## `StartCreditsOffer` (P433), which owns every ad call; none lives here. It is a menu: no Command,
## no sim.
## Each map row is a landscape type (ADR 0055 section 13, P695b; on since P698, which took the
## three fixed maps out of the skirmish): the screen draws one map seed when it opens (from the
## flow's `seed_source`, outside the sim), the picture shows the map of that seed for the chosen
## landscape (`MapPreview.texture_for_spec`), and START plays that same map (the spec goes into the
## `MatchSetup`; the match seed is drawn by `MenuFlow.start_match`). NEW MAP, a plate directly under
## the MAP row (P698c), draws a fresh seed; the map code stands under the picture. The map's size
## is chosen in the MAP picker's SIZE row from the catalog's `size_ids` (SMALL, MEDIUM and LARGE:
## 48, 56 and 64; Michael, 2026-12-15), and the summary line names it. A seed
## whose map is refused is passed over for the next one (`usable_spec`, at most `SEED_TRIES`); a
## landscape with no preset, or no usable seed in reach, starts the template's own map.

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
const STACKED_MAX_DP: float = 560.0  ## The picture's most side in one column (plan row 180a).
## P698c choice A (Michael, 2026-12-15): the right column's gaps where the offer fits only with
## them (the page's own gap, 12 dp, elsewhere).
const TIGHT_GAP_DP: float = 4.0
## Seeds tried, one after another, before the template's own map is played (P698).
const SEED_TRIES: int = 8
const NEW_MAP_ICON: Texture2D = preload("res://assets/art/svg/icons/glyph_restart.svg")
const NEW_MAP_ICON_DP: float = 22.0
const OPPONENT_PATH: String = "res://data/ai/opponent_%s.tres"
const LEVEL_PATH: String = "res://data/ai/difficulty/%s.tres"
const KIND_MAP: StringName = &"map"
const KIND_LEVEL: StringName = &"level"
const FOSSIL: StringName = &"fossil"
const RENEW: StringName = &"renew"
const SIDES: Array[StringName] = [FOSSIL, RENEW]
const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]
## The map sizes, in the order of a preset's `sizes` (ADR 0055 question 10 A: 48, 56, 64); the
## catalog's `size_ids` says which the MAP picker offers.
const SIZES_IDS: Array[StringName] = [&"small", &"medium", &"large"]
const SIZE_TEXT: Dictionary[StringName, StringName] = {
	&"small": MapSelectText.SIZE_SMALL,
	&"medium": MapSelectText.SIZE_MEDIUM,
	&"large": MapSelectText.SIZE_LARGE,
}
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
var map_size: StringName = &"medium"  ## One of the catalog's `size_ids`.

var _progression: ProgressionScript
var _flow: FlowScript
var _steppers: Dictionary[StringName, MenuStepper] = {}  ## &"side", &"map", &"level".
## The player's map seed: drawn when the screen opens and by NEW MAP, and nothing else moves it. The
## map played is the first usable one from it (`_spec`), so a size or side whose map passes over a
## refused seed never changes the seed of the others.
var _map_seed: int = 0
var _spec: MapSpec = null  ## The usable spec of the current choice (null: the template's map).
var _title: Label
var _summary: Label
var _slot: PanelContainer
var _preview: TextureRect
var _preview_dim: Panel
var _offer_slot: OfferSlot
var _code_row: BoxContainer  ## The code alone, under the picture.
var _new_map_row: HBoxContainer  ## NEW MAP, under the MAP row, as wide as its value plate.
var _new_map_pads: Array[Control] = []  ## The room left and right of it: caption and arrows.
var _code: Label
var _new_map: Button
var _aspect: float = 1.0
var _start: Button
var _starting: bool = false
var _two: bool = false
## The page room (x, y) and pane mode the offer's give-way was last decided for (P698c lens 2).
var _way_for: Vector3 = Vector3(-1.0, -1.0, -1.0)
## Whether the right column stands at TIGHT_GAP_DP (choice A), decided with the give-way.
var _tight: bool = false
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
	if offered_sizes().has(catalog.default_size):
		map_size = catalog.default_size
	elif not offered_sizes().is_empty():
		map_size = offered_sizes()[0]
	_body = BoxContainer.new()
	column.add_child(_body)
	_left = VBoxContainer.new()
	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(_left)
	_body.add_child(_right)
	_title = share_top_row(_label(_left, tr(MapSelectText.TITLE), &"CapsTitle")) as Label
	_build_preview(_left)
	_build_code_row(_left)
	_summary = _label(_left, "", &"MenuLockNote")
	_rows = VBoxContainer.new()
	_right.add_child(_rows)
	for key: StringName in CAPTIONS:
		var row: MenuStepper = MenuStepper.make(tr(CAPTIONS[key]))
		row.stepped.connect(_step.bind(key))
		row.value_pressed.connect(_open_picker.bind(key))
		_rows.add_child(row)
		_steppers[key] = row
		if key == &"map":
			_build_new_map_row(_rows)
	offer = StartCreditsOffer.new()
	_offer_slot = OfferSlot.add_to(_right, self)
	_offer_slot.add_child(offer)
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


## The generated map START plays (the one the picture and the code show), or null while generated
## skirmishes are off, or when the choice has no preset or no usable seed: the template's map then.
func map_spec() -> MapSpec:
	return _spec


## The sizes the MAP picker offers: the catalog's `size_ids` that are known sizes.
func offered_sizes() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in catalog.size_ids:
		if SIZES_IDS.has(id):
			out.append(id)
	return out


## The size the choice makes, in tiles (0 when the landscape has no preset).
func size_tiles() -> int:
	return tiles_of(map_id, map_size)


## The tiles of size `size_id` of landscape `map`: the preset's size at that place (0 for none).
static func tiles_of(map: StringName, size_id: StringName) -> int:
	var preset: MapGenPresetDef = GeneratedMatch.preset_of(map)
	var at: int = SIZES_IDS.find(size_id)
	if preset == null or at < 0 or at >= preset.sizes.size():
		return 0
	return preset.sizes[at]


## The seed of the map the screen shows and START plays (after any refused seeds were passed over),
## or the player's seed when the template's own map is played.
func map_seed() -> int:
	return _spec.map_seed if _spec != null else _map_seed


## NEW MAP: a fresh seed from the flow (outside the sim), then the first usable one from it.
func new_map() -> void:
	if _starting:
		return
	_map_seed = int(_flow.seed_source.call()) & MapCode.SEED_MAX
	_refresh()


## The spec of landscape `map` from `map_seed` at `size` tiles (0: the preset's middle size), or
## null while generated skirmishes are off, or when it has no preset or is refused.
static func spec_for(map: StringName, map_seed: int, size: int = 0) -> MapSpec:
	if not GeneratedMatch.skirmish_enabled:
		return null
	var spec: MapSpec = GeneratedMatch.default_spec(map, map_seed)
	if spec != null and size > 0:
		spec = MapGen.spec_for(map_seed, map, size)
	return spec if spec != null and GeneratedMatch.problems(spec).is_empty() else null


## The first spec from `map_seed` on (at most `SEED_TRIES` seeds) whose map is made in the template
## of `map` for `player_side` (its picture is built on the way, `MapPreview.makes_map`), or null
## when generated skirmishes are off, the landscape has no preset or no seed in reach makes a map.
static func usable_spec(
	maps: MapCatalog, map: StringName, player_side: StringName, map_seed: int, size: int = 0
) -> MapSpec:
	var opponent_side: StringName = RENEW if player_side == FOSSIL else FOSSIL
	var path: String = maps.scenario_path(map, player_side, opponent_side)
	if path.is_empty():
		return null
	for step: int in SEED_TRIES:
		var spec: MapSpec = spec_for(map, (map_seed + step) & MapCode.SEED_MAX, size)
		if spec == null:
			return null
		if MapPreview.makes_map(path, spec):
			return spec
	return null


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
	if key == &"map":
		picker.choices_caption = tr(MapSelectText.CAP_SIZE)
		for id: StringName in offered_sizes():
			picker.choices.append(SkirmishPicker.Option.make(id, tr(SIZE_TEXT[id])))
		picker.choice = map_size
		picker.chose.connect(_on_size.bind(picker))
	stack.push(picker)


## A size in the MAP picker: the choice follows it, and so do the tiles' pictures.
func _on_size(id: StringName, picker: SkirmishPicker) -> void:
	map_size = id
	_refresh()
	picker.show_choice(id)
	for map: StringName in catalog.map_ids():
		picker.set_art(map, _map_art(map))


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
			option.art = _map_art(id)
		_:
			option.pips = LEVELS.find(id) + 1
	return option


## The picture of landscape `id` at the chosen size from the shown seed, for the chosen side.
func _map_art(id: StringName) -> Texture2D:
	var opponent: StringName = RENEW if side == FOSSIL else FOSSIL
	var path: String = catalog.scenario_path(id, side, opponent)
	if path == "":
		return null
	var spec: MapSpec = usable_spec(catalog, id, side, _map_seed, tiles_of(id, map_size))
	return MapPreview.texture_for_spec(path, spec)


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
	_way_for = Vector3(-1.0, -1.0, -1.0)  # A turn, a resize or a new scale: decide the offer anew.
	_tight = false  # Decided again from the page's own gaps.
	_two = two_panes(Vector2(room, page_room_px().y), get_viewport_rect().size)
	_summary.visible = _two  # One column: the steppers name it all, the size stands by the code.
	_show_code()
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
	# NEW MAP lines up with the MAP value plate: the caption and an arrow left of it, an arrow right.
	var step_gap: float = UiScale.dp(MenuStepper.GAP_DP)
	var arrow: float = UiScale.dp(MenuStepper.ARROW_DP.x)
	_new_map_pads[0].custom_minimum_size.x = caption_px + gap + step_gap + arrow + step_gap
	_new_map_pads[1].custom_minimum_size.x = step_gap + arrow
	var icon: int = roundi(UiScale.dp(NEW_MAP_ICON_DP))
	_new_map.add_theme_constant_override("icon_max_width", icon)
	_fit_later()


## Two panes where the width holds both (`PANES_DP`) and the page is not taller than it is wide
## (plan row 180a); `page` is the measured page room, `frame` the viewport, read while the page
## has no height yet.
static func two_panes(page: Vector2, frame: Vector2) -> bool:
	var shape: Vector2 = page if page.y > 0.0 else frame
	return page.x >= UiScale.dp(PANES_DP) and shape.x >= shape.y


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
	var lines: float = _summary_px(_summary.text, wide) if _two else -gap  # One column: none.
	_summary.custom_minimum_size.y = maxf(lines, 0.0)
	var others: float = column_px(_title) + lines + gap  # P897: the title's row and its gap.
	if _code_row.visible:
		others += _code_row.get_combined_minimum_size().y + gap
	var frame: Vector2 = _slot.get_combined_minimum_size() - _preview.custom_minimum_size
	var room: Vector2 = page_room_px()
	var key: Vector3 = Vector3(room.x, room.y, 1.0 if _two else 0.0)
	if key != _way_for:
		_way_for = key
		_tight = false  # P897: START's footer bar can change the room after `_apply`; so the
		for box: BoxContainer in [_left, _right, _rows]:  # columns are measured at the page's gaps.
			box.add_theme_constant_override("separation", roundi(gap))
		_give_way(wide, frame.y, _right_without_offer(), gap)
	var right: float = _right_without_offer()
	var right_gap: float = _right.get_theme_constant("separation")
	if not _two:
		others += right + gap
		if _offer_slot.visible:
			others += offer.held_px() + right_gap
	var high: float = page_room_px().y - others - frame.y
	var most: float = UiScale.dp(PREVIEW_MAX_DP if _two else STACKED_MAX_DP)
	high = minf(minf(high, (wide - frame.x) / _aspect), most)
	high = maxf(high, UiScale.dp(PREVIEW_MIN_DP))
	var want: Vector2 = Vector2(high * _aspect, high)
	if not want.is_equal_approx(_preview.custom_minimum_size):
		_preview.custom_minimum_size = want


## The right pane's height without the credits offer's slot (and its gap), whatever it shows now.
func _right_without_offer() -> float:
	var right: float = _right.get_combined_minimum_size().y
	if _offer_slot.visible:
		right -= _offer_slot.get_combined_minimum_size().y + _right.get_theme_constant("separation")
	return right


## The height of `text` in the summary's font, wrapped at `wide` px, with its line spacing.
func _summary_px(text: String, wide: float) -> float:
	var font: Font = _summary.get_theme_font("font")
	var size: int = _summary.get_theme_font_size("font_size")
	var block: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide, size).y
	var count: float = roundf(block / font.get_height(size))
	return block + (count - 1.0) * _summary.get_theme_constant("line_spacing")


## P698c (Michael, 2026-12-15, choices A and C): where the page is too short for the NEW MAP
## plate and the credits offer at the page's gaps, the right column's gaps close to TIGHT_GAP_DP
## (A); where even that is too short, the offer gives way (`StartCreditsOffer.no_room`) at the
## page's gaps (C), unless the right column alone is too tall at them (row 175: web_phone_small
## sideways, three rows and NEW MAP at 12 dp over a 545 px room), when its gaps close as well.
## A function of the screen alone (lens 2 of #1189): `_fit` decides only when the page room or the
## pane mode changes, never on a choice, and against the layout's worst case over every choice: the
## longest summary of any side, map, size and level, the code line and the NEW MAP plate both shown.
## Two panes: the right pane with the offer against the room; one column: everything with the offer
## and the picture at its least. `right` is the right pane without the offer, measured at the
## page's gaps (`_apply` set them), and `frame_px` the picture frame's own height.
func _give_way(wide: float, frame_px: float, right: float, gap: float) -> void:
	if not _new_map_row.visible:
		right += _new_map_row.get_combined_minimum_size().y + gap
	var tight: float = UiScale.dp(TIGHT_GAP_DP)
	var steps: float = maxf(_rows.get_child_count() - 1.0, 0.0)  # The gaps between the rows.
	var column_high: float = 0.0
	if not _two:
		column_high = column_px(_title)  # P897: the title's row and gap; no summary (180a).
		column_high += _worst_code_px() + gap + frame_px + gap
	var roomy: bool = _offer_fits(column_high, right, gap)
	var kept: bool = not roomy and _offer_fits(column_high, right - steps * (gap - tight), tight)
	offer.no_room = not roomy and not kept
	_tight = kept or (offer.no_room and not _fits(column_high, right, 0.0))
	if _two and _left_px(wide, frame_px) + 3.0 * gap > page_room_px().y + 0.5:
		# P897: the back link makes the title's row 48 dp; where the left pane is too tall even at
		# its least picture (web_phone_small sideways), its own gaps close too.
		_left.add_theme_constant_override("separation", roundi(tight))
		_fit_later()
	if _tight:
		var px: int = roundi(tight)
		_rows.add_theme_constant_override("separation", px)
		_right.add_theme_constant_override("separation", px)
		_fit_later()  # The picture takes the room the gaps gave back.


## The left pane without its three gaps, in the worst case: the title's row (with the back link),
## the picture at its least in its frame, the code line and the longest summary.
func _left_px(wide: float, frame_px: float) -> float:
	var head: float = column_px(_title) - float(column.get_theme_constant(&"separation"))
	var code: float = _code_row.get_combined_minimum_size().y
	return head + frame_px + UiScale.dp(PREVIEW_MIN_DP) + code + _worst_summary_px(wide)


## Whether the offer fits under a right column of `right` px whose gaps are `right_gap` px: the
## right pane against the room (two panes), or `column_high` (the rest of the one column, without
## the picture) with it and the picture at its least.
func _offer_fits(column_high: float, right: float, right_gap: float) -> bool:
	return _fits(column_high, right, offer.held_px() + right_gap)


## Whether a right column of `right` px with `more` px under it fits: the right pane against the
## room (two panes), or with `column_high` and the picture at its least (one column).
func _fits(column_high: float, right: float, more: float) -> bool:
	var need: float = right + more
	if not _two:
		need += column_high + UiScale.dp(PREVIEW_MIN_DP)
	return need <= page_room_px().y + 0.5


## The code line's height with its longest size word (one column, 180a): one line of its face.
func _worst_code_px() -> float:
	return maxf(
		_code_row.get_combined_minimum_size().y,
		_code.get_theme_font("font").get_height(_code.get_theme_font_size("font_size"))
	)


## The summary's height at `wide` px for its longest text over every side, map, size and level.
func _worst_summary_px(wide: float) -> float:
	var most: float = 0.0
	for side_id: StringName in SIDES:
		for map: StringName in catalog.map_ids():
			for level_id: StringName in LEVELS:
				var words: Array = [_word(&"side", side_id), _word(&"map", map)]
				var level_word: String = _word(&"level", level_id)
				most = maxf(
					most, _summary_px(tr(MapSelectText.SUMMARY) % (words + [level_word]), wide)
				)
				for size_id: StringName in SIZE_TEXT:
					var sized: Array = words + [tr(SIZE_TEXT[size_id]), level_word]
					most = maxf(most, _summary_px(tr(MapSelectText.SUMMARY_SIZED) % sized, wide))
	return most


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


## The line under the picture: the map code, to show and share (information, not a setting;
## entering one is a later step, ADR 0055 question 13). Shown while a generated map has a code.
func _build_code_row(parent: Control) -> void:
	_code_row = BoxContainer.new()
	_code_row.name = &"MapCodeRow"
	parent.add_child(_code_row)
	_code = Label.new()
	_code.name = &"MapCode"
	_code.theme_type_variation = &"MenuEyebrow"
	_code.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_code_row.add_child(_code)


## NEW MAP (P698c, Michael 2026-12-14, choice A): a plate directly under the MAP row, exactly as
## wide as the MAP value plate (pads stand where the caption and the arrows are), 48 dp high, in
## the value plate's look with an amber outline (`MenuItemAccent`) and the circular-arrow glyph, so
## it reads as part of the map choice. Shown while maps are generated, also with no usable seed in
## reach, so a tap can draw the next seed.
func _build_new_map_row(parent: Control) -> void:
	_new_map_row = HBoxContainer.new()
	_new_map_row.name = &"NewMapRow"
	_new_map_row.add_theme_constant_override("separation", 0)
	parent.add_child(_new_map_row)
	for _pad: int in 2:
		var pad: Control = Control.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_new_map_pads.append(pad)
	_new_map_row.add_child(_new_map_pads[0])
	_new_map = Button.new()
	_new_map.name = &"NewMapButton"
	_new_map.theme_type_variation = &"MenuItemAccent"
	_new_map.text = tr(MapSelectText.NEW_MAP)
	_new_map.icon = NEW_MAP_ICON
	_new_map.expand_icon = true
	_new_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = BUTTON_DP
	_new_map.add_child(floor_dp)
	_new_map.pressed.connect(new_map)
	_new_map_row.add_child(_new_map)
	_new_map_row.add_child(_new_map_pads[1])


## Shows the picture of the chosen map for the chosen side (the team colours follow the side).
func _show_preview() -> void:
	var opponent_side: StringName = RENEW if side == FOSSIL else FOSSIL
	var path: String = catalog.scenario_path(map_id, side, opponent_side)
	_spec = usable_spec(catalog, map_id, side, _map_seed, size_tiles())
	# The line stands while maps are generated, so NEW MAP can leave a run of refused seeds; the
	# code only while there is a generated map to name.
	_new_map_row.visible = spec_for(map_id, _map_seed, size_tiles()) != null
	_code_row.visible = _spec != null
	_show_code()
	_new_map.disabled = _starting
	var texture: ImageTexture = (
		MapPreview.texture_for_spec(path, _spec) if not path.is_empty() else null
	)
	_preview.texture = texture
	_aspect = 1.0 if texture == null else float(texture.get_width()) / texture.get_height()
	_preview_dim.visible = map_id != &"" and not _can_start()  # A locked map or level.
	_fit_later()


## The map code; in one column with its size word too (180a), since no summary names the size.
func _show_code() -> void:
	if _code == null:
		return
	var code: String = MapCode.encode(_spec) if _spec != null else ""
	if not _two and not code.is_empty():
		code = tr(MapSelectText.CODE_SIZED) % [code, tr(SIZE_TEXT[map_size])]
	_code.text = code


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
	if _spec != null:
		var size_word: String = tr(SIZE_TEXT[map_size])
		_summary.text = (
			tr(MapSelectText.SUMMARY_SIZED) % [side_word, map_word, size_word, level_word]
		)
	else:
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
