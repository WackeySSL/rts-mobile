class_name MissionRetryOffer
extends RewardedOffer
## The rewarded retry of a lost mission (plan P733, ADR 0056 section 16): the generic rewarded
## offer "RETRY WITH +500 CREDITS", and under it the ad mark and the line "No third star on this
## try". The result screen puts it in its `OfferSlot` in place of the Double XP offer while it shows
## a lost mission (`set_mission`), so the screen still holds one offer. It shows only while a
## rewarded ad is ready; a tap shows the ad, and `AdService.grant_mission_retry(mission)` runs only
## inside the SDK's reward callback (RewardRelay), bound to the service, never to the screen. The
## base's `granted` follows in the same callback: the screen then starts the mission, whose start
## takes the grant (MenuFlow). A closed or failed ad grants nothing and the offer stays.
## No layout shift under the finger (the ad policy forbids it): while it holds a mission the offer
## keeps its full height (button, line and the `banner_gap_dp` gap), invisible and untappable until
## an ad is ready; only the grant (the player's own action) collapses it. A shown button ignores
## taps for `reward_arm_ms`. Remove ads does not hide it: rewarded stays. The texts and the amount
## come from `data/ads_settings.tres`.

const PLACEMENT: StringName = &"mission_retry"
## The ad mark's and the line's look: the banner caption's.
const CAPTION_VARIATION: StringName = &"AdCaption"

## Milliseconds clock for the arm delay; tests replace it with a fake one.
var now_ms: Callable = Time.get_ticks_msec

var _mission: StringName = &""
var _note: Label = Label.new()
var _line: HBoxContainer
var _live: bool = false
var _armed_at_ms: int = 1 << 60


func _init() -> void:
	super()
	name = &"MissionRetryOffer"
	configure(
		null, PLACEMENT, settings.reward_retry_text % settings.reward_retry_credits, Callable()
	)
	var line: HBoxContainer = HBoxContainer.new()
	line.name = &"NoteLine"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	move_child(line, _button.get_index() + 1)
	var mark: Label = Label.new()
	mark.name = &"AdMark"
	mark.text = settings.reward_retry_mark
	mark.theme_type_variation = CAPTION_VARIATION
	line.add_child(mark)
	_note.name = &"Note"
	_note.text = settings.reward_retry_note
	_note.theme_type_variation = CAPTION_VARIATION
	# One short line, centred with the mark under the button (no wrap: a wrapped Label in a box
	# has no width of its own).
	line.add_child(_note)
	_line = line
	var gap: Control = Control.new()
	gap.name = &"Gap"
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = Vector2(0, settings.banner_gap_dp)
	gap.add_child(floor_dp)
	add_child(gap)
	_show(false)


## The lost mission the offer retries, or empty for none (a win, a skirmish, another screen).
func set_mission(mission_id: StringName) -> void:
	if _busy:
		return
	_mission = mission_id
	on_reward = Callable()
	refresh()


## Uses another AdService than the autoload (tests).
func use_service(service_node: AdServiceScript) -> void:
	configure(service_node, PLACEMENT, reward_text, on_reward, _scope)


## True while the button shows an ad that can be tapped.
func is_offered() -> bool:
	return _live and is_visible_in_tree()


func _may_offer() -> bool:
	return _mission != &"" and super()


func _show(on: bool) -> void:
	var was: bool = _live
	_live = on
	visible = on or (_mission != &"" and not _done and _claimed_scope != null)
	# Not a colour: 1 while shown, 0 while the offer only holds its space.
	_button.modulate.a = float(on)
	_line.modulate.a = float(on)
	_button.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	_button.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	if on and not was:
		_armed_at_ms = int(now_ms.call()) + settings.reward_arm_ms


func _on_pressed() -> void:
	if not _live or int(now_ms.call()) < _armed_at_ms:
		return
	var svc: AdServiceScript = _resolve_service()
	if svc == null:
		return
	on_reward = svc.grant_mission_retry.bind(_mission)
	super()


## The slot hides itself while this offer is hidden, so the base's parent test would never let the
## offer show: the offer follows the screen (the slot's owner) instead.
func _screen_shown() -> bool:
	var screen: CanvasItem = _find_scope() as CanvasItem
	return is_inside_tree() and (screen == null or screen.is_visible_in_tree())


func _bind_parent() -> void:
	var screen: CanvasItem = _find_scope() as CanvasItem
	if screen != null and not screen.visibility_changed.is_connected(refresh):
		screen.visibility_changed.connect(refresh)


func _unbind_parent() -> void:
	var screen: CanvasItem = _find_scope() as CanvasItem
	if screen != null and screen.visibility_changed.is_connected(refresh):
		screen.visibility_changed.disconnect(refresh)
