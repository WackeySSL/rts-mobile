class_name DeployRing
extends Control
## The set-up ring on a selection chip's card (ADR 0063 section 8, plan P860): a grey track and the
## set-up's share drawn clockwise from the top, the strike button's ring look (its theme colours).
## Hidden without a share. It redraws only when the percent changes and takes no touch.

const RING_DP: float = 4.0
const POINTS: int = 48
const TRACK: StringName = &"ring_track"
const FILL: StringName = &"ring_charge"
const THEME: StringName = &"StrikeButton"

var percent: int = -1  ## 0 to 100, -1 for none.


func _init() -> void:
	name = "DeployRing"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


## Shows the ring at `value` percent (-1 hides it); a repeat of the same value does nothing.
func show_percent(value: int) -> void:
	if value == percent:
		return
	percent = value
	visible = value >= 0
	queue_redraw()


func _draw() -> void:
	var width: float = UiScale.dp(RING_DP)
	var reach: float = minf(size.x, size.y) * 0.5 - width * 0.5
	if reach <= 0.0:
		return  # Not laid out yet.
	var middle: Vector2 = size * 0.5
	draw_arc(middle, reach, 0.0, TAU, POINTS, get_theme_color(TRACK, THEME), width, true)
	if percent > 0:
		var turn: float = TAU * percent / 100.0
		var fill: Color = get_theme_color(FILL, THEME)
		draw_arc(middle, reach, -PI * 0.5, -PI * 0.5 + turn, POINTS, fill, width, true)
