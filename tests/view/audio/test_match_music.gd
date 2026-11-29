extends GdUnitTestSuite
## The in-match music of plan row M4 (MatchMusic through AudioService and its MusicDeck): Shuffle
## never plays one track twice in a row and reaches every track, a fixed choice loops, a new choice
## is heard at once in a match, the menu or a sting ends the rotation, no track in the build means
## `battle`, the shipped catalog lists the 12 M3 tracks and skips files not in the build, and the
## music code names nothing of the sim. Leaves no orphan node and no running tween.

const Fixtures: GDScript = preload("res://tests/view/audio/support/music_fixtures.gd")
const PositionDeck: GDScript = preload("res://tests/view/audio/support/position_deck.gd")
const SHIPPED: String = "res://data/music/match_tracks.tres"
const VIEW_SOURCES: Array[String] = [
	"res://game/view/audio/MatchMusic.gd",
	"res://game/view/audio/MusicCatalog.gd",
	"res://game/view/audio/MusicTrackDef.gd",
	"res://game/ui/menu/MusicPickerScreen.gd",
]
## What a music file must never name: the sim's random streams, its state and its queue.
const SIM_NAMES: String = (
	"\\bDetRandom\\b|\\bDetRng\\b|\\bCommandQueue\\b|\\bWorld\\b|\\bMatchRunner\\b|res://game/sim/"
	+ "|(?<![\\w.])randi\\(|(?<![\\w.])randf\\("
)

var _service: Node
var _music: MatchMusic
var _deck: MusicDeck
var _orphans_before: int = 0
var _tweens_before: int = 0


func before_test() -> void:
	_orphans_before = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_tweens_before = get_tree().get_processed_tweens().size()


func after_test() -> void:
	if is_instance_valid(_service):
		_service.call(&"stop_music")  # Kills the crossfade tweens (IntroRig.teardown's rule).
		_service.free()
	await await_idle_frame()
	assert_int(get_tree().get_processed_tweens().size()).is_equal(_tweens_before)
	assert_int(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))).is_equal(
		_orphans_before
	)


func _boot(tracks: MusicCatalog) -> void:
	_service = Fixtures.service(Fixtures.settings(tracks))
	add_child(_service)
	_music = _service.get("match_music") as MatchMusic
	_deck = _service.call(&"get_music_for_tests") as MusicDeck
	_music.seed_for_tests(7)


## The current track ends (as a track that does not loop does); the next check moves on.
func _end_track() -> void:
	_deck.stop()
	_music.step()


func test_shuffle_never_repeats_a_track_back_to_back_and_reaches_every_track() -> void:
	for count: int in [2, 3, 12]:
		_boot(Fixtures.catalog(count))
		assert_bool(_music.start()).is_true()
		var heard: Array[StringName] = [_deck.current()]
		for i: int in 8 * count:
			_end_track()
			heard.append(_deck.current())
		for i: int in range(1, heard.size()):
			assert_str(String(heard[i])).override_failure_message(str(count, heard)).is_not_equal(
				String(heard[i - 1])
			)
		for track: MusicTrackDef in _music._catalog.tracks:
			assert_array(heard).contains([track.id])
		_service.call(&"stop_music")
		_service.free()


func test_shuffle_moves_on_after_the_catalog_s_loop_count_and_a_fixed_track_stays() -> void:
	for loops: int in [1, 2]:
		var tracks: MusicCatalog = Fixtures.catalog(3)
		tracks.shuffle_loops = loops
		var deck: MusicDeck = PositionDeck.new()
		var music: MatchMusic = MatchMusic.new()
		music.setup(deck, tracks)
		music.seed_for_tests(3)
		music.start()
		var first: StringName = deck.current()
		for wrap: int in loops:
			assert_str(String(deck.current())).is_equal(String(first))
			for at: float in [40.0, 90.0, 1.0]:  # Through the loop, then back to its start.
				deck.set(&"pos", at)
				music.step()
		assert_str(String(deck.current())).override_failure_message(str(loops)).is_not_equal(
			String(first)
		)
		music.set_choice(deck.current())
		var fixed: StringName = deck.current()
		for at: float in [40.0, 90.0, 1.0, 40.0, 90.0, 1.0]:
			deck.set(&"pos", at)
			music.step()
		assert_str(String(deck.current())).is_equal(String(fixed))
		music.free()
		deck.free()


func test_shuffle_is_the_default_choice() -> void:
	_boot(Fixtures.catalog(3))
	assert_str(String(_music.choice)).is_equal(String(MatchMusic.SHUFFLE))


func test_a_fixed_choice_plays_that_track_again_and_again() -> void:
	_boot(Fixtures.catalog(4))
	_music.set_choice(&"t03")
	assert_bool(_music.start()).is_true()
	for i: int in 5:
		assert_str(String(_deck.current())).is_equal("t03")
		_end_track()
	assert_bool(_music.is_running()).is_true()


func test_a_new_choice_is_heard_at_once_in_a_match_and_shuffle_keeps_the_track() -> void:
	_boot(Fixtures.catalog(4))
	_music.start()
	_music.set_choice(&"t02")
	assert_str(String(_deck.current())).is_equal("t02")
	_music.set_choice(MatchMusic.SHUFFLE)
	assert_str(String(_deck.current())).is_equal("t02")
	_end_track()
	assert_str(String(_deck.current())).is_not_equal("t02")


func test_a_choice_outside_a_match_starts_nothing() -> void:
	_boot(Fixtures.catalog(4))
	_music.set_choice(&"t02")
	assert_str(String(_deck.current())).is_empty()


func test_an_unknown_saved_choice_falls_back_to_the_shuffle() -> void:
	_boot(Fixtures.catalog(3))
	_music.set_choice(&"t99")
	assert_bool(_music.start()).is_true()
	assert_bool(String(_deck.current()).begins_with("t0")).is_true()


func test_the_menu_music_or_a_sting_ends_the_rotation() -> void:
	_boot(Fixtures.catalog(3))
	_music.start()
	_service.call(&"play_music", &"victory")
	assert_bool(_music.is_running()).is_false()
	_music.step()
	assert_str(String(_deck.current())).is_equal("victory")
	_music.start()
	_service.call(&"play_music", &"menu")
	assert_bool(_music.is_running()).is_false()


func test_with_no_track_in_the_build_a_match_plays_battle() -> void:
	_boot(MusicCatalog.new())
	assert_bool(_music.start()).is_true()
	assert_str(String(_deck.current())).is_equal("battle")


func test_the_preview_plays_one_track_without_a_rotation() -> void:
	_boot(Fixtures.catalog(3))
	assert_bool(_music.preview(&"t02")).is_true()
	assert_str(String(_deck.current())).is_equal("t02")
	assert_bool(_music.is_running()).is_false()


func test_the_shipped_catalog_lists_the_twelve_tracks_and_skips_missing_files() -> void:
	var catalog: MusicCatalog = load(SHIPPED) as MusicCatalog
	assert_int(catalog.tracks.size()).is_equal(12)
	assert_int(catalog.shuffle_loops).is_greater_equal(1)
	var ids: Array[StringName] = []
	for track: MusicTrackDef in catalog.tracks:
		ids.append(track.id)
		assert_str(track.title).is_not_empty()
		assert_int(track.bpm).is_between(90, 152)
		assert_int(track.loop_start_ms).is_greater(0)
		assert_bool(track.path.begins_with("res://assets/audio/music/match/")).is_true()
		var listed: bool = catalog.find(track.id) != null
		assert_bool(listed).is_equal(ResourceLoader.exists(track.path))
	assert_array(ids).contains_exactly(
		[
			&"match_cold_derricks",
			&"match_dust_line",
			&"match_iron_march",
			&"match_grid_down",
			&"match_ridge_assault",
			&"match_flare_stack",
			&"match_breach_point",
			&"match_overcharge",
			&"match_turbine_pulse",
			&"match_pumpjack_stomp",
			&"match_low_pressure",
			&"match_last_reserve"
		]
	)
	var settings: AudioSettings = load("res://data/audio_settings.tres") as AudioSettings
	assert_object(settings.match_catalog).is_same(catalog)


func test_no_music_code_names_the_sim_and_the_sim_names_no_music() -> void:
	var names: RegEx = RegEx.create_from_string(SIM_NAMES)
	for path: String in VIEW_SOURCES:
		var text: String = _code(path)
		assert_str(text).is_not_empty()
		var hit: RegExMatch = names.search(text)
		(
			assert_object(hit)
			. override_failure_message(path + ": " + (hit.get_string() if hit else ""))
			. is_null()
		)
	var music: RegEx = RegEx.create_from_string("MatchMusic|MusicCatalog|MusicTrackDef|match_music")
	for path: String in _scripts("res://game/sim"):
		(
			assert_object(music.search(FileAccess.get_file_as_string(path)))
			. override_failure_message(path)
			. is_null()
		)


## The file without its comments (a doc comment may name what the code must not use).
func _code(path: String) -> String:
	var lines: PackedStringArray = []
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		if not line.strip_edges().begins_with("#"):
			lines.append(line)
	return "\n".join(lines)


func _scripts(folder: String) -> Array[String]:
	var out: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			out.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder.path_join(sub)))
	return out
