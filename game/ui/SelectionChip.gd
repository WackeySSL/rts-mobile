class_name SelectionChip
extends PanelContainer
## One selected type, on the order buttons' plate and at their height (P299, Michael 2026-12-14):
## its item card and "xN" (a building: no name; the compact form: the count on the card), the
## health bar a thin line under them inside the plate.

var card: TextureRect = TextureRect.new()
var label: Label = Label.new()  ## "xN" for units; empty and hidden for a building.
var health: ChipHealthBar = ChipHealthBar.new()
var pips: SeatPips = SeatPips.new()  ## A carrier's seats; hidden for any other type.
var ring: DeployRing = DeployRing.new()  ## An HQ vehicle's set-up progress, on its card.
## A small shield on the card's top right while the type's units hold position (P299).
var shield: TextureRect = TextureRect.new()
## The compact form's count, on the card's bottom right (P299); `label` hides in that form.
var badge: Label = Label.new()
var compact: bool = false
var pad: MarginContainer = MarginContainer.new()  ## `CHIP_PAD_DP` inside the plate.
var stack: VBoxContainer = VBoxContainer.new()  ## The picture's line above the health line.
var line: BoxContainer = BoxContainer.new()  ## The card and the count (and seats) side by side.
## The count and, for a carrier, its seat pips beside it, so a carrier's chip keeps the bar's
## height (P299, lens 2: under the count they made it 52 dp).
var text_box: HBoxContainer = HBoxContainer.new()
var type: StringName = &""  ## The card's type, to load it once.
var enemy: bool = false


func _init() -> void:
	theme_type_variation = CommandBar.CHIP
	mouse_filter = Control.MOUSE_FILTER_STOP  # A touch on the read-only chip is no order.
	size_flags_vertical = Control.SIZE_SHRINK_END  # Its own height, on the keys' bottom line.
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.name = "Card"
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # The picture's square, not the slot.
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # Nor stretched to the health line.
	card.add_child(ring)
	shield.name = "Shield"
	shield.texture = load(CommandBar.SHIELD_ART)
	shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield.visible = false
	card.add_child(shield)
	badge.name = "Badge"
	badge.theme_type_variation = CommandBar.BADGE
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	card.add_child(badge)
	card.draw.connect(_paint_frame)  # Over the picture: the card draws it before this signal.
	line.add_child(card)
	var text: HBoxContainer = text_box
	text.alignment = BoxContainer.ALIGNMENT_BEGIN
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.name = "Count"
	label.theme_type_variation = CommandBar.NUMBER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(label)
	pips.name = "Pips"
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pips.visible = false
	text.add_child(pips)
	health.name = "Health"
	health.show_percentage = false
	health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # The plate's inner width.
	line.add_child(text)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(line)
	stack.add_child(health)
	pad.add_child(stack)
	add_child(pad)


## Writes the chip for one type; an enemy building wears P115b's look (brackets, amber bar).
## `small`: the compact form for a unit type, the count on the card (P299).
func show_type(
	snap: MatchSnapshot, group: CommandBar.Group, as_enemy: bool, small: bool = false
) -> void:
	var units: bool = not group.building
	var text: String = "×%d" % group.count if units else ""  # A building: its card, no name.
	compact = units and small
	label.visible = units and not compact
	badge.visible = compact
	if compact and badge.text != text:
		badge.text = text
		_place_badge()
	if units and not compact:
		line.remove_theme_constant_override(&"separation")
	else:
		line.add_theme_constant_override(&"separation", 0)
	if label.text != text:
		label.text = text
		fit_label()
	if type != snap.type_ids[group.type]:
		type = snap.type_ids[group.type]
		card.texture = CardArt.of(String(type))
	if enemy != as_enemy:
		enemy = as_enemy
		health.set_enemy(enemy)
		card.queue_redraw()
	pips.show_seats(group.seats, group.aboard, label.get_theme_color(&"font_color"))
	ring.show_percent(group.ring)
	shield.visible = units and group.held > 0 and group.held == group.holdable
	health.max_value = maxf(group.max_hp, 1.0)
	health.value = group.hp
	health.visible = not group.fogged


## The label asks for its text's width, at most `CommandBar.LABEL_MAX_DP`, so the chip and the bar
## grow to a 3-digit count instead of cutting it to the health bar's width.
func fit_label() -> void:
	var font: Font = label.get_theme_font(&"font")
	var font_px: int = label.get_theme_font_size(&"font_size")
	var text_px: float = (
		font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x
	)
	label.custom_minimum_size.x = minf(ceilf(text_px), UiScale.dp(CommandBar.LABEL_MAX_DP))


## The count's place: on the card's bottom right corner, a whole px in.
func _place_badge() -> void:
	badge.size = badge.get_combined_minimum_size()
	var box: Vector2 = UiScale.dp_vec(CommandBar.CARD_DP, CommandBar.CARD_DP)
	badge.position = (box - badge.size).floor()


func apply_dp() -> void:
	badge.add_theme_constant_override("outline_size", roundi(UiScale.dp(CommandBar.BADGE_EDGE_DP)))
	_place_badge()
	custom_minimum_size = UiScale.dp_vec(0.0, CommandBar.CHIP_H_DP)
	var across: int = roundi(UiScale.dp(CommandBar.CHIP_PAD_DP.x))
	var down: int = roundi(UiScale.dp(CommandBar.CHIP_PAD_DP.y))
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, across)
	for side: String in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, down)
	stack.add_theme_constant_override("separation", roundi(UiScale.dp(CommandBar.CHIP_GAP_DP)))
	text_box.add_theme_constant_override("separation", roundi(UiScale.dp(CommandBar.PIP_GAP_DP)))
	card.custom_minimum_size = UiScale.dp_vec(CommandBar.CARD_DP, CommandBar.CARD_DP)
	var side: float = UiScale.dp(CommandBar.SHIELD_DP)
	shield.size = Vector2(side, side)
	shield.position = Vector2(UiScale.dp(CommandBar.CARD_DP) - side, 0.0)  # The card's top right.
	health.custom_minimum_size = UiScale.dp_vec(CommandBar.HEALTH_DP.x, CommandBar.HEALTH_DP.y)
	pips.apply_dp()
	fit_label()


## The brackets of an enemy building's chip (none for any other), as `HealthBarLayer` frames a
## selected building: four corners round the picture, each an arm `FRAME_ARM_DP` long at the
## most and `FRAME_THICK_DP` thick, the dark outline of every arm first (8 rects), then the 8
## arms, in the card's coordinates. They are drawn over the picture and take no room.
func frame_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not enemy:
		return out
	var box: Rect2 = Rect2(Vector2.ZERO, card.size)  # In the card's own coordinates.
	var dp: float = UiScale.base_px_per_dp()
	var arm: float = minf(HealthBarLayer.FRAME_ARM_DP * dp, 0.4 * minf(box.size.x, box.size.y))
	var thick: float = HealthBarLayer.FRAME_THICK_DP * dp
	for outline: int in 2:
		for arm_at: int in 8:
			var corner: int = arm_at >> 1
			var way: Vector2 = Vector2(-1.0 if corner & 1 else 1.0, -1.0 if corner & 2 else 1.0)
			var from: Vector2 = Vector2(
				box.end.x if corner & 1 else box.position.x,
				box.end.y if corner & 2 else box.position.y
			)
			var along: Vector2 = Vector2(arm, thick) if arm_at & 1 == 0 else Vector2(thick, arm)
			var rect: Rect2 = Rect2(from, along * way).abs()
			out.append(rect.grow(HealthBarLayer.EDGE_DP * dp) if outline == 0 else rect)
	return out


## Paints the brackets on the card, after its picture (the card's `draw` signal).
func _paint_frame() -> void:
	var rects: Array[Rect2] = frame_rects()
	for index: int in rects.size():
		var tone: StringName = &"edge" if index < 8 else &"enemy"
		card.draw_rect(rects[index], get_theme_color(tone, CommandBar.FRAME))
