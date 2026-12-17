extends GdUnitTestSuite
## The FX shader foundation (ADR 0059 section 2, plan row P770), headless: the twin's math on fixed
## inputs, FxNoise, the passthrough mapping, `reduced` dropping the material, the warm-up running
## once, and the source scans. The shader against its twin is tests/render/render_fx_passthrough.gd
## (CI only, under xvfb-run); the dummy renderer cannot draw.

const SHADER: String = "res://game/view/fx_uber.gdshader"
const NOISE_SCRIPT: String = "res://game/view/FxNoise.gd"
const SALT: int = FxNoise.SALT
## The warm-up's plain part: the shapes, the CanvasGroup and the silhouette (rows 250, 250b).
const PLAIN_ITEMS: Array[String] = ["Node2D", "CanvasGroup", "Node2D"]


func before_test() -> void:
	FxWarmup.started = 0
	FxWarmup.plain_started = 0


func after_test() -> void:
	FxWarmup.started = 0
	FxWarmup.plain_started = 0


func test_the_code_round_trips_through_8_bits() -> void:
	var code: Color = FxShade.encode(FxShade.Mode.PROBE, 0.5, 200, 0.25)
	assert_int(FxShade.mode_of(code)).is_equal(FxShade.Mode.PROBE)
	assert_int(code.r8).is_equal(96)
	assert_int(code.g8).is_equal(128)
	assert_int(code.b8).is_equal(200)
	assert_int(code.a8).is_equal(64)
	for mode: int in 4:
		assert_int(FxShade.mode_of(FxShade.encode(mode, 0.0, 0, 1.0))).is_equal(mode)


func test_passthrough_only_premultiplies() -> void:
	var out: Color = FxShade.passthrough(Color(0.5, 0.8, 0.2, 0.5))
	assert_float(out.r).is_equal_approx(0.25, 1e-6)
	assert_float(out.g).is_equal_approx(0.4, 1e-6)
	assert_float(out.b).is_equal_approx(0.1, 1e-6)
	assert_float(out.a).is_equal(0.5)
	assert_object(FxShade.passthrough(Color(0.3, 0.6, 0.9, 1.0))).is_equal(
		Color(0.3, 0.6, 0.9, 1.0)
	)
	assert_object(FxShade.passthrough(Color(0.3, 0.6, 0.9, 0.0))).is_equal(
		Color(0.0, 0.0, 0.0, 0.0)
	)


func test_the_coded_modes_on_fixed_inputs() -> void:
	var tex: Color = Color(0.8, 0.4, 0.2, 0.5)
	var uv: Vector2 = Vector2(0.5, 0.5)
	var none: Color = FxShade.shade(FxShade.encode(0, 0.0, 0, 1.0), tex, uv, 0.0)
	assert_object(none).is_equal(Color(0.0, 0.0, 0.0, 0.0))
	var mixed: Color = FxShade.shade(FxShade.encode(1, 0.0, 0, 1.0), tex, uv, 0.0)
	assert_float(mixed.r).is_equal_approx(0.4, 1e-6)
	assert_float(mixed.a).is_equal_approx(0.5, 1e-6)
	var added: Color = FxShade.shade(FxShade.encode(2, 0.0, 0, 1.0), tex, uv, 0.0)
	assert_float(added.r).is_equal_approx(0.4, 1e-6)
	assert_float(added.a).is_equal(0.0)  # Alpha 0 adds under premultiplied blending.
	var probe: Color = FxShade.shade(FxShade.encode(3, 0.0, 0, 1.0), tex, uv, 0.0)
	assert_float(probe.a).is_equal(0.0)
	# The probe's first texel by hand: the local UV of 0.5 is 0.5 (the cell's bytes 125 and 130 meet
	# at 127.5), so x = 0.5 * 0.25 + 0.0009765625 = 0.1259765625 -> texel 16, y = 0.125 -> texel 16.
	assert_float(probe.r).is_equal_approx(FxNoise.texel(16, 16), 1e-6)
	# Match time scrolls it: 1000 ms is one noise tile, so the same texel (the wrap).
	var later: Color = FxShade.shade(FxShade.encode(3, 0.0, 0, 1.0), tex, uv, 1000.0)
	assert_float(later.r).is_equal_approx(probe.r, 1e-6)
	var half: Color = FxShade.shade(FxShade.encode(3, 0.0, 0, 0.5), tex, uv, 0.0)
	assert_float(half.r).is_equal_approx(probe.r * 128.0 / 255.0, 1e-6)


func test_the_noise_is_128_square_deterministic_and_from_the_mix() -> void:
	var image: Image = FxNoise.image()
	assert_int(image.get_width()).is_equal(128)
	assert_int(image.get_height()).is_equal(128)
	assert_int(image.get_format()).is_equal(Image.FORMAT_L8)
	var data: PackedByteArray = image.get_data()
	assert_int(data.size()).is_equal(128 * 128)
	for index: int in [0, 1, 127, 128, 5000, 16383]:
		assert_int(data[index]).is_equal((LifeClock.mix(index, SALT) >> 7) & 0xFF)
	var distinct: Dictionary[int, bool] = {}
	for value: int in data:
		distinct[value] = true
	assert_int(distinct.size()).is_greater(200)  # White noise uses the whole range.
	assert_int(FxNoise.texture().get_width()).is_equal(128)
	assert_float(FxNoise.texel(-1, -1)).is_equal(FxNoise.texel(127, 127))  # It wraps.


func test_the_noise_bytes_are_pinned() -> void:
	# Any change to the mix or the salt moves this sum, and so the render test's expectation.
	var sum: int = 0
	for value: int in FxNoise.image().get_data():
		sum += value
	assert_int(sum).is_equal(2085525)


func test_reduced_drops_the_material_and_back() -> void:
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var item: FxUber = FxUber.attach(host)
	assert_object(item.material).is_not_null()
	assert_object(item.get_parent()).is_same(host)
	item.follow(1000.0, true)
	assert_object(item.material).is_null()
	item.follow(2000.0, false)
	var made: ShaderMaterial = item.material as ShaderMaterial
	assert_object(made).is_not_null()
	assert_float(made.get_shader_parameter(&"now_ms")).is_equal(2000.0)
	assert_bool(made.get_shader_parameter(&"use_code")).is_true()
	assert_object(made.get_shader_parameter(&"noise")).is_same(FxNoise.texture())


func test_following_frames_makes_no_node() -> void:
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var item: FxUber = FxUber.attach(host)
	var nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var material: Material = item.material
	for frame: int in 120:
		item.follow(float(frame) * 16.0, false)
	assert_float(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)).is_equal(nodes)
	assert_object(item.material).is_same(material)
	assert_int(host.get_child_count()).is_equal(1)


func test_both_hosts_carry_one_item_and_reduced_follows_life() -> void:
	var air: AirFx = auto_free(AirFx.new())
	add_child(air)
	var effects: EffectsLayer = auto_free(EffectsLayer.new())
	add_child(effects)
	for host: Node2D in [air, effects]:
		var items: Array[Node] = host.get_children().filter(
			func(n: Node) -> bool: return n is FxUber
		)
		assert_int(items.size()).is_equal(1)
		assert_object((items[0] as FxUber).material).is_not_null()


func test_the_missile_exhaust_adds_no_uber_item_it_paints_into_the_effects_layers() -> void:
	# P883: the draw-call forecast (PerfBases 20, 21, 27) holds the two items of P770 and no more:
	# only AirFx and EffectsLayer make one, and the projectile layer hands its exhaust to the latter.
	var makers: Array[String] = []
	var dir: DirAccess = DirAccess.open("res://game/view")
	for file: String in dir.get_files():
		if file.begins_with("art_gallery"):
			continue  # The dev art gallery's pages (P889 Shots) never run in a match.
		if (
			file.ends_with(".gd")
			and FileAccess.get_file_as_string("res://game/view/" + file).contains("FxUber.attach(")
		):
			makers.append(file)
	makers.sort()
	assert_array(makers).is_equal(["AirFx.gd", "EffectsLayer.gd"])
	var layer: ProjectileLayer = auto_free(ProjectileLayer.new())
	add_child(layer)
	assert_int(layer.get_child_count()).is_equal(0)
	assert_int(PerfBases.CALLS_FORECAST).is_equal(20)
	assert_int(PerfBases.CALLS_STRIKE).is_equal(21)
	assert_int(PerfBases.CALLS_WORST).is_equal(27)


func test_the_warm_up_runs_once() -> void:
	var host: Node = auto_free(Node.new())
	add_child(host)
	assert_bool(FxWarmup.start(host, false, true)).is_true()
	assert_int(FxWarmup.started).is_equal(1)
	assert_int(host.get_child_count()).is_equal(1)
	assert_bool(FxWarmup.start(host, false, true)).is_false()
	assert_int(host.get_child_count()).is_equal(1)


func test_the_warm_up_draws_every_mode_in_its_port() -> void:
	assert_int(FxWarmup.mode_count()).is_equal(FxShade.Mode.size())
	assert_int(FxWarmup.mode_count()).is_equal(9)  # Move with the enum: a new mode is warmed too.
	assert_int(FxWarmup.side() * FxWarmup.side()).is_greater_equal(FxWarmup.mode_count())
	assert_int(FxWarmup.side()).is_equal(3)  # 9 modes: a 3 x 3 port, every pixel one mode.
	for mode: int in FxShade.Mode.values():  # The enum is dense, so a count is every mode.
		assert_int(mode).is_less(FxWarmup.mode_count())


func test_the_warm_up_skips_no_renderer() -> void:
	var host: Node = auto_free(Node.new())
	add_child(host)
	assert_bool(FxWarmup.start(host, false, false)).is_false()
	assert_bool(FxWarmup.start(host, true, false)).is_false()
	assert_int(FxWarmup.started).is_equal(0)  # Neither used the one run.
	assert_int(FxWarmup.plain_started).is_equal(0)
	assert_int(host.get_child_count()).is_equal(0)
	# Headless is the default's answer under this suite.
	assert_bool(FxWarmup.start(host, false)).is_false()


## Row 250b: reduced skips the FX shader under reduced, but still warms the plain geometry (the
## tracers draw either way); a later call with reduced off then warms the FX shader only.
func test_reduced_skips_the_fx_shader_but_warms_plain_geometry() -> void:
	var host: Node = auto_free(Node.new())
	add_child(host)
	assert_bool(FxWarmup.start(host, true, true)).is_true()
	assert_int(FxWarmup.started).is_equal(0)  # The card's fx_warm stays false.
	assert_int(FxWarmup.plain_started).is_equal(1)
	assert_array(_port_items(host.get_child(0))).is_equal(PLAIN_ITEMS)
	assert_bool(FxWarmup.start(host, true, true)).is_false()  # Nothing left to warm under reduced.
	assert_bool(FxWarmup.start(host, false, true)).is_true()
	assert_int(FxWarmup.started).is_equal(1)
	assert_int(FxWarmup.plain_started).is_equal(1)
	assert_array(_port_items(host.get_child(1))).is_equal(["FxUber"])
	assert_bool(FxWarmup.start(host, false, true)).is_false()
	assert_int(host.get_child_count()).is_equal(2)


func test_a_full_warm_up_draws_both_parts() -> void:
	var host: Node = auto_free(Node.new())
	add_child(host)
	assert_bool(FxWarmup.start(host, false, true)).is_true()
	assert_int(FxWarmup.plain_started).is_equal(1)
	assert_array(_port_items(host.get_child(0))).is_equal(["FxUber"] + PLAIN_ITEMS)


## The items in `warm`'s port, by class name or script class.
func _port_items(warm: Node) -> Array[String]:
	var out: Array[String] = []
	for item: Node in warm.get_child(0).get_children():
		var script: Script = item.get_script()
		out.append(script.get_global_name() if script != null else item.get_class())
	return out


func test_the_deploy_card_starts_the_warm_up() -> void:
	var source: String = FileAccess.get_file_as_string("res://game/ui/menu/DeployCard.gd")
	assert_str(source).contains("FxWarmup.start(self, MenuPrefs.reduced_effects())")


func test_no_fx_shader_reads_time_or_the_screen() -> void:
	var dir: DirAccess = DirAccess.open("res://game/view")
	var seen: int = 0
	for file: String in dir.get_files():
		if not file.begins_with("fx_") or not file.ends_with(".gdshader"):
			continue
		seen += 1
		var text: String = FileAccess.get_file_as_string("res://game/view/" + file)
		var code: String = _without_comments(text)
		assert_bool(_has_word(code, "TIME")).is_false()
		assert_bool(_has_word(code, "SCREEN_TEXTURE")).is_false()
		assert_str(code).not_contains("hint_screen_texture")
		assert_str(code).not_contains("hint_depth_texture")
	assert_int(seen).is_greater(0)
	assert_str(FileAccess.get_file_as_string(SHADER)).contains("render_mode blend_premul_alpha")


func test_the_noise_and_the_twin_use_no_random_calls() -> void:
	for path: String in [NOISE_SCRIPT, "res://game/view/FxShade.gd", "res://game/view/FxUber.gd"]:
		var code: String = _without_comments(FileAccess.get_file_as_string(path))
		for banned: String in ["randf", "randi", "RandomNumberGenerator", "Time."]:
			assert_str(code).not_contains(banned)


func _has_word(text: String, word: String) -> bool:
	var pattern: RegEx = RegEx.create_from_string("\\b" + word + "\\b")
	return pattern.search(text) != null


func _without_comments(text: String) -> String:
	var kept: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		var cut: int = line.find("//")
		if cut < 0:
			cut = line.find("#")
		kept.append(line if cut < 0 else line.substr(0, cut))
	return "\n".join(kept)
