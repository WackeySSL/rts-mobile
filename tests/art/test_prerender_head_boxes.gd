extends GdUnitTestSuite
## The boxes of a pre-rendered head (plan rows P646b and P647b; ADR 0053's P646b note): the atlas
## trims each directional frame to its sheet box (`IsoSheetDef.frame_box`), so a box drawn from the
## SVG outline would cut a baked head that reaches past it (the flak tower's d08 head starts 2 rows
## above its SVG box). Every pre-rendered sheet's head and turret boxes hold all the alpha of their
## PNG frames, and none is the whole canvas.

const TURNING: Array[StringName] = [&"head", &"turret"]
## The Ironward 1x1 head buildings, pre-rendered since P646b: at least these must be checked.
const HEADS: Array[StringName] = [&"defence_turret", &"fossil_aa"]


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
