extends SceneTree
## Renders each building's dmg2 frame (and a vehicle's hull d06) with its burn2 (green), damage
## (red) points, as PNGs for a marker sheet.

func _cross(img: Image, at: Vector2, c: Color, r: int) -> void:
	for k: int in range(-r, r + 1):
		for w: int in [-1, 0, 1]:
			var p1 := Vector2i(int(at.x) + k, int(at.y) + w)
			var p2 := Vector2i(int(at.x) + w, int(at.y) + k)
			for p: Vector2i in [p1, p2]:
				if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
					img.set_pixelv(p, c)

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var index: IsoIndex = load(IsoIndex.PATH)
	for sheet: IsoSheetDef in index.sheets:
		var bld: bool = sheet.category == &"bld"
		var part: StringName = &"dmg2" if bld else &"hull"
		if not sheet.has_part(part) or not (bld or sheet.emitters.has("damage")):
			continue
		if sheet.category == &"inf" or sheet.flies():
			continue
		var dir: int = -1 if bld else 6
		var path: String = sheet.path(part, dir)
		var img := Image.new()
		img.load_svg_from_string(FileAccess.get_file_as_string(path), 1.0)
		img.convert(Image.FORMAT_RGBA8)
		var bg := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		bg.fill(Color8(120, 130, 100))
		bg.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		var origin: Vector2 = Vector2(sheet.origin(part))
		for i: int in sheet.emitters.size():
			var kind: String = sheet.emitters[i]
			var c := Color.GREEN if kind == "burn2" else (Color.RED if kind == "damage" else Color.TRANSPARENT)
			if c.a == 0.0:
				continue
			_cross(bg, origin + sheet.emitter_point(i, dir), c, 6)
		bg.save_png(out.path_join("%s_%s.png" % [sheet.faction, sheet.art_id]))
	quit()
