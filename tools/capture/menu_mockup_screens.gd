extends RefCounted
## Developer tool (plan row NS5, no-scroll menus): the content of the menu mockups, one static
## builder per screen. Each takes the mockup screen (a real `MenuScreen` frame) and adds the
## proposed layout of `docs/plans/2026-12-07-no-scroll-menus.md` section 2 with the real theme, real
## fonts and real words from `data/` and the translation tables. They are stubs: no route, no
## Command, no save. Michael's answers of 2026-12-07 are what they draw: CONTINUE / PLAY / MORE,
## paged long text, Settings tabs, Skirmish steppers, the one scroll of the licence texts.
## Not part of the game: `tools/capture/` is left out of every export.

const Kit: GDScript = preload("res://tools/capture/menu_mockup_kit.gd")
const MAP_PATH: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const MISSION_CATALOG: String = "res://data/missions/catalog.tres"
const PROGRESSION: String = "res://data/meta/progression.tres"
const HELP: String = "res://data/help/how_to_play.tres"
const GLYPHS: String = "res://assets/art/svg/icons/%s.svg"
const SHOWN_MISSION: StringName = &"c1m3"  ## The next mission, whose briefing is shown.
const MOCK_RANK: int = 3
const MOCK_XP: int = 330
const WIDE_LIST_DP: float = 400.0  ## A list's column, where the room is wider.
const SETTINGS_DP: float = 0.0
const LICENCE_ROWS: int = 8  ## Entries a page of the licence list holds (plan section 2).
const BAR_DP: float = 10.0  ## The licence text's scroll bar (Michael's exception 5b: 8 dp or more).
const HOW_PAGES: Dictionary[bool, int] = {false: 5, true: 4}  ## Camera: plan table, L and P.


static func register_words() -> void:
	MenuText.register()
	MainMenuText.register()
	MapSelectText.register()
	MissionText.register()
	ResultText.register()
	RankText.register()


## The column's width in px, and the room a title takes beside tabs sideways (0 upright).
static func _room(s: MenuScreen) -> float:
	return (
		s.column_room_px() if s.get(&"width_dp") == 0.0 else UiScale.dp(float(s.get(&"width_dp")))
	)


static func _beside(title_dp: float) -> float:
	return 0.0 if is_upright() else UiScale.dp(title_dp + Kit.GAP_DP)


static func is_upright() -> bool:
	return HudLayout.is_portrait()


## A BoxContainer that is a row sideways and a column upright, in `parent`.
static func panes(parent: Node, gap: float = Kit.GAP_DP) -> BoxContainer:
	var host: BoxContainer = BoxContainer.new()
	host.vertical = is_upright()
	host.add_theme_constant_override("separation", roundi(UiScale.dp(gap)))
	parent.add_child(host)
	return host


# --- Main menu and the two levels -------------------------------------------------------------


static func main_menu(s: MenuScreen) -> void:
	register_words()
	var host: BoxContainer = panes(s.column)
	var head: VBoxContainer = Kit.vbox(host)
	if not is_upright():
		head.custom_minimum_size.x = UiScale.dp(290.0)
	Kit.label(head, s.tr(MainMenuText.TITLE), &"MenuTitle")
	Kit.label(head, s.tr(MainMenuText.TAGLINE).to_upper(), &"MenuEyebrow", true)
	Kit.sides_row(
		head, s.tr(MainMenuText.SIDE_FOSSIL), s.tr(MainMenuText.SIDE_RENEW), s.tr(MainMenuText.VS)
	)
	var items: VBoxContainer = Kit.vbox(host)
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.row_item(items, s.tr(MainMenuText.CONTINUE), "", "01", true, Kit.TOUCH_DP)
	Kit.row_item(items, "PLAY", "", "02", false, Kit.TOUCH_DP)
	Kit.row_item(items, "MORE", "", "03", false, Kit.TOUCH_DP)
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	var line: String = (
		s.tr(MainMenuText.VERSION) % version if version != "" else s.tr(MainMenuText.COPYRIGHT)
	)
	var holder: Node = s.column if is_upright() else head
	Kit.label(holder, line, &"PauseMuted")
	_profile_line(s)


## The commander's line in the footer bar (it opens Rank).
static func _profile_line(s: MenuScreen) -> void:
	var def: ProgressionDef = load(PROGRESSION) as ProgressionDef
	var xp: String = s.tr(MainMenuText.XP) % [MOCK_XP, def.rank_xp[MOCK_RANK]]
	var profile: Button = Button.new()
	profile.theme_type_variation = &"MenuProfile"
	profile.alignment = HORIZONTAL_ALIGNMENT_LEFT
	profile.clip_text = true
	profile.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	profile.text = s.tr(MainMenuText.PROFILE) % [MOCK_RANK, xp]
	profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.floor_dp(profile, 0.0, Kit.TOUCH_DP)
	s.footer.get_child(0).add_child(profile)


static func play_level(s: MenuScreen) -> void:
	register_words()
	s.set(&"width_dp", WIDE_LIST_DP)
	Kit.title(s.column, "PLAY")
	var rows: VBoxContainer = Kit.vbox(s.column)
	Kit.row_item(rows, s.tr(MainMenuText.MISSIONS), "2 / 12 done", "01", true, 64.0)
	Kit.row_item(rows, s.tr(MainMenuText.SKIRMISH), "You against the computer", "02", false, 64.0)
	var lessons: int = TutorialStart.ORDER.size()
	Kit.row_item(rows, s.tr(MainMenuText.TUTORIAL), "%d lessons" % lessons, "03", false, 64.0)


static func more_level(s: MenuScreen) -> void:
	register_words()
	s.set(&"width_dp", WIDE_LIST_DP)
	Kit.title(s.column, "MORE")
	var def: ProgressionDef = load(PROGRESSION) as ProgressionDef
	var rank: String = s.tr(MainMenuText.RANK_HINT) % def.rank_titles[MOCK_RANK - 1].to_upper()
	var rows: VBoxContainer = Kit.vbox(s.column)
	Kit.row_item(rows, rank, "", "01", true, Kit.TOUCH_DP)
	Kit.row_item(rows, s.tr(MainMenuText.HOW_TO_PLAY), "", "02", false, Kit.TOUCH_DP)
	Kit.row_item(rows, s.tr(MainMenuText.SETTINGS), "", "03", false, Kit.TOUCH_DP)
	Kit.row_item(rows, "CREDITS & LICENCES", "", "04", false, Kit.TOUCH_DP)


# --- Skirmish and Settings --------------------------------------------------------------------


static func skirmish(s: MenuScreen) -> void:
	register_words()
	var host: BoxContainer = panes(s.column)
	var left: VBoxContainer = Kit.vbox(host, Kit.TIGHT_DP)
	if not is_upright():
		left.custom_minimum_size.x = UiScale.dp(232.0)
	Kit.title(left, s.tr(MapSelectText.TITLE))
	var side: String = s.tr(MapSelectText.SIDE_FOSSIL)
	var map_name: String = (load(MapCatalog.DEFAULT_PATH) as MapCatalog).title(&"kestrel_flats")
	var level: String = s.tr(MapSelectText.NORMAL)
	var picture: ImageTexture = MapPreview.texture_for(MAP_PATH)
	var slot: PanelContainer = Kit.map_slot(left, picture, 160.0 if is_upright() else 168.0)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var summary: String = s.tr(MapSelectText.SUMMARY) % [side, map_name.to_upper(), level]
	Kit.label(left, summary, &"MenuLockNote", true)
	var right: VBoxContainer = Kit.vbox(host)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_upright():
		right.add_theme_constant_override("separation", roundi(UiScale.dp(Kit.GAP_DP)))
	Kit.stepper(right, "SIDE", side, Kit.EMBLEMS[&"fossil"])
	Kit.stepper(right, "MAP", map_name.to_upper())
	Kit.stepper(right, "LEVEL", level)
	var ads: AdsSettingsDef = AdsSettingsDef.load_default()
	var offer: Button = Button.new()
	offer.theme_type_variation = &"CapsButton"
	offer.text = (ads.reward_credits_text % ads.reward_start_credits).to_upper()
	offer.clip_text = true
	offer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.floor_dp(offer, 0.0, Kit.TOUCH_DP)
	right.add_child(offer)
	_start_in_footer(s, s.tr(MapSelectText.START))


## START in the footer bar beside the back link, filling the rest of the bar.
static func _start_in_footer(s: MenuScreen, text: String) -> void:
	s.hint_label.visible = false
	var start: Button = Kit.primary(s.back_link.get_parent(), text, Kit.TOUCH_DP)
	start.name = &"StartButton"


static func settings(s: MenuScreen) -> void:
	register_words()
	s.set(&"width_dp", SETTINGS_DP)
	Kit.title(s.column, "SETTINGS")
	var words: Array[String] = ["SOUND", "VOICES", "GAME", "ACCOUNT"]
	Kit.tabs(s.column, words, 0, [], _room(s))
	var rows: VBoxContainer = Kit.vbox(s.column)
	Kit.slider_row(rows, "SOUND", 7, 10)
	Kit.slider_row(rows, "MUSIC", 5, 10)
	var battle: Button = Kit.item(rows, "BATTLE MUSIC ›")
	battle.alignment = HORIZONTAL_ALIGNMENT_LEFT


# --- Missions and the briefing ----------------------------------------------------------------


static func missions(s: MenuScreen) -> void:
	register_words()
	var catalog: MissionCatalog = load(MISSION_CATALOG) as MissionCatalog
	var chapter: MissionChapterDef = catalog.chapter_for_side(&"fossil")
	var head: BoxContainer = panes(s.column, Kit.GAP_DP)
	var heading: Label = Kit.title(head, "MISSIONS")
	heading.custom_minimum_size.x = UiScale.dp(130.0)
	var gap_word: String = "\n" if is_upright() else "  "
	var words: Array[String] = ["IRONWARD" + gap_word + "2/6", "FACET" + gap_word + "0/6"]
	var icons: Array[Texture2D] = [Kit.EMBLEMS[&"fossil"], Kit.EMBLEMS[&"renew"]]
	var tabs: HBoxContainer = Kit.tabs(head, words, 0, icons, _room(s) - _beside(130.0))
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var chapter_title: String = s.tr(MissionText.chapter_key(chapter.number, "title")).to_upper()
	var line: Label = Kit.label(s.column, chapter_title, &"MenuStepTitle")
	line.custom_minimum_size.y = UiScale.dp(24.0)
	var cols: BoxContainer = panes(s.column, Kit.GAP_DP)
	cols.vertical = false  # Two columns of three sideways; upright below, one column of six.
	var count: int = chapter.missions.size()
	var half: int = ceili(count / 2.0)
	var left: VBoxContainer = Kit.vbox(cols, Kit.TIGHT_DP)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right: VBoxContainer = Kit.vbox(cols, Kit.TIGHT_DP)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index: int in count:
		var target: VBoxContainer = left if index < half or is_upright() else right
		_mission_row(s, target, chapter.missions[index], index)
	if is_upright():
		right.queue_free()


## One 56 dp mission row: two done (3 and 2 stars), the third next, the rest locked.
static func _mission_row(s: MenuScreen, parent: Node, def: MissionDef, index: int) -> void:
	var done: bool = index < 2
	var next: bool = index == 2
	var card: PanelContainer = PanelContainer.new()
	card.theme_type_variation = (
		&"MenuMapCardOn" if next else (&"MenuMapCard" if done else &"MenuMapCardLocked")
	)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.floor_dp(card, 0.0, 56.0)
	parent.add_child(card)
	_compact(card)
	var touch: Button = Button.new()
	touch.flat = true
	touch.theme_type_variation = &"CapsButton"
	card.add_child(touch)
	var inset: MarginContainer = MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		inset.add_theme_constant_override(
			"margin_" + side, roundi(UiScale.dp(6.0 if side in ["top", "bottom"] else 12.0))
		)
	card.add_child(inset)
	var content: HBoxContainer = Kit.hbox(inset, Kit.GAP_DP)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number: Label = Kit.label(content, "%02d" % def.place, &"MenuNumber")
	number.custom_minimum_size.x = UiScale.dp(Kit.NUMBER_DP)
	var words: VBoxContainer = VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(words)
	var name_look: StringName = &"MenuOptionName" if (done or next) else &"MenuOptionNameLocked"
	var title: Label = Kit.label(words, s.tr(def.text_key("title")).to_upper(), name_look)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var state: String = "NEXT" if next else ("DONE" if done else "LOCKED")
	if not done and not next:
		state = "Win mission %d first" % (def.place - 1)
	var note: Label = Kit.label(words, state, &"MenuLockNote")
	note.clip_text = true
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var end: HBoxContainer = Kit.hbox(content, 2.0)
	end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if done:
		var stars: int = 3 if index == 0 else 2
		for star_index: int in MissionDef.MAX_STARS:
			var star: TextureRect = Kit.glyph(end, Kit.STAR_ART, 16.0)
			star.modulate = (
				Color(0.96, 0.71, 0.33) if star_index < stars else Color(0.36, 0.45, 0.48)
			)
	elif next:
		Kit.label(end, "PLAY ›", &"MenuTag")
	else:
		Kit.glyph(end, Kit.LOCK_ART, 18.0)


## The card's frame without margins (the row keeps 6 dp above and below, 12 at the sides, inside
## it), so the whole 56 dp row is the touch target (NS14 adds this as a theme variation).
static func _compact(card: PanelContainer) -> void:
	var box: StyleBoxFlat = card.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	box.set_content_margin_all(0.0)
	card.add_theme_stylebox_override(&"panel", box)


static func briefing(s: MenuScreen, tab: int) -> void:
	register_words()
	var catalog: MissionCatalog = load(MISSION_CATALOG) as MissionCatalog
	var def: MissionDef = null
	for chapter: MissionChapterDef in catalog.chapters:
		for mission: MissionDef in chapter.missions:
			def = mission if mission.id == SHOWN_MISSION else def
	var scenario: ScenarioDef = load(def.scenario_path) as ScenarioDef
	var labels: Array[String] = ["MAP & GOALS", "BRIEFING"]
	Kit.tabs(s.column, labels, tab, [], _room(s))
	var host: BoxContainer = panes(s.column)
	_start_in_footer(s, s.tr(&"mission.briefing.start"))
	if tab == 0:
		_briefing_goals(s, host, def, scenario)
	else:
		_briefing_text(s, host, def)


static func _briefing_goals(
	s: MenuScreen, host: BoxContainer, def: MissionDef, scenario: ScenarioDef
) -> void:
	var rules: MissionRulesDef = scenario.mission
	var side: float = 216.0 if not is_upright() else 192.0
	var image: Image = MapPreview.build(scenario, false)
	var areas: Array[Rect2i] = []
	for area: MissionAreaDef in rules.areas:
		if area.id in MissionBriefing.shown_areas(rules):
			areas.append(Rect2i(area.origin_tile, area.size_tiles))
	var slot: PanelContainer = Kit.map_slot(
		host, MapPreview.with_areas(MapPreview.quiet(image), areas), side
	)
	var map: TextureRect = slot.get_child(0) as TextureRect
	map.add_child(_map_labels(s, scenario, rules))
	var words: VBoxContainer = Kit.vbox(host)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.title(words, s.tr(def.text_key("title")).to_upper())
	Kit.label(words, s.tr(def.text_key("hook")), &"", true)
	_objectives(s, words, rules)


## The map's pins and numbered badges, as the real briefing draws them.
static func _map_labels(s: MenuScreen, played: ScenarioDef, rules: MissionRulesDef) -> BriefingMap:
	var labels: BriefingMap = BriefingMap.new()
	labels.cells = played.map.size_tiles()
	var found: Dictionary[int, Vector2i] = MapPreview.starts(played)
	var owners: Array = found.keys()
	owners.erase(played.local_player)
	owners.push_front(played.local_player)
	for owner: int in owners:
		if not found.has(owner):
			continue
		var tag: String = s.tr(ResultText.YOU if owner == played.local_player else ResultText.ENEMY)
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
	var objectives: Array[MissionObjectiveDef] = MissionBriefing.numbered(rules)
	for number: int in objectives.size():
		for id: StringName in [objectives[number].area] + objectives[number].areas:
			for area: MissionAreaDef in rules.areas:
				if area.id == id:
					var middle: Vector2 = Vector2(area.origin_tile) + Vector2(area.size_tiles) * 0.5
					labels.places.append({"cell": middle, "number": number + 1})
	labels.route_to = 0 if not labels.places.is_empty() else -1
	return labels


## The objectives told at the start, primary first, then the conditions, then BONUS.
static func _objectives(s: MenuScreen, parent: Node, rules: MissionRulesDef) -> void:
	var list: VBoxContainer = Kit.vbox(parent, 4.0)
	var numbers: Array[MissionObjectiveDef] = MissionBriefing.numbered(rules)
	for role: int in MissionBriefing.ROLE_ORDER:
		for objective: MissionObjectiveDef in rules.objectives:
			if objective.role != role or objective.starts_hidden:
				continue
			var row: HBoxContainer = Kit.hbox(list, Kit.GAP_DP)
			var number: int = numbers.find(objective) + 1
			var badge: NumberBadge = NumberBadge.new(number)
			badge.visible = true
			badge.modulate.a = float(number > 0)
			row.add_child(badge)
			var bonus: bool = role == MissionObjectiveDef.Role.BONUS
			var art: Texture2D = load(GLYPHS % ("glyph_star" if bonus else "glyph_objective"))
			Kit.glyph(row, art, 22.0)
			var text: String = s.tr(String(objective.text_key))
			if bonus:
				text = "BONUS · " + text
			var line: Label = Kit.label(row, text, &"", true)
			line.clip_text = true
			line.autowrap_mode = TextServer.AUTOWRAP_OFF
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


static func _briefing_text(s: MenuScreen, host: BoxContainer, def: MissionDef) -> void:
	var left: VBoxContainer = Kit.vbox(host)
	if not is_upright():
		left.custom_minimum_size.x = UiScale.dp(210.0)
	var enemy: StringName = &"renew"
	var sides: BoxContainer = BoxContainer.new()
	sides.vertical = not is_upright()
	sides.add_theme_constant_override("separation", roundi(UiScale.dp(Kit.GAP_DP)))
	left.add_child(sides)
	for pair: Array in [[def.side, ResultText.YOU], [enemy, ResultText.ENEMY]]:
		var row: HBoxContainer = Kit.hbox(sides, Kit.GAP_DP)
		Kit.glyph(row, Kit.EMBLEMS[pair[0] as StringName], 28.0)
		var word: String = s.tr(
			MainMenuText.SIDE_FOSSIL if pair[0] == &"fossil" else MainMenuText.SIDE_RENEW
		)
		Kit.label(row, "%s · %s" % [s.tr(pair[1] as StringName), word])
	var best: HBoxContainer = Kit.hbox(left, Kit.GAP_DP)
	for index: int in MissionDef.MAX_STARS:
		var star: TextureRect = Kit.glyph(best, Kit.STAR_ART, 22.0)
		star.modulate = Color(0.96, 0.71, 0.33) if index < 2 else Color(0.36, 0.45, 0.48)
	Kit.label(best, "2/3", &"MenuLockNote")
	Kit.label(best, s.tr(&"mission.briefing.best_time") % [4, 38], &"MenuLockNote")
	var right: VBoxContainer = Kit.vbox(host)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.label(right, s.tr("mission.commander.%s.name" % def.side), &"CapsTitle")
	Kit.label(right, s.tr(def.text_key("brief")), &"", true)


# --- Rank, How to play, Licences --------------------------------------------------------------


static func rank(s: MenuScreen) -> void:
	register_words()
	s.set(&"width_dp", SETTINGS_DP)
	var def: ProgressionDef = load(PROGRESSION) as ProgressionDef
	Kit.title(s.column, s.tr(MainMenuText.CARD))
	var labels: Array[String] = ["RANK", "TROPHIES", "RECORD"]
	Kit.tabs(s.column, labels, 0, [], _room(s))
	var head: HBoxContainer = Kit.hbox(s.column, Kit.GAP_DP)
	var insignia: RankInsignia = RankInsignia.new()
	insignia.rank = MOCK_RANK
	insignia.max_rank = def.rank_xp.size()
	head.add_child(insignia)
	var name_text: String = (
		s.tr(MainMenuText.RANK) % [MOCK_RANK, def.rank_titles[MOCK_RANK - 1].to_upper()]
	)
	Kit.label(head, name_text, &"MenuRankLabel", true)
	var bar: ProgressBar = ProgressBar.new()
	bar.theme_type_variation = &"MenuXpBar"
	bar.show_percentage = false
	bar.min_value = def.rank_xp[MOCK_RANK - 1]
	bar.max_value = def.rank_xp[MOCK_RANK]
	bar.value = MOCK_XP
	bar.custom_minimum_size.y = UiScale.dp(12.0)
	s.column.add_child(bar)
	Kit.label(s.column, s.tr(MainMenuText.XP) % [MOCK_XP, def.rank_xp[MOCK_RANK]])
	var unlock: VBoxContainer = Kit.vbox(s.column, 4.0)
	Kit.label(unlock, s.tr(MainMenuText.NEXT), &"MenuEyebrow")
	Kit.label(unlock, _next_unlock(s, def), &"", true)


static func _next_unlock(s: MenuScreen, def: ProgressionDef) -> String:
	var best: Dictionary = {}
	for row: Dictionary in def.unlocks:
		var at: int = int(row[&"rank"])
		if at > MOCK_RANK and (best.is_empty() or at < int(best[&"rank"])):
			best = row
	if best.is_empty():
		return s.tr(MainMenuText.UNLOCK_DONE)
	if best[&"kind"] == &"map":
		var maps: MapCatalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
		return (
			s.tr(MainMenuText.UNLOCK_MAP)
			% [maps.title(best[&"id"] as StringName), int(best[&"rank"])]
		)
	var word: String = s.tr(MapSelect.LEVEL_TEXT.get(best[&"id"], &"") as StringName).capitalize()
	return s.tr(MainMenuText.UNLOCK_OPPONENT) % [word, int(best[&"rank"])]


## Page 1 of the Camera section: the entries flowed by their measured height, a heading never
## alone. The page count is the plan's measured table (5 sideways, 4 upright).
static func how_to_play(s: MenuScreen) -> void:
	register_words()
	var help: HelpDef = load(HELP) as HelpDef
	var section: HelpSectionDef = null
	for candidate: HelpSectionDef in help.sections:
		section = candidate if candidate.id == &"camera" else section
	Kit.title(s.column, section.title.to_upper())
	var page: VBoxContainer = Kit.vbox(s.column)
	for _frame: int in 3:
		await s.get_tree().process_frame
	var room_px: float = s.scroll.size.y - 2.0 * UiScale.dp(Kit.GAP_DP)
	for entry: HelpEntryDef in section.entries:
		var box: VBoxContainer = Kit.vbox(page, 4.0)
		Kit.label(box, s.tr(entry.title).to_upper(), &"CapsTitle")
		Kit.label(box, s.tr(entry.body), &"", true)
		await s.get_tree().process_frame
		await s.get_tree().process_frame
		if s.column.get_combined_minimum_size().y > room_px and page.get_child_count() > 1:
			page.remove_child(box)
			box.queue_free()
			break
	Kit.pager(s, 1, HOW_PAGES[is_upright()])


static func licences_list(s: MenuScreen) -> void:
	register_words()
	var entries: Array[LicenceEntry] = LicenceCatalog.from_build().build()
	var head: BoxContainer = panes(s.column)
	var heading: Label = Kit.title(head, "LICENCES")
	heading.custom_minimum_size.x = UiScale.dp(150.0)
	var labels: Array[String] = ["CREDITS", "LICENCES"]
	var tabs: HBoxContainer = Kit.tabs(head, labels, 1, [], _room(s) - _beside(150.0))
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cols: BoxContainer = BoxContainer.new()
	cols.add_theme_constant_override("separation", roundi(UiScale.dp(Kit.GAP_DP)))
	s.column.add_child(cols)
	var half: int = LICENCE_ROWS / (1 if is_upright() else 2)
	var per_page: Array[VBoxContainer] = []
	for _column: int in 1 if is_upright() else 2:
		var list: VBoxContainer = Kit.vbox(cols, Kit.TIGHT_DP)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		per_page.append(list)
	for index: int in mini(LICENCE_ROWS, entries.size()):
		var button: Button = Kit.item(per_page[index / half], entries[index].title.to_upper())
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
	Kit.pager(s, 1, ceili((entries.size() - 4.0) / LICENCE_ROWS))
	s.set(&"width_dp", 0.0)


## One licence text in a plate: the one scroll of any menu (Michael's exception 5b), its vertical
## bar always shown and `BAR_DP` wide. The title, the back link and the footer stay outside it.
static func licence_text(s: MenuScreen) -> void:
	register_words()
	var entries: Array[LicenceEntry] = LicenceCatalog.from_build().build()
	var entry: LicenceEntry = entries[0]
	for candidate: LicenceEntry in entries:
		entry = candidate if candidate.title.to_upper().contains("GODOT") else entry
	Kit.title(s.column, entry.title.to_upper())
	var plate: PanelContainer = PanelContainer.new()
	plate.theme_type_variation = &"MenuSectionPlate"
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.column.add_child(plate)
	var scroller: ScrollContainer = ScrollContainer.new()
	scroller.name = &"LicenceScroll"
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	plate.add_child(scroller)
	var text: Label = Label.new()
	text.text = entry.text.left(6000)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inset: MarginContainer = MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_right", roundi(UiScale.dp(8.0)))
	scroller.add_child(inset)
	inset.add_child(text)
	_style_bar(scroller.get_v_scroll_bar())


## The bar's look: a 10 dp track and a amber grabber, so it reads as a bar on the dark plate.
## (The theme has no ScrollBar styles; NS18 puts these in `theme.tres`.)
static func _style_bar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = UiScale.dp(BAR_DP)
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color(0.1, 0.13, 0.15)
	track.set_corner_radius_all(roundi(UiScale.dp(4.0)))
	bar.add_theme_stylebox_override(&"scroll", track)
	for look: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		var grabber: StyleBoxFlat = StyleBoxFlat.new()
		grabber.bg_color = Color(0.96, 0.71, 0.33)
		grabber.set_corner_radius_all(roundi(UiScale.dp(4.0)))
		bar.add_theme_stylebox_override(look, grabber)
