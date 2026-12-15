class_name MainMenu
extends MenuScreen
## The main menu (ADR 0043 section 5, ADR 0052 section 3, ADR 0066 section 3, plans P524, P664 and
## NS10, P897), after the Figma main menu: numbered items, CONTINUE (only while a resume file
## exists), PLAY and MORE (each a `MenuLevel`) and SETTINGS (Michael 2026-12-14: on the start menu,
## not under MORE), all through `MenuRoutes`. Two panes where the measured
## width holds them (`PANES_DP`, never the orientation): the header (TREADLINE, its tagline in
## amber caps, the two sides and the version line) on the left, the items on the right; else one
## column with the version line under the items. The first item shown is filled amber. The
## items start level with the tagline's first line, so the strip beside TREADLINE stays free
## (`_apply`). There is no profile line: rank lives in MORE, RANK. The footer bar holds only the web
## preview's FULL SCREEN chip and its hint, and is hidden while neither shows. At the foot the real
## `AdBannerBand` on the start page (its air is the band's data, 16 dp). A route nobody registered
## yet leaves the item present and disabled, and enables when the route is registered later. It is
## a menu: no Command, no sim.

const AdServiceScript: GDScript = preload("res://game/ads/AdService.gd")
const EMBLEM_DP: float = 32.0
const PANES_DP: float = 540.0  ## The room at which the header and the items stand side by side,
const PANES_MAX_DP: float = 640.0  ## taking at most this width.
const HEADER_DP: float = 290.0  ## The header pane's width.
const VERSION_SETTING: String = "application/config/version"
const SIDES: Array[Array] = [
	[
		preload("res://assets/art/svg/icons/emblem_fossil.svg"),
		MainMenuText.SIDE_FOSSIL,
		&"SideNameFossil"
	],
	[
		preload("res://assets/art/svg/icons/emblem_renew.svg"),
		MainMenuText.SIDE_RENEW,
		&"SideNameRenew"
	],
]

## The routes the buttons use; tests replace it.
var routes: MenuRoutes = MenuRoutes.shared
## Tests inject this before the screen is pushed; null means the autoload.
var ad_service: AdServiceScript = null
## Whether a resume file exists (ADR 0042 section 6); tests replace it.
var resume_check: Callable = func() -> bool: return ResumeStore.has_file()
## The notice key a failed restore left for this menu, taken once; tests replace it.
var take_notice: Callable = func() -> StringName: return MenuFlow.take_pending_notice()

## The web preview's fullscreen chip (ADR 0066 section 11); tests replace these three.
var fullscreen_ask: Callable = WebFullscreen.ask_browser
var fullscreen_mode: Callable = func() -> int: return DisplayServer.window_get_mode()
var is_ios: Callable = WebFullscreen.is_ios

var _chip: Button
var _continue: MenuRowButton
var _play: MenuRowButton
var _more: MenuRowButton
var _settings: MenuRowButton
var _panes: BoxContainer
var _head: VBoxContainer
var _rows: VBoxContainer
var _rows_margin: MarginContainer
var _title: Label
var _version: Label
var _two: bool = false
var _sides: HBoxContainer
var _names: Array[Label] = []


func _ready() -> void:
	top_left = true
	super()
	MainMenuText.register()
	_panes = BoxContainer.new()
	_panes.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	column.add_child(_panes)
	_head = VBoxContainer.new()
	_head.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_panes.add_child(_head)
	_build_header()
	_rows_margin = MarginContainer.new()  # Its top margin is the header's strip (`_apply`).
	_rows_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panes.add_child(_rows_margin)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_rows_margin.add_child(_rows)
	_continue = _row(MainMenuText.CONTINUE, MenuRoutes.CONTINUE)  # P515.
	_play = _row(MainMenuText.PLAY, MenuRoutes.PLAY)
	_more = _row(MainMenuText.MORE, MenuRoutes.MORE)
	_settings = _row(MainMenuText.SETTINGS, MenuRoutes.SETTINGS)  # P897.
	var notice: StringName = take_notice.call()
	if notice != &"":
		_label(tr(notice), &"PauseMuted").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var version: String = _version_text()  # No key yet (P523 adds it): only the copyright shows.
	_version = _label(
		tr(MainMenuText.VERSION) % version if version != "" else tr(MainMenuText.COPYRIGHT),
		&"PauseMuted"
	)
	back_link.visible = false  # The root has nothing to go back to.
	hint_label.visible = false
	_build_chip()
	var band: AdBannerBand = AdBannerBand.new()
	band.start_page = true
	band.service = ad_service
	slot.host(band)
	_listen()
	_refresh()
	scroll.resized.connect(_fit_strip)  # The room shows only once the banner slot has its height.
	_apply()


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and _continue != null:
		_listen()  # Back from a screen: the resume file and the routes may have changed.
		_refresh()
	elif what == NOTIFICATION_EXIT_TREE and _continue != null:
		routes.changed.disconnect(_refresh)


func _listen() -> void:
	routes.changed.connect(_refresh)


func _refresh() -> void:
	_continue.visible = resume_check.call()
	var shown: int = 0
	for item: MenuRowButton in [_continue, _play, _more, _settings]:
		if item.visible:
			shown += 1
			item.show_as(shown, shown == 1, routes.has(item.route))
	_fit_strip()  # CONTINUE came or went.


## The chip at the footer's right end: FULL SCREEN, or on an iPhone ADD TO HOME SCREEN (its tap
## shows the hint in the footer). Shown by `_update_chip` only in a web tab below the floor.
func _build_chip() -> void:
	_chip = Button.new()
	_chip.name = &"FullScreenChip"
	_chip.theme_type_variation = &"MenuFooterLink"
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = BUTTON_DP
	_chip.add_child(floor_dp)
	_chip.pressed.connect(_on_chip)
	footer.get_child(0).add_child(_chip)
	_update_chip()


func _update_chip() -> void:
	if _chip == null or not is_inside_tree():
		return
	var ios: bool = is_ios.call()
	_chip.text = tr(MainMenuText.ADD_HOME if ios else MainMenuText.FULL_SCREEN)
	_chip.visible = (
		UiScale.current().os_name == "Web"
		and below_floor()
		and not WebFullscreen.is_fullscreen(fullscreen_mode.call() as int)
	)
	if not _chip.visible:
		hint_label.visible = false
	footer.visible = _chip.visible  # Nothing else lives in the bar.


## A press is a release inside the input handling, so the browser still counts the user gesture.
func _on_chip() -> void:
	if is_ios.call():
		hint_label.text = tr(MainMenuText.ADD_HOME_HINT)
		hint_label.visible = true
	else:
		fullscreen_ask.call()


## An item: a numbered `MenuRowButton` in the items pane.
func _row(text_key: StringName, route: StringName) -> MenuRowButton:
	var item: MenuRowButton = MenuRowButton.make(tr(text_key), route)
	item.pressed.connect(routes.open_from.bind(self, route))
	_rows.add_child(item)
	return item


## The items shown, in order.
func items() -> Array[MenuRowButton]:
	var shown: Array[MenuRowButton] = []
	for item: MenuRowButton in [_continue, _play, _more, _settings]:
		if item.visible:
			shown.append(item)
	return shown


func _build_header() -> void:
	_title = _label(tr(MainMenuText.TITLE), &"MenuTitle", _head)
	_label(tr(MainMenuText.TAGLINE).to_upper(), &"MenuEyebrow", _head).autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART
	)
	var sides: HBoxContainer = HBoxContainer.new()
	sides.alignment = BoxContainer.ALIGNMENT_BEGIN
	sides.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_head.add_child(sides)
	for index: int in range(SIDES.size()):
		if index == 1:
			var vs: Label = Label.new()
			vs.text = tr(MainMenuText.VS)
			sides.add_child(vs)
		var side: Array = SIDES[index]
		var emblem: TextureRect = TextureRect.new()
		emblem.texture = side[0] as Texture2D
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem.custom_minimum_size = Vector2.ONE * UiScale.dp(EMBLEM_DP)
		sides.add_child(emblem)
		var name_label: Label = Label.new()
		name_label.text = tr(side[1] as StringName)
		name_label.theme_type_variation = side[2] as StringName
		sides.add_child(name_label)
		_names.append(name_label)
	_sides = sides
	_fit_names.call_deferred()


## The screen's layout hook: the panes side by side where the measured room holds both, else one
## column; the row of sides is fitted again once every handler of the resize has run.
func _apply() -> void:
	super()
	_update_chip()
	if _panes == null or not is_inside_tree():
		return
	var room: float = column_room_px()
	_two = room >= UiScale.dp(PANES_DP)
	_panes.vertical = not _two
	_head.custom_minimum_size.x = UiScale.dp(HEADER_DP) if _two else 0.0
	if _two:
		column.custom_minimum_size.x = minf(room, UiScale.dp(PANES_MAX_DP))
	_fit_strip()
	var home: Node = _head if _two else column
	if _version.get_parent() != home:
		_version.reparent(home, false)
	_fit_names.call_deferred()


## Two panes: the items start level with the tagline's first line, so the strip beside the title
## stays free; the offset is the real title's height and the header's gap. Where the items do not
## fit under the strip (a short phone held sideways with a banner, P897's fourth item) they start
## level with the title instead. One column: no offset.
func _fit_strip() -> void:
	var strip: float = (
		_title.get_combined_minimum_size().y + float(_head.get_theme_constant("separation"))
	)
	var room: float = scroll.size.y - 2.0 * UiScale.dp(GAP_DP)
	var under: bool = _rows.get_combined_minimum_size().y + strip <= room + 0.5
	var offset: int = roundi(strip) if _two and under else 0
	if _rows_margin.get_theme_constant("margin_top") != offset:
		_rows_margin.add_theme_constant_override("margin_top", offset)


## Compact and centred while the row's natural width fits the widest column the screen allows (the
## column grows to it); when it does not (a 360 dp phone held upright) the names take the room left
## and wrap by word. The emblems and "vs"
## keep their size.
func _fit_names() -> void:
	if _sides == null or not is_inside_tree():
		return
	var natural: float = 0.0
	for child: Node in _sides.get_children():
		var label: Label = child as Label
		if label != null and _names.has(label):
			var font: Font = label.get_theme_font("font")
			var size: int = label.get_theme_font_size("font_size")
			natural += font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
		else:
			natural += (child as Control).get_combined_minimum_size().x
	natural += _sides.get_theme_constant("separation") * (_sides.get_child_count() - 1)
	var wrap: bool = natural > (UiScale.dp(HEADER_DP) if _two else column_room_px())
	for label: Label in _names:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wrap else Control.SIZE_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF


func _label(text: String, variation: StringName, parent: Node = column) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	parent.add_child(label)
	return label


## The name the footer link of a screen over this one shows.
func screen_name() -> String:
	return tr("MAIN MENU")


func _version_text() -> String:
	return str(ProjectSettings.get_setting(VERSION_SETTING, "")).strip_edges()
