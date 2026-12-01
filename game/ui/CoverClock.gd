class_name CoverClock
extends Node
## The feedback layers' one clock (row B22, `touch-ui-rules`' reveal-warning rule): match time
## (`LifeClock.ms` of the published tick and alpha, so it runs at match speed and stops with the
## runner: the pause menu, the tutorial hold) that also stops while the battle is covered, by the
## predicate the reveal warning uses (`RevealBadge.battle_covered`: the drawer, the full map or the
## pause unfold). A mark or a warning on it never runs out unseen behind them. `now_ms` is an int
## of whole ms (64 bit), monotone, never wrapping; a new match keeps counting from where it was.
## It ticks before the layers that read it (`process_priority`), allocates nothing per frame and
## sends nothing.

@export var runner: MatchRunner
@export var feed: HudStateFeed  ## Its state says what covers the battle; none: never covered.

var _ms: float = 0.0  ## The clock, ms.
var _last: float = -1.0  ## The match time of the last frame; -1 before the first.
var _serial: int = -1
var _shown: HudCorners.Shown = HudCorners.Shown.new()  ## Scratch for the predicate.


func _init() -> void:
	process_priority = -100  # Before every layer that reads it.


func _process(_delta: float) -> void:
	step()


## Brings the clock up to the runner's published tick and alpha.
func step() -> void:
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	if snap == null:
		return
	var match_ms: float = LifeClock.ms(snap, runner.alpha())
	if snap.match_serial != _serial or _last < 0.0:
		_serial = snap.match_serial
		_last = match_ms  # A new match: no jump, the clock goes on from where it was.
	var passed: float = maxf(match_ms - _last, 0.0)
	_last = match_ms
	if not covered():
		_ms += passed


## Whether the battle is covered now.
func covered() -> bool:
	return feed != null and RevealBadge.battle_covered(feed.state, _shown)


## The clock in whole ms.
func now_ms() -> int:
	return int(_ms)
