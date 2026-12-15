class_name MissionBriefing
extends MenuScreen
## The mission briefing (ADR 0056 section 14, plan rows P709 and NS15, ADR 0066): a tap on an open
## row of the Missions screen pushes it; START MISSION (the one primary action) starts the mission
## through `MenuFlow.start_mission`, once, and the back link returns to the list. Two tabs on a
## `MenuTabs` row, so it never scrolls:
## - MAP & GOALS: the map (Michael's "ret" of 2026-12-01: where you start, where you go, what the
##   picture is): the quiet ground (`MapPreview.quiet`) with the areas the shown objectives name
##   outlined, never a hidden objective's area, an item or a holding site, and over it
##   `BriefingMap`: a "YOU" and an "ENEMY" pin at the starts, a numbered badge on each place (the
##   same number in front of that objective in the list; an objective with no place has none) and
##   a dashed line from YOU to badge 1; beside it (under it upright) the mission's title and hook
##   and the objectives the player is told at the start (primary, then the conditions, then BONUS),
##   each with its glyph and its word as on the card. Sideways the picture is a square as tall as
##   the room under the tabs (at most 46 % of the safe width); upright up to the column's width
##   and 40 % of the visible height, so a tablet's is no thumbnail.
## - BRIEFING: the player's side and the enemy's (emblem and name, "You" and "Enemy") and, once
##   won, the best stars ("2/3") and the best time; beside them (under them upright) the side's
##   commander over the briefing text (`mission.<id>.brief`, shown once it has words) and the
##   chapter's title and hook (moved here from the Missions screen), on a `PagedText` that the
##   footer pager turns when it is longer than the room.
## START fills the footer bar (the back link is in the top bar, P897) on both tabs
## (the look Michael approved, 2026-12-01). Its words and the best time's are in
## `data/missions/text_en.tres`. No ad is asked for here (ADR 0056 section 16).

const GLYPHS: String = "res://assets/art/svg/icons/%s.svg"
const STAR_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_star.svg")
const EMBLEMS: Dictionary[StringName, Texture2D] = MissionsScreen.EMBLEMS
const SIDE_WORDS: Dictionary[StringName, StringName] = MissionsScreen.SIDE_WORDS
const TOKENS: StringName = &"HudTokens"
const BEST_TIME: StringName = &"mission.briefing.best_time"  ## "Best time %d:%02d".
const START_MISSION: StringName = &"mission.briefing.start"
const TAB_GOALS: String = "MAP & GOALS"
const TAB_BRIEF: String = "BRIEFING"
## The NS5 mockup's footer: 48 dp (64 before NS15) leaves MAP & GOALS its room sideways.
const START_DP: Vector2 = Vector2(0.0, 48.0)
const PREVIEW_DP: float = 200.0  ## The picture's least side; it grows to the room it has.
const WIDE_SHARE: float = 0.46  ## Sideways the picture is at most this share of the safe width.
const TALL_SHARE: float = 0.4  ## Upright it is at most this share of the visible height.
const GLYPH_DP: float = 22.0
const LIST_PIN_DP: float = 10.0  ## The list's badge: 24 dp across, so an objective line is 24 dp.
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

## The tab row and its two panes (MAP & GOALS, BRIEFING).
var tabs: MenuTabs
var panes: Array[BoxContainer] = []
## The BRIEFING tab's text: the commander's briefing and the chapter's hook, paged.
var brief_text: PagedText

var _body: BoxContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _brief_left: VBoxContainer
var _sides: BoxContainer
var _commander: Label
var _preview: TextureRect
var _start: Button
var _starting: bool = false
var _wide: bool = false


func _ready() -> void:
	top_left = true  # The tabs stand at the top left, as a `MenuLevel`'s title does.
	super()
	MissionText.register()
	MapSelectText.register()
	MainMenuText.register()
	ResultText.register()
	var rules: MissionRulesDef = _scenario().mission if _scenario() != null else null
	tabs = MenuTabs.new()
	tabs.name = &"Tabs"
	column.add_child(tabs)
	tabs.set_tabs(PackedStringArray([tr(TAB_GOALS), tr(TAB_BRIEF)]))  # Words only, as Settings'.
	share_top_row(tabs)  # P897: the tabs stand right of the back link where they fit.
	_body = _pane(&"Goals")
	_left = _part(_body, false)
	_right = _part(_body, true)
	_build_preview(rules)
	_label(_right, tr(def.text_key("title")).to_upper(), &"CapsTitle").name = &"Title"
	_words(_right, def.text_key("hook"), &"").name = &"Hook"
	_build_objectives(rules)
	var brief: BoxContainer = _pane(&"Brief")
	_brief_left = _part(brief, false)
	var brief_right: VBoxContainer = _part(brief, true)
	_build_sides()
	_build_best()
	var commander: StringName = StringName("mission.commander.%s.name" % def.side)
	_commander = _words(brief_right, commander, &"CapsTitle")
	_commander.name = &"Commander"
	brief_text = PagedText.new()
	brief_text.name = &"BriefText"
	brief_text.title_variation = &"MenuEyebrow"
	brief_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brief_right.add_child(brief_text)
	brief_text.set_blocks(_brief_blocks())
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
	footer_row.add_child(_start)
	tabs.tab_changed.connect(_show_tab)
	brief_text.page_changed.connect(_on_page_changed)
	for part: Control in [tabs, _brief_left, _commander]:
		part.minimum_size_changed.connect(_feed_brief)  # Text and turns settle a frame late.
	_apply()
	_show_tab(0)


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


## The whole safe width; sideways the picture left of the goals and the sides left of the text,
## upright one column each.
func _apply() -> void:
	super()
	if _body == null or _start == null:
		return
	_wide = not HudLayout.is_portrait()
	column.custom_minimum_size.x = column_room_px()
	var gap: int = roundi(UiScale.dp(GAP_DP))
	for pane: BoxContainer in panes:
		pane.vertical = not _wide
		pane.add_theme_constant_override("separation", gap)
	_sides.vertical = _wide  # Sideways the two sides stand one over the other.
	for box: BoxContainer in [_left, _right, _brief_left, _sides]:
		box.add_theme_constant_override("separation", gap)
	_feed_brief()
	_size_preview.call_deferred()  # After the layout: it reads the room the tabs leave.


## The room the briefing text may fill: sideways the width right of the sides.
func page_room_px() -> Vector2:
	var room: Vector2 = super()
	if _wide and _brief_left != null:
		var left: float = _brief_left.get_combined_minimum_size().x + UiScale.dp(GAP_DP)
		room.x = maxf(room.x - left, 0.0)
	return room


## Shows the pane of tab `index`; BRIEFING takes the pager, shown while its text has 2+ pages.
func _show_tab(index: int) -> void:
	for at: int in panes.size():
		panes[at].visible = at == index
	if index == 1:
		bind_pager(brief_text, _brief_reserved_px())
		show_page(brief_text.page(), brief_text.pages())
	_on_page_changed(brief_text.page(), brief_text.pages())


func _on_page_changed(_page: int, pages: int) -> void:
	pager.visible = tabs.selected == 1 and pages > 1


## The height over the briefing text inside the room: the tabs, upright the sides and the best,
## and the commander's name, each with its gap.
func _brief_reserved_px() -> float:
	var gap: float = UiScale.dp(GAP_DP)
	var high: float = column_px(tabs)  # The tabs' row, with the link beside them where it fits.
	if not _wide:
		high += _brief_left.get_combined_minimum_size().y + gap
	if _commander.visible:
		high += _commander.get_combined_minimum_size().y + gap
	return high


func _feed_brief() -> void:
	if brief_text != null:
		brief_text.reserved_px = _brief_reserved_px()


## The text's blocks: the commander's briefing (once it has words), then the chapter's title and
## hook (the Missions screen's before NS15).
func _brief_blocks() -> Array[PagedText.Block]:
	var blocks: Array[PagedText.Block] = []
	var brief: String = tr(def.text_key("brief"))
	if brief != String(def.text_key("brief")):
		blocks.append(PagedText.Block.new("", brief))
	var chapter: MissionChapterDef = _chapter()
	if chapter != null:
		var title: String = tr(MissionText.chapter_key(chapter.number, "title")).to_upper()
		var hook_key: StringName = MissionText.chapter_key(chapter.number, "hook")
		if tr(hook_key) != String(hook_key):
			blocks.append(PagedText.Block.new(title, tr(hook_key)))
	return blocks


func _chapter() -> MissionChapterDef:
	var book: MissionBook = _progression().get(&"missions") as MissionBook
	var catalog: MissionCatalog = book.catalog if book != null else null
	return catalog.chapter_for_side(def.side) if catalog != null else null


## A tab's pane under the tabs (hidden until its tab opens).
func _pane(pane_name: StringName) -> BoxContainer:
	var pane: BoxContainer = BoxContainer.new()
	pane.name = pane_name
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(pane)
	panes.append(pane)
	return pane


## A column of a pane: the one at the right takes the rest of the width.
func _part(pane: BoxContainer, rest: bool) -> VBoxContainer:
	var part: VBoxContainer = VBoxContainer.new()
	if rest:
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.add_child(part)
	return part


## The picture's side: sideways the height between the title block and the footer (the scroll's
## visible height less where the body starts), at most `WIDE_SHARE` of the safe width; upright the
## column's width, at most `TALL_SHARE` of the visible height; never under `PREVIEW_DP`.
func _size_preview() -> void:
	if _preview == null or not is_inside_tree():
		return
	var gap: float = UiScale.dp(GAP_DP)
	var side: float = 0.0
	if _wide:
		var top: float = _body.global_position.y - column.global_position.y
		var frame: float = _preview.get_parent().get_theme_stylebox(&"panel").get_minimum_size().y
		var room: float = scroll.size.y - top - gap * 2.0 - frame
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
	_body.item_rect_changed.connect(_size_preview, CONNECT_DEFERRED)  # The tabs settled.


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
	_sides = BoxContainer.new()
	_sides.name = &"Sides"
	_brief_left.add_child(_sides)
	var enemy: StringName = MissionDef.SIDES[1 - MissionDef.SIDES.find(def.side)]
	for pair: Array in [[def.side, ResultText.YOU], [enemy, ResultText.ENEMY]]:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
		_sides.add_child(row)
		_glyph(row, EMBLEMS.get(pair[0]), EMBLEM_DP)
		var words: PackedStringArray = PackedStringArray([tr(pair[1]), tr(SIDE_WORDS[pair[0]])])
		_label(row, tr(MissionCardWords.SEPARATOR).join(words), &"", false)


## The objectives told at the start, primary first, then the conditions, then BONUS.
func _build_objectives(rules: MissionRulesDef) -> void:
	var list: VBoxContainer = VBoxContainer.new()
	list.name = &"Objectives"
	list.add_theme_constant_override("separation", 0)  # Lines of 24 dp (plan NS15's budget).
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
			var badge: NumberBadge = NumberBadge.new(number, LIST_PIN_DP)  # Kept, unnumbered too.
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
	_brief_left.add_child(row)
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
