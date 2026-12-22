class_name IntroRig
extends RefCounted
## What the IntroPlayer suites share: a fake clock, a fake loader, a fake consent, a host for the
## menu and a log of the console lines. `setup` before each test, `teardown` after it.

const AdConsentSnapshot: GDScript = preload("res://tests/support/ad_consent_snapshot.gd")

var now: int = 0
var loader: FakeIntroLoader
var consent: FakeConsent
var host: Control
var logs: Array[String] = []
## How many times the player asked for the menu track (ADR 0058 section 9).
var music_starts: int = 0
var presses: int = 0
## How many times the player removed the web page's bar (row 248).
var hand_overs: int = 0

var _quit_on_back: bool = false
## The hand-over's real main menu asks the AdService autoload for consent; put back after.
var _autoload_consent: Dictionary[StringName, Variant] = {}


## A consent that waits until `release` is emitted.
class FakeConsent:
	extends RefCounted
	signal release
	var calls: int = 0

	func wait() -> bool:
		calls += 1
		await release
		return true


func setup(suite: GdUnitTestSuite, menu: PackedScene, size: Vector2) -> void:
	now = 0
	presses = 0
	hand_overs = 0
	logs.clear()
	music_starts = 0
	loader = FakeIntroLoader.new()
	loader.scene = menu
	consent = FakeConsent.new()
	host = suite.auto_free(Control.new())
	host.size = size
	suite.add_child(host)
	_quit_on_back = suite.get_tree().quit_on_go_back
	_autoload_consent = AdConsentSnapshot.take()


func teardown(suite: GdUnitTestSuite) -> void:
	UiScale.clear_override()
	suite.get_tree().quit_on_go_back = _quit_on_back
	consent.release.emit()  # A pending fake consent never outlives its test.
	# The hand-over's main menu starts music: a real-time crossfade tween on the AudioService
	# autoload, which would outlive the suite and free its Tween objects some real seconds later,
	# in whatever suite runs then (B7). Same as MenuRig.end().
	AudioService.stop_music()
	AdConsentSnapshot.restore(_autoload_consent)


func instant_consent() -> bool:
	return true


## A player on the fakes, in the tree and begun. `consent_call` replaces the instant consent.
## `fill_rule` keeps P898's shown fill and hold; off, the bar follows `progress()` at once. `web`
## plays it as the web build (row 248), its hand-over counted in `hand_overs`.
func make(
	suite: GdUnitTestSuite,
	size: Vector2,
	reduced: bool = false,
	wait_consent: bool = false,
	consent_call: Callable = Callable(),
	fill_rule: bool = false,
	web: bool = false
) -> IntroPlayer:
	var player: IntroPlayer = IntroPlayer.new()
	player.has_feature = func(feature: String) -> bool: return web and feature == "web"
	player.hand_over = func() -> void: hand_overs += 1
	if not fill_rule:  # P898's shown fill and hold off: the bar follows `progress()` at once.
		player.settings = player.settings.duplicate() as IntroSettings
		player.settings.bar_min_fill_ms = 0
		player.settings.bar_hold_ms = 0
	player.clock = func() -> int: return now
	player.loader = loader
	player.reduced = reduced
	player.host = host
	player.log_line = func(text: String) -> void: logs.append(text)
	player.start_music = func() -> void: music_starts += 1
	player.consent = instant_consent
	if wait_consent:
		player.consent = consent.wait
	elif consent_call.is_valid():
		player.consent = consent_call
	player.size = size
	suite.add_child(suite.auto_free(player))
	return player


func at(player: IntroPlayer, ms: int) -> void:
	now = ms
	player.step()
