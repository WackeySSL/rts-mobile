class_name RankBadge
extends Control
## A rank's badge (row 273): the rank's stripes (`RankInsignia`) in a framed box, the theme's
## `RankBadge` and `RankBadgeOn`. CURRENT is the player's rank (amber stripes and frame on the amber
## wash), EARNED one below it (amber stripes, plain frame), LOCKED one still to reach (dim). A word
## always stands beside or under it, so the state never rests on colour alone. The owner sets the
## rank and the state, and calls `apply_dp` when the dp changes.

enum State { CURRENT, EARNED, LOCKED }

const BOX_DP: float = 42.0
const STRIPES_SHARE: float = 0.6  ## The stripes' square as a share of the box.

## The box's side; the ladder's current rank is larger.
var box_dp: float = BOX_DP:
	set(value):
		box_dp = value
		apply_dp()
var rank: int = 1:
	set(value):
		rank = value
		_stripes.rank = value
var max_rank: int = 7:
	set(value):
		max_rank = value
		_stripes.max_rank = value
var state: State = State.CURRENT:
	set(value):
		state = value
		_stripes.token = &"text_mute" if value == State.LOCKED else &"money"
		queue_redraw()

var _stripes: RankInsignia = RankInsignia.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_stripes)


func _ready() -> void:
	resized.connect(_place)
	apply_dp()


func apply_dp() -> void:
	custom_minimum_size = UiScale.dp_vec(box_dp, box_dp)
	_stripes.side_dp = box_dp * STRIPES_SHARE
	_place()
	queue_redraw()


func _place() -> void:
	_stripes.size = _stripes.custom_minimum_size
	_stripes.position = (size - _stripes.size) * 0.5


func _draw() -> void:
	var look: StringName = &"RankBadgeOn" if state == State.CURRENT else &"RankBadge"
	draw_style_box(get_theme_stylebox(&"panel", look), Rect2(Vector2.ZERO, size))
