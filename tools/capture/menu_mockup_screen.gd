extends MenuScreen
## Developer tool (plan row NS5, no-scroll menus): the frame of one mockup screen. It is the real
## `MenuScreen`: the same safe-rect frame, footer bar, back link, hint and foot banner slot,
## with the real theme. A mockup adds its content with `builder` (a Callable taking this screen,
## may be a coroutine) after the frame is built. It is a stub, not a feature: no route, no Command.
## Not part of the game: `tools/capture/` is left out of every export.
## After the layout settles the tool calls `measure()` (the content's own height against the room
## the scroll gives it, in dp) and then `fill_room()`, which gives the column the whole room so a
## pane or a text view can fill it. A content taller than its room shows a scroll bar: the shot then
## tells the truth about a screen that does not fit.

var screen_title: String = ""
var back_text: String = ""
var footer_hint: String = ""
var builder: Callable = Callable()
## The column's width in dp; 0 takes the whole room the frame gives (`column_room_px`).
var width_dp: float = 0.0
## The main menu's footer: the profile line instead of a back link.
var root_footer: bool = false
## The `AdBannerBand` for the foot slot, or null for no banner. Set before the screen is added.
var band: Control = null
var built: bool = false
## Filled by `measure()`: the content's height and the room, both in dp.
var content_dp: float = 0.0
var room_dp: float = 0.0


func _ready() -> void:
	top_left = true
	super()
	if root_footer:
		footer.visible = true
		back_link.visible = false
		hint_label.visible = false
	else:
		use_footer(footer_hint)
		if not back_text.is_empty():
			set_back_name(back_text)
	if band != null:
		slot.host(band)
	if builder.is_valid():
		await builder.call(self)
	_apply()
	built = true


func screen_name() -> String:
	return screen_title


## The column as wide as the room, or `width_dp` when that is less.
func _apply() -> void:
	super()
	if column == null:
		return
	var room: float = column_room_px()
	column.custom_minimum_size.x = room if width_dp <= 0.0 else minf(room, UiScale.dp(width_dp))


## The content's own height and the room, in dp. The column must have no height of its own yet.
func measure() -> void:
	column.custom_minimum_size.y = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	var gap: float = UiScale.dp(GAP_DP)
	content_dp = column.get_combined_minimum_size().y / UiScale.base_px_per_dp()
	room_dp = (scroll.size.y - 2.0 * gap) / UiScale.base_px_per_dp()


## Gives the column the whole room, so an expanding child fills it.
func fill_room() -> void:
	column.custom_minimum_size.y = maxf(room_dp * UiScale.base_px_per_dp(), 0.0)
