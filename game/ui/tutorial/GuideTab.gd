class_name GuideTab
extends Button
## The guide card's tab (ADR 0048 section 1, plan row P589): one button, 48 dp square, with the
## card counter ("3/26") over a chevron that points down while the card is open and up while it is
## folded. It stands at the dock's scope-side corner, or in its own slot where the dock has no
## room. Moved out of `CoachMark` (follow-up N3) with its own metrics; the behaviour is unchanged.

const MIN_TARGET_DP: float = GuideRing.MIN_TARGET_DP
const CHEVRON_PATH: String = "res://assets/art/svg/icons/glyph_chevron.svg"
const CHEVRON_DP: Vector2 = Vector2(14.0, 10.0)

var counter: Label
var chevron: TextureRect


func _init() -> void:
	name = "Tab"
	theme_type_variation = &"PauseButton"
	focus_mode = Control.FOCUS_NONE
	visible = false
	var stack: VBoxContainer = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 0)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	counter = Label.new()
	counter.name = "Counter"
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chevron = TextureRect.new()
	chevron.name = "Chevron"
	chevron.texture = load(CHEVRON_PATH)
	chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chevron.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chevron.resized.connect(_on_chevron_resized)
	stack.add_child(counter)
	stack.add_child(chevron)
	add_child(stack)


## A resize or turn: the 48 dp floor and the chevron's size in px for `dp`.
func apply_metrics(dp: float) -> void:
	custom_minimum_size = Vector2(MIN_TARGET_DP, MIN_TARGET_DP) * dp
	chevron.custom_minimum_size = CHEVRON_DP * dp


## The chevron points down while the card is open, up while it is folded.
func show_open(open: bool) -> void:
	chevron.rotation = 0.0 if open else PI


## At the dock's scope-side corner (right; `mirror`, left) when `roomy`, else at `slot`. The same
## place whether the card is open or folded.
func place(roomy: bool, dock: Rect2, slot: Rect2, mirror: bool, dp: float) -> void:
	var size_px: Vector2 = Vector2(MIN_TARGET_DP, MIN_TARGET_DP) * dp
	size = size_px
	if roomy:
		var left: float = dock.position.x if mirror else dock.end.x - size_px.x
		global_position = Vector2(left, dock.position.y)
	else:
		global_position = slot.position


func _on_chevron_resized() -> void:
	chevron.pivot_offset = chevron.size / 2.0
