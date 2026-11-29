class_name MissionsScreen
extends MenuScreen
## The Missions screen (ADR 0056 section 14, plan row P708): two side tabs at the top (IRONWARD,
## FACET), each at least 48 dp with the side's mark, its word and its progress ("2/6"), the open
## one marked by its fill and pressed state as well as its word, so never colour alone. It opens on
## the side played last (`MissionBook.last_side`) and saves the side a tab picks. Under the tabs:
## the chapter's title and hook, then one row per mission, at least 64 dp, the whole row the
## button. Each row shows its number, its title, a word (NEXT, DONE or LOCKED) and, at the right
## end, the stars and "2/3" for a won row, "PLAY ›" for the NEXT row, or the lock glyph. A locked
## row explains itself ("Win mission 2 first") and a tap on it starts nothing. One column in both
## orientations. A tap on an open row starts the mission (`open_mission`; P709 puts the briefing
## there). No ad method is called and no banner is hosted. No Command, no sim.

const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const LOCK_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_lock.svg")
const STAR_PATH: String = "res://assets/art/svg/icons/glyph_star.svg"
const EMBLEMS: Dictionary[StringName, Texture2D] = {
	&"fossil": preload("res://assets/art/svg/icons/emblem_fossil.svg"),
	&"renew": preload("res://assets/art/svg/icons/emblem_renew.svg"),
}
const SIDE_WORDS: Dictionary[StringName, StringName] = {
	&"fossil": MainMenuText.SIDE_FOSSIL,
	&"renew": MainMenuText.SIDE_RENEW,
}
const TITLE: String = "MISSIONS"
const NEXT_WORD: String = "NEXT"
const DONE_WORD: String = "DONE"
const LOCKED_WORD: String = "LOCKED"
const PLAY_TAG: String = "PLAY ›"
const LOCKED_NOTE: String = "Win mission %d first"
const COUNT: String = "%d/%d"
const TAB_DP: Vector2 = Vector2(0.0, 48.0)
const ROW_DP: Vector2 = Vector2(0.0, 64.0)
const EMBLEM_DP: float = 24.0
const GLYPH_DP: float = 18.0
const NUMBER_DP: float = 28.0
const TOKENS: StringName = &"HudTokens"

## Tests inject these two before the screen is pushed; null means the autoloads.
var progression: ProgressionScript = null
var flow: Node = null

var _progression: ProgressionScript
var _side: StringName = &""
var _tabs: Dictionary[StringName, Button] = {}
var _chapter_title: Label
var _chapter_hook: Label
var _rows: VBoxContainer
var _buttons: Dictionary[StringName, Button] = {}
var _starting: bool = false


func _ready() -> void:
	super()
	MainMenuText.register()
	MissionText.register()
	_progression = progression if progression != null else (Progression as ProgressionScript)
	var heading: Label = _label(column, tr(TITLE), &"CapsTitle")
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	column.add_child(tabs)
	for side: StringName in MissionDef.SIDES:
		var tab: Button = Button.new()
		tab.name = String(side)
		tab.toggle_mode = true
		tab.icon = EMBLEMS[side]
		tab.expand_icon = false
		tab.add_theme_constant_override("icon_max_width", roundi(UiScale.dp(EMBLEM_DP)))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var floor_dp: DpMinSize = DpMinSize.new()
		floor_dp.min_dp = TAB_DP
		tab.add_child(floor_dp)
		tab.pressed.connect(pick_side.bind(side))
		tabs.add_child(tab)
		_tabs[side] = tab
	_chapter_title = _label(column, "", &"MenuStepTitle")
	_chapter_hook = _label(column, "", &"")
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	column.add_child(_rows)
	use_footer()
	var saved: StringName = _progression.missions.last_side()
	_side = saved if MissionDef.SIDES.has(saved) else MissionDef.SIDES[0]
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and _rows != null:
		refresh()  # Back from a mission: stars and locks may have changed.


## The side whose chapter shows.
func side() -> StringName:
	return _side


## Shows `side`'s chapter and saves it as the side to open on next time.
func pick_side(picked: StringName) -> void:
	if not MissionDef.SIDES.has(picked):
		return
	if picked != _side:
		_side = picked
		_progression.missions.set_last_side(picked)
	refresh()


## The row of mission `id`, or null when it is not shown.
func row(id: StringName) -> Button:
	return _buttons.get(id) as Button


## The tabs' words and the rows of the shown chapter, built again.
func refresh() -> void:
	var book: MissionBook = _progression.missions
	for tab_side: StringName in _tabs:
		var tab: Button = _tabs[tab_side]
		var chapter: MissionChapterDef = _chapter(tab_side)
		var count: int = chapter.missions.size() if chapter != null else 0
		var won: int = 0
		if chapter != null:
			for def: MissionDef in chapter.missions:
				won += 1 if book.is_won(def.id) else 0
		# Two lines: the word never loses its progress to an ellipsis on a narrow phone.
		tab.text = "%s\n%s" % [tr(SIDE_WORDS[tab_side]), tr(COUNT) % [won, count]]
		tab.set_pressed_no_signal(tab_side == _side)
		tab.theme_type_variation = &"MenuTabOn" if tab_side == _side else &"MenuTab"
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_buttons.clear()
	var shown: MissionChapterDef = _chapter(_side)
	var number: int = shown.number if shown != null else 0
	_chapter_title.text = tr(MissionText.chapter_key(number, "title")).to_upper()
	_chapter_hook.text = tr(MissionText.chapter_key(number, "hook"))
	if shown == null:
		return
	var next: StringName = next_mission_id(shown, book)
	for def: MissionDef in shown.missions:
		_add_row(def, book, def.id == next)


## The first open, unwon mission of `chapter`, or &"" when every open one is won.
static func next_mission_id(chapter: MissionChapterDef, book: MissionBook) -> StringName:
	for def: MissionDef in chapter.missions:
		if book.is_unlocked(def.id) and not book.is_won(def.id):
			return def.id
	return &""


## Back does nothing while a mission starts.
func on_back() -> bool:
	return _starting


func screen_name() -> String:
	return tr(TITLE)


## Starts mission `def` when it is open; a locked one starts nothing (its row explains why).
func open_mission(def: MissionDef) -> void:
	if _starting or not _progression.missions.is_unlocked(def.id):
		return
	_starting = true
	var error: Error = await _flow().call(&"start_mission", def)
	if error != OK:
		push_warning(
			"MissionsScreen: mission %s did not start (%s)" % [def.id, error_string(error)]
		)
		_starting = false


func _chapter(chapter_side: StringName) -> MissionChapterDef:
	var catalog: MissionCatalog = _progression.missions.catalog
	return catalog.chapter_for_side(chapter_side) if catalog != null else null


## A card (`MenuMapCard`, `MenuMapCardOn` for NEXT, `MenuMapCardLocked`) holding a flat button over
## the whole row, which takes the touch, and the row's words and glyphs, which take none.
func _add_row(def: MissionDef, book: MissionBook, is_next: bool) -> void:
	var won: bool = book.is_won(def.id)
	var open: bool = book.is_unlocked(def.id)
	var card: PanelContainer = PanelContainer.new()
	card.name = String(def.id)
	card.theme_type_variation = (
		&"MenuMapCardOn" if is_next else (&"MenuMapCard" if open else &"MenuMapCardLocked")
	)
	_rows.add_child(card)
	var button: Button = Button.new()
	button.flat = true
	button.theme_type_variation = &"CapsButton"
	button.disabled = not open
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = ROW_DP
	button.add_child(floor_dp)
	button.pressed.connect(open_mission.bind(def))
	card.add_child(button)
	_buttons[def.id] = button
	var content: HBoxContainer = HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	card.add_child(content)
	var number: Label = _label(
		content, "%02d" % def.place, &"MenuNumberOn" if is_next else &"MenuNumber", false
	)
	number.name = &"Number"
	number.custom_minimum_size.x = UiScale.dp(NUMBER_DP)  # Every title starts at the same x.
	var words: VBoxContainer = VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(words)
	var title_look: StringName = &"MenuOptionName" if open else &"MenuOptionNameLocked"
	_label(words, tr(def.text_key("title")).to_upper(), title_look).name = &"Title"
	var state: String = tr(NEXT_WORD) if is_next else (tr(DONE_WORD) if won else tr(LOCKED_WORD))
	if not open:
		state += " · " + tr(LOCKED_NOTE) % (def.place - 1)
	_label(words, state, &"MenuLockNote").name = &"State"
	var end: HBoxContainer = HBoxContainer.new()
	end.name = &"End"
	end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(end)
	if won:
		var stars: int = book.stars(def.id)
		var star_art: Texture2D = (
			load(STAR_PATH) as Texture2D if ResourceLoader.exists(STAR_PATH) else null
		)
		for index: int in MissionDef.MAX_STARS:
			var star: TextureRect = _glyph(end, star_art)
			star.modulate = star.get_theme_color(
				&"money" if index < stars else &"text_mute", TOKENS
			)
		_label(end, tr(COUNT) % [stars, MissionDef.MAX_STARS], &"MenuLockNote", false).name = (&"Stars")
	elif is_next:
		_label(end, tr(PLAY_TAG), &"MenuTag", false).name = &"Play"
	elif not open:
		_glyph(end, LOCK_ART).name = &"Lock"


func _glyph(parent: Control, art: Texture2D) -> TextureRect:
	var glyph: TextureRect = TextureRect.new()
	glyph.texture = art
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.custom_minimum_size = Vector2.ONE * UiScale.dp(GLYPH_DP)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(glyph)
	return glyph


## A label that takes no touch; `wrap` labels break by word (titles, notes), the others keep one
## line (numbers, counts, tags) so a narrow row never stacks them a letter per line.
func _label(parent: Control, text: String, look: StringName, wrap: bool = true) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = look
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label


func _flow() -> Node:
	return flow if flow != null else MenuFlow
