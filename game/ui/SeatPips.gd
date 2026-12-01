class_name SeatPips
extends Control
## A carrier chip's seats: a row of squares, one per seat, filled for a squad aboard and hollow for
## a free seat (the shape tells them apart, not the colour).

var seats: int = 0
var aboard: int = 0
var tone: Color


func show_seats(total: int, filled: int, colour: Color) -> void:
	var shown: int = mini(total, CommandBar.PIPS_MAX)
	var lit: int = mini(filled, shown)
	if shown == seats and lit == aboard and colour == tone:
		return
	seats = shown
	aboard = lit
	tone = colour
	visible = seats > 0
	apply_dp()
	queue_redraw()


func apply_dp() -> void:
	var dp: float = UiScale.base_px_per_dp()
	custom_minimum_size = Vector2(
		seats * (CommandBar.PIP_DP + CommandBar.PIP_GAP_DP) * dp, CommandBar.PIP_DP * dp
	)


func _draw() -> void:
	var dp: float = UiScale.base_px_per_dp()
	var side: float = CommandBar.PIP_DP * dp
	for index: int in seats:
		var box: Rect2 = Rect2(
			Vector2(index * (CommandBar.PIP_DP + CommandBar.PIP_GAP_DP) * dp, 0.0),
			Vector2(side, side)
		)
		if index < aboard:
			draw_rect(box, tone)
		else:
			draw_rect(box.grow(-dp * 0.5), tone, false, maxf(dp, 1.0))
