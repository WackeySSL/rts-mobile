class_name MenuTabs
extends HBoxContainer
## One row of tabs for a menu screen (ADR 0066 section 5, plan row NS8): each tab is an icon over
## its word, 56 dp tall and at least 48 dp wide, the build drawer's form (`BuildSidebar`) with its
## look (`SidebarTab`, `ItemCaption`). The word keeps the theme's size; it never shrinks. The open
## tab is the lighter plate with the thick bar at its foot, and its icon is white where the others'
## are grey: fill, bar and tint, never colour alone.
## The drawer's fit rule, measured: every tab shows its word while the words fit `room_px`; else
## only the open tab keeps its word and the others are bare 48 dp icons; else every tab is a bare
## icon. The tab buttons are the row's direct children (the guard's states walk presses them).

## Emitted when another tab opens, by a tap or by `select`.
signal tab_changed(index: int)

const ICON_ART: String = "res://assets/art/svg/icons/%s.svg"
const TAB_VARIATION: StringName = &"MenuRowTab"  ## SidebarTab with the rounded plates of the menus.
const WORD_VARIATION: StringName = &"ItemCaption"
const TAB_DP: float = 56.0  ## An icon over the word needs more than a bare icon's 48 dp.
const ICON_DP: float = 22.0
const BARE_DP: float = 48.0
const EDGE_DP: float = 2.0  ## Clear room at each side of a tab: the plate's old 2 dp border.
const WORD_PAD_DP: float = 4.0  ## Clear space each side of a word inside the plate's borders.
const GAP_DP: float = 2.0

## The open tab.
var selected: int = 0
## The width the row may take, in px; 0 reads the parent's minimum width, else the safe width.
var room_px: float = 0.0

var _buttons: Array[Button] = []
var _icons: Array[TextureRect] = []
var _words: Array[Label] = []


func _ready() -> void:
	set_meta(&"menu_tabs", true)
	get_viewport().size_changed.connect(_fit.call_deferred)
	_fit()


## Builds the tabs: `words` in order, and an icon for each. A missing or null icon leaves the
## tab with its word alone, and the fit never drops that word. Replaces any earlier tabs; the
## first one is open.
func set_tabs(words: PackedStringArray, icons: Array[Texture2D] = []) -> void:
	for button: Button in _buttons:
		remove_child(button)
		button.queue_free()
	_buttons.clear()
	_icons.clear()
	_words.clear()
	for index: int in words.size():
		_add_tab(index, words[index], icons[index] if index < icons.size() else null)
	selected = 0
	select(0, false)


## Opens tab `index` (another value is ignored) and tells `tab_changed` unless it was open.
func select(index: int, announce: bool = true) -> void:
	if index < 0 or index >= _buttons.size():
		return
	var changed: bool = index != selected
	selected = index
	for at: int in _buttons.size():
		_buttons[at].set_pressed_no_signal(at == index)  # A tap on the open tab keeps it open.
		var tint: StringName = &"icon_pressed_color" if at == index else &"icon_normal_color"
		_icons[at].modulate = _buttons[at].get_theme_color(tint, TAB_VARIATION)
	_fit()
	if changed and announce:
		tab_changed.emit(index)


## Shows or hides tab `index` (a screen whose tab has nothing to show); the others refit. The open
## tab is the caller's to move before it hides.
func set_tab_visible(index: int, shown: bool) -> void:
	if index >= 0 and index < _buttons.size() and _buttons[index].visible != shown:
		_buttons[index].visible = shown
		_fit()


## The icon art of `name` under assets/art/svg/icons, for a caller that has no texture of its own.
static func icon(art_name: String) -> Texture2D:
	return load(ICON_ART % art_name) as Texture2D


func _add_tab(index: int, word: String, texture: Texture2D) -> void:
	var button: Button = Button.new()
	button.name = "Tab" + word.validate_node_name()
	button.tooltip_text = word
	button.theme_type_variation = TAB_VARIATION
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE  # No focus ring left behind after a tap.
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(select.bind(index))
	var content: VBoxContainer = VBoxContainer.new()
	content.name = "Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 0)
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	button.add_child(content)
	var art: TextureRect = TextureRect.new()
	art.name = "Icon"
	art.texture = texture
	art.visible = texture != null
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.custom_minimum_size = UiScale.dp_vec(ICON_DP, ICON_DP)
	content.add_child(art)
	var label: Label = Label.new()
	label.name = "Word"
	label.text = word
	label.theme_type_variation = WORD_VARIATION
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(label)
	add_child(button)
	_buttons.append(button)
	_icons.append(art)
	_words.append(label)


## The width the row may take now.
func _room() -> float:
	if room_px > 0.0:
		return room_px
	var parent: Control = get_parent() as Control
	if parent != null and parent.custom_minimum_size.x > 0.0:
		return parent.custom_minimum_size.x
	return UiScale.safe_rect_base().size.x


## Whether tab `index` has an icon to show when its word is dropped.
func _has_icon(index: int) -> bool:
	return _icons[index].texture != null


## Picks the level (every word, the open tab's, none) that fits the room, measured, and sets the
## tabs' widths to it. A tab is never narrower than 48 dp or shorter than 56 dp.
func _fit() -> void:
	if _buttons.is_empty() or not is_inside_tree():
		return
	var gap: int = roundi(UiScale.dp(GAP_DP))
	add_theme_constant_override("separation", gap)
	var edges: float = 2.0 * roundi(UiScale.dp(EDGE_DP))
	var bare: float = UiScale.dp(BARE_DP)
	var named: Array[float] = []
	var all_named: float = 0.0
	var open_named: float = 0.0
	var shown: int = 0
	for index: int in _buttons.size():
		if not _buttons[index].visible:
			named.append(0.0)
			continue
		shown += 1
		var width: float = maxf(
			UiScale.dp(TAB_DP),
			_words[index].get_minimum_size().x + edges + 2.0 * UiScale.dp(WORD_PAD_DP)
		)
		named.append(width)
		all_named += width
		open_named += width if index == selected or not _has_icon(index) else bare
	var gaps: float = maxi(shown - 1, 0) * gap
	var room: float = _room()
	var level: int = 0 if all_named + gaps <= room else (1 if open_named + gaps <= room else 2)
	for index: int in _buttons.size():
		var show_word: bool = level == 0 or (level == 1 and index == selected)
		show_word = show_word or not _has_icon(index)  # A tab with no icon keeps its word.
		_words[index].visible = show_word
		var width: float = named[index] if show_word else bare
		_buttons[index].custom_minimum_size = Vector2(width, UiScale.dp(TAB_DP))
