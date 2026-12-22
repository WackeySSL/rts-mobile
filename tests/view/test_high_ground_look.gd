extends GdUnitTestSuite
## Row 254 (Michael, 2026-12-17: "måske græsset skal have en anden farve når det er et niveau
## oppe"; he picked option C): the high ground's surface is drawn times `ReliefLook.high_tint`, and
## each back crest gets a light lip on the plateau's side (`CrestBoost`). Low, ramp, water, face,
## crest and prop pieces keep their colour.

const Fog: GDScript = preload("res://tests/view/support/fog_rig.gd")
const CATALOG_PATH: String = "res://data/maps/catalog.tres"
const MAP: StringName = &"kestrel_flats"
const MAP_SEED: int = 12345
## Frames the dim pass waits at most for the DIM state to reach every drawn cell.
const SETTLE_FRAMES_MAX: int = 240
## DIM cells the dim pass needs at least (kestrel 12345 draws about 2,100 cells).
const DIM_CELLS_MIN: int = 100

var _made: Array[Node] = []


func after_test() -> void:
	for node: Node in _made:
		if is_instance_valid(node):
			remove_child(node)
			node.free()
	_made.clear()
	CommandQueue.clear()


# --- The data ---


func test_the_data_keys_are_valid() -> void:
	var look: ReliefLook = ReliefLook.load_default()
	for channel: float in [look.high_tint.r, look.high_tint.g, look.high_tint.b]:
		assert_float(channel).is_between(1.0, 1.5)  # Lighter, never darker or blown out.
	assert_float(look.high_tint.a).is_equal(1.0)
	# Lightness, not a hue: colour-blind safe.
	assert_float(look.high_tint.r).is_equal(look.high_tint.g)
	assert_int(look.lip_px).is_between(1, 16)
	assert_float(look.lip_alpha).is_between(0.1, 1.0)
	assert_float(look.lip_colour.get_luminance()).is_greater(0.7)  # A light lip.
	assert_float(look.lip_colour.a).is_equal(1.0)
	var blank: ReliefLook = ReliefLook.new()  # The script's defaults change nothing.
	assert_object(blank.high_tint).is_equal(Color.WHITE)
	assert_int(blank.lip_px).is_equal(0)
	assert_float(blank.lip_alpha).is_equal(0.0)


# --- Which pieces the tint takes ---


func test_only_the_high_surface_is_tinted() -> void:
	var high: int = WallLayer.DRAWN_HIGH
	var cliff: int = WallLayer.DRAWN_CLIFF
	assert_bool(WallLayer.is_high_surface(high, &"grass/base/0")).is_true()
	assert_bool(WallLayer.is_high_surface(high, &"grass/edge/ne")).is_true()
	assert_bool(WallLayer.is_high_surface(high, &"scrub/tree/2")).is_false()  # A tree on it.
	assert_bool(WallLayer.is_high_surface(high, &"house/ruin/0")).is_false()  # A house on it.
	assert_bool(WallLayer.is_high_surface(high, &"scrub/base/0")).is_true()  # Woods' own ground.
	assert_bool(WallLayer.is_high_surface(high, &"scrub/blend/ne")).is_true()
	assert_bool(WallLayer.is_high_surface(high, &"rock/wall_face/s")).is_false()  # Row 267.
	assert_bool(WallLayer.is_high_surface(cliff, &"grass/wall_top/0")).is_true()
	assert_bool(WallLayer.is_high_surface(cliff, &"grass/wall_face/s")).is_false()
	assert_bool(WallLayer.is_high_surface(cliff, &"grass/wall_rim/n")).is_false()
	assert_bool(WallLayer.is_high_surface(WallLayer.DRAWN_RAMP, &"ramp/up/ne")).is_false()
	assert_bool(WallLayer.is_high_surface(WallLayer.DRAWN_ROCK, &"rock/wall_top/0")).is_false()
	assert_bool(WallLayer.is_high_surface(WallLayer.DRAWN_PROP, &"scrub/tree/0")).is_false()
	assert_bool(WallLayer.is_high_surface(0, &"water/foam/side_ne")).is_false()


## On a generated map, lit then dim: each high-surface piece is its cell's state colour times the
## tint, every other piece (face, crest, ramp, prop, water) the plain state colour.
func test_a_generated_map_tints_the_high_surface_only_lit_and_dim() -> void:
	var tint: Color = ReliefLook.load_default().high_tint
	for dim: bool in [false, true]:
		var main: Node = await _match(dim)
		var runner: MatchRunner = main.get_node("MatchRunner")
		var walls: WallLayer = main.get_node("WallLayer") as WallLayer
		var counts: Vector2i = _check(walls, runner.snapshot, tint, dim)
		assert_int(counts.x).override_failure_message("tinted, dim %s" % dim).is_greater(100)
		assert_int(counts.y).override_failure_message("plain, dim %s" % dim).is_greater(100)
		after_test()


## The generated map's match, every wall piece lit (no fog) or, `dim`, explored out of sight.
func _match(dim: bool) -> Node:
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	var setup: MatchSetup = MapSelect.make_setup(
		maps, MAP, MapSelect.FOSSIL, &"normal", MapSelect.spec_for(MAP, MAP_SEED)
	)
	var main: Node = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = main.get_node("MatchRunner")
	assert_int(setup.apply(runner)).is_equal(OK)
	if not dim:
		(main.get_node("WallLayer") as WallLayer).fog = null  # Every piece lit.
	add_child(main)
	_made.append(main)
	await await_idle_frame()
	runner.wait_idle()
	if dim:
		var walls: WallLayer = main.get_node("WallLayer") as WallLayer
		# Only the ticks below step the match: a reveal from outside a step reaches the view only
		# when the next step is not the player's fog turn (`FogRig.reveal_between_ticks`), and a
		# match running on its own clock would pick that step (the CI case that stayed HIDDEN).
		runner.paused = true
		_post_on_high_ground(runner)  # Its sight keeps some drawn cells LIT through the dim pass.
		Fog.reveal_between_ticks(runner, 1, 1)  # Seen, then out of sight: explored, the dim state.
		for _i: int in 8:
			runner.run_ticks(1)
			runner.wait_idle()
			await await_idle_frame()
		Fog.reveal_between_ticks(runner, 1, -1)
		# The fog layer paints a published tick on a later frame, and how many frames that takes
		# varies (CI). Own sight keeps some cells LIT, so wait until no drawn cell is HIDDEN (all
		# explored), bounded, not until all are DIM: that may never hold.
		var states: Vector3i = _drawn_states(walls, runner.snapshot)
		for _i: int in SETTLE_FRAMES_MAX:
			if states.x == 0 and states.y > 0:
				break
			runner.run_ticks(1)
			runner.wait_idle()
			await await_idle_frame()
			states = _drawn_states(walls, runner.snapshot)
		var why: String = "drawn cells (hidden, dim, lit) %s" % states
		assert_int(states.x).override_failure_message(why).is_equal(0)
		assert_int(states.y).override_failure_message(why).is_greater_equal(DIM_CELLS_MIN)
		assert_int(states.z).override_failure_message(why).is_greater(0)
	else:
		await await_idle_frame()
		runner.wait_idle()
	return main


## The drawn cells of `walls` by fog state: x HIDDEN, y DIM, z LIT.
func _drawn_states(walls: WallLayer, snap: MatchSnapshot) -> Vector3i:
	var states: Vector3i = Vector3i.ZERO
	for cell: int in snap.height.size():
		if walls.drawn_at(cell) == 0:
			continue
		match walls.state_of(cell):
			WallLayer.State.HIDDEN:
				states.x += 1
			WallLayer.State.DIM:
				states.y += 1
			_:
				states.z += 1
	return states


## Puts a rifle squad of player 1 on the first high cell, so the dim pass mixes LIT and DIM cells
## whatever the frame timing (the CI case that a settle on "all DIM" never met).
@warning_ignore("integer_division")
func _post_on_high_ground(runner: MatchRunner) -> void:
	var w: World = runner.world
	var snap: MatchSnapshot = runner.snapshot
	for cell: int in snap.height.size():
		if snap.height[cell] == MapRelief.HIGH:
			var col: int = cell % w.map_cols
			var row: int = cell / w.map_cols
			w.add_unit(1, w.type_ids.find(&"rifle_squad"), col * 1000 + 500, row * 1000 + 500)
			return


## (tinted, plain) shown pieces checked on `walls`; fails on a wrong colour.
func _check(walls: WallLayer, snap: MatchSnapshot, tint: Color, dim: bool) -> Vector2i:
	var counts: Vector2i = Vector2i.ZERO
	var white: Color = Color.WHITE
	for cell: int in snap.height.size():
		var kind: int = walls.drawn_at(cell)
		var pieces: Array[Dictionary] = walls.pieces_of(cell)
		var plain: Color = Color(0, 0, 0, 0)  # The cell's untinted colour, from a plain piece.
		for piece: Dictionary in pieces:
			if piece["visible"] and not WallLayer.is_high_surface(kind, piece["key"]):
				if not _is_shade(piece):
					plain = piece["colour"]
		for piece: Dictionary in pieces:
			if not piece["visible"]:
				continue
			var colour: Color = piece["colour"]
			var why: String = "%s at %d, kind %d" % [piece["key"], cell, kind]
			if _is_shade(piece):  # Under the fog, which dims it: always white (row 254).
				assert_object(colour).override_failure_message(why).is_equal(white)
				continue
			if WallLayer.is_high_surface(kind, piece["key"]):
				counts.x += 1
				var base: Color = white if not dim else plain
				if dim and plain.a == 0.0:
					continue  # No plain piece in this cell to read the dim colour from.
				var want: Color = Color(base.r * tint.r, base.g * tint.g, base.b * tint.b, base.a)
				assert_bool(colour.is_equal_approx(want)).override_failure_message(why).is_true()
			else:
				counts.y += 1
				if not dim:
					assert_object(colour).override_failure_message(why).is_equal(white)
				else:
					(
						assert_bool(colour.is_equal_approx(plain))
						. override_failure_message(why)
						. is_true()
					)
	return counts


func _is_shade(piece: Dictionary) -> bool:
	return String(piece["key"]).get_slice("/", 1) == String(WallKit.RIM_SHADE)


# --- The crest shadows' group (row 254) ---


## Every crest's shadow hangs from one node with the decals, under the unit shadows, the rings and
## the fog, drawn with nearest filtering (no seam at the joins), and every back crest of a cliff
## cell has its shadow; every look kit with relief carries the shadow pieces.
func test_the_crest_shadows_are_one_nearest_filtered_group() -> void:
	var main: Node = await _match(false)
	var runner: MatchRunner = main.get_node("MatchRunner")
	var walls: WallLayer = main.get_node("WallLayer") as WallLayer
	var group: Node2D = main.find_child("CrestShades", true, false) as Node2D
	assert_object(group).is_not_null()
	assert_int(group.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)
	assert_bool(group.z_as_relative).is_false()
	assert_int(group.z_index).is_equal(DecalLayer.Z_DECALS)
	assert_int(group.z_index).is_less(WorldSort.Z_SHADOW)  # Under rings, shadows and the fog.
	for look: String in ["", "crags", "heron"]:
		var kit: TerrainKitDef = walls.relief_kit_for(StringName(look))
		for terrain: StringName in WallKit.plateau_terrains(kit):
			for mask: String in ["ne", "nw", "n", "inner_n"]:
				assert_bool(kit.has_piece(terrain, WallKit.RIM_SHADE, StringName(mask))).is_true()
	var rims: int = 0
	for cell: int in runner.snapshot.height.size():
		var kinds: Array[String] = []
		for piece: Dictionary in walls.pieces_of(cell):
			var kind: String = String(piece["key"]).get_slice("/", 1)
			kinds.append(kind)
			var shade: bool = kind == String(WallKit.RIM_SHADE)
			assert_bool(piece["row"] == group).override_failure_message(piece["key"]).is_equal(
				shade
			)
		if walls.drawn_at(cell) == WallLayer.DRAWN_CLIFF and String(WallKit.RIM) in kinds:
			rims += 1
			assert_array(kinds).contains([String(WallKit.RIM_SHADE)])
	assert_int(rims).is_greater(50)


## A layer with no sorted world (a dev scene, a test) takes a perf mode without making the group.
func test_a_layer_with_no_sorted_world_takes_a_perf_mode() -> void:
	var layer: WallLayer = auto_free(WallLayer.new())
	layer.perf_show = WallLayer.PerfShow.NONE
	layer.perf_show = WallLayer.PerfShow.ALL
	assert_object(layer.world_sort).is_null()


# --- The lip ---


## A 4 x 12 crest: a light line on row 4, its shadow on row 3 at alpha 100; an opaque texel at
## (3, 6).
func _crest() -> Image:
	var image: Image = Image.create(4, 12, false, Image.FORMAT_RGBA8)
	for x: int in 4:
		image.set_pixel(x, 4, Color8(220, 220, 180, 255))
		image.set_pixel(x, 3, Color8(20, 20, 20, 100))
	image.set_pixel(3, 6, Color8(1, 2, 3, 255))
	return image


func _lip_look(px: int) -> ReliefLook:
	var look: ReliefLook = ReliefLook.new()
	look.crest_shadow = Color8(10, 10, 8)
	look.crest_line_px = 1
	look.lip_px = px
	look.lip_colour = Color8(240, 230, 200)
	look.lip_alpha = 0.8
	return look


func test_the_lip_is_under_the_line_only_and_bounded_by_lip_px() -> void:
	var out: Image = CrestBoost.apply(_crest(), _lip_look(3))
	# The line is rows 4 and 5 (thickened by 1); the lip rows 6, 7 and 8, fading.
	assert_int(out.get_pixel(0, 6).a8).is_equal(roundi(0.8 * 255))
	assert_int(out.get_pixel(0, 7).a8).is_equal(roundi(0.8 * (1.0 - 1.0 / 3.0) * 255))
	assert_int(out.get_pixel(0, 8).a8).is_equal(roundi(0.8 * (1.0 - 2.0 / 3.0) * 255))
	assert_int(out.get_pixel(0, 8).a8).is_less(out.get_pixel(0, 7).a8)
	assert_int(out.get_pixel(0, 9).a8).is_equal(0)  # `lip_px` deep, no more.
	(
		assert_vector(
			Vector3i(out.get_pixel(0, 6).r8, out.get_pixel(0, 6).g8, out.get_pixel(0, 6).b8)
		)
		. is_equal(Vector3i(240, 230, 200))
	)
	# Above the line: the low side keeps its shadow (the source's, alpha 100), no lip.
	assert_object(out.get_pixel(0, 3)).is_equal(Color8(20, 20, 20, 100))
	assert_int(out.get_pixel(0, 0).a8).is_equal(0)
	assert_object(out.get_pixel(3, 6)).is_equal(Color8(1, 2, 3, 255))  # Opaque art is kept.


func test_no_lip_without_lip_px_or_alpha() -> void:
	var plain: Image = CrestBoost.apply(_crest(), _lip_look(0))
	assert_int(plain.get_pixel(0, 6).a8).is_equal(0)
	var look: ReliefLook = _lip_look(3)
	look.lip_alpha = 0.0
	assert_int(CrestBoost.apply(_crest(), look).get_pixel(0, 6).a8).is_equal(0)


func test_a_lip_never_runs_off_the_canvas() -> void:
	var image: Image = Image.create(2, 4, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 3, Color8(220, 220, 180, 255))  # A line on the last row.
	image.set_pixel(1, 2, Color8(220, 220, 180, 255))
	var out: Image = CrestBoost.apply(image, _lip_look(16))
	assert_vector(Vector2i(out.get_size())).is_equal(Vector2i(2, 4))
	assert_int(out.get_pixel(1, 3).a8).is_greater(0)  # One row of lip fits under (1, 2).
