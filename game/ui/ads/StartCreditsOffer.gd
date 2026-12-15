class_name StartCreditsOffer
extends RewardedOffer
## The starting-credits offer of the map select (ADR 0039 section 7, plan P433): the generic
## rewarded offer, "+500 credits next match". A tap shows the ad; the service's
## `grant_start_credits_bonus(reward_start_credits)` runs only inside the SDK's reward callback
## (RewardRelay), bound to the service, never to the screen. The grant lands in the ledger's
## `ads` section; this widget writes no `MatchSetup` (MenuFlow takes the bonus at match start,
## once). Once the bonus is pending the button shows the pending text, untappable but not greyed,
## and no second ad is offered; it clears by itself after the match start took the bonus (the
## recheck timer and the screen's visibility ask the service again). Remove ads does not hide it:
## rewarded stays. Text and amount come from `data/ads_settings.tres`.
## No layout shift (the ad policy forbids it): while it holds a slot the offer keeps its full height
## (the button, invisible and untappable until an ad is ready, plus `banner_gap_dp` below), so an ad
## that loads late moves nothing, START included. A shown button ignores taps for `reward_arm_ms`.
## One exception, decided once per visit when the screen opens: with consent already answered "no
## ads" and no bonus pending, the offer takes no space at all. It never grows or shrinks while the
## screen is visible; a late consent waits for the next visit, and unknown consent keeps the space.
## The screen may also say there is no room for it (`no_room`, P698c, Michael 2026-12-15: on a
## screen too short for the Skirmish screen's NEW MAP plate and the offer, the offer gives way): it
## then takes no space and offers nothing. The screen sets it from its layout without the offer, so
## it changes only when the screen is laid out anew (opened or turned), never while an ad loads.
## `granted` (the base's signal) may emit more than once per offer: a grant does not end the offer.

const PLACEMENT: StringName = &"start_credits"

## Milliseconds clock for the arm delay; tests replace it with a fake one.
var now_ms: Callable = Time.get_ticks_msec
## P698c: the screen has no room for the offer (see the class comment).
var no_room: bool = false:
	set = _set_no_room

var _live: bool = false
var _pending: bool = false
var _armed_at_ms: int = 1 << 60
var _decided: bool = false
var _collapsed: bool = false


func _init() -> void:
	super()
	_follows_screen = true  # It sits in an OfferSlot.
	name = &"StartCreditsOffer"
	var text: String = settings.reward_credits_text % settings.reward_start_credits
	configure(null, PLACEMENT, text, Callable())
	var gap: Control = Control.new()
	gap.name = &"Gap"
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = Vector2(0, settings.banner_gap_dp)
	gap.add_child(floor_dp)
	add_child(gap)
	_show(false)


## The height the offer takes while it holds its slot (the button and the gap under it), whether it
## shows now or not: what a screen counts when it decides `no_room`.
func held_px() -> float:
	var gap: Control = get_node_or_null(^"Gap") as Control
	var gap_px: float = gap.get_combined_minimum_size().y if gap != null else 0.0
	return _button.get_combined_minimum_size().y + gap_px + get_theme_constant(&"separation")


## Uses another AdService than the autoload (tests).
func use_service(service_node: AdServiceScript) -> void:
	configure(service_node, PLACEMENT, reward_text, on_reward, _scope)


## True while the button shows an ad that can be tapped.
func is_offered() -> bool:
	return _live and is_visible_in_tree()


## True while the offer's ad is loading, open or closing (START waits for it).
func is_running() -> bool:
	return _busy


## True while the granted bonus waits for the next match.
func is_pending() -> bool:
	return _pending and is_visible_in_tree()


## The grant is not "done": after it the offer shows the pending state, and a bonus that was taken
## may be earned again. The relay's own once-per-tap guard stops a second callback.
func note_granted() -> bool:
	return true


func _may_offer() -> bool:
	return not _pending_now() and super()


func _pending_now() -> bool:
	var svc: AdServiceScript = _resolve_service()
	return svc != null and svc.pending_start_credits() > 0


func _show(on: bool) -> void:
	var was: bool = _live
	_pending = _claimed_scope != null and _pending_now()
	_decide_visit()
	_live = on and not _pending and not _collapsed and not no_room
	visible = _claimed_scope != null and not _collapsed and not no_room
	_button.modulate.a = float(_live or _pending)  # 0 while it only holds its space.
	_button.mouse_filter = Control.MOUSE_FILTER_STOP if _live else Control.MOUSE_FILTER_IGNORE
	_button.focus_mode = Control.FOCUS_ALL if _live else Control.FOCUS_NONE
	if _pending:
		var waiting: int = _resolve_service().pending_start_credits()
		_button.text = (settings.reward_credits_pending_text % waiting).to_upper()
	else:
		_button.text = reward_text.to_upper()
	if _live and not was:
		_armed_at_ms = int(now_ms.call()) + settings.reward_arm_ms


## Giving up the slot (the screen hides, another service) ends the visit.
func _release() -> void:
	super()
	_decided = false


## Once per visit, when the offer takes its slot: collapse for consent that said no.
func _decide_visit() -> void:
	if _claimed_scope == null:
		_decided = false
		_collapsed = false
	elif not _decided:
		_decided = true
		var svc: AdServiceScript = _resolve_service()
		_collapsed = (
			svc != null and svc.consent_state() == AdServiceScript.ConsentState.NO and not _pending
		)


func _set_no_room(on: bool) -> void:
	if on == no_room:
		return
	no_room = on
	refresh()  # Asks the service again: room back shows a loaded ad at once.


func _on_pressed() -> void:
	if not _live or int(now_ms.call()) < _armed_at_ms:
		return
	var svc: AdServiceScript = _resolve_service()
	if svc == null:
		return
	on_reward = svc.grant_start_credits_bonus.bind(settings.reward_start_credits)
	super()
