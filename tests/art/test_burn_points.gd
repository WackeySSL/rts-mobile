extends GdUnitTestSuite
## The burn points (P754, Michael 2026-11-29): fire comes from the broken parts. A building's model
## names 1 to 4 `burn2 x y z group=<g>` points on stage 2's damage geometry, a vehicle's one
## `burn2` on its hull's damaged part; `ArtModel.problems` refuses the rest. Every shipped
## building sheet of both factions carries its `burn2` points, and each lies on an opaque pixel of
## its `dmg2` picture (the frame the game shows at KRITISK); a vehicle's lies on its hull. A model
## with no `burn2` line gets `ArtDamage.burn_defaults`, the broken walls' torn edges.

const MAX_BURN: int = 4
const PLANT: String = "res://assets/art/models/fossil/power_plant.tres"
const TANK: String = "res://assets/art/models/fossil/heavy_tank.tres"
const OPAQUE: float = 0.5
## Row 129: a head tower's front flame point sits on the wall base at the plinth edge, where the
## baked dmg2 picture ends; it may lie up to this many picture px below the last row, over that
## row's ink (the flame rises from the foot of the wall).
const WALL_BASE_SLACK: int = 3
const WALL_BASE_TOWERS: Array[StringName] = [
	&"defence_turret", &"fossil_aa", &"renew_defence", &"renew_aa"
]


func test_every_building_sheet_of_both_factions_has_burn_points_on_its_dmg2_picture() -> void:
	var seen: Dictionary[StringName, int] = {}
	var baked: int = 0
	for sheet: IsoSheetDef in _sheets():
		if sheet.category != &"bld" or not sheet.has_part(&"dmg2"):
			continue
		seen[sheet.faction] = seen.get(sheet.faction, 0) + 1
		baked += 1 if sheet.png else 0
		var picture: Image = _picture(sheet, &"dmg2")
		var origin: Vector2 = Vector2(sheet.origin(&"dmg2"))
		# A pre-rendered dmg2 is baked smaller than the sheet's canvas (ADR 0053 section 5).
		var factor: float = IsoAtlas.part_factor(&"dmg2") if sheet.png else 1.0
		var burns: int = 0
		for index: int in sheet.emitters.size():
			if sheet.emitters[index] != String(ArtModel.BURN):
				continue
			burns += 1
			var at: Vector2i = Vector2i(
				((origin + sheet.emitter_point(index, -1)) * factor).round()
			)
			var note: String = "%s burn point %s" % [sheet.art_id, at]
			if sheet.art_id in WALL_BASE_TOWERS and at.y >= picture.get_height():
				if at.y < picture.get_height() + WALL_BASE_SLACK:
					at.y = picture.get_height() - 1
			(
				assert_bool(Rect2i(Vector2i.ZERO, picture.get_size()).has_point(at))
				. override_failure_message(note)
				. is_true()
			)
			if Rect2i(Vector2i.ZERO, picture.get_size()).has_point(at):
				assert_float(picture.get_pixelv(at).a).override_failure_message(note).is_greater(
					OPAQUE
				)
		assert_int(burns).override_failure_message(String(sheet.art_id)).is_between(1, MAX_BURN)
	assert_int(seen.get(&"fossil", 0)).is_greater(10)
	assert_int(seen.get(&"renew", 0)).is_greater(10)
	assert_int(baked).is_greater_equal(6)  # The pre-rendered Ironward 3x3s (P644d).


func test_every_ground_vehicle_with_a_damage_point_burns_on_its_hull() -> void:
	var vehicles: int = 0
	for sheet: IsoSheetDef in _sheets():
		if sheet.category != &"veh" or sheet.flies() or not sheet.emitters.has("damage"):
			continue
		vehicles += 1
		var index: int = sheet.emitters.find(String(ArtModel.BURN))
		assert_int(index).override_failure_message(String(sheet.art_id)).is_greater_equal(0)
		var picture: Image = _raster(sheet.path(&"hull", 6))
		var at: Vector2i = Vector2i(
			(Vector2(sheet.origin(&"hull")) + sheet.emitter_point(index, 6)).round()
		)
		(
			assert_float(picture.get_pixelv(at).a)
			. override_failure_message(String(sheet.art_id))
			. is_greater(OPAQUE)
		)
	assert_int(vehicles).is_greater(10)


func test_the_model_refuses_a_burn_point_off_its_broken_part() -> void:
	var plant: ArtModel = _model(PLANT)
	assert_array(Array(plant.problems())).is_empty()
	var cases: Dictionary[String, String] = {
		"burn2 0 0 0.3": "needs a group",  # No group on a building.
		"burn2 0 0 0.3 group=bodya": "needs a group",  # An intact group, not stage 2's.
		"burn2 0 0 0.3 group=nothere": "needs a group",
	}
	for line: String in cases:
		var model: ArtModel = plant.duplicate() as ArtModel
		model.emitters = PackedStringArray([line])
		var found: String = "; ".join(model.problems())
		assert_str(found).override_failure_message(line).contains(cases[line])
	var many: ArtModel = plant.duplicate() as ArtModel
	many.emitters = plant.emitters.duplicate()
	for k: int in MAX_BURN:
		many.emitters.append("burn2 0.05 0.8 0.21 group=k2")
	assert_str("; ".join(many.problems())).contains("1 to 4 burn2 points")
	var tank: ArtModel = _model(TANK)
	assert_array(Array(tank.problems())).is_empty()
	var grouped: ArtModel = tank.duplicate() as ArtModel
	grouped.emitters = PackedStringArray(["burn2 0 0 0.2 group=k2"])
	assert_str("; ".join(grouped.problems())).contains("a vehicle's burn2 has no group")


func test_the_default_burn_points_are_the_torn_edges_of_stage_2s_broken_walls() -> void:
	var plant: ArtModel = _model(PLANT)
	var found: Array[Vector3] = ArtDamage.burn_defaults(plant)
	var want: Array[Vector3] = []
	for prim: ArtPrim in plant.damage_prims(2):
		if prim.shape == &"broken" and prim.damage == 2:
			want.append(Vector3(prim.centre.x, prim.centre.y, prim.z0 + prim.low * prim.size.z))
	assert_int(found.size()).is_equal(5)  # The plant's five broken stage-2 parts.
	assert_array(found).is_equal(want)
	# The hall's inner wall: `broken ... -0.18 0 0.2 ... 0.5 high, low=0.4`, torn at 0.2 + 0.2.
	assert_bool(found.has(Vector3(-0.18, 0.0, 0.4))).is_true()
	# A unit and an intact-only model have none.
	assert_array(ArtDamage.burn_defaults(_model(TANK))).is_empty()


func test_a_sheet_whose_model_has_no_burn_line_gets_the_defaults() -> void:
	var plant: ArtModel = _model(PLANT)
	var bare: ArtModel = plant.duplicate() as ArtModel
	var kept: PackedStringArray = PackedStringArray()
	for line: String in plant.emitters:
		if not line.begins_with(String(ArtModel.BURN)):
			kept.append(line)
	bare.emitters = kept
	var sheet: IsoSheetDef = ArtSheet.of(bare, ArtGen.all_shots(bare))
	assert_int(Array(sheet.emitters).count(String(ArtModel.BURN))).is_equal(5)
	var own: IsoSheetDef = ArtSheet.of(plant, ArtGen.all_shots(plant))
	assert_int(Array(own.emitters).count(String(ArtModel.BURN))).is_equal(3)  # Its own three.


func _sheets() -> Array[IsoSheetDef]:
	return (load(IsoIndex.PATH) as IsoIndex).sheets


## A sheet's frame as the game reads it: the committed PNG of a pre-rendered sheet, else the SVG.
func _picture(sheet: IsoSheetDef, part: StringName) -> Image:
	if sheet.png:
		return IsoAtlas.read_png(sheet.path(part, -1))
	return _raster(sheet.path(part, -1))


func _raster(path: String) -> Image:
	var image: Image = Image.new()
	image.load_svg_from_string(FileAccess.get_file_as_string(path), 1.0)
	return image


func _model(path: String) -> ArtModel:
	return load(path) as ArtModel
