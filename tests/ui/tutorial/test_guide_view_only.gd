extends GdUnitTestSuite
## Plan row P595 (ADR 0048 section 3 and 13): the guide is view only. The TutorialBot plays Basics
## on one seed, through its real match, three times at the same size: the guide on, the guide on
## again, and the guide on with Reduced effects on (a steady frame, a still hand, no Tween). The
## three runs must end in the same command log, the same tick count and the same final state hash,
## so nothing the guide draws or animates reaches the sim. The hash and the tick count of the
## landscape run are pinned as golden values: a change of either is a change of what Basics plays
## (the lesson, the scripted opponent or the sim) and is read, never relaxed.
##
## Option used: "guide on" against "guide on + Reduced effects", not "guide off". The bot cannot be
## driven with no guide: it finds each control and unit step through the coach mark's ring
## (`target_control`, `unit_anchor`), so with no mark it has nothing to tap. The director that the
## guide's beats run on also holds the match during a card and lets the scripted opponent's waves
## leave on the player's progress, which are part of the lesson and not of the view.
## What the log leaves out: nothing. The command log (`MatchRunner.replay.commands`) holds every
## Command the match stamped, the bot's orders and the scripted opponent's. The guide's own taps
## (the card's Next, Skip and the drawer tab, the hand, the ring) are UI calls on the director and
## send no Command, so there is nothing to exclude.
## Two things are held still so that the bot's ticks do not depend on wall time (a first version
## differed between two runs of the same guide, in landscape and upright):
## - the camera's zoom snap is a Tween of real time and the bot waits for the zoom level, so its
##   command ticks moved: each camera gets a copy of its settings with `zoom_snap_ms` 0;
## - the match runner ticks by real time in each frame until the bot turns it off, so the frames
##   waited for after the scene was added played a few ticks (the `welcome` card showed at tick 1,
##   2 or 3): the runner's `_process` is off as soon as the scene is in the tree.
## Replay: each run's log is also replayed from the scenario and the seed (`Replay.play`, no
## controller: the log already holds the scripted opponent's orders, which MatchRunner stamps and
## records like a player's) to the run's last tick, and must end in the run's hash, so the log is
## the whole story of the run.
## The runs are played at the phone's landscape size and at its portrait twin (ScreenSizes), each
## with its own golden (the bot's taps are screen points).

const Bot: GDScript = preload("res://tests/e2e/support/tutorial_bot.gd")
const ChainRig: GDScript = preload("res://tests/ui/tutorial/support/chain_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const LESSON: String = "res://data/tutorial/basics.tres"
## The golden of Basics at the landscape phone: ticks the bot played and the World's state hash.
## Re-pinned for P681 (named exception 27: STATE_FORMAT 8, ADR 0055 section 15): only the hash moved
## (the header and the map digest), the ticks and the command words did not. Before:
## -8777520963123993103 landscape and 6731924923334771205 portrait. Re-pinned for P791 (plan
## exceptions 10 and 32: STATE_FORMAT 9, ADR 0060 section 2): only the hash moved (two zero row
## columns joined the layout), the ticks and the command words did not. Before:
## -4052599906176438997 landscape and -7317308030217314540 portrait. Re-pinned for P701 (plan
## exceptions 10 and 29: STATE_FORMAT 10, the section `mission`, ADR 0056 section 9): only the hash
## moved. Before: -832006166046830157 landscape and -2671086398058696811 portrait. Re-pinned for
## P852 (plan exceptions 10 and 34: STATE_FORMAT 11, ADR 0063 section 12): only the hash moved (the
## row column `deploy_cell` and the deploy type tables joined the layout). Before:
## 5144847473567052914 landscape and 4436394419696598424 portrait.
## P843 (plan 2026-11-30-radar-and-satellite, exception 33 (a)): player 1's Signal Mast joined the
## rows, so only the hash moved; the ticks and the command words did not (the lesson plays the
## same). Before: 5144847473567052914 landscape and 4436394419696598424 portrait. P852 merged with
## P843 (the mast and `deploy_cell` together): re-taken on the merged tree; P843 alone gave
## 2301189521563481380 and -2136697735387866362, P852 alone 8718749139251339971 and
## -6412195466125411922. Ticks and command words unchanged. ECO2a (Facet data: the Linemen's own
## rifle hits 15, Torque 600 hp; Basics' enemies are Linemen): only the hash moved, in both runs.
## Before: 5528922457717748032 landscape and -2294002721948605386 portrait.
## Re-pinned for P812 (exception 31, ADR 0061): Basics is a cross match, so its ore and its
## harvesting changed;
## the ticks and the command words did not. Before: 5144847473567052914 landscape and
## 4436394419696598424 portrait.
## Re-pinned again for P812 on the tree that holds the P701 merge and the AI mine-reserve fix
## (exception 31, ADR 0061): ticks 1193 and 1220 and the words unchanged. Before:
## 5144847473567052914 landscape and 4436394419696598424 portrait.
## P843 (plan 2026-11-30-radar-and-satellite, exception 33 (a)): player 1's Signal Mast joined the
## rows, so only the hash moved; the ticks and the command words did not (the lesson plays the
## same). Before: 5144847473567052914 landscape and 4436394419696598424 portrait.
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with P796 and P843. Before:
## 2301189521563481380 landscape and -2136697735387866362 portrait.
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with STATE_FORMAT 11 (P852). Ticks
## 1193 and 1220 and the words unchanged. Before: 5528922457717748032 landscape and
## -3292726739676181576 portrait.
const GOLDEN_TICKS: int = 1194
## Re-pinned for TUT1 on the merged tree: the guide eases the camera to an off-screen subject at a
## beat's start, and upright a Basics beat starts with its subject off the screen, so the portrait
## ticks and hash moved; the command words and the landscape run did not. Before: 1220 ticks and
## -3292726739676181576 portrait.
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with TUT1. Before: 5528922457717748032
## landscape and -2294002721948605386 portrait.
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with ECO2a. Before: -6335339660735961170
## landscape and 4082058686778008807 portrait.
## Re-pinned for P859 (exception 34, ADR 0063): the HQ vehicles join the rosters, so every Facet
## type index moves up by one (the Spudder ends Ironward's roster, before Facet's). A probe showed
## every tick of Basics equal to main's once types are compared by id, with no HQ vehicle in it;
## ticks and words did not move. Before: 4815221206743213995 landscape and
## -5700302159556662139 portrait.
## Re-pinned for P825 (exception 36, ADR 0061 as amended 2026-12-01): Basics is a cross match, and
## its lesson field is now the player's oil throughout and the enemy's field brine; the ticks and
## the words did not move. Before: 3059407895444157266 landscape and -123151905391845645 portrait.
## Re-pinned for P697f (STATE_FORMAT 12): the row columns `field_best`, `field_stall` and
## `field_near` joined the hash, so only the hash moved. A probe played the lesson on this tree and
## on `origin/main` at 942d6ed85: the ticks and the words are equal, and every old section's
## content, hashed without its tag, is equal in both sizes. Before: -7689414321166958455 landscape
## and -2854302848956694413 portrait.
## Re-pinned for row 125 (neutral line-check stagger; STATE_FORMAT 13 and the line-check phase of
## every unit): the lesson takes 1 tick more landscape and 2 more portrait, the command words did
## not move. Before: 1193 ticks and 6972233278649758614 landscape, 1195 ticks and
## 4772164611252919885 portrait.
## Re-pinned for row 132 (retarget phase: the scan turn is the stagger, not the id): landscape keeps
## its 1194 ticks, portrait takes 2 fewer (1195); both hashes moved, the command words did not.
## Before: 7667063491279215341 landscape, 1197 ticks and -7040584349349456428 portrait.
## Re-pinned for row 136 (Harvest and Mend turns on the stagger, not the id): landscape did not
## move; portrait keeps its 1195 ticks and its command words, its hash moved. Before:
## -5663669409096148228 portrait.
## Re-pinned for row 145 (coincident tie: two units on one point split by the stagger, turned
## over in the far half of a half-turn map, not by the row): both hashes moved, the ticks and the
## words did not. Before: 4334505647109168223 landscape and -718452511981050037 portrait. With the
## kernel's tie put back on the row, both runs end in the Before values again.
## Re-pinned for P846 (the satellite upgrades join both factions' lists, so the type tables and
## the "mission" section of the hash grow by one research type each; Basics plays the same): only
## the hash moved, the ticks and the command words did not. Before: 217284359390557872 landscape
## and 7113951827258090296 portrait.
## Re-pinned for P266 (the transports and the drone squads join both rosters, 56 types to 60; Basics
## plays the same): only the hash moved, and in `WorldHash.hash_parts` only the "mission" section
## (landscape), the ticks and the command words did not. Before: 2585150334032403189 landscape and
## -604610621334043641 portrait.
## Re-pinned for row 245 (the halls require the refinery; Basics plays the same): the enemy's Crew
## Hall loads the Salt Hall right after it, so later type indices shift and only the hash moved,
## the ticks and the command words did not. Before: 7754991315208722364 landscape and
## -7119356987083570906 portrait.
## Re-pinned for row 240 on top of row 245 (the infantry halls' exit side and 600 door depth: the
## type tables carry `type_exit_front` and the halls' depth, and a trained squad steps out of the
## hall): only the hash moved, the ticks and the command words did not. Before:
## 1877018646721539490 landscape and 8015944767373565595 portrait.
const GOLDEN_HASH: int = 8030774741952672923
const GOLDEN_TICKS_PORTRAIT: int = 1195
const GOLDEN_HASH_PORTRAIT: int = -8612636645027790532
const GOLDEN_COMMAND_WORDS: int = 175

var _window_size_before: Vector2i
var _main: Node2D


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	CommandQueue.clear()


func after_test() -> void:
	_free_main()
	CommandQueue.clear()
	UiScale.clear_override()
	MenuRig.end()


func test_basics_ends_the_same_with_the_guide_on_twice_and_with_reduced_effects() -> void:
	var run: Dictionary = await _three(ScreenSizes.LANDSCAPE[1])
	_assert_golden(run, GOLDEN_TICKS, GOLDEN_HASH, "landscape")


func test_basics_ends_the_same_upright_with_the_guide_on_twice_and_with_reduced_effects() -> void:
	var run: Dictionary = await _three(ScreenSizes.PORTRAIT[1])
	_assert_golden(run, GOLDEN_TICKS_PORTRAIT, GOLDEN_HASH_PORTRAIT, "portrait")


func _assert_golden(run: Dictionary, ticks: int, state_hash: int, label: String) -> void:
	assert_int(run["ticks"]).override_failure_message(label + " golden ticks").is_equal(ticks)
	assert_int(run["hash"]).override_failure_message(label + " golden hash").is_equal(state_hash)
	assert_int(run["words"]).override_failure_message(label + " golden words").is_equal(
		GOLDEN_COMMAND_WORDS
	)


## Plays Basics three times at `size` (the guide, the guide again, the guide with Reduced effects)
## and asserts the runs agree; returns the first run's ticks, hash and command words.
func _three(size: Vector2i) -> Dictionary:
	var first: Dictionary = await _play(size, false)
	var again: Dictionary = await _play(size, false)
	var reduced: Dictionary = await _play(size, true)
	print(
		(
			"VIEW-ONLY %dx%d ticks %d hash %d command words %d"
			% [size.x, size.y, first["ticks"], first["hash"], first["words"]]
		)
	)
	assert_bool(first["done"]).override_failure_message("run 1 did not end Basics").is_true()
	assert_str(first["failure"]).override_failure_message("run 1").is_empty()
	for other: Dictionary in [again, reduced]:
		var which: String = "reduced effects" if other == reduced else "the guide again"
		assert_bool(other["done"]).override_failure_message(which + " did not end").is_true()
		assert_str(other["failure"]).override_failure_message(which).is_empty()
		_report_drift(first, other, which)
		assert_int(other["ticks"]).override_failure_message(which + ": ticks").is_equal(
			first["ticks"]
		)
		assert_int(other["hash"]).override_failure_message(which + ": state hash").is_equal(
			first["hash"]
		)
		(
			assert_bool(other["log"] == first["log"])
			. override_failure_message(which + ": command log")
			. is_true()
		)
	for run: Dictionary in [first, again, reduced]:
		var back: Dictionary = run["replayed"]
		assert_int(back["checked"]).override_failure_message("replay checkpoints").is_equal(
			Replay.PLAY_MATCHED
		)
		assert_int(back["tick"]).override_failure_message("replay ticks").is_equal(back["want"])
		assert_int(back["hash"]).override_failure_message("replay hash").is_equal(run["hash"])
	assert_bool(reduced["reduced_on"]).override_failure_message("mark not reduced").is_true()
	assert_bool(first["reduced_on"]).override_failure_message("mark reduced").is_false()
	assert_int(first["words"]).override_failure_message("the log holds commands").is_greater(0)
	return first


## One run: the lesson through the bot with Reduced effects `reduced`; its ticks, the final state
## hash, the command log as the runner recorded it and whether the mark ran reduced.
func _play(size: Vector2i, reduced: bool) -> Dictionary:
	assert_int(MenuPrefs.set_reduced_effects(reduced)).is_equal(OK)
	var profile: UiMetrics = ChainRig.new(self).profile_of(size)
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	var lesson: TutorialLessonDef = load(LESSON) as TutorialLessonDef
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner")
	runner.scenario = lesson.scenario
	runner.match_seed = lesson.match_seed
	runner.tick_mode = MatchRunner.TickMode.SYNC
	var opponents: Array[AiDef] = [lesson.enemy]
	runner.opponents = opponents
	add_child(_main)
	# The runner ticks by real time in every frame until the bot turns it off; the frames waited
	# for below would play a few ticks of the match before the lesson starts, a different few in
	# each run (the `welcome` card showed at tick 1, 2 or 3). The bot ticks it from here.
	runner.set_process(false)
	await await_idle_frame()
	# The zoom snap is a Tween of real time; the bot's ticks must not depend on how many frames it
	# takes. A copy of the settings snaps at once (`RtsCamera._snap_to_level`).
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.settings = camera.settings.duplicate() as InputSettings
	camera.settings.zoom_snap_ms = 0
	var bot: RefCounted = Bot.new(self, _main)
	var result: Dictionary = await bot.play(lesson)
	var commands: PackedInt32Array = runner.replay.commands.duplicate()
	var made: Dictionary = {
		"done": result["done"],
		"failure": result["failure"],
		"ticks": result["ticks"],
		"hash": runner.world.state_hash(),
		"log": commands,
		"words": commands.size(),
		"shown": result["shown"],
		"reduced_on": result["reduced"],
		"replayed": _replayed(runner),
	}
	_free_main()
	CommandQueue.clear()
	return made


## The hash of a fresh World of the run's scenario and seed that replays the run's log up to the
## run's last tick (no controller: the log already holds the scripted opponent's orders), or 0 and
## a failure line when the replay does not match its checkpoints.
func _replayed(runner: MatchRunner) -> Dictionary:
	var world: World = World.from_scenario(
		runner.scenario, DetRng.create(runner.match_seed, DetRandom.STREAM_SIM)
	)
	runner.replay.apply_setup(world)
	var ticks: int = runner.world.tick
	var checked: int = Replay.play(runner.replay, world, ticks)
	return {"checked": checked, "tick": world.tick, "hash": world.state_hash(), "want": ticks}


## Prints the first beat whose card showed at another tick than in `first` (a drift finder).
func _report_drift(first: Dictionary, other: Dictionary, which: String) -> void:
	var a: Dictionary = first["shown"]
	var b: Dictionary = other["shown"]
	for id: StringName in a:
		if a[id] != b.get(id):
			print("DRIFT ", which, " first beat ", id, " ", a[id], " vs ", b.get(id))
			return


func _free_main() -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	_main = null
