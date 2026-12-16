extends GdUnitTestSuite
## The transports' and drone squads' art (plan row P266, STYLE.md "The transports and the drone
## squads", redrawn 2026-12-15 as single-rotor helicopters, autogyros and hang-glider trikes): the
## Derrick League's Skyhauler (`fossil_transport`) and Hoist Crew (`fossil_drone`), the Lumen
## Accord's Ferrywing (`renew_transport`) and Kite Crew (`renew_drone`). A transport is a
## vehicle model with a hull in 16 directions, a cast shadow, an item card and a lift (`fly_px`); a
## drone squad is a squad model with a hull in 8 directions, a cast shadow, an item card and a low
## lift (`low_fly_px`), no walk and no idle frames (a flyer has no animation frames, ADR 0036
## section 15). It pins the sheets' parts and lifts, that nothing touches the ground (so the shadow
## has neither a pad nor a contact line), the team share at zoom 1 (30 to 65 % in the default view
## and 25 to 75 % in every direction at detail 2, the key band), a helicopter's shadow that is one
## main mark in every direction, one main rotor of the right blade count on each transport, and
## the silhouettes at 32 px in greyscale against the faction's other
## flyers, carriers and squads. That the bytes equal a fresh run is test_artgen.gd.

const MODEL: String = "res://assets/art/models/%s/%s.tres"
const Support: GDScript = preload("res://tests/art/building_picture_support.gd")
const IDS: Array[StringName] = [
	&"fossil_transport", &"renew_transport", &"fossil_drone", &"renew_drone"
]
const FACTION: Dictionary[StringName, StringName] = {
	&"fossil_transport": &"fossil",
	&"renew_transport": &"renew",
	&"fossil_drone": &"fossil",
	&"renew_drone": &"renew",
}
const NAMES: Dictionary[StringName, String] = {
	&"fossil_transport": "Skyhauler",
	&"renew_transport": "Ferrywing",
	&"fossil_drone": "Hoist Crew",
	&"renew_drone": "Kite Crew",
}
## The pictures each must read apart from at 32 px (its faction's flyers, carriers and squads, and
## its sibling in the other faction).
const OTHERS: Dictionary[StringName, Array] = {
	&"fossil_transport":
	[
		&"fossil_fighter",
		&"fossil_bomber",
		&"fossil_bunk_wagon",
		&"heavy_tank",
		&"harvester",
		&"renew_transport"
	],
	&"renew_transport":
	[
		&"renew_fighter",
		&"renew_bomber",
		&"renew_linecar",
		&"renew_tank",
		&"renew_tanker",
		&"fossil_transport"
	],
	&"fossil_drone":
	[&"rifle_squad", &"rocket_squad", &"fossil_patchers", &"ironward_crew", &"renew_drone"],
	&"renew_drone":
	[&"renew_rifle", &"renew_rocket", &"renew_menders", &"facet_engineers", &"fossil_drone"],
}
const TEAM_DEFAULT: Vector2 = Vector2(0.30, 0.65)
const TEAM_EVERY: Vector2 = Vector2(0.25, 0.75)
## The hover a sheet may ask for, world px at zoom 1.
const FLY_PX: Vector2i = Vector2i(16, 36)
const LOW_FLY_PX: Vector2i = Vector2i(4, 16)
const MAX_OVERLAP: float = 0.85
## The blades of each transport's one main rotor (rods drawn still, from one hub).
const BLADES: Dictionary[StringName, int] = {&"fossil_transport": 5, &"renew_transport": 4}
## A helicopter's thin rotor blades and tail boom cast thin marks that may part from the body's: the
## largest connected mark keeps at least this share of the shadow's ink.
const MAIN_MARK: float = 0.85

var _index: IsoIndex = null


func before() -> void:
	_index = load(IsoIndex.PATH) as IsoIndex


func test_a_sheet_is_a_hull_and_a_shadow_with_a_card_and_a_lift_and_no_poses() -> void:
	for id: StringName in IDS:
		var squad: bool = _squad(id)
		var model: ArtModel = _model(id)
		assert_array(Array(model.problems())).override_failure_message(String(id)).is_empty()
		assert_str(String(model.category)).is_equal("inf" if squad else "veh")
		assert_str(model.silhouette).starts_with(NAMES[id] + ":")
		assert_bool(model.silhouette.contains("\n")).is_false()
		if squad:
			assert_int(model.fly_px).is_equal(0)
			assert_int(model.low_fly_px).is_between(LOW_FLY_PX.x, LOW_FLY_PX.y)
		else:
			assert_int(model.low_fly_px).is_equal(0)
			assert_int(model.fly_px).is_between(FLY_PX.x, FLY_PX.y)
		var sheet: IsoSheetDef = _index.sheet(id)
		# Row 209: a rotor craft's main rotor is a part of its own, seen from above.
		var parts: Array = (
			["hull", "shadow"] if id == &"renew_drone" else ["hull", "rotor", "shadow"]
		)
		assert_array(Array(sheet.parts)).override_failure_message(String(id)).is_equal(parts)
		var dirs: Array = range(0, 16, 2) if squad else range(16)
		assert_array(sheet.directions(&"hull")).is_equal(dirs)
		assert_array(sheet.directions(&"shadow")).is_equal(dirs)
		for part: StringName in [&"turret", &"head", &"anim", &"dmg1", &"dmg2", &"walk", &"idle"]:
			assert_bool(sheet.has_part(part)).override_failure_message(String(part)).is_false()
		assert_int(sheet.boxes.size()).is_equal(0)  # Page 2 is not trimmed (P306).
		assert_bool(sheet.flies()).is_true()
		if squad:
			assert_int(sheet.fly_px).is_equal(0)
			assert_int(sheet.low_fly_px).is_between(LOW_FLY_PX.x, LOW_FLY_PX.y)
			assert_int(sheet.stride_milli).is_equal(0)
		else:
			assert_int(sheet.low_fly_px).is_equal(0)
			assert_int(sheet.fly_px).override_failure_message(String(id)).is_between(
				FLY_PX.x, FLY_PX.y
			)
		assert_bool(sheet.icon.ends_with("item_%s.svg" % id)).is_true()
		assert_bool(FileAccess.file_exists(sheet.icon)).is_true()
		for dir: int in dirs:
			assert_bool(FileAccess.file_exists(sheet.path(&"hull", dir))).is_true()
			assert_bool(FileAccess.file_exists(sheet.path(&"shadow", dir))).is_true()


func test_each_is_named_in_its_silhouette_line_and_the_unit_file() -> void:
	for id: StringName in IDS:
		var def: UnitDef = load("res://data/units/%s.tres" % id) as UnitDef
		assert_str(def.display_name).is_equal(NAMES[id])
		assert_bool(def.low_flying).is_equal(_squad(id))


## A flyer hangs in the air: no primitive reaches the ground, so its cast shadow has no pad and no
## contact line (`ArtShadow.pad`).
func test_no_primitive_of_a_flyer_touches_the_ground() -> void:
	for id: StringName in IDS:
		for prim: ArtPrim in _model(id).primitives(&"hull"):
			(
				assert_float(prim.aabb().position.z)
				. override_failure_message("%s: %s" % [id, prim.line])
				. is_greater_equal(ArtShadow.GROUND_Z)
			)


func test_the_faction_marks_are_on_each() -> void:
	for id: StringName in IDS:
		var hexagons: int = 0
		var mint: int = 0
		var lamp: int = 0
		for prim: ArtPrim in _model(id).primitives(&"hull"):
			hexagons += int(prim.shape == &"prism" and prim.sides in [6, 10])
			mint += int(prim.material == &"mint")
			lamp += int(prim.material == &"lamp")
		if FACTION[id] == &"renew":
			assert_int(mint).override_failure_message(String(id)).is_greater(0)
			assert_int(hexagons).override_failure_message(String(id)).is_greater(0)
		else:
			assert_int(lamp).override_failure_message(String(id)).is_greater(0)


## A helicopter has one main rotor: the `rotor` part's rods share one hub (no tandem pair, no rotor
## on a wing tip), five blades on the Skyhauler and four on the Ferrywing; a Hoist Crew has three
## gyros of two blades. The rotor is a part of two frames seen from above (row 209), blades and
## blur, which the view turns at one `rotor` point per hub; the hull keeps the mast and the hub.
func test_a_rotor_craft_has_its_blades_in_the_rotor_part_round_one_hub() -> void:
	var hubs: Dictionary[StringName, int] = {
		&"fossil_transport": 1, &"renew_transport": 1, &"fossil_drone": 3, &"renew_drone": 0
	}
	for id: StringName in IDS:
		var model: ArtModel = _model(id)
		var sheet: IsoSheetDef = _index.sheet(id)
		assert_int(ArtRotor.hubs(model).size()).override_failure_message(String(id)).is_equal(
			hubs[id]
		)
		assert_int(Array(sheet.emitters).count("rotor")).is_equal(hubs[id])
		if hubs[id] == 0:
			assert_bool(sheet.has_part(&"rotor")).is_false()
			continue
		assert_int(ArtRotor.blade_count(model)).override_failure_message(String(id)).is_equal(
			BLADES.get(id, 2)
		)
		assert_array(Array(sheet.directions(&"rotor"))).is_equal([-1])
		assert_int(sheet.frame_count(&"rotor")).is_equal(2)
		for frame: int in 2:
			assert_bool(FileAccess.file_exists(sheet.path(&"rotor", -1, frame))).is_true()
		var blur: String = FileAccess.get_file_as_string(sheet.path(&"rotor", -1, ArtRotor.BLUR))
		assert_str(blur).contains('fill-opacity="%s"' % ArtRotor.BLUR_OPACITY)
		# No blade is left in the hull: every rod at the rotor's height is in the rotor part.
		var top: float = ArtRotor.hubs(model)[0].z
		for prim: ArtPrim in model.primitives(&"hull"):
			if prim.shape == &"rod":
				(
					assert_bool(prim.rod_a.z >= top - 0.01 and prim.rod_b.z >= top - 0.01)
					. override_failure_message("%s: %s" % [id, prim.line])
					. is_false()
				)


## The small props (the tail rotors, the Ferrywing's fan, the pushers of both crews) are flat blur
## discs in the hull frames at the rotor's blur opacity, never blades and a disc together (row 209).
func test_the_rotor_check_catches_a_blade_off_its_hub_and_an_unlike_rotor() -> void:
	# The Hoist Crew's three rotors pass; a blade lifted off its hub's height, and a second rotor
	# turned a quarter from the first (the view draws the first rotor at every hub), do not.
	var path: String = MODEL % [&"fossil", &"fossil_drone"]
	assert_array(Array(ArtRotor.problems(load(path)))).is_empty()
	var lifted: ArtModel = (load(path) as ArtModel).duplicate()
	var turned: ArtModel = (load(path) as ArtModel).duplicate()
	var rod: String = "rod rotor gunmetal -0.315 -0.702 0.727 -0.315 -0.198 0.727 4"
	var at: int = Array(lifted.prims).find(rod)
	assert_int(at).is_greater_equal(0)
	lifted.prims[at] = "rod rotor gunmetal -0.315 -0.702 0.9 -0.315 -0.198 0.9 4"
	turned.prims[at] = "rod rotor gunmetal -0.567 -0.45 0.727 -0.063 -0.45 0.727 4"
	var off: PackedStringArray = ArtRotor.problems(lifted)
	(
		assert_bool(" ".join(off).contains("off its hub's height"))
		. override_failure_message(str(off))
		. is_true()
	)
	var unlike: PackedStringArray = ArtRotor.problems(turned)
	(
		assert_bool(" ".join(unlike).contains("unlike the first"))
		. override_failure_message(str(unlike))
		. is_true()
	)


func test_the_small_props_are_flat_blur_discs_in_the_hull() -> void:
	var discs: Dictionary[StringName, int] = {
		&"fossil_transport": 1, &"renew_transport": 1, &"fossil_drone": 3, &"renew_drone": 3
	}
	for id: StringName in IDS:
		var model: ArtModel = _model(id)
		var found: int = 0
		for prim: ArtPrim in model.primitives(&"hull"):
			if prim.shape == &"disc":
				found += 1
				assert_int(prim.axis).override_failure_message(prim.line).is_not_equal(2)
		assert_int(found).override_failure_message(String(id)).is_equal(discs[id])
		var sheet: IsoSheetDef = _index.sheet(id)
		var hull: String = FileAccess.get_file_as_string(sheet.path(&"hull", 6))
		assert_str(hull).contains('fill-opacity="%s"' % ArtRotor.BLUR_OPACITY)


func test_a_transport_has_an_exhaust_and_a_damage_point_and_a_squad_none() -> void:
	for id: StringName in IDS:
		var kinds: Array[StringName] = []
		for emitter: Array in _model(id).emitter_list():
			kinds.append(emitter[0])
		assert_array(kinds).override_failure_message(String(id)).is_equal(
			[] if _squad(id) else [&"exhaust", &"damage"]
		)
		assert_int(_model(id).scar_milli).is_equal(0)


func test_the_team_share_of_the_default_view_is_in_its_band_at_zoom_1() -> void:
	for id: StringName in IDS:
		var share: float = _share(id, _model(id).default_dir())
		assert_float(share).override_failure_message("%s team share %.3f" % [id, share]).is_between(
			TEAM_DEFAULT.x, TEAM_DEFAULT.y
		)


func test_the_team_share_holds_in_every_direction_at_zoom_1() -> void:
	for id: StringName in IDS:
		for dir: int in _index.sheet(id).directions(&"hull"):
			var share: float = _share(id, dir)
			(
				assert_float(share)
				. override_failure_message("%s d%02d: %.3f" % [id, dir, share])
				. is_between(TEAM_EVERY.x, TEAM_EVERY.y)
			)


func test_the_cast_shadow_of_a_helicopter_is_one_main_mark_in_every_direction() -> void:
	for id: StringName in IDS:
		if _squad(id):
			continue  # Three figures cast three marks, one each, by design.
		var sheet: IsoSheetDef = _index.sheet(id)
		for dir: int in 16:
			var shadow: Image = Support.raster(
				FileAccess.get_file_as_string(sheet.path(&"shadow", dir)), 1.0
			)
			shadow.convert(Image.FORMAT_RGBA8)
			for y: int in shadow.get_height():
				for x: int in shadow.get_width():
					if shadow.get_pixel(x, y).a > 0.0:
						shadow.set_pixel(x, y, Color.BLACK)
			var share: float = _largest_piece_share(shadow)
			(
				assert_float(share)
				. override_failure_message("%s d%02d: main mark %.3f of the ink" % [id, dir, share])
				. is_greater_equal(MAIN_MARK)
			)


func test_each_reads_apart_from_the_neighbours_at_32_px_in_greyscale() -> void:
	for id: StringName in IDS:
		var mask: Image = Support.mask_32(_picture(id, _model(id).default_dir()))
		var ink: int = 0
		for y: int in 32:
			for x: int in 32:
				ink += int(mask.get_pixel(x, y).a > 0.5)
		assert_float(float(ink) / 1024.0).override_failure_message("%s fills" % id).is_greater(0.1)
		for other: StringName in OTHERS[id]:
			var theirs: Image = Support.mask_32(_picture(other, _default(other)))
			var overlap: float = Support.overlap(mask, theirs)
			(
				assert_float(overlap)
				. override_failure_message("%s against %s: %.2f" % [id, other, overlap])
				. is_less(MAX_OVERLAP)
			)


## The share of the shadow's opaque pixels (more than half opaque, 8 neighbours) that lie in its
## largest connected mark.
func _largest_piece_share(image: Image) -> float:
	image.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = image.get_data()
	var w: int = image.get_width()
	var h: int = image.get_height()
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(w * h)
	var total: int = 0
	var best: int = 0
	for first: int in w * h:
		if data[first * 4 + 3] > 127:
			total += 1
		if seen[first] == 1 or data[first * 4 + 3] <= 127:
			continue
		var size: int = 1
		seen[first] = 1
		var stack: PackedInt32Array = PackedInt32Array([first])
		while not stack.is_empty():
			var at: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var x: int = at % w + dx
					var y: int = at / w + dy
					if x < 0 or y < 0 or x >= w or y >= h:
						continue
					var next: int = y * w + x
					if seen[next] == 0 and data[next * 4 + 3] > 127:
						seen[next] = 1
						size += 1
						stack.append(next)
		best = maxi(best, size)
	return float(best) / float(maxi(total, 1))


func _squad(id: StringName) -> bool:
	return String(id).ends_with("_drone")


func _model(id: StringName) -> ArtModel:
	return load(MODEL % [FACTION[id], id]) as ArtModel


## The default direction of any sheet (a ground unit's, from its faction's model rule).
func _default(id: StringName) -> int:
	return 6 if _index.sheet(id).faction == &"fossil" else 10


## The hull facing `dir` at zoom 1 on a transparent page, its ground point at GROUND_POINT.
func _picture(id: StringName, dir: int) -> Image:
	var sheet: IsoSheetDef = _index.sheet(id)
	var picture: Image = Image.create_empty(
		Support.PAGE.x, Support.PAGE.y, false, Image.FORMAT_RGBA8
	)
	var hull: Image = Support.raster(
		FileAccess.get_file_as_string(sheet.path(&"hull", dir)), Support.SCALE
	)
	picture.blend_rect(
		hull,
		Rect2i(Vector2i.ZERO, hull.get_size()),
		Support.GROUND_POINT - Vector2i(Vector2(sheet.origin(&"hull")) * Support.SCALE)
	)
	return picture


func _share(id: StringName, dir: int) -> float:
	return Support.model_share(_model(id), _picture(id, dir))
