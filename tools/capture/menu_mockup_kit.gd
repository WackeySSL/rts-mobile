extends RefCounted
## Developer tool (plan row NS5, no-scroll menus): the widgets of the menu mockups, built from the
## real theme's variations (`game/ui/theme.tres`), so a shot shows the real look at the real size.
## Static helpers only; every size is in dp through `UiScale`. Not part of the game.

const TOKENS: StringName = &"HudTokens"
const ARROW: Texture2D = preload("res://assets/art/svg/ui/menu_arrow.svg")
const LOCK_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_lock.svg")
const STAR_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_star.svg")
const EMBLEMS: Dictionary[StringName, Texture2D] = {
	&"fossil": preload("res://assets/art/svg/icons/emblem_fossil.svg"),
	&"renew": preload("res://assets/art/svg/icons/emblem_renew.svg"),
}
const GAP_DP: float = 12.0
const TIGHT_DP: float = 8.0
const TOUCH_DP: float = 48.0
const ITEM_PAD_DP: float = 14.0
const NUMBER_DP: float = 28.0
const ARROW_DP: float = 18.0
const TAB_SPACING: float = 1.3  ## The caps font's letter spacing, which the measure leaves out.
const ROW_LEFT_DP: float = 52.0  ## The MenuRow's left margin, where its word starts.


## `control` keeps at least `width` x `height` dp (0 leaves that axis free).
static func floor_dp(control: Control, width: float, height: float) -> void:
	var floor_node: DpMinSize = DpMinSize.new()
	floor_node.min_dp = Vector2(width, height)
	control.add_child(floor_node)


static func hbox(parent: Node, gap: float = GAP_DP) -> HBoxContainer:
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(UiScale.dp(gap)))
	parent.add_child(box)
	return box


static func vbox(parent: Node, gap: float = GAP_DP) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(UiScale.dp(gap)))
	parent.add_child(box)
	return box


## A label that takes no touch; a wrapping one breaks by word and takes the width it is given.
static func label(parent: Node, text: String, look: StringName = &"", wrap: bool = false) -> Label:
	var item: Label = Label.new()
	item.text = text
	item.theme_type_variation = look
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(item)
	return item


## The screen's title: a `CapsTitle` line, left aligned (the picture's dark side is on the left).
static func title(parent: Node, text: String) -> Label:
	var item: Label = label(parent, text, &"CapsTitle")
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return item


## Runs `action` now when `control` is in the tree (a theme lookup needs it), else once it is ready.
static func when_ready(control: Control, action: Callable) -> void:
	if control.is_inside_tree():
		action.call()
	else:
		control.ready.connect(action, CONNECT_ONE_SHOT)


## `control`'s font colour is the token `token` (set once it is in the tree and has its theme).
static func tint(control: Control, token: StringName, alpha: float = 1.0) -> void:
	when_ready(
		control,
		func() -> void:
			var colour: Color = control.get_theme_color(token, TOKENS)
			colour.a = alpha
			control.add_theme_color_override(&"font_color", colour)
	)


static func glyph(parent: Node, art: Texture2D, size_dp: float) -> TextureRect:
	var item: TextureRect = TextureRect.new()
	item.texture = art
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	floor_dp(item, size_dp, size_dp)
	parent.add_child(item)
	return item


## A numbered menu item as the main menu draws it (`MenuRow`, the first one amber `MenuRowOn`): the
## number on the left, the arrow on the right. With a `hint` the row shows the word with a muted
## line under it. `height` is 48 for a plain row, 64 for one with a hint.
static func row_item(
	parent: Node, word: String, hint: String, number: String, on: bool, height: float
) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"MenuRowOn" if on else &"MenuRow"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_dp(button, 0.0, height)
	parent.add_child(button)
	var pad: float = UiScale.dp(ITEM_PAD_DP)
	var num: Label = Label.new()
	num.text = number
	num.theme_type_variation = &"MenuNumberOn" if on else &"MenuNumber"
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_child(num)
	num.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	num.offset_left = pad
	num.offset_right = pad + UiScale.dp(NUMBER_DP)
	var arrow: TextureRect = TextureRect.new()
	arrow.texture = ARROW
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	button.add_child(arrow)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	arrow.offset_left = -(pad + UiScale.dp(ARROW_DP))
	arrow.offset_right = -pad
	arrow.offset_top = -UiScale.dp(ARROW_DP) * 0.5
	arrow.offset_bottom = UiScale.dp(ARROW_DP) * 0.5
	when_ready(
		arrow,
		func() -> void:
			arrow.modulate = arrow.get_theme_color(&"ground_deep" if on else &"text", TOKENS)
	)
	if hint.is_empty():
		button.text = word
		return button
	var words: VBoxContainer = VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.offset_left = UiScale.dp(ROW_LEFT_DP)
	words.offset_right = -(pad + UiScale.dp(ARROW_DP) + pad)
	tint(label(words, word, &"MenuOptionName"), &"ground_deep" if on else &"text")
	var note: Label = label(words, hint, &"MenuLockNote")
	if on:
		tint(note, &"ground_deep", 0.8)
	return button


## One 48 dp row of tabs: each tab shows its word (the open one `MenuTabOn`, marked by its fill and
## pressed state as well as its colour). `icons` may hold one texture per tab. `width_px` is the
## room of the row: the words are set at the theme's 18 sp where they fit, else at the largest size
## that does (a measured stand-in for the plan's icon fallback, reported by the tool).
static func tabs(
	parent: Node, words: Array[String], active: int, icons: Array = [], width_px: float = 0.0
) -> HBoxContainer:
	var row: HBoxContainer = hbox(parent, 4.0)
	var size_px: int = _tab_font(row, words, icons.size() > 0, width_px)
	for index: int in words.size():
		var tab: Button = Button.new()
		tab.toggle_mode = true
		tab.text = words[index]
		tab.clip_text = true
		tab.set_pressed_no_signal(index == active)
		tab.theme_type_variation = &"MenuTabOn" if index == active else &"MenuTab"
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if size_px > 0:
			tab.add_theme_font_size_override(&"font_size", size_px)
		if index < icons.size():
			tab.icon = icons[index] as Texture2D
			tab.expand_icon = false
			tab.add_theme_constant_override("icon_max_width", roundi(UiScale.dp(24.0)))
		floor_dp(tab, 0.0, TOUCH_DP)
		row.add_child(tab)
	return row


## The font size (px) that lets every word fit its tab in `width_px`, or 0 to keep the theme's.
static func _tab_font(row: Control, words: Array[String], icon: bool, width_px: float) -> int:
	if width_px <= 0.0 or not row.is_inside_tree():
		return 0
	var font: Font = row.get_theme_font(&"font", &"MenuTab")
	var theme_px: int = row.get_theme_font_size(&"font_size", &"MenuTab")
	var margin: float = row.get_theme_stylebox(&"normal", &"MenuTab").get_minimum_size().x
	var each: float = (width_px - UiScale.dp(4.0) * (words.size() - 1)) / words.size()
	each -= margin + (UiScale.dp(24.0 + 8.0) if icon else 0.0)
	for step: int in range(theme_px, 8, -1):
		var widest: float = 0.0
		for word: String in words:
			for line: String in word.split("\n"):
				widest = maxf(widest, font.get_string_size(line, 0, -1.0, step).x)
		if widest * TAB_SPACING <= each:
			return 0 if step == theme_px else step
	return 9


## A stepper row: the step's word, then `‹ value ›` (the value opens a picker, the arrows cycle).
static func stepper(
	parent: Node, caption: String, value: String, art: Texture2D = null
) -> HBoxContainer:
	var row: HBoxContainer = hbox(parent, 4.0)
	var word: Label = label(row, caption, &"MenuEyebrow")
	word.custom_minimum_size.x = UiScale.dp(56.0)
	row.add_child(_arrow_button("‹"))
	var picker: Button = Button.new()
	picker.theme_type_variation = &"MenuItem"
	picker.text = value
	picker.clip_text = true
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if art != null:
		picker.icon = art
		picker.expand_icon = false
		picker.add_theme_constant_override("icon_max_width", roundi(UiScale.dp(20.0)))
	floor_dp(picker, 0.0, TOUCH_DP)
	row.add_child(picker)
	row.add_child(_arrow_button("›"))
	return row


static func _arrow_button(word: String) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"MenuItem"
	button.text = word
	floor_dp(button, TOUCH_DP, TOUCH_DP)
	return button


## The footer pager `‹  n / N  ›` (three 48 dp targets) right of the back link.
static func pager(screen: MenuScreen, page: int, pages: int) -> void:
	var row: HBoxContainer = screen.back_link.get_parent() as HBoxContainer
	var box: HBoxContainer = HBoxContainer.new()
	box.name = &"Pager"
	row.add_child(box)
	row.move_child(box, screen.back_link.get_index() + 1)
	for word: String in ["‹", "%d / %d" % [page, pages], "›"]:
		if word.length() == 1:
			var button: Button = Button.new()
			button.theme_type_variation = &"MenuFooterLink"
			button.text = word
			button.add_theme_font_size_override(&"font_size", roundi(UiScale.dp(28.0)))
			floor_dp(button, TOUCH_DP, TOUCH_DP)
			box.add_child(button)
		else:
			var counter: Label = label(box, word, &"MenuStepTitle")
			counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			counter.custom_minimum_size.x = UiScale.dp(56.0)


## A solid amber action button (`MenuPrimary`).
static func primary(parent: Node, text: String, height: float = TOUCH_DP) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"MenuPrimary"
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_dp(button, 0.0, height)
	parent.add_child(button)
	return button


## A slider row of Settings: the word, a `TouchSlider` of whole steps and its value.
static func slider_row(parent: Node, caption: String, value: int, top: int) -> HBoxContainer:
	var row: HBoxContainer = hbox(parent)
	floor_dp(row, 0.0, TOUCH_DP)
	var word: Label = label(row, caption)
	word.custom_minimum_size.x = UiScale.dp(96.0)
	var slider: TouchSlider = TouchSlider.new()
	slider.theme_type_variation = &"MenuSlider"
	slider.min_value = 0.0
	slider.max_value = float(top)
	slider.step = 1.0
	slider.value = float(value)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	floor_dp(slider, 0.0, TOUCH_DP)
	row.add_child(slider)
	var number: Label = label(row, str(value))
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.custom_minimum_size.x = UiScale.dp(32.0)
	return row


## A menu button of the plain `MenuItem` look, 48 dp.
static func item(parent: Node, text: String) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"MenuItem"
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_dp(button, 0.0, TOUCH_DP)
	parent.add_child(button)
	return button


## The map picture in its frame (`MenuMapPreview`), `size_dp` square at least.
static func map_slot(parent: Node, texture: Texture2D, size_dp: float) -> PanelContainer:
	var slot: PanelContainer = PanelContainer.new()
	slot.theme_type_variation = &"MenuMapPreview"
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(slot)
	var picture: TextureRect = TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2.ONE * UiScale.dp(size_dp)
	slot.add_child(picture)
	return slot


## Emblem and name of both sides in a row, "IRONWARD vs FACET" (the main menu's header row).
static func sides_row(parent: Node, fossil: String, renew: String, vs: String) -> HBoxContainer:
	var row: HBoxContainer = hbox(parent, 8.0)
	glyph(row, EMBLEMS[&"fossil"], 32.0)
	label(row, fossil, &"SideNameFossil")
	label(row, vs)
	glyph(row, EMBLEMS[&"renew"], 32.0)
	label(row, renew, &"SideNameRenew")
	return row
