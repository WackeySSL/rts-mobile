class_name TickerLabel
extends Control
## One line of text that runs when it does not fit (plan row NS20, Michael's answer of 2026-12-08:
## a running line instead of a cut one). A line that fits stands still. A line wider than this
## control holds `hold` at its start, runs left at `speed` to its end, holds `hold` there and
## jumps back, over and over (`offset_at`, a pure function of the elapsed time). It processes only
## while it overflows and is visible, and allocates nothing per frame: the shaped line is made
## when the text, the look or the width changes and only drawn at its offset after. Under reduced
## effects (`MenuPrefs.reduced_effects`, the player asked for less motion) it never runs: the line
## is trimmed with an ellipsis instead. The speed and the hold are the theme's constants of type
## `TickerLabel` (`speed_dp`, `hold_ms`); the font, size and colour are those of the Label
## variation `label_variation`. It draws its own text (no child node), clipped to its rect. UI
## only: it reads the frame's real delta and never the match.

const THEME_TYPE: StringName = &"TickerLabel"

## The text, and the Label look it is drawn in.
var text: String = "":
	set = set_text
var label_variation: StringName = &"Label":
	set = set_label_variation
## Whether the player asked for less motion: `MenuPrefs.reduced_effects`, read again each time the
## line comes into view and on `follow_prefs` (the pause menu calls it when its Settings overlay
## closes), so a switch made mid-match counts at once.
var reduced: bool = false:
	set = set_reduced
## Tests: -1 follows the prefs; 0 or 1 holds `reduced` false or true, whatever the prefs say.
var forced_reduced: int = -1:
	set = set_forced_reduced

var _line: TextLine = TextLine.new()
var _text_px: float = 0.0  ## The whole text's width, px.
var _color: Color  ## The look's font colour, read with the font.
var _elapsed: float = 0.0
var _offset: float = 0.0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS  # UI motion: never held by a tree pause.
	resized.connect(_refit)
	visibility_changed.connect(_on_visibility)
	set_process(false)


func _ready() -> void:
	follow_prefs()
	_reshape()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_reshape()


## Where the text's left edge stands, px, `elapsed_s` seconds after the line started: 0 through
## the first hold, then left at `speed_px_s` to `-overflow_px`, held there for `hold_s`, then back
## to 0, repeating. Always 0 when the text fits (`overflow_px` <= 0) or the speed is not positive.
static func offset_at(
	elapsed_s: float, overflow_px: float, speed_px_s: float, hold_s: float
) -> float:
	if overflow_px <= 0.0 or speed_px_s <= 0.0:
		return 0.0
	var run_s: float = overflow_px / speed_px_s
	var cycle: float = 2.0 * hold_s + run_s
	var at: float = fposmod(elapsed_s, cycle)
	if at <= hold_s:
		return 0.0
	if at >= hold_s + run_s:
		return -overflow_px
	return -(at - hold_s) * speed_px_s


func set_text(value: String) -> void:
	if value == text:
		return
	text = value
	_elapsed = 0.0
	_reshape()


func set_label_variation(value: StringName) -> void:
	label_variation = value
	_reshape()


func set_reduced(value: bool) -> void:
	reduced = value
	_refit()


func set_forced_reduced(value: int) -> void:
	forced_reduced = value
	follow_prefs()


## Reads the player's Reduced effects again (or the test's `forced_reduced`) and refits.
func follow_prefs() -> void:
	reduced = MenuPrefs.reduced_effects() if forced_reduced < 0 else forced_reduced == 1


func _on_visibility() -> void:
	if is_visible_in_tree():
		follow_prefs()  # It refits.
	else:
		_refit()


## How far the whole text reaches past this control, px (0 when it fits).
func overflow_px() -> float:
	return maxf(_text_px - size.x, 0.0)


## Whether the line runs now (it overflows, is shown and motion is allowed).
func is_running() -> bool:
	return is_processing()


## Where the text is drawn now, px (0 or less).
func offset() -> float:
	return _offset


## Whether the drawn line is trimmed with an ellipsis (it overflows under reduced effects).
func is_trimmed() -> bool:
	return reduced and overflow_px() > 0.0


func _get_minimum_size() -> Vector2:
	return Vector2(0.0, _line.get_size().y)


func _process(delta: float) -> void:
	_elapsed += delta
	_offset = offset_at(_elapsed, overflow_px(), _speed_px(), _hold_s())
	queue_redraw()


func _draw() -> void:
	var y: float = (size.y - _line.get_size().y) / 2.0
	_line.draw(get_canvas_item(), Vector2(_offset, y), _color)


## Shapes the whole text in the look's font (on a text or theme change, never per frame).
func _reshape() -> void:
	var font: Font = get_theme_font(&"font", label_variation)
	var font_size: int = get_theme_font_size(&"font_size", label_variation)
	_color = get_theme_color(&"font_color", label_variation)
	_line.clear()
	_line.width = -1.0
	_line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if font != null:
		_line.add_string(text, font, font_size)
	_text_px = _line.get_size().x
	update_minimum_size()
	_refit()


## Runs the line while it overflows, is shown and motion is allowed; else it stands at 0, trimmed
## with an ellipsis under reduced effects.
func _refit() -> void:
	var trim: bool = reduced
	_line.width = size.x if trim else -1.0
	_line.text_overrun_behavior = (
		TextServer.OVERRUN_TRIM_ELLIPSIS if trim else TextServer.OVERRUN_NO_TRIMMING
	)
	var run: bool = not trim and is_visible_in_tree() and overflow_px() > 0.0
	if not run:
		_elapsed = 0.0
		_offset = 0.0
	set_process(run)
	queue_redraw()


func _speed_px() -> float:
	return UiScale.dp(float(get_theme_constant(&"speed_dp", THEME_TYPE)))


func _hold_s() -> float:
	return get_theme_constant(&"hold_ms", THEME_TYPE) / 1000.0
