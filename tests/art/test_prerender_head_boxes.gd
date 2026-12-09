extends GdUnitTestSuite
## The boxes of a pre-rendered head (plan rows P646b and P647b; ADR 0053's P646b note): the atlas
## trims each directional frame to its sheet box (`IsoSheetDef.frame_box`), so a box drawn from the
## SVG outline would cut a baked head that reaches past it (the flak tower's d08 head starts 2 rows
## above its SVG box). Every pre-rendered sheet's head and turret boxes hold all the alpha of their
## PNG frames, and none is the whole canvas. Row 98 trims the loops and doors the same way.

const TURNING: Array[StringName] = [&"head", &"turret", &"head_dmg2"]
## The 1x1 head buildings, pre-rendered since P646b (Ironward) and P647b (Facet): at least these
## must be checked.
const HEADS: Array[StringName] = [&"defence_turret", &"fossil_aa", &"renew_defence", &"renew_aa"]
## Pre-rendered sheets with a loop or doors (row 98): at least these must be checked.
const LOOPS: Array[StringName] = [&"power_plant", &"fossil_space", &"renew_factory"]


func test_every_pre_rendered_head_box_holds_its_frames_alpha() -> void:
	var checked: Array[StringName] = []
	for sheet: IsoSheetDef in (load(IsoIndex.PATH) as IsoIndex).sheets:
		if not sheet.png:
			continue
		for part: StringName in TURNING:
			if not sheet.has_part(part):
				continue
			(
				assert_bool(sheet.has_boxes(part))
				. override_failure_message(String(sheet.art_id))
				. is_true()
			)
			var canvas: Rect2i = Rect2i(Vector2i.ZERO, sheet.frame_size(part))
			for dir: int in sheet.directions(part):
				var image: Image = IsoAtlas.read_png(sheet.path(part, dir))
				var used: Rect2i = image.get_used_rect()
				var box: Rect2i = sheet.frame_box(part, dir)
				var label: String = (
					"%s %s d%02d: alpha %s, box %s" % [sheet.art_id, part, dir, used, box]
				)
				assert_bool(box.encloses(used)).override_failure_message(label).is_true()
				assert_bool(box == canvas).override_failure_message(label).is_false()
			checked.append(sheet.art_id)
	for id: StringName in HEADS:
		assert_bool(id in checked).override_failure_message(String(id)).is_true()


## Row 98: a pre-rendered loop or door (a one-view part with several frames) is trimmed frame by
## frame like a head, and the trim changes no px: each frame cut out at its box at bake 1.0
## (`IsoAtlas.trim_rect`, as the atlas cuts it) and put back at the box's corner is the PNG, byte
## for byte. The box is smaller than the canvas, or the trim would win nothing.
func test_every_pre_rendered_loop_frame_is_trimmed_and_put_back_is_its_png() -> void:
	var checked: Array[StringName] = []
	for sheet: IsoSheetDef in (load(IsoIndex.PATH) as IsoIndex).sheets:
		if not sheet.png:
			continue
		for name: String in sheet.parts:
			var part: StringName = StringName(name)
			if sheet.counts[sheet.parts.find(name)] != 1 or sheet.frame_count(part) < 2:
				continue
			assert_bool(sheet.has_boxes(part)).override_failure_message(name).is_true()
			var canvas: Vector2i = sheet.frame_size(part)
			for frame: int in sheet.frame_count(part):
				var image: Image = IsoAtlas.read_png(sheet.path(part, -1, frame))
				var box: Rect2i = sheet.frame_box(part, -1, frame)
				var crop: Rect2i = IsoAtlas.trim_rect(canvas, box, 1.0)
				var label: String = "%s %s f%d: box %s" % [sheet.art_id, part, frame, box]
				assert_that(crop).override_failure_message(label).is_equal(box)
				(
					assert_bool(box.size.x * box.size.y < canvas.x * canvas.y)
					. override_failure_message(label)
					. is_true()
				)
				var back: Image = Image.create_empty(canvas.x, canvas.y, false, image.get_format())
				back.blit_rect(
					image.get_region(crop), Rect2i(Vector2i.ZERO, crop.size), crop.position
				)
				(
					assert_bool(back.get_data() == image.get_data())
					. override_failure_message(label)
					. is_true()
				)
			checked.append(sheet.art_id)
	for id: StringName in LOOPS:
		assert_bool(id in checked).override_failure_message(String(id)).is_true()
