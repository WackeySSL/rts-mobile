class_name WebFullscreen
extends Node
## Fullscreen for the web preview (ADR 0066 sections 10 to 12, plan row NS9). A phone browser tab
## has no room for the menus (the bars take about 110 dp), so on the mobile web the release of the
## first tap asks the browser for fullscreen. On the web, `DisplayServer.window_set_mode` with
## `WINDOW_MODE_FULLSCREEN` asks the Fullscreen API for the canvas. A browser allows that only
## inside a user activation, so the call is made inside `_input` of the release itself, never later
## (not in a timer or a deferred call). A refusal leaves a console error and no mode change, so the
## node watches the mode `CHECK_MS` later; when it is still not fullscreen the session is `refused`.
## A tap asks at most once a session (`auto_asked`), so a player who leaves fullscreen stays
## windowed; after that only the FULL SCREEN chip of the main menu asks (`ask_browser`). Only
## the menu root and the battle scene carry it; nothing here touches the sim or a Command. If the
## browser refuses Godot's call on a phone, the fallback is a `pointerup` listener in the preset's
## `html/head_include` that calls `canvas.requestFullscreen()` (not added: plan section 5).

const CHECK_MS: int = 1500  ## How long a request has to take before it counts as refused.

## Set once a request did not take; for the rest of the session the taps do not ask again.
static var refused: bool = false
## Set by the first request a tap made; taps never ask again this session.
static var auto_asked: bool = false
static var _asked_at_ms: int = 0

## Tests replace these.
var is_mobile_web: Callable = WebFullscreen.mobile_web
var mode_of: Callable = func() -> int: return DisplayServer.window_get_mode()
var below_floor: Callable = func() -> bool: return MenuScreen.is_below_floor(get_viewport())
var ask: Callable = WebFullscreen.ask_browser


## The decision, pure: ask for fullscreen on this release only on the mobile web, below the floor,
## while the window is not fullscreen, the browser has not refused this session and no tap has
## asked before.
static func should_request(
	mobile_web: bool, mode: int, below_the_floor: bool, was_refused: bool, was_asked: bool
) -> bool:
	return (
		mobile_web
		and below_the_floor
		and not is_fullscreen(mode)
		and not was_refused
		and not was_asked
	)


static func is_fullscreen(mode: int) -> bool:
	return (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)


## A phone's browser (the Godot feature tags `web_android` and `web_ios`).
static func mobile_web() -> bool:
	return OS.has_feature("web") and (OS.has_feature("web_android") or OS.has_feature("web_ios"))


## An iPhone (iPad Safari reports a Mac and has element fullscreen): Safari has none for a canvas.
static func is_ios() -> bool:
	return OS.has_feature("web") and OS.has_feature("web_ios")


## The call, from an input handler (the chip's press is one). Marks the time to check the result.
static func ask_browser() -> void:
	_asked_at_ms = maxi(Time.get_ticks_msec(), 1)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # The pause menu counts too.


func _input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch == null or touch.pressed:
		return  # The release: the button under the finger has finished its press.
	if should_request(
		is_mobile_web.call(), mode_of.call(), below_floor.call(), refused, auto_asked
	):
		auto_asked = true
		ask.call()


func _process(_delta: float) -> void:
	if _asked_at_ms == 0 or Time.get_ticks_msec() - _asked_at_ms < CHECK_MS:
		return
	_asked_at_ms = 0
	refused = not is_fullscreen(mode_of.call())
