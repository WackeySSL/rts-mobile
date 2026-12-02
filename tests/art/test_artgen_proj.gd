extends GdUnitTestSuite
## The projectile frames (plan row P881, `docs/plans/2026-12-01-projectile-look.md`): the `proj`
## category of `tools/artgen`, six lit bodies in 16 headings. Its rules, its files (hull frames and
## a sheet; no shadow, no card, not in the index), the golden hash of the whole set, the baked light
## (a tone per face shade, an edge shade and no dark outline), and readability at 32 px greyscale.

const IDS: Array[String] = [
	"res://assets/art/models/fossil/proj_artillery_shell.tres",
	"res://assets/art/models/fossil/proj_bomb.tres",
	"res://assets/art/models/fossil/proj_tank_shell.tres",
	"res://assets/art/models/fossil/proj_wildcatter_rocket.tres",
	"res://assets/art/models/renew/proj_aa_shell.tres",
	"res://assets/art/models/renew/proj_breaker_missile.tres",
]
## SHA-256 of every file the six models make, path and text, in path order. A change to a model, to
## `ArtPalette.lit` or to the renderer moves it: regenerate (`bash scripts/gen-art.sh`), look at the
## frames on the gallery sheet, then pin the new value.
const GOLDEN: String = "a7fc60e372bc23625417b0c865404a19881179cff9063901745bfcc2dbd6300d"
const SIDE_PX: int = 32
## A projectile is a thin body, not a squad: at 32 px along its long side it covers fewer pixels
## than a unit (`test_artgen_readability`'s 150) and is mostly one material, so its spread of
## tones comes from the light alone. Measured lows at P881: 104 body px (AA shell) and a spread of
## 53 (tank shell).
const MIN_BODY_PX: int = 90
const MIN_SPREAD: float = 45.0  ## Luminance, 5th to 95th percentile, 0 to 255.
const MIN_ZOOM1_PX: int = 16  ## Opaque px at zoom 1 (scale 0.5) in every heading.
const MIN_TONES: int = 6  ## Distinct fills in a side view: more than the three tones of a unit.

var _fresh: Dictionary[String, String] = {}


func before() -> void:
	for path: String in ArtGen.proj_paths():
		_fresh.merge(ArtGen.build(load(path) as ArtModel))


func test_the_six_projectiles_are_valid_proj_models_and_no_unit_list_holds_them() -> void:
	assert_array(ArtGen.proj_paths()).is_equal(IDS)
	for path: String in IDS:
		var model: ArtModel = load(path) as ArtModel
		assert_array(Array(model.problems())).override_failure_message(path).is_empty()
		assert_str(String(model.category)).is_equal(String(ArtModel.PROJ))
		assert_str(path).is_equal(
			"res://assets/art/models/%s/%s.tres" % [model.faction, model.art_id]
		)
		assert_array(model.directions(&"hull")).is_equal(range(16))
		assert_array(model.frame_parts()).is_equal([&"hull"])
		assert_array(ArtGen.model_paths()).not_contains([path])
	assert_str(ArtGen.index_text()).not_contains(ArtModel.PROJ_PREFIX)


func test_each_makes_16_hull_frames_and_a_sheet_and_no_shadow_or_card() -> void:
	for path: String in IDS:
		var model: ArtModel = load(path) as ArtModel
		var files: Dictionary[String, String] = ArtGen.build(model)
		var frames: int = 0
		for file: String in files:
			if file.ends_with(".svg"):
				assert_str(file).contains("/%s/proj/%s_hull_d" % [model.faction, model.art_id])
				frames += 1
		assert_int(frames).override_failure_message(path).is_equal(16)
		assert_bool(files.has(ArtGen.sheet_path(model))).is_true()
		assert_bool(files.has(ArtGen.icon_path(model, false))).is_false()


func test_two_runs_give_the_same_bytes_and_the_golden_hash() -> void:
	var again: Dictionary[String, String] = {}
	for path: String in ArtGen.proj_paths():
		again.merge(ArtGen.build(load(path) as ArtModel))
	assert_dict(again).is_equal(_fresh)
	var paths: Array[String] = []
	paths.assign(_fresh.keys())
	paths.sort()
	var hashing: HashingContext = HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	for path: String in paths:
		hashing.update((path + "\n" + _fresh[path]).to_utf8_buffer())
	assert_str(hashing.finish().hex_encode()).is_equal(GOLDEN)
	for path: String in paths:
		(
			assert_bool(FileAccess.get_file_as_string(path) == _fresh[path])
			. override_failure_message("%s is missing or stale: bash scripts/gen-art.sh" % path)
			. is_true()
		)


func test_every_face_is_lit_with_an_edge_shade_and_no_dark_outline() -> void:
	var polygon: RegEx = RegEx.create_from_string(
		'<polygon points="[^"]*" fill="(#[0-9A-F]{6})" stroke="(#[0-9A-F]{6})" stroke-width="1"'
	)
	for path: String in IDS:
		var model: ArtModel = load(path) as ArtModel
		var text: String = _fresh[ArtGen.frame_path(model, &"hull", 4)]
		var fills: Dictionary[String, bool] = {}
		var faces: Array[RegExMatch] = polygon.search_all(text)
		assert_int(faces.size()).override_failure_message(path).is_equal(text.count("<polygon"))
		for face: RegExMatch in faces:
			var fill: Color = Color(face.get_string(1))
			var stroke: Color = Color(face.get_string(2))
			fills[face.get_string(1)] = true
			assert_str(face.get_string(2)).is_equal(ArtPalette.lit_edge(face.get_string(1)))
			assert_float(stroke.get_luminance()).is_less(fill.get_luminance() + 0.001)
		assert_int(fills.size()).override_failure_message(path).is_greater_equal(MIN_TONES)


func test_the_light_runs_from_a_cool_shade_to_a_white_lit_face() -> void:
	var dark: Color = Color(ArtPalette.lit(&"renew", &"ceramic", ArtPalette.LIT_SHADE.x))
	var mid: Color = Color(ArtPalette.lit(&"renew", &"ceramic", 0.75))
	var lit: Color = Color(ArtPalette.lit(&"renew", &"ceramic", ArtPalette.LIT_SHADE.y))
	assert_float(dark.get_luminance()).is_less(mid.get_luminance())
	assert_float(mid.get_luminance()).is_less(lit.get_luminance())
	assert_float(dark.b - dark.r).is_greater(0.0)  # The shade leans cool.
	assert_float(lit.get_luminance()).is_greater(Color("#D5DBDC").get_luminance())


func test_a_projectile_has_no_team_colour_no_pose_and_a_proj_id() -> void:
	assert_str(_refusals(["prism hull team 0 0 -0.03 0.3 0.06 0.06 axis=x"])).contains(
		"no team colour"
	)
	var model: ArtModel = _missile()
	model.emitters = PackedStringArray(["exhaust -0.3 0 0"])
	assert_str("\n".join(model.problems())).contains("no pose, emitter or lift")
	model = _missile()
	model.poses = PackedStringArray(["dmg2 0 hull char 60"])
	assert_str("\n".join(model.problems())).contains("no pose, emitter or lift")
	model = _missile()
	model.fly_px = 8
	assert_str("\n".join(model.problems())).contains("no pose, emitter or lift")
	assert_str(_refusals(["box turret graphite 0 0 0 0.05 0.05 0.05"])).contains(
		"no pose, emitter or lift"
	)
	model = _missile()
	model.art_id = &"breaker_missile"
	assert_str("\n".join(model.problems())).contains("a projectile's and only")
	model.art_id = &"proj_breaker_missile"
	model.category = &"veh"
	assert_str("\n".join(model.problems())).contains("a projectile's and only")


func test_a_projectile_holds_only_what_the_baked_light_draws() -> void:
	assert_str(_refusals(["box hull interior 0 0 -0.03 0.1 0.06 0.06"])).contains("no interior")
	for line: String in [
		"sphere hull ceramic 0 0 -0.03 0.06 0.06 0.06",
		"rod hull graphite -0.1 0 0 0.1 0 0 4",
		"broken hull ceramic -0.05 0 -0.03 0.1 0.06 0.06 teeth=3 low=0.3",
	]:
		assert_str(_refusals([line])).override_failure_message(line).contains(
			"boxes, wedges and prisms"
		)
	for line: String in [
		"box hull graphite 0 0 -0.03 0.1 0.06 0.06 detail=1",
		"box hull graphite 0 0 -0.03 0.1 0.06 0.06 damage=1 group=p1",
	]:
		assert_str(_refusals([line])).override_failure_message(line).contains("no detail or damage")
	var model: ArtModel = _missile()
	model.detail = 1
	assert_str("\n".join(model.problems())).contains("no detail level or decal")
	model = _missile()
	model.decals = PackedStringArray(["hazard 6 front 0.5 0.55 0.5"])
	assert_str("\n".join(model.problems())).contains("no detail level or decal")


## A fresh copy of the Breaker missile, valid until a test changes it.
func _missile() -> ArtModel:
	return (load(IDS[5]) as ArtModel).duplicate() as ArtModel


## The problems of the Breaker missile with `lines` added to its primitives, one per line.
func _refusals(lines: Array[String]) -> String:
	var model: ArtModel = _missile()
	model.prims = PackedStringArray(lines + Array(model.prims))
	return "\n".join(model.problems())


func test_every_heading_reads_at_32_px_in_greyscale_and_shows_at_zoom_1() -> void:
	for path: String in IDS:
		var model: ArtModel = load(path) as ArtModel
		for dir: int in 16:
			var label: String = "%s d%02d" % [model.art_id, dir]
			var image: Image = Image.new()
			image.load_svg_from_string(_fresh[ArtGen.frame_path(model, &"hull", dir)], 0.5)
			var shown: int = 0
			for y: int in image.get_height():
				for x: int in image.get_width():
					shown += 1 if image.get_pixel(x, y).a > 0.5 else 0
			assert_int(shown).override_failure_message(label).is_greater_equal(MIN_ZOOM1_PX)
			var box: Rect2i = image.get_used_rect()
			var small: Image = image.get_region(box)
			var factor: float = float(SIDE_PX) / maxi(box.size.x, box.size.y)
			small.resize(
				maxi(1, roundi(box.size.x * factor)),
				maxi(1, roundi(box.size.y * factor)),
				Image.INTERPOLATE_LANCZOS
			)
			var grey: Array[float] = []
			for y: int in small.get_height():
				for x: int in small.get_width():
					var pixel: Color = small.get_pixel(x, y)
					if pixel.a > 0.9:
						grey.append((0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b) * 255.0)
			grey.sort()
			assert_int(grey.size()).override_failure_message(label).is_greater_equal(MIN_BODY_PX)
			var spread: float = grey[int(grey.size() * 0.95)] - grey[int(grey.size() * 0.05)]
			(
				assert_float(spread)
				. override_failure_message("%s spread %.0f" % [label, spread])
				. is_greater_equal(MIN_SPREAD)
			)
