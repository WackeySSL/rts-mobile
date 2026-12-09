class_name NumberBadge
extends Control
## The number of an objective's place in the briefing's list (P709), drawn as the badge on the map
## (`BriefingMap.draw_badge`), so the list and the map link up. Takes no touch.

var number: int = 0
## The badge's radius in dp: the map's by default; the briefing's list draws it smaller (NS15).
var pin_dp: float = BriefingMap.PIN_DP


func _init(value: int = 0, radius_dp: float = BriefingMap.PIN_DP) -> void:
	number = value
	pin_dp = radius_dp
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	var side: float = UiScale.dp(pin_dp * 2.0 + BriefingMap.EDGE_DP * 2.0)
	custom_minimum_size = Vector2(side, side)


func _draw() -> void:
	var font: Font = get_theme_font(&"font", &"Label")
	var font_size: int = get_theme_font_size(&"font_size", &"Label")
	var radius: float = UiScale.dp(pin_dp)
	BriefingMap.draw_badge(self, size * 0.5, radius, str(number), font, font_size)
