extends GdUnitTestSuite
## The rows of the Licences screen (plan P529, ADR 0043 section 7): which rows the build decides,
## their texts, and which of them are credits. The screen itself is `test_licences_level.gd`.


func test_the_catalog_lists_the_engine_the_fonts_the_assets_and_the_plugins() -> void:
	var titles: Array[String] = _titles(_catalog(false, false))
	for expected: String in [
		"Game art and audio",
		"Asset credits (CC BY)",
		"Godot Engine",
		"Godot copyright",
		"Roboto Condensed font",
		"Inter font",
		"IBM Plex Mono font",
		"Poing AdMob plugin",
	]:
		assert_array(titles).contains([expected])
	# Every text the engine reports is a row.
	for license_name: String in Engine.get_license_info():
		assert_array(titles).contains([license_name])


## The CREDITS tab holds exactly the game's art and audio, the CC BY lines and the AI notes, first.
func test_the_credit_rows_are_the_first_four_and_no_licence_is_one() -> void:
	var credits: Array[String] = []
	var seen_licence: bool = false
	for row: LicenceEntry in _catalog(true, true).build():
		if row.credit:
			assert_bool(seen_licence).override_failure_message(row.title).is_false()
			credits.append(row.title)
		else:
			seen_licence = true
	assert_array(credits).is_equal(
		["Game art and audio", "Asset credits (CC BY)", "Voices", "AI music"]
	)


func test_the_play_billing_row_shows_only_once_its_text_file_exists() -> void:
	# TODO P411: when the file lands this flips; then assert the row and its text instead.
	var file: String = LicenceCatalog.LICENCES_DIR + LicenceCatalog.PLAY_BILLING
	var shown: bool = _titles(_catalog(false, false)).has("Google Play Billing plugin")
	assert_bool(shown).is_equal(FileAccess.file_exists(file))


## ADR 0057 section 6 and Amendment 1 (A5), plan rows V3 and CV8a: the "Voices" row shows exactly
## when CREDITS.md lists an ElevenLabs voice line, and says the voices are AI-generated.
func test_the_unit_voices_row_shows_exactly_when_a_voice_line_is_credited() -> void:
	var catalog: LicenceCatalog = _catalog(false, false)
	var credits: String = FileAccess.get_file_as_string(LicenceCatalog.CREDITS)
	var shown: bool = _titles(catalog).has("Voices")
	assert_bool(shown).is_equal(catalog.has_ai_voices(credits))
	if shown:
		assert_str(_row(catalog.build(), "Voices").text).is_equal(
			"Unit and commander voices are AI-generated with ElevenLabs."
		)
	var mark: String = "AI-made with ElevenLabs (paid plan, commercial licence)"
	var row: String = "| `assets/audio/voice/fossil/a.wav` | E | S | %s | n |\n" % mark
	assert_bool(catalog.has_ai_voices(row)).is_true()
	(
		assert_bool(catalog.has_ai_voices("| `a.wav` | A | S | CC0 1.0 | ElevenLabs in notes |\n"))
		. is_false()
	)
	assert_bool(catalog.has_ai_voices("")).is_false()
	# Another ElevenLabs row (music) or the voice marking outside assets/audio/voice/ never counts.
	var music: String = (
		"| `assets/audio/music/battle_2.ogg` | E | S"
		+ " | AI-made with ElevenLabs Music, no copyright claimed by AppCode ApS | n |\n"
	)
	assert_bool(catalog.has_ai_voices(music)).is_false()
	var elsewhere: String = "| `assets/audio/sfx/ui/tap.wav` | E | S | %s | n |\n" % mark
	assert_bool(catalog.has_ai_voices(elsewhere)).is_false()


## ADR 0058 section 4: the "AI music" row shows exactly when CREDITS.md lists an ElevenLabs Music
## file under assets/audio/music/, and says some music is AI-generated.
func test_the_ai_music_row_shows_exactly_when_an_elevenlabs_track_is_credited() -> void:
	var catalog: LicenceCatalog = _catalog(false, false)
	var credits: String = FileAccess.get_file_as_string(LicenceCatalog.CREDITS)
	var shown: bool = _titles(catalog).has("AI music")
	assert_bool(shown).is_equal(catalog.has_ai_music(credits))
	assert_bool(shown).is_true()  # The menu theme (plan row M2) is credited.
	assert_str(_row(catalog.build(), "AI music").text).is_equal(
		"Some music tracks are AI-generated with ElevenLabs Music."
	)
	var mark: String = "AI-made with ElevenLabs Music (paid plan, commercial licence)"
	var row: String = "| `assets/audio/music/a.ogg` | E | S | %s | n |\n" % mark
	assert_bool(catalog.has_ai_music(row)).is_true()
	var elsewhere: String = "| `assets/audio/sfx/a.wav` | E | S | %s | n |\n" % mark
	assert_bool(catalog.has_ai_music(elsewhere)).is_false()
	var voice: String = (
		"| `assets/audio/music/b.ogg` | E | S"
		+ " | AI-made with ElevenLabs (paid plan, commercial licence) | n |\n"
	)
	assert_bool(catalog.has_ai_music(voice)).is_false()


func test_the_engine_texts_are_the_engines_own() -> void:
	var rows: Array[LicenceEntry] = _catalog(false, false).build()
	assert_str(_row(rows, "Godot Engine").text).is_equal(Engine.get_license_text())
	assert_str(_row(rows, "Godot copyright").text).contains("Copyright:")


func test_libcxx_shows_on_android_only() -> void:
	assert_array(_titles(_catalog(false, false))).not_contains(["LLVM libc++"])
	var rows: Array[LicenceEntry] = _catalog(true, false).build()
	assert_str(_row(rows, "LLVM libc++").text).contains("LLVM Exceptions")


func test_godot_cpp_shows_exactly_when_the_build_has_the_kernels() -> void:
	assert_array(_titles(_catalog(false, false))).not_contains(["godot-cpp"])
	var rows: Array[LicenceEntry] = _catalog(false, true).build()
	assert_str(_row(rows, "godot-cpp").text).contains("MIT")
	# Whether the library loads is not asked: the row follows the build fact only.
	assert_array(_titles(_catalog(true, true))).contains(["godot-cpp"])


func test_the_build_facts_come_from_the_feature_tags_and_the_editor() -> void:
	var from_build: LicenceCatalog = LicenceCatalog.from_build()
	assert_bool(from_build.android).is_equal(OS.has_feature("android"))
	var kernels: bool = OS.has_feature("sim_kernels") or OS.has_feature("editor")
	assert_bool(from_build.kernels).is_equal(kernels)


func test_both_ofl_texts_and_the_poing_text_are_real() -> void:
	var rows: Array[LicenceEntry] = _catalog(false, false).build()
	for font: String in ["Roboto Condensed font", "Inter font", "IBM Plex Mono font"]:
		assert_str(_row(rows, font).text).contains("SIL Open Font License")
	assert_str(_row(rows, "Poing AdMob plugin").text).contains("MIT")


func test_the_asset_licence_and_the_cc_by_credits() -> void:
	var rows: Array[LicenceEntry] = _catalog(false, false).build()
	assert_str(_row(rows, "Game art and audio").text).contains("All rights reserved")
	var table: String = (
		"| File | Author | Source | Licence | Notes |\n| --- | --- | --- | --- | --- |\n"
		+ "| a.ogg | Ann | https://x | CC BY 4.0 | n |\n| b.ogg | Bob | https://y | CC0 | n |\n"
	)
	var credits: String = _catalog(false, false).credit_lines(table)
	assert_str(credits).contains("a.ogg")
	assert_str(credits).contains("Ann")
	assert_str(credits).not_contains("b.ogg")
	assert_str(_catalog(false, false).credit_lines("")).is_equal(LicenceCatalog.NO_CREDITS)
	# The real CREDITS.md lists the engine logo, which is CC BY 4.0.
	assert_str(_row(rows, "Asset credits (CC BY)").text).contains("Andrea Calabr")


func _catalog(android: bool, kernels: bool) -> LicenceCatalog:
	var catalog: LicenceCatalog = LicenceCatalog.new()
	catalog.android = android
	catalog.kernels = kernels
	return catalog


func _titles(catalog: LicenceCatalog) -> Array[String]:
	var titles: Array[String] = []
	for row: LicenceEntry in catalog.build():
		titles.append(row.title)
	return titles


func _row(rows: Array[LicenceEntry], title: String) -> LicenceEntry:
	for row: LicenceEntry in rows:
		if row.title == title:
			return row
	return LicenceEntry.new()
