class_name ScrollHint
extends Control
## A thin pill at the right edge of a scroll list that hides its own bar (row 220, Michael
## 2026-12-15; the build drawer's card list, `SCROLL_MODE_SHOW_NEVER`, which since rows 213 and 219
## ends on a whole row, so nothing else says that more cards lie below). It shows only while the
## list holds more than it shows; its length is the share on view and its place the scroll's
## position. It stands in the list's right margin (`inset_px` beyond the list's edge), never over a
## card, and takes no touch. At rest it is dim; a scroll lights it for `ACTIVE_S`, then it fades
## back over `FADE_S`. With reduced effects (`MenuPrefs.reduced_effects`) it keeps one alpha.
## View only: no Command.

const WIDTH_DP: float = 3.0
const LEAST_DP: float = 24.0  ## The pill is never shorter, however long the list.
const REST_ALPHA: float = 0.45
const ACTIVE_ALPHA: float = 0.9
const REDUCED_ALPHA: float = 0.6
const ACTIVE_S: float = 1.0
const FADE_S: float = 0.3

var scroll: ScrollContainer = null  ## The list it follows.
var color: Color = Color.WHITE
var inset_px: float = 0.0  ## From the list's right edge to the pill's left edge, base px.
## Room at the list's foot that scrolls but hides nothing (the upright drawer's foot room under the
## gesture bar, P120i), base px: a list no longer than that shows no pill.
var slack_px: float = 0.0
var reduced: bool = false  ## Forced reduced effects (tests); `MenuPrefs` is read as well.
var _seen: float = NAN  ## The scroll position last seen.
var _since: float = INF  ## Seconds since the list last scrolled.
var _style: StyleBoxFlat = StyleBoxFlat.new()


func _ready() -> void:
	name = "ScrollHint"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(delta: float) -> void:
	advance(delta)


## One frame: shows the pill while the list holds more than it shows, at its place and length.
func advance(delta: float) -> void:
	visible = scroll != null and scroll.is_visible_in_tree() and _more() - slack_px > 1.0
	if not visible:
		_seen = NAN
		return
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	if bar.value != _seen:
		_since = 0.0 if not is_nan(_seen) else INF  # A scroll lights it; first showing does not.
		_seen = bar.value
	else:
		_since += delta
	var area: Rect2 = scroll.get_global_rect()
	var width: float = UiScale.dp(WIDTH_DP)
	var length: float = maxf(area.size.y * bar.page / bar.max_value, UiScale.dp(LEAST_DP))
	var top: float = (area.size.y - length) * clampf(bar.value / _more(), 0.0, 1.0)
	global_position = Vector2(area.end.x + inset_px, area.position.y + top)
	size = Vector2(width, length)
	modulate.a = _alpha()
	queue_redraw()


func _more() -> float:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	return bar.max_value - bar.page


func _alpha() -> float:
	if reduced or MenuPrefs.reduced_effects():
		return REDUCED_ALPHA
	if _since <= ACTIVE_S:
		return ACTIVE_ALPHA
	var fade: float = clampf((_since - ACTIVE_S) / FADE_S, 0.0, 1.0)
	return lerpf(ACTIVE_ALPHA, REST_ALPHA, fade)


func _draw() -> void:
	_style.bg_color = color
	_style.set_corner_radius_all(roundi(size.x * 0.5))
	draw_style_box(_style, Rect2(Vector2.ZERO, size))
