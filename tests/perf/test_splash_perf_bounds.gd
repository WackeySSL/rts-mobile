extends GdUnitTestSuite
## The cost of the artillery splash with it switched ON (plan row ECO1s2p, ADR 0064 sections 1 and
## 10), all deterministic counts and no timing. ECO1s2 shipped the splash dormant (`splash_percent`
## 0, `blast_milli` 0); `Combat._splash` tests EVERY row once per landed splash shell and adds the
## rows to World.stats[SPLASH_CHECKS]. ECO1s3 turns it on with `splash_percent` 50 and `blast_milli`
## 1000 on artillery_gun.tres and arcline_gun.tres; this suite measures what that costs before it
## does, on duplicated defs in memory (data/*.tres is untouched, no golden hash moves).
##
## The arena (tests/perf/support/splash_arena.gd): 150 rows on a flat open 40 x 30 map, seed 42,
## DetRandom only. 16 artillery of player 1 (8 Ironward `artillery` and 8 Facet `renew_artillery`)
## stand 6500 to 8000 milli west of a blob of 134 hit-point-padded dummies of player 2 (12 columns
## at 950 milli, +-50 jitter), and a tick 0 order sends each gun at one blob row of the front
## columns. 300 ticks through Sim.step.
##
## MEASURED (GDScript phases; Combat is GDScript in both implementations):
##   per-tick max of SPLASH_CHECKS   450  (3 splash shells landing on one tick, 150 rows each)
##   total over 300 ticks          12,000  (80 splash IMPACTs, 5 volleys of 16, 150 rows each)
##   blob rows hurt                    33  (16 with the splash off: the primary hits alone)
##
## WORST CASE: every artillery landing on the same tick is 16 x 150 = 2,400 row tests in one tick,
## about 5.3 times the measured max. The measured arena reaches 450 because 16 guns at different
## ranges land over several ticks. Against the other per-tick counters (tests/perf/support/
## perf_bounds.gd): the worst case equals SEP_PAIRS's bound (16 x 150 = 2,400) and is 342 under
## TARGET_CANDIDATES's bound (2,742); the measured 450 is about a fifth of either. A row test here
## reads the owner, the type's footprint and layer and then a squared distance, the same order of
## work as a separation pair or a targeting candidate, so ECO1s3 adds at most one more counter of
## that size per tick. Whether that fits the 150-unit, 60 fps phone budget (4 frames to each 15 Hz
## tick) is for the CI timing to say; this suite gives the count. The scan is shells x all rows, so
## it grows with the artillery count and with the rows: a spatial bucket is a question for ECO1s3
## only above 16 artillery or 150 rows, or when the CI tick time shows the scan.
##
## What the suite pins: the exact contract every tick (SPLASH_CHECKS == splash IMPACTs x rows), the
## three numbers above to PerfBounds.MARGIN_PERCENT either side (a value on the bound passes, one
## over is named), that the blob takes splash damage, and that two runs agree on the final state
## hash and on every tick's SPLASH_CHECKS.

const PerfBounds: GDScript = preload("res://tests/perf/support/perf_bounds.gd")
const Arena: GDScript = preload("res://tests/perf/support/splash_arena.gd")
## The measured values, pinned (ECO1s2p). Re-pin only with the arena or the splash rule.
const MAX_PIN: int = 450
const TOTAL_PIN: int = 12000
const IMPACTS_PIN: int = 80
const HURT_OFF_PIN: int = 16
const HURT_ON_PIN: int = 33
const WORST_CASE: int = 16 * 150

var _on: Dictionary
var _again: Dictionary
var _off: Dictionary


func before() -> void:
	_on = Arena.run(Arena.build())
	_again = Arena.run(Arena.build())
	_off = Arena.run(Arena.build(0))


func test_the_arena_is_150_rows_with_no_overflow() -> void:
	assert_int(Arena.GUNS_PER_FACTION * 2 + Arena.BLOB_UNITS).is_equal(150)
	assert_int(_on.rows.size()).is_equal(Arena.TICKS)
	for rows: int in _on.rows:
		assert_int(rows).is_equal(150)
	assert_int(_on.overflow).is_equal(0)
	assert_int(_on.rows[0] * Arena.GUNS_PER_FACTION * 2).is_equal(WORST_CASE)


## The contract of ADR 0064 section 10: a splash shell tests every row once, and with no overflow
## nothing else splashes.
func test_each_tick_checks_every_row_once_per_splash_impact() -> void:
	for tick: int in Arena.TICKS:
		assert_int(_on.checks[tick]).override_failure_message("tick %d" % tick).is_equal(
			contract_checks(_on.impacts[tick], _on.rows[tick])
		)


func test_the_splash_off_scans_nothing() -> void:
	assert_int(_off.checks.count(0)).is_equal(Arena.TICKS)
	assert_int(_off.impacts.count(0)).is_equal(Arena.TICKS)


func test_the_measured_numbers_are_inside_their_bounds() -> void:
	var lines: Array[String] = pin_lines(
		max_of(_on.checks), sum_of(_on.checks), sum_of(_on.impacts)
	)
	assert_array(lines).is_empty()
	# Pinned to the number too: the arena is deterministic, so the bounds only guard a re-pin.
	assert_int(max_of(_on.checks)).is_equal(MAX_PIN)
	assert_int(sum_of(_on.checks)).is_equal(TOTAL_PIN)
	assert_int(sum_of(_on.impacts)).is_equal(IMPACTS_PIN)
	assert_int(max_of(_on.checks)).is_less_equal(WORST_CASE)


func test_a_value_on_a_bound_passes_and_one_over_is_named() -> void:
	var top: int = MAX_PIN + PerfBounds.margin(MAX_PIN)
	var low: int = MAX_PIN - PerfBounds.margin(MAX_PIN)
	assert_int(top).is_equal(563)
	assert_array(pin_lines(top, TOTAL_PIN, IMPACTS_PIN)).is_empty()
	assert_array(pin_lines(low, TOTAL_PIN, IMPACTS_PIN)).is_empty()
	assert_array(pin_lines(top + 1, TOTAL_PIN, IMPACTS_PIN)).contains_exactly(
		["per-tick max 564 is outside 337..563 (450 plus or minus 113)"]
	)
	assert_array(pin_lines(low - 1, TOTAL_PIN, IMPACTS_PIN)).contains_exactly(
		["per-tick max 336 is outside 337..563 (450 plus or minus 113)"]
	)
	var total_top: int = TOTAL_PIN + PerfBounds.margin(TOTAL_PIN)
	assert_int(total_top).is_equal(15000)
	assert_array(pin_lines(MAX_PIN, total_top, IMPACTS_PIN)).is_empty()
	assert_array(pin_lines(MAX_PIN, total_top + 1, IMPACTS_PIN)).contains_exactly(
		["total 15001 is outside 9000..15000 (12000 plus or minus 3000)"]
	)
	var impacts_top: int = IMPACTS_PIN + PerfBounds.margin(IMPACTS_PIN)
	assert_int(impacts_top).is_equal(100)
	assert_array(pin_lines(MAX_PIN, TOTAL_PIN, impacts_top)).is_empty()
	assert_array(pin_lines(MAX_PIN, TOTAL_PIN, impacts_top + 1)).contains_exactly(
		["splash impacts 101 is outside 60..100 (80 plus or minus 20)"]
	)
	assert_array(pin_lines(top + 1, total_top + 1, impacts_top + 1)).has_size(3)


## The blob takes splash damage: rows that no gun targets are hurt, and more of them than with the
## splash off, where only the primary hits land.
func test_the_blob_takes_splash_damage() -> void:
	assert_int(_off.blob_hurt).is_equal(HURT_OFF_PIN)
	assert_int(_on.blob_hurt).is_equal(HURT_ON_PIN)
	assert_int(_on.blob_hurt).is_greater(_off.blob_hurt)
	assert_int(_on.blob_lost).is_greater(_off.blob_lost)


func test_two_runs_end_on_the_same_hash_and_the_same_checks_series() -> void:
	assert_int(_again.hash).is_equal(_on.hash)
	assert_array(_again.checks).is_equal(_on.checks)
	assert_array(_again.impacts).is_equal(_on.impacts)
	# The splash is not a no-op for the state.
	assert_int(_off.hash).is_not_equal(_on.hash)


## SPLASH_CHECKS of a tick: `impacts` splash shells, each testing `rows` rows.
static func contract_checks(impacts: int, rows: int) -> int:
	return impacts * rows


## One line for each of the three numbers that is further than PerfBounds' margin from its pin.
static func pin_lines(tick_max: int, total: int, impacts: int) -> Array[String]:
	var found: Array[String] = []
	_pin(found, "per-tick max", tick_max, MAX_PIN)
	_pin(found, "total", total, TOTAL_PIN)
	_pin(found, "splash impacts", impacts, IMPACTS_PIN)
	return found


static func _pin(found: Array[String], label: String, value: int, pin: int) -> void:
	var room: int = PerfBounds.margin(pin)
	if value < pin - room or value > pin + room:
		found.append(
			(
				"%s %d is outside %d..%d (%d plus or minus %d)"
				% [label, value, pin - room, pin + room, pin, room]
			)
		)


static func max_of(series: PackedInt32Array) -> int:
	var top: int = 0
	for value: int in series:
		top = maxi(top, value)
	return top


static func sum_of(series: PackedInt32Array) -> int:
	var total: int = 0
	for value: int in series:
		total += value
	return total
