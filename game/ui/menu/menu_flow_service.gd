extends Node
## The one owner of scene changes between the menu and a match (ADR 0043 section 6). No class_name:
## this is an autoload (tests/project/test_autoloads.gd), listed after AdService; DeployCardService
## follows it.
##
## `start_match(setup)` seeds the match, emits `match_loading(setup)` at once (before any await, so
## the loading card shows in the same frame), takes the Phase 6 start-credits bonus (a skirmish
## only) once the ads settle, waits two frames so the loading card is drawn (a start from a tap
## arrives before the frame is drawn: the first frame only ends the tap's own), and changes to a new
## main scene; `match_start_finished(error)` follows when the start is over, on every path.
## `start_match`, `restart`, `leave_match` and `continue_match` are coroutines: always `await` them.
## While one runs, the others return ERR_BUSY (leave_match and return_to_menu do nothing), so a new
## match is never torn down by a late menu change; every await re-checks the match serial before it
## acts.
## When the runner reports the end, the summary is built and `Progression.award_match` runs once;
## `leave_match()` (the result screen's Back) then counts the match for the ad caps
## (`note_match_completed`, once per match) and awaits the post-match interstitial before the menu.
## `return_to_menu()` (Exit to menu, a failed restore) goes straight to the menu: no XP, no ad
## bookkeeping. The next lesson starts through `start_match(next_setup)`.
## Restart (`restart()`, the result screen's Play again or the pause menu's Restart) plays the
## same setup again:
## - after an ENDED skirmish it is the end of that match: `note_match_completed` once, the
##   interstitial awaited (it is between matches), then the new match with bonus 0 (it was used);
## - MID-match (abandoned) it counts nothing and shows no interstitial, and the bonus carries over
##   unchanged: it was paid for with a rewarded ad and `take_start_credits_bonus` is not called
##   again, so it is not a second grant;
## - a lesson restart calls no ad method and keeps the lesson's seed;
## - a mission restart counts and shows ads as a skirmish's does, but keeps the mission's seed;
## - a skirmish restart draws a fresh match seed and keeps the map spec (ADR 0055 section 12: the
##   map seed is separate, so the same generated map is played again).
## A mission (`start_mission`, ADR 0056 section 16) plays as a skirmish for the ad caps and the
## interstitial, but keeps its own seed, takes no menu start-credits bonus and is never resumed.
## Every mission start (START, NEXT MISSION, RETRY) takes the rewarded retry's grant when it is for
## that mission and drops it when it is for another (P733), and gives it back when that start fails;
## the retry's own start shows no interstitial for the ended try (the player has just watched the
## rewarded ad). A pause-menu restart of the assisted try keeps its credits, as a skirmish's does.
## A tutorial lesson (a setup with a lesson id) touches none of `take_start_credits_bonus`,
## `note_match_completed` and `maybe_show_interstitial`, so lessons never count toward Phase 6's
## new-player ad grace or its caps.
## The seams of other rows, which never edit this file: `current_runner()`, `current_setup()`,
## `match_loading`, `mark_surrendered()`, `last_award()`, `take_pending_screen()`,
## `take_pending_notice()`, `cancel_restore()`, `next_mission()`, `current_mission()`;
## `continue_match()` is P515's.
## It also sets the frame cap on every scene change (`FrameCap`: 60 in a match, 30 on the menu).
## No game rule and no number lives here, and no Command is sent.

## Emitted after the bonus and the seed are written and before the main scene is built; two frames
## are awaited after it, so a loading card is drawn.
signal match_loading(setup: MatchSetup)
## Emitted when a start that emitted `match_loading` is over: OK once the new main scene has been
## handed to `switch_to_main` (it may enter the tree a frame later), else the error (a refused
## setup, a scene that could not be changed, ERR_BUSY when the match was forgotten meanwhile).
## The deploy card (P536) hides on it.
signal match_start_finished(error: Error)
## Emitted once per match when its end has been scored; `award` is null for a lesson that paid
## nothing or a save that could not take the write.
signal match_scored(summary: MatchSummary, award: XpAward)
## A restore began; the restore screen reads `progressed` from `restorer`.
signal restore_started(restorer: Restorer)

const MAIN_SCENE: String = "res://scenes/main.tscn"
const MENU_SCENE: String = "res://scenes/menu/main_menu.tscn"
const PLACEMENT_POST_MATCH: StringName = &"post_match"
const SEED_BYTES: int = 4
const DEFAULT_LEVEL: StringName = &"normal"
const LIFE: LifeSettings = preload("res://data/life_settings.tres")

## The ad facade; tests swap in a fake with the same methods.
var ads: Node = null
## Where the seed of a skirmish comes from (outside the sim); tests replace it.
var seed_source: Callable = _random_seed
## What a scene change does; tests replace them so no scene is swapped. Called with the main scene
## node and with no argument for the menu.
## Both return an Error.
var switch_to_main: Callable = _switch_to_main
var switch_to_menu: Callable = _switch_to_menu
## Awaited after `match_loading`: a coroutine (or a Signal) that returns once two frames passed;
## tests drive their own.
var loading_frame: Callable = _next_frame
## Builds the main scene a restore plays into; tests give a light one.
var make_main: Callable = _instantiate_main
## The service that scores a match and holds the missions; null means the Progression autoload
## (tests inject one bound to their own save).
var progression: Node = null

## Held here so the cached resource the views share stays alive (a const's field is read-only).
var _life: LifeSettings = LIFE
var _main: Node = null
var _runner: MatchRunner = null
var _setup: MatchSetup = null
var _surrendered: bool = false
var _summary: MatchSummary = null
var _award: XpAward = null
var _scored: bool = false
var _counted: bool = false  ## note_match_completed ran for the current match.
var _busy: bool = false  ## A start, restart or leave is in flight.
var _loading: bool = false  ## A match is being built (from `match_loading` to its scene).
var _serial: int = 0  ## Bumped whenever a match is forgotten or begun.
var _pending_screen: StringName = &""
var _pending_notice: StringName = &""
var _restorer: Restorer = null


func _ready() -> void:
	if get_parent() == get_tree().root:  # The autoload; a suite's own flow installs none.
		ResumeWatcher.install(get_tree(), self)
	ads = AdService
	if get_parent() == get_tree().root:  # The autoload: the consent retry shows no form over a match.
		AdService.match_on_screen = match_on_screen
	MenuPrefs.apply_audio(AudioService)  # AudioService loads before SaveService (P526).
	# The main scene (boot.tscn, whose root is the IntroPlayer) entered the tree before this
	# autoload's _ready, so node_added has missed it; LifeSettings is written at a match start only.
	apply_reduced_to(get_tree().current_scene)
	get_tree().node_added.connect(apply_reduced_to)
	# The frame cap follows the scene: 60 in a match, 30 on the menu (FrameCap, PERF1a).
	FrameCap.apply(get_tree().current_scene)
	get_tree().scene_changed.connect(_on_scene_changed)


func _exit_tree() -> void:
	MenuRoutes.shared.clear()  # The static table must not outlive the screens' scripts at exit.


## Every scene change, the menu's and a match's alike (the intro's too): the frame cap of the scene
## that is current now.
func _on_scene_changed() -> void:
	FrameCap.apply(get_tree().current_scene)


## Puts the saved Reduced effects switch on the shared `LifeSettings` the match views read (they
## all use this one cached resource). Runs before each match is built, never at boot (a headless
## run must not write the shared resource), so a change in Settings reaches the next match and
## never one that runs (P526b).
func apply_reduced() -> void:
	_life.reduced = MenuPrefs.reduced_effects()


## True while a match is loading, being restored or on screen: from the start of `_begin` (or of
## `continue_match`'s restore) until the match is forgotten. AdService's consent retry reads it so
## no form opens over a match.
func match_on_screen() -> bool:
	return _loading or _restorer != null or current_runner() != null


## The running match's runner, or null outside a match.
func current_runner() -> MatchRunner:
	return _runner if is_instance_valid(_runner) else null


## The setup of the running match (the bonus and seed written), or null outside a match.
func current_setup() -> MatchSetup:
	return _setup


## The summary and the award of the match that has ended (null before its end).
func last_summary() -> MatchSummary:
	return _summary


func last_award() -> XpAward:
	return _award


## The pause menu calls this when the player's own Surrender command is sent: the sim cannot tell
## a surrender from a defeat (MatchSummary).
func mark_surrendered() -> void:
	_surrendered = true


## The screen the last `leave_match(screen)` or `return_to_menu(screen)` asked the menu to open,
## returned once and then &"" (the start menu reads it; ADR 0043 section 6).
func take_pending_screen() -> StringName:
	var screen: StringName = _pending_screen
	_pending_screen = &""
	return screen


## Starts a match from `setup`. A skirmish gets a fresh seed and the pending start-credits bonus
## (taken after the fullscreen settle, so a late rewarded ad that pays meanwhile counts);
## a lesson or a mission keeps its own seed and takes no bonus (the grant stays for the next
## skirmish). Nothing
## changes and the error comes back (the caller reports it) when the setup is refused (see
## `MatchSetup.apply`; the bonus is taken only after the setup passed), or ERR_BUSY.
func start_match(setup: MatchSetup) -> Error:
	if _busy:
		return ERR_BUSY
	var refused: Error = _check(setup)
	if refused != OK:
		return refused
	_busy = true
	if not setup.restarts_only():
		setup.match_seed = int(seed_source.call()) & DetRandom.SEED_MASK
	var error: Error = await _begin(setup, not setup.restarts_only())
	_busy = false
	return error


## Starts mission `def` (ADR 0056 section 13): its scenario, seat, opponents, levels and fixed
## seed. From a scored match (the result's NEXT MISSION) the ended match is counted for the ad
## caps first, as `restart` counts it (ADR 0056 section 16). Always `await` it.
## `after_rewarded`: the result's rewarded retry starts it, so the ended match is counted but shows
## no interstitial (ADR 0056 section 16: none after the rewarded ad on the same result).
func start_mission(def: MissionDef, after_rewarded: bool = false) -> Error:
	var setup: MatchSetup = mission_setup(def)
	if setup == null:
		return ERR_INVALID_PARAMETER
	if _busy:
		return ERR_BUSY
	if _scored:
		var refused: Error = _check(setup)
		if refused != OK:
			return refused
		_busy = true
		var serial: int = _serial
		await _count_end(not after_rewarded)
		_busy = false
		if serial != _serial:
			return ERR_BUSY
	return await start_match(setup)


## The setup of mission `def`, or null when `def` is null or has no id.
static func mission_setup(def: MissionDef) -> MatchSetup:
	if def == null or def.id == &"":
		return null
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = def.scenario_path
	setup.match_seed = def.match_seed & DetRandom.SEED_MASK
	setup.local_seat = def.local_seat
	setup.opponents = def.opponents.duplicate()
	setup.opponent_levels = def.opponent_levels.duplicate()
	setup.mission_id = def.id
	return setup


## The mission the current match plays (the result's rewarded retry, P733), or null.
func current_mission() -> MissionDef:
	var book: MissionBook = _progression().get(&"missions") as MissionBook
	if _setup == null or _setup.mission_id == &"" or book == null or book.catalog == null:
		return null
	return book.catalog.find(_setup.mission_id)


## The mission after the one that has just ended, for the result's NEXT MISSION (P712): null
## unless the current match is a mission that is won, has a next one in its chapter and that one
## is open.
func next_mission() -> MissionDef:
	if _setup == null or _setup.mission_id == &"" or _summary == null:
		return null
	var book: MissionBook = _progression().get(&"missions") as MissionBook
	if _summary.outcome != MatchSummary.OUTCOME_WIN or book == null:
		return null
	var next: MissionDef = book.catalog.next(_setup.mission_id) if book.catalog != null else null
	return next if next != null and book.is_unlocked(next.id) else null


## Plays `_setup` again; the rules are in the header comment.
func restart() -> Error:
	if _busy:
		return ERR_BUSY
	if _setup == null:
		return ERR_UNCONFIGURED
	var again: MatchSetup = MatchSetup.from_dict(_setup.to_dict())
	if again == null:
		return ERR_INVALID_DATA
	var refused: Error = _check(again)
	if refused != OK:
		return refused
	_busy = true
	var serial: int = _serial
	if again.lesson_id == &"":
		if again.mission_id == &"":
			again.match_seed = int(seed_source.call()) & DetRandom.SEED_MASK
		if _scored:
			await _count_end()
			again.bonus_starting_credits = 0
	if serial != _serial:
		_busy = false
		return ERR_BUSY
	var error: Error = await _begin(again)
	_busy = false
	return error


## The restore of ADR 0042 section 6 (a `Restorer`, plan P515): no `match_loading`, so the watcher
## keeps the file it restores from. Another build's file, or one that does not replay to its
## checkpoints, is deleted and the menu opens with a notice (`take_pending_notice`); Cancel keeps
## it.
func continue_match() -> Error:
	if _busy:
		return ERR_BUSY
	var had_file: bool = FileAccess.file_exists(ResumeStore.path())
	var data: ResumeData = ResumeStore.read()
	if data == null:
		if had_file:  # A refused file is deleted by `read`; the screen must not wait on it.
			_pending_notice = MainMenuText.RESTORE_FAILED
			_to_menu()
		return ERR_FILE_NOT_FOUND
	_busy = true
	apply_reduced()
	var main: Node = make_main.call() as Node
	_restorer = Restorer.new()
	add_child(_restorer)
	restore_started.emit(_restorer)
	var error: Error = _restorer.begin(data, main)
	if error == OK:
		error = await _restorer.finished
	if error == OK:
		_forget_match()
		_busy = true
		_main = main
		_runner = _restorer.runner
		_setup = data.setup
		_runner.match_ended.connect(_on_match_ended)
		error = switch_to_main.call(main) as Error
		if error == OK:
			_open_pause_when_ready(main)
			_restorer.hand_over(main)
			_restorer = null
			_busy = false
			return OK
	_restorer.abandon()
	_restorer = null
	main.free()
	if error != ERR_SKIP:
		if error != ERR_TIMEOUT:  # A runner that would not go idle: the file itself is good.
			ResumeStore.delete()
		_pending_notice = MainMenuText.RESTORE_FAILED
	_to_menu()
	return error


## The restore screen's Cancel or Back: the file stays. With no restore running (the file was
## refused) it leaves for the menu.
func cancel_restore() -> void:
	if _restorer != null:
		_restorer.cancel()
	elif not _busy:
		_to_menu()


## The restored match opens under the pause menu (the unfold a pause tap asks for).
func _open_pause_when_ready(main: Node) -> void:
	if main.is_node_ready():
		_open_pause(main)
	else:
		main.ready.connect(_open_pause.bind(main), CONNECT_ONE_SHOT)


func _open_pause(main: Node) -> void:
	for node: Node in main.find_children("*", "PauseMenu", true, false):
		var menu: PauseMenu = node as PauseMenu
		if menu != null and menu.feed != null:
			menu.feed.state.open(HudState.Unfold.PAUSE)


## The notice key the menu shows once (a failed restore), then &"".
func take_pending_notice() -> StringName:
	var notice: StringName = _pending_notice
	_pending_notice = &""
	return notice


## Leaves a finished match for the menu (the result screen's Back), asking it to open `screen`
## (see `take_pending_screen`). An ended skirmish counts for the ad caps and awaits the post-match
## interstitial first; a lesson and a match with no end go straight. A second call while one runs
## does nothing. Always `await` it.
func leave_match(screen: StringName = &"") -> void:
	if _busy:
		return
	_busy = true
	_pending_screen = screen
	var serial: int = _serial
	var lesson: bool = _setup != null and _setup.lesson_id != &""
	if _scored and not lesson:
		await _count_end()
	if serial != _serial:
		_busy = false
		return
	_to_menu()


## A lesson that ended on its last beat (TutorialHost): it is scored like a finished match, a win
## with `Progression.award_match` once (ADR 0045: a lesson pays once), `match_scored` is emitted,
## and the player leaves for `screen` as `leave_match` does (no ad is touched). A match that is not
## a lesson, or was scored already, is just left.
func finish_lesson(screen: StringName = &"") -> void:
	if _busy:
		return
	if not _scored and _setup != null and _runner != null and _setup.lesson_id != &"":
		_scored = true
		_summary = MatchSummary.for_lesson(
			_setup.lesson_id,
			_level_id(),
			_setup.map_id,
			_local_seat(),
			_runner.snapshot.tick,
			_faction_id(),
			_runner.snapshot
		)
		_award = _progression().call(&"award_match", _summary) as XpAward
		match_scored.emit(_summary, _award)
	await leave_match(screen)


## Exit to menu from the pause menu or a failed restore, asking it to open `screen`: no XP, no ad
## bookkeeping.
func return_to_menu(screen: StringName = &"") -> void:
	if _busy:
		return
	_busy = true
	_pending_screen = screen
	_to_menu()


## Counts an ended skirmish once for the ad caps, then awaits the post-match interstitial.
func _count_end(show_ad: bool = true) -> void:
	if _counted:
		return
	_counted = true
	# Whole seconds of play: ticks over the tick rate, the remainder dropped on purpose.
	@warning_ignore("integer_division")
	var seconds: int = _summary.ticks / Sim.TICK_RATE
	ads.note_match_completed(seconds)
	if show_ad:
		await ads.maybe_show_interstitial(PLACEMENT_POST_MATCH)


## A probe runner checks the setup before anything is taken or built, so a refused setup costs
## nothing.
func _check(setup: MatchSetup) -> Error:
	var probe: MatchRunner = MatchRunner.new()
	var error: Error = setup.apply(probe)
	probe.free()
	return error


## The setup has passed `_check`. Emits `match_loading` first, settles ads (bounded), waits for the
## card to be drawn, builds the scene.
func _begin(setup: MatchSetup, take_bonus: bool = false) -> Error:
	_loading = true
	var error: Error = await _build(setup, take_bonus)
	_loading = false
	return error


func _build(setup: MatchSetup, take_bonus: bool) -> Error:
	var serial: int = _serial
	# At once, before any await: the DeployCard shows in this frame, so a slow settle or load never
	# leaves the menu looking dead (P450).
	match_loading.emit(setup)
	await ads.settle_fullscreen()
	if take_bonus:
		# After the settle: a rewarded ad that opened late and paid meanwhile counts for this match.
		setup.bonus_starting_credits = int(ads.take_start_credits_bonus())
	var retry: int = 0
	if not take_bonus and setup.mission_id != &"":
		# The rewarded retry (P733), also after the settle: this mission takes its grant, another
		# mission drops it. A try that takes none keeps what its setup holds. A start that fails
		# from here on gives a taken grant back, so a paid retry is never lost.
		retry = int(ads.take_mission_retry(setup.mission_id))
		if retry > 0:
			setup.bonus_starting_credits = retry
	await loading_frame.call()
	if serial != _serial:
		_give_back(setup, retry)
		match_start_finished.emit(ERR_BUSY)
		return ERR_BUSY
	apply_reduced()
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = main.get_node("MatchRunner")
	var error: Error = setup.apply(runner)
	if error != OK:
		main.free()
		_give_back(setup, retry)
		match_start_finished.emit(error)
		return error
	_forget_match()
	_main = main
	_runner = runner
	_setup = setup
	runner.match_ended.connect(_on_match_ended)
	error = switch_to_main.call(main) as Error
	if error != OK:
		_forget_match()
		main.free()
		_give_back(setup, retry)
	match_start_finished.emit(error)
	return error


## A start that failed after it took the retry grant puts it back for the same mission.
func _give_back(setup: MatchSetup, retry: int) -> void:
	if retry > 0:
		ads.grant_mission_retry(setup.mission_id)


## The boot's main scene and every `IntroPlayer` and `MenuStack` that enters the tree take the
## saved switch before its `_ready` (a node that set `reduced` on itself stays on); any other node
## is left alone.
func apply_reduced_to(node: Node) -> void:
	if node is IntroPlayer:
		(node as IntroPlayer).reduced = (node as IntroPlayer).reduced or MenuPrefs.reduced_effects()
	elif node is MenuStack:
		(node as MenuStack).reduced = (node as MenuStack).reduced or MenuPrefs.reduced_effects()


func _on_match_ended(_winner: int) -> void:
	if _scored or _setup == null or _runner == null:
		return
	_scored = true
	_summary = MatchSummary.from_snapshot(
		_runner.snapshot,
		_level_id(),
		_setup.map_id,
		_local_seat(),
		_surrendered,
		_setup.lesson_id,
		_faction_id(),
		_setup.mission_id,
		_setup.bonus_starting_credits > 0  # A mission takes credits only from the retry grant.
	)
	_award = _progression().call(&"award_match", _summary) as XpAward
	match_scored.emit(_summary, _award)


func _progression() -> Node:
	return progression if progression != null else Progression


func _level_id() -> StringName:
	for level: AiDifficultyDef in _setup.opponent_levels:
		if level != null:
			return level.id
	return DEFAULT_LEVEL


## The local seat's faction id from the scenario, empty when the scenario names none.
func _faction_id() -> StringName:
	var scenario: ScenarioDef = _setup.scenario()
	var seat: int = _local_seat()
	if scenario == null or seat < 0 or seat >= scenario.factions.size():
		return &""
	var faction: FactionDef = scenario.factions[seat]
	return faction.id if faction != null else &""


func _local_seat() -> int:
	if _setup.local_seat != 0:
		return _setup.local_seat
	return _setup.scenario().local_player


func _to_menu() -> void:
	_forget_match()
	var error: Error = switch_to_menu.call() as Error
	if error != OK:
		push_error("MenuFlow: cannot change to the menu (%s)" % error_string(error))


func _forget_match() -> void:
	if is_instance_valid(_runner) and _runner.match_ended.is_connected(_on_match_ended):
		_runner.match_ended.disconnect(_on_match_ended)
	_main = null
	_runner = null
	_setup = null
	_surrendered = false
	_summary = null
	_award = null
	_scored = false
	_counted = false
	_busy = false
	_serial += 1


func _switch_to_main(main: Node) -> Error:
	return get_tree().change_scene_to_node(main)


func _switch_to_menu() -> Error:
	return get_tree().change_scene_to_file(MENU_SCENE)


func _instantiate_main() -> Node:
	return (load(MAIN_SCENE) as PackedScene).instantiate()


## Two process frames: input runs before the frame's draw, so a start from a tap resumes after the
## first one before anything is drawn; the second is the frame in which the card is drawn.
func _next_frame() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _random_seed() -> int:
	var bytes: PackedByteArray = Crypto.new().generate_random_bytes(SEED_BYTES)
	return bytes.decode_u32(0)
