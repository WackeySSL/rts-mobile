extends GdUnitTestSuite
## A building's bake geometry (plan row P644b, ADR 0053 sections 5 and 7): its `ArtModel`'s
## primitives with the `_detail.tres` parts on them, and the `dmg2` pose of the `ArtModel`, which
## hides, moves and chars primitives and the detail parts of their groups alike.

const IDS: Array[StringName] = [
	&"headquarters",
	&"refinery",
	&"vehicle_factory",
	&"fossil_airfield",
	&"fossil_space",
	&"fossil_strike",
	&"renew_hq",
	&"renew_refinery",
	&"renew_factory",
	&"renew_airfield",
	&"renew_space",
	&"renew_strike"
]
const DETAIL: String = "res://assets/art/models/%s/%s_detail.tres"
## The Facet ids (P645a); every other is Ironward.
const FACET: Array[StringName] = [
	&"renew_hq",
	&"renew_refinery",
	&"renew_factory",
	&"renew_airfield",
	&"renew_space",
	&"renew_strike"
]


func _path(id: StringName) -> String:
	return DETAIL % [&"renew" if id in FACET else &"fossil", id]


func _built(id: StringName, part: StringName) -> BakeMesh:
	var detail: DetailModel = DetailModel.read(_path(id))
	var m: BakeMesh = BakeMesh.new(id)
	BakeBuilding.build(load(detail.art_model) as ArtModel, detail, part, m)
	return m


func _move(line: String) -> ArtMove:
	return ArtMove.parse(line)


func test_every_building_reads_sound_and_names_its_art_model() -> void:
	for id: StringName in IDS:
		var detail: DetailModel = DetailModel.read(_path(id))
		assert_array(detail.problems()).override_failure_message(String(id)).is_empty()
		assert_str(detail.art_model).is_equal(_path(id).replace("_detail.tres", ".tres"))
		assert_str(String(detail.art_id)).is_equal(String(id))


func test_the_body_and_the_kritisk_pose_stay_under_the_triangle_cap() -> void:
	for id: StringName in IDS:
		for part: StringName in [&"hull", &"dmg2"]:
			var m: BakeMesh = _built(id, part)
			assert_str(m.cap_error()).override_failure_message("%s %s" % [id, part]).is_empty()
			assert_int(m.triangles).is_greater(2000)


## The pose: the hall of the vehicle factory is hidden at dmg2, so its steel pilasters go with it,
## and the stage's charred team faces are built in CHAR (headquarters: `gbeam char 100`).
func test_the_kritisk_pose_hides_and_chars_the_detail_with_its_group() -> void:
	var intact: BakeMesh = _built(&"vehicle_factory", &"hull")
	var hurt: BakeMesh = _built(&"vehicle_factory", &"dmg2")
	var steel: int = (intact.batches[&"steel"] as BakeMesh.Batch).indices.size()
	assert_int((hurt.batches[&"steel"] as BakeMesh.Batch).indices.size()).is_less(steel)
	assert_bool(intact.batches.has(BakeBuilding.CHAR)).is_false()
	assert_bool(_built(&"headquarters", &"dmg2").batches.has(BakeBuilding.CHAR)).is_true()


func test_a_part_follows_its_groups_move() -> void:
	var piece: DetailPart = DetailPart.new()
	piece.material = &"steel"
	piece.group = &"hall"
	var none: Array[ArtMove] = []
	assert_str(String(BakeBuilding.pose_material(piece, none))).is_equal("steel")
	for line: String in ["dmg2 0 hall hide", "dmg2 0 hall shift 0 0 -0.3"]:
		var moves: Array[ArtMove] = [_move(line)]
		(
			assert_str(String(BakeBuilding.pose_material(piece, moves)))
			. override_failure_message(line)
			. is_empty()
		)
	var charred: Array[ArtMove] = [_move("dmg2 0 hall char 100")]
	assert_str(String(BakeBuilding.pose_material(piece, charred))).is_equal("char")
	var singed: Array[ArtMove] = [_move("dmg2 0 hall char 55")]
	assert_str(String(BakeBuilding.pose_material(piece, singed))).is_equal("steel")
	var other: Array[ArtMove] = [_move("dmg2 0 ctrl hide")]
	assert_str(String(BakeBuilding.pose_material(piece, other))).is_equal("steel")
	piece.group = &""
	assert_str(String(BakeBuilding.pose_material(piece, charred))).is_equal("steel")


func test_a_building_missing_a_material_of_its_art_model_is_named() -> void:
	var detail: DetailModel = DetailModel.read(_path(&"refinery")).duplicate(true)
	var kept: Array[DetailMaterial] = []
	for m: DetailMaterial in detail.materials:
		if m.id not in [&"rust", BakeBuilding.CHAR]:
			kept.append(m)
	detail.materials = kept
	var text: String = "\n".join(detail.problems())
	assert_str(text).contains("no material rust")
	assert_str(text).contains("no material char")
	detail.art_model = "res://nowhere.tres"
	assert_str("\n".join(detail.problems())).contains("is not an ArtModel")


## No material but `team` lies in the key band (ADR 0053 section 4), so the recolour finds only
## the team paint; `team` is the sentinel's mid exactly.
func test_only_the_team_material_is_in_the_key_band() -> void:
	for id: StringName in IDS:
		for m: DetailMaterial in DetailModel.read(_path(id)).materials:
			var keyed: bool = ArtPalette.in_key_band(
				DetailModel.read(_path(id)).faction, "#" + m.base.to_html(false)
			)
			assert_bool(keyed).override_failure_message("%s %s" % [id, m.id]).is_equal(
				m.id == &"team"
			)
			if m.id == &"team":
				assert_str(m.base.to_html(false).to_upper()).is_equal("D234D2")
				assert_int(m.kind).is_equal(DetailMaterial.Kind.TEAM)


func test_a_sphere_is_closed_and_smooth() -> void:
	var m: BakeMesh = BakeMesh.new(&"s")
	BakeBuilding.sphere(m, &"steel", Vector3(0, 0, 1), 0.5)
	var rows: int = BakeBuilding.SPHERE_SEGS >> 1
	assert_int(m.triangles).is_equal(BakeBuilding.SPHERE_SEGS * (2 * rows - 2))
	var batch: BakeMesh.Batch = m.batches[&"steel"]
	for i: int in batch.vertices.size():
		var radial: Vector3 = BakeMesh.to_godot(Vector3(0, 0, 1))
		assert_float((batch.vertices[i] - radial).length()).is_equal_approx(0.5, 0.001)


## A building with a turning head (P646b: the Ironward gun turret and flak tower) bakes that head
## from its own `ArtModel` primitives with the detail parts of `head` on them, apart from the hull,
## in each of its sheet's 16 directions.
func test_a_buildings_head_bakes_its_own_primitives_and_detail() -> void:
	for id: StringName in [&"defence_turret", &"fossil_aa"]:
		var detail: DetailModel = DetailModel.read(_path(id))
		var art: ArtModel = load(detail.art_model) as ArtModel
		var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(id)
		assert_int(sheet.directions(&"head").size()).override_failure_message(String(id)).is_equal(
			16
		)
		var bare: BakeMesh = BakeMesh.new(&"bare")
		for prim: ArtPrim in art.primitives(&"head"):
			BakeBuilding.emit(bare, prim, prim.material)
		var head: BakeMesh = _built(id, &"head")
		var hull: BakeMesh = _built(id, &"hull")
		assert_int(bare.triangles).override_failure_message(String(id)).is_greater(0)
		# The head's detail parts are on it, and none of the hull's is.
		var head_parts: int = 0
		for piece: DetailPart in detail.parts:
			head_parts += int(piece.part == &"head")
		assert_int(head_parts).override_failure_message(String(id)).is_greater(0)
		assert_int(head.triangles).override_failure_message(String(id)).is_greater(bare.triangles)
		assert_int(head.triangles).override_failure_message(String(id)).is_not_equal(hull.triangles)


## A posed rod and a posed sphere go where their group's move puts them, as boxes and prisms do
## (`ArtPrim.place`; P646a: the weld shed's arc stood still while its arm swung).
func test_a_posed_rod_and_sphere_follow_their_groups_move() -> void:
	var move: Array[ArtMove] = [_move("anim 0 g shift 0.5 0 1")]
	for line: String in [
		"rod anim steel 0 0 0.2 0.4 0 0.2 4 group=g",
		"sphere anim steel 0 0 0.1 0.2 0.2 0.2 group=g"
	]:
		var rest: BakeMesh = BakeMesh.new(&"rest")
		var posed: BakeMesh = BakeMesh.new(&"posed")
		BakeBuilding.emit(rest, ArtPrim.parse(line), &"steel")
		BakeBuilding.emit(posed, ArtPrim.parse(line).moved(move), &"steel")
		var from: PackedVector3Array = (rest.batches[&"steel"] as BakeMesh.Batch).vertices
		var to: PackedVector3Array = (posed.batches[&"steel"] as BakeMesh.Batch).vertices
		assert_int(to.size()).is_equal(from.size())
		var shift: Vector3 = BakeMesh.to_godot(Vector3(0.5, 0, 1)) - BakeMesh.to_godot(Vector3.ZERO)
		for i: int in from.size():
			assert_vector(to[i] - from[i]).override_failure_message(line).is_equal_approx(
				shift, Vector3(0.001, 0.001, 0.001)
			)


## `kritisk_char` (vehicle_factory: the lintel) chars those groups at dmg2 only: the lintel's team
## faces move from `team` to CHAR, so the stage keeps less of the intact key coverage.
func test_the_kritisk_char_groups_are_charred_at_dmg2_only() -> void:
	var detail: DetailModel = DetailModel.read(_path(&"vehicle_factory"))
	assert_array(Array(detail.kritisk_char)).is_equal(["lintel"])
	var art: ArtModel = load(detail.art_model) as ArtModel
	var plain: DetailModel = detail.duplicate(true)
	plain.kritisk_char = PackedStringArray()
	var with: BakeMesh = BakeMesh.new(&"a")
	BakeBuilding.build(art, detail, &"dmg2", with)
	var without: BakeMesh = BakeMesh.new(&"b")
	BakeBuilding.build(art, plain, &"dmg2", without)
	var team: Callable = func(m: BakeMesh) -> int:
		return (
			(m.batches[&"team"] as BakeMesh.Batch).indices.size() if m.batches.has(&"team") else 0
		)
	assert_int(team.call(with)).is_less(team.call(without))
	assert_int(team.call(_built(&"vehicle_factory", &"hull"))).is_greater(team.call(without))


## A building bakes under a neutral sun and fill, the sun at 0.90 (ADR 0053's P644b note). The team
## recolour (section 4, P644a) reads the key's share from the paint's own chroma: under the warm sun
## and the cool fill of the kit, Signal was left under-shifted in the shades, a mean error of 3.9 to
## 5.4 against the bound of 3.5. Do not warm these lights back up; the kit keeps its own.
func test_a_building_bakes_under_neutral_lights() -> void:
	assert_object(BakeRig.BUILDING_LIGHT).is_equal(Color.WHITE)
	assert_float(BakeRig.BUILDING_SUN_ENERGY).is_equal_approx(0.90, 0.0001)
	assert_object(BakeRig.SUN_COLOUR).is_equal(Color(1.0, 0.96, 0.88))  # the kit's, unchanged
	var source: String = FileAccess.get_file_as_string("res://tools/prerender/bake_model.gd")
	assert_str(source).contains("BakeRig.BUILDING_SUN_ENERGY")
	assert_int(source.count("BakeRig.BUILDING_LIGHT")).is_equal(2)
	var rig: BakeRig = BakeRig.new()
	rig.setup(false, BakeRig.BUILDING_SUN_ENERGY, BakeRig.BUILDING_LIGHT, BakeRig.BUILDING_LIGHT)
	var lights: Array[DirectionalLight3D] = []
	for child: Node in rig.viewport.get_children():
		if child is DirectionalLight3D:
			lights.append(child)
	assert_int(lights.size()).is_equal(2)
	for light: DirectionalLight3D in lights:
		assert_object(light.light_color).is_equal(Color.WHITE)
	assert_float(lights[0].light_energy).is_equal_approx(0.90, 0.0001)
	rig.free()


## P644c: a building with an `anim` element builds each pose frame of it alone, the element moves
## between frames, and its shadow casts the element at rest with the body.
func test_an_anim_element_builds_per_frame_and_casts_its_shadow_at_rest() -> void:
	var detail: DetailModel = DetailModel.read(_path(&"fossil_space"))
	var art: ArtModel = load(detail.art_model) as ArtModel
	assert_int(art.frames(&"anim")).is_equal(16)
	var first: BakeMesh = BakeMesh.new(&"a")
	BakeBuilding.build(art, detail, &"anim", first, 0)
	var later: BakeMesh = BakeMesh.new(&"b")
	BakeBuilding.build(art, detail, &"anim", later, 8)
	assert_int(first.triangles).is_equal(later.triangles)
	var a: BakeMesh.Batch = first.batches[&"olive"]
	var b: BakeMesh.Batch = later.batches[&"olive"]
	assert_bool(a.vertices == b.vertices).is_false()
	var body: BakeMesh = BakeMesh.new(&"c")
	BakeBuilding.build(art, detail, &"hull", body)
	var shadow: BakeMesh = BakeMesh.new(&"d")
	BakeBuilding.build(art, detail, &"shadow", shadow)
	assert_int(shadow.triangles).is_equal(body.triangles + first.triangles)


## Row 114a: the `head_dmg2` mesh is the head's, with the ring's faces (a `char` of 75 or more) in
## `CHAR`, and its detail parts follow the same moves. A crafted model; no shipped one has it.
func _crafted_head() -> ArtModel:
	var art: ArtModel = ArtModel.new()
	art.art_id = &"crafted_head"
	art.faction = &"fossil"
	art.category = &"bld"
	art.footprint = 2
	art.mount = Vector3(0, 0, 1.0)
	art.prims = PackedStringArray(
		[
			"box hull concrete 0 0 0 1.6 1.6 1.0",
			"box hull steel -0.4 -0.4 1.0 0.4 0.4 0.25 group=roof",
			"prism head olive 0 0 0 0.5 0.5 0.14 sides=8",
			"prism head team 0 0 0.14 0.52 0.52 0.08 sides=8 group=ring",
			"box head iron 0.2 -0.05 0.2 0.5 0.1 0.1",
		]
	)
	art.poses = PackedStringArray(["dmg2 0 roof hide", "dmg2 0 ring char 100"])
	return art


func test_the_head_dmg2_mesh_chars_the_ring_and_keeps_every_other_batch() -> void:
	var art: ArtModel = _crafted_head()
	var detail: DetailModel = DetailModel.new()
	var head: BakeMesh = BakeMesh.new(&"head")
	var hurt: BakeMesh = BakeMesh.new(&"hurt")
	BakeBuilding.build(art, detail, &"head", head)
	BakeBuilding.build(art, detail, &"head_dmg2", hurt)
	assert_bool(head.batches.has(BakeBuilding.CHAR)).is_false()
	assert_bool(hurt.batches.has(BakeBuilding.CHAR)).is_true()
	assert_bool(hurt.batches.has(&"team")).is_false()
	var ring: BakeMesh = BakeMesh.new(&"ring")
	BakeBuilding.emit(ring, art.primitives(&"head")[1], &"team")
	assert_int((hurt.batches[BakeBuilding.CHAR] as BakeMesh.Batch).indices.size()).is_equal(
		(ring.batches[&"team"] as BakeMesh.Batch).indices.size()
	)
	assert_int(hurt.triangles).is_equal(head.triangles)
	for name: StringName in [&"olive", &"iron"]:
		assert_int((hurt.batches[name] as BakeMesh.Batch).indices.size()).is_equal(
			(head.batches[name] as BakeMesh.Batch).indices.size()
		)


func test_the_charred_threshold_lives_in_the_art_model() -> void:
	assert_float(ArtModel.CHARRED_FROM).is_equal(75.0)
	var source: String = FileAccess.get_file_as_string("res://tools/prerender/BakeBuilding.gd")
	assert_str(source).contains("ArtModel.CHARRED_FROM")
	assert_str(source).not_contains("const CHARRED_FROM")


func test_bake_model_lists_head_dmg2_after_dmg2_for_a_sheet_that_has_it() -> void:
	var art: ArtModel = _crafted_head()
	var sheet: IsoSheetDef = ArtSheet.of(art, ArtGen.all_shots(art), false)
	var detail: DetailModel = DetailModel.new()
	detail.art_model = "res://assets/art/models/fossil/defence_turret.tres"
	var bake: Object = (load("res://tools/prerender/bake_model.gd") as GDScript).new()
	var parts: Array[StringName] = bake.call("_parts", detail, sheet)
	bake.free()
	assert_array(parts).is_equal([&"hull", &"head", &"dmg2", &"head_dmg2"])
