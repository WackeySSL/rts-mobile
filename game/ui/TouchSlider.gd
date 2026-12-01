class_name TouchSlider
extends HSlider
## An HSlider a finger can move (bug B27). The project keeps `emulate_mouse_from_touch` off, because
## the match's gesture layer reads raw touch, and the stock slider reads only mouse events, so a tap
## or a sideways drag on it did nothing on a phone. This one reads `InputEventScreenTouch` and
## `InputEventScreenDrag` itself:
## - a sideways drag past `InputSettings.tap_slop_dp` follows the finger;
## - a tap that does not move sets the step under the finger on release;
## - a vertical drag is left to the page (`TouchScroll` takes it before this control sees it).
## Mouse input is unchanged (the engine's own handler still runs beside this one).

## The thresholds: `tap_slop_dp` is the drag slop (data/input_settings.tres).
var settings: InputSettings = preload("res://data/input_settings.tres")

var _finger: int = -1  ## The touch index being followed, -1 for none.
var _from: Vector2
var _dragging: bool = false


func _gui_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if touch != null:
		# A press of the followed index again: its release went to the page (`TouchScroll` keeps
		# the release of a touch it scrolled), so the old touch is over and this one starts afresh.
		if touch.pressed and (_finger == -1 or touch.index == _finger) and editable:
			_finger = touch.index
			_from = touch.position
			_dragging = false
			accept_event()
		elif not touch.pressed and touch.index == _finger:
			if not _dragging and not touch.canceled:
				_set_from_x(touch.position.x)
			_finger = -1
			_dragging = false
			accept_event()
	elif drag != null and drag.index == _finger:
		if not _dragging and absf(drag.position.x - _from.x) > UiScale.dp(settings.tap_slop_dp):
			_dragging = true
		if _dragging:
			_set_from_x(drag.position.x)
		accept_event()


## The step under local x: the slider's width spans min to max.
func _set_from_x(x: float) -> void:
	if size.x <= 0.0:
		return
	var ratio: float = clampf(x / size.x, 0.0, 1.0)
	value = min_value + ratio * (max_value - min_value)
