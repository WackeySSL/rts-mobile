extends RefCounted
## What a suite that sets the window size or a UiScale override must leave as it found it (P524c).
## Not a test suite. A suite that builds UI calls `restore` in `after_test`; a suite that reads dp
## or a stretch calls `leaks` in `before` and fails with the names, so a leak shows up at its
## source (the suite that ran just before) and not as a wrong dp width far from the cause.
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const LANDSCAPE_BASE: Vector2i = Vector2i(1280, 720)


## Puts the window back to `size` and clears the UiScale override, per test. The UiOrientation
## autoload follows the window's size_changed, so the content scale size comes back with it.
static func restore(window: Window, size: Vector2i) -> void:
	UiScale.clear_override()
	window.size = size


## The leaks to read off the live tree, as lines for a failure message; empty when there are none.
## The headless window is not any of the six test screens, so one of them is a suite's leftover.
static func leaks(tree: SceneTree) -> Array[String]:
	var found: Array[String] = []
	var root: Window = tree.root
	if UiScale.has_override():
		found.append("a UiScale override is still set")
	var base: Vector2i = UiScale.base_size_for(root.size, LANDSCAPE_BASE)
	if root.content_scale_size != base:
		found.append(
			(
				"content scale size %s is not the base %s of the window"
				% [root.content_scale_size, base]
			)
		)
	if DisplayServer.get_name() == "headless" and ScreenSizes.ALL.has(root.size):
		found.append("the window is still %s, a size a suite set" % [root.size])
	if WorldSort.bake_through.is_valid():
		found.append("WorldSort.bake_through is still set (a suite without AtlasCache.end)")
	if tree.current_scene != null:
		found.append("current_scene is %s" % [tree.current_scene.name])
	found.append_array(ad_service_leaks(tree))
	return found


## What a suite left on the live `/root/AdService` autoload: a banner request still open, a banner
## up or alive, or a consent answer. A banner band asks the autoload, so any of these shows up as
## an ad band in a later suite's pause menu or main menu. The autoload starts with consent unknown
## and no request, so anything else is a suite's leftover. Empty without the autoload.
static func ad_service_leaks(tree: SceneTree) -> Array[String]:
	var found: Array[String] = []
	var ads: Node = tree.root.get_node_or_null("AdService")
	if ads == null:
		return found
	var requests: int = int(ads.get("_banner_requests"))
	if requests != 0:
		found.append(
			"AdService has %d banner requests open (a band never left the tree)" % requests
		)
	if bool(ads.get("_banner_alive")) or bool(ads.get("_banner_shown")):
		found.append("AdService has a banner up")
	if int(ads.call("banner_height_dp")) != 0:
		found.append(
			"AdService reports a banner height of %d dp" % int(ads.call("banner_height_dp"))
		)
	if int(ads.call("consent_state")) != AdService.ConsentState.UNKNOWN:
		found.append("AdService has a consent answer (a suite asked the autoload for consent)")
	return found
