class_name MissionBriefing
extends MenuScreen
## The mission briefing (ADR 0056 section 14, plan row P709): a tap on an open row of the Missions
## screen pushes it; START MISSION (the one primary action) starts the mission through
## `MenuFlow.start_mission`, once, and the back link returns to the list. It shows the mission's
## title and hook; the map (Michael's "ret" of 2026-12-01: where you start, where you go, what the
## picture is): the quiet ground (`MapPreview.quiet`) with the areas the shown objectives name
## outlined, never a hidden objective's area, an item or a holding site, and over it `BriefingMap`:
## a "YOU" and an "ENEMY" pin at the starts, a numbered badge on each place (the same number in
## front of that objective in the list; an objective with no place has none) and a dashed line from
## YOU to badge 1; the player's side and the enemy's (emblem and name, "You" and "Enemy"); the
## side's commander over the briefing text (`mission.<id>.brief`, shown once it has words); the
## objectives the player is told at the start (primary, then the conditions, then BONUS), each with
## its glyph and its word as on the card; and, once won, the best stars ("2/3") and the best time.
## Sideways the picture stands left of the words, a square as tall as the room under the title
## (at most 46 % of the safe width); upright one column, the picture up to the column's width and
## 40 % of the visible height, so a tablet's is no thumbnail. START stands in the footer bar beside
## the back link and fills the rest of the bar, in both orientations (the look Michael approved,
## 2026-12-01), so it is in view however far a long briefing scrolls. Its words and the best time's
## are in `data/missions/text_en.tres`. No ad is asked for here (ADR 0056 section 16).

const GLYPHS: String = "res://assets/art/svg/icons/%s.svg"
const STAR_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_star.svg")
const EMBLEMS: Dictionary[StringName, Texture2D] = MissionsScreen.EMBLEMS
const SIDE_WORDS: Dictionary[StringName, StringName] = MissionsScreen.SIDE_WORDS
const TOKENS: StringName = &"HudTokens"
const BEST_TIME: StringName = &"mission.briefing.best_time"  ## "Best time %d:%02d".
const START_MISSION: StringName = &"mission.briefing.start"
const START_DP: Vector2 = Vector2(0.0, 64.0)
const PREVIEW_DP: float = 200.0  ## The picture's least side; it grows to the room it has.
const WIDE_SHARE: float = 0.46  ## Sideways the picture is at most this share of the safe width.
const TALL_SHARE: float = 0.4  ## Upright it is at most this share of the visible height.
const GLYPH_DP: float = 22.0
const EMBLEM_DP: float = 28.0
const ROLE_ORDER: Array[int] = [
	MissionObjectiveDef.Role.PRIMARY,
	MissionObjectiveDef.Role.FAIL,
	MissionObjectiveDef.Role.BONUS,
]

## The mission shown; set before the screen is pushed.
var def: MissionDef
## Tests inject these; null means the autoloads (MenuFlow, Progression) and `def`'s scenario file.
var flow: Node = null
var progression: Node = null
var scenario: ScenarioDef = null

var _body: BoxContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _preview: TextureRect
var _start: Button
var _starting: bool = false
var _wide: bool = false


func _ready() -> void:
	super()
	MissionText.register()
	MapSelectText.register()
	MainMenuText.register()
	ResultText.register()
	var rules: MissionRulesDef = _scenario().mission if _scenario() != null else null
	_label(column, tr(def.text_key("title")).to_upper(), &"CapsTitle").name = &"Title"
	_body = BoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_body)
	_left = VBoxContainer.new()
	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(_left)
	_body.add_child(_right)
	_words(column, def.text_key("hook"), &"").name = &"Hook"
	column.move_child(_body, column.get_child_count() - 1)  # The hook stands over the body.
	_build_preview(rules)
	_build_sides()
	var commander: StringName = StringName("mission.commander.%s.name" % def.side)
	_words(_right, commander, &"CapsTitle").name = &"Commander"
	_words(_right, def.text_key("brief"), &"").name = &"Brief"
	_build_objectives(rules)
	_build_best()
	_start = Button.new()
	_start.name = &"StartButton"
	_start.theme_type_variation = &"MenuPrimary"
	_start.text = tr(START_MISSION)
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = START_DP
	_start.add_child(floor_dp)
	_start.pressed.connect(_on_start)
	use_footer()
	hint_label.visible = false  # START takes the bar's free width.
	back_link.get_parent().add_child(_start)
	_apply()


func screen_name() -> String:
	return tr(def.text_key("title")).to_upper() if def != null else ""


## Back does nothing while the mission starts.
func on_back() -> bool:
	return _starting


## START: the flow starts the mission (it may wait for a late ad to close); a second tap waits.
func _on_start() -> void:
	if _starting:
		return
	_starting = true
	_show_start()
	var error: Error = await _flow().call(&"start_mission", def)
	if error != OK:
		push_warning(
			"MissionBriefing: mission %s did not start (%s)" % [def.id, error_string(error)]
		)
		_starting = false
		_show_start()


func _show_start() -> void:
	_start.text = tr(MapSelectText.STARTING) if _starting else tr(START_MISSION)
	_start.disabled = _starting
	UiWait.hold(_start, _starting)


## Sideways the whole safe width with the picture left of the words; upright the base column.
func _apply() -> void:
	super()
	if _body == null or _start == null:
		return
	_wide = not HudLayout.is_portrait()
	if _wide:
		column.custom_minimum_size.x = column_room_px()
	_body.vertical = not _wide
	var gap: int = roundi(UiScale.dp(GAP_DP))
	for box: BoxContainer in [_body, _left, _right]:
		box.add_theme_constant_override("separation", gap)
	_size_preview.call_deferred()  # After the layout: it reads the room the title leaves.


## The picture's side: sideways the height between the title block and the footer (the scroll's
## visible height less where the body starts), at most `WIDE_SHARE` of the safe width; upright the
## column's width, at most `TALL_SHARE` of the visible height; never under `PREVIEW_DP`.
func _size_preview() -> void:
	if _preview == null or not is_inside_tree():
		return
	var gap: float = UiScale.dp(GAP_DP)
	var side: float = 0.0
	if _wide:
		var room: float = scroll.size.y - _body.position.y - gap * 2.0
		side = minf(room, column_room_px() * WIDE_SHARE)
	else:
		side = minf(column.size.x * 0.9, scroll.size.y * TALL_SHARE)
	side = maxf(side, UiScale.dp(PREVIEW_DP))
	if not is_equal_approx(_preview.custom_minimum_size.x, side):
		_preview.custom_minimum_size = Vector2(side, side)


func _build_preview(rules: MissionRulesDef) -> void:
	var image: Image = _map_image()
	if image == null:
		return
	var areas: Array[Rect2i] = []
	for area: MissionAreaDef in rules.areas if rules != null else []:
		if area.id in shown_areas(rules):
			areas.append(Rect2i(area.origin_tile, area.size_tiles))
	var slot: PanelContainer = PanelContainer.new()
	slot.name = &"MapPreviewSlot"
	slot.theme_type_variation = &"MenuMapPreview"
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_child(slot)
	_preview = TextureRect.new()
	_preview.name = &"MapPreview"
	_preview.texture = MapPreview.with_areas(MapPreview.quiet(image), areas)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(_preview)
	_preview.add_child(_labels(rules))
	scroll.resized.connect(_size_preview, CONNECT_DEFERRED)
	_body.item_rect_changed.connect(_size_preview, CONNECT_DEFERRED)  # The hook's wrap settled.


## The map's labels: the starts (yours first, "YOU", then "ENEMY") and a badge per place of each
## numbered objective, the dashed line to badge 1's first place when it is a primary's.
func _labels(rules: MissionRulesDef) -> BriefingMap:
	var labels: BriefingMap = BriefingMap.new()
	var played: ScenarioDef = _scenario()
	labels.cells = played.map.size_tiles()
	var found: Dictionary[int, Vector2i] = MapPreview.starts(played)
	var owners: Array = found.keys()
	owners.erase(played.local_player)
	owners.push_front(played.local_player)
	for owner: int in owners:
		if not found.has(owner):
			continue
		var tag: String = tr(ResultText.YOU if owner == played.local_player else ResultText.ENEMY)
		(
			labels
			. starts
			. append(
				{
					"cell": Vector2(found[owner]) + Vector2.ONE * 0.5,
					"colour": MapPreview.mark_colour(played, owner),
					"tag": tag.to_upper(),
				}
			)
		)
	var objectives: Array[MissionObjectiveDef] = numbered(rules)
	for number: int in objectives.size():
		for id: StringName in [objectives[number].area] + objectives[number].areas:
			for area: MissionAreaDef in rules.areas:
				if area.id == id:
					var middle: Vector2 = Vector2(area.origin_tile) + Vector2(area.size_tiles) * 0.5
					labels.places.append({"cell": middle, "number": number + 1})
	var first_primary: bool = (
		not objectives.is_empty() and objectives[0].role == MissionObjectiveDef.Role.PRIMARY
	)
	labels.route_to = 0 if first_primary and not labels.places.is_empty() else -1
	return labels


## The objectives with a place (an area) in the list's order, the shown ones only: objective `i` of
## the result wears number `i + 1`, on the map and in the list.
static func numbered(rules: MissionRulesDef) -> Array[MissionObjectiveDef]:
	var found: Array[MissionObjectiveDef] = []
	for role: int in ROLE_ORDER:
		for objective: MissionObjectiveDef in rules.objectives if rules != null else []:
			if objective.role != role or objective.starts_hidden:
				continue
			if objective.area != &"" or not objective.areas.is_empty():
				found.append(objective)
	return found


## The ids of the areas the objectives shown at the start name (never a hidden one's).
static func shown_areas(rules: MissionRulesDef) -> Array[StringName]:
	var found: Array[StringName] = []
	for objective: MissionObjectiveDef in rules.objectives if rules != null else []:
		if objective.starts_hidden:
			continue
		var ids: Array[StringName] = [objective.area]
		if objective.kind == MissionObjectiveDef.Kind.VISIT:  # MissionLoad keeps no other's.
			ids.append_array(objective.areas)
		for id: StringName in ids:
			if id != &"" and not found.has(id):
				found.append(id)
	return found


## The player's side and the enemy's: emblem, name and "You" / "Enemy".
func _build_sides() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = &"Sides"
	row.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_right.add_child(row)
	var enemy: StringName = MissionDef.SIDES[1 - MissionDef.SIDES.find(def.side)]
	for pair: Array in [[def.side, ResultText.YOU], [enemy, ResultText.ENEMY]]:
		_glyph(row, EMBLEMS.get(pair[0]), EMBLEM_DP)
		var words: PackedStringArray = PackedStringArray([tr(pair[1]), tr(SIDE_WORDS[pair[0]])])
		_label(row, tr(MissionCardWords.SEPARATOR).join(words), &"", false)


## The objectives told at the start, primary first, then the conditions, then BONUS.
func _build_objectives(rules: MissionRulesDef) -> void:
	var list: VBoxContainer = VBoxContainer.new()
	list.name = &"Objectives"
	_right.add_child(list)
	var numbers: Array[MissionObjectiveDef] = numbered(rules)
	for role: int in ROLE_ORDER:
		for objective: MissionObjectiveDef in rules.objectives if rules != null else []:
			if objective.role != role or objective.starts_hidden:
				continue
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
			list.add_child(row)
			var number: int = numbers.find(objective) + 1
			var badge: NumberBadge = NumberBadge.new(number)  # Its room kept, unnumbered too.
			badge.name = StringName("Number%d" % number)
			badge.visible = true
			badge.modulate.a = float(number > 0)
			row.add_child(badge)
			var bonus: bool = role == MissionObjectiveDef.Role.BONUS
			_glyph(row, load(GLYPHS % ("glyph_star" if bonus else "glyph_objective")), GLYPH_DP)
			var text: String = tr(String(objective.text_key))
			if bonus:
				var parts: PackedStringArray = PackedStringArray([tr(MissionCardWords.BONUS), text])
				text = tr(MissionCardWords.SEPARATOR).join(parts)
			_label(row, text, &"").size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Once won: the best stars, lit, with "2/3", and the best time.
@warning_ignore("integer_division")
func _build_best() -> void:
	var book: MissionBook = _progression().get(&"missions") as MissionBook
	if book == null or not book.is_won(def.id):
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.name = &"Best"
	row.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_right.add_child(row)
	var stars: int = book.stars(def.id)
	for index: int in MissionDef.MAX_STARS:
		var star: TextureRect = _glyph(row, STAR_ART, GLYPH_DP)
		star.modulate = star.get_theme_color(&"money" if index < stars else &"text_mute", TOKENS)
	_label(row, tr(MissionsScreen.COUNT) % [stars, MissionDef.MAX_STARS], &"MenuLockNote", false)
	var seconds: int = book.best_ticks(def.id) / Sim.TICK_RATE
	if seconds > 0:
		var time: String = tr(BEST_TIME) % [seconds / 60, seconds % 60]
		_label(row, time, &"MenuLockNote", false).name = &"BestTime"


## Words under key `key`, or none when the key has no words yet (a label that stays hidden).
func _words(parent: Control, key: Variant, look: StringName) -> Label:
	var text: String = tr(String(key))
	var label: Label = _label(parent, text, look)
	label.visible = text != String(key)
	return label


## A label of `look`; `wrap` only where it has a width of its own (a line in a row of glyphs does
## not: it would wrap to one letter a line).
func _label(parent: Control, text: String, look: StringName, wrap: bool = true) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = look
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label


func _glyph(parent: Control, art: Texture2D, dp: float) -> TextureRect:
	var glyph: TextureRect = TextureRect.new()
	glyph.texture = art
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = Vector2(dp, dp)
	glyph.add_child(floor_dp)
	parent.add_child(glyph)
	return glyph


func _scenario() -> ScenarioDef:
	if scenario == null and def != null and ResourceLoader.exists(def.scenario_path):
		scenario = load(def.scenario_path) as ScenarioDef
	return scenario


func _map_image() -> Image:
	if _scenario() == null:
		return null
	return MapPreview.build(_scenario(), false)  # The starts are the labels' pins.


func _flow() -> Node:
	return flow if flow != null else MenuFlow


func _progression() -> Node:
	return progression if progression != null else Progression
