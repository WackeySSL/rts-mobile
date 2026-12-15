class_name ChipHealthBar
extends ProgressBar
## A chip's health bar. An enemy building's is amber (the theme's `EnemyHealth`) with a notch in
## its top edge, the cue that does not rest on colour alone: `HealthBarLayer`'s enemy bar.

var enemy: bool = false


func set_enemy(on: bool) -> void:
	enemy = on
	theme_type_variation = CommandBar.ENEMY_BAR if on else &""
	queue_redraw()


## The notch, `NOTCH_WIDTH_DP` by `NOTCH_DEPTH_DP` at the middle of the top edge (empty for an
## own bar).
func notch_rect() -> Rect2:
	if not enemy:
		return Rect2()
	var dp: float = UiScale.base_px_per_dp()
	var width: float = HealthBarLayer.NOTCH_WIDTH_DP * dp
	return Rect2(roundf((size.x - width) / 2.0), 0.0, width, HealthBarLayer.NOTCH_DEPTH_DP * dp)


func _draw() -> void:
	var notch: Rect2 = notch_rect()
	if notch.size != Vector2.ZERO:
		draw_rect(notch, get_theme_color(&"edge", CommandBar.FRAME))
