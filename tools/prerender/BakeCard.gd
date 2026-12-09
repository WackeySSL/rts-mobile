class_name BakeCard
extends RefCounted
## The item card of a pre-rendered building (ADR 0053 sections 4 and 5, plan row P644d): the SVG
## card's plate, grid and faction corner (`ArtIcon.plate`), with the building's own bake on it in
## place of the SVG picture. The picture is the posted shadow, hull, first anim frame and head (in
## `HEAD_DIR`, at its mount), laid at their sheet origins as the match draws them (the moving
## element at rest, as `ArtIcon.card` has it), its team key recoloured to the faction's fixed
## colour through the twin, since no player's atlas bakes a card (the Python post never
## recolours). It is fitted to `ArtIcon.FIT_PX` and centred, as the SVG card is. CPU only, with no
## time and no GPU: the same frames give the same bytes on any machine.

## The direction a building's turning head faces on its card, as the SVG card has it (`ArtIcon.card`
## seats the head at the mount in direction 6).
const HEAD_DIR: int = 6


## The parts the card is made of, in drawing order: shadow, hull, the anim's frame 0, then a head
## seated at the mount in `HEAD_DIR` (P646b: the turret's card shows its gun, as the SVG card did).
static func parts(sheet: IsoSheetDef) -> Array[StringName]:
	var found: Array[StringName] = [&"shadow", &"hull"]
	if sheet.has_part(ArtPrim.ANIM):
		found.append(ArtPrim.ANIM)
	if sheet.has_part(&"head"):
		found.append(&"head")
	return found


## The PNG frames the card is made of, in the order of `parts`.
static func sources(sheet: IsoSheetDef) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for part: StringName in parts(sheet):
		match part:
			ArtPrim.ANIM:
				found.append(sheet.path(part, -1, 0))
			&"head":
				found.append(sheet.path(part, HEAD_DIR))
			_:
				found.append(sheet.path(part, -1))
	return found


## The 128 x 128 card of `sheet` (a pre-rendered sheet: `png` true), as RGBA8.
static func card(sheet: IsoSheetDef) -> Image:
	var ground: Image = Image.new()
	ground.load_svg_from_string(ArtIcon.plate(sheet.faction))
	ground.convert(Image.FORMAT_RGBA8)
	var picture: Image = picture(sheet)
	var box: Rect2i = picture.get_used_rect()
	var fit: Vector2 = ArtIcon.FIT_PX / Vector2(box.size)
	var scale: float = minf(minf(fit.x, fit.y), ArtIcon.MAX_SCALE)
	var size: Vector2i = Vector2i((Vector2(box.size) * scale).round()).maxi(1)
	var cut: Image = ArtResize.lanczos(picture.get_region(box), size)
	var at: Vector2i = Vector2i((Vector2.ONE * ArtIcon.SIZE / 2.0 - Vector2(size) / 2.0).round())
	ground.blend_rect(cut, Rect2i(Vector2i.ZERO, size), at)
	return ground


## The shadow, hull and anim frame 0 on one canvas that holds them all, each at its origin, with
## the key in the faction's fixed colour.
static func picture(sheet: IsoSheetDef) -> Image:
	var names: Array[StringName] = parts(sheet)
	var files: PackedStringArray = sources(sheet)
	var frames: Array[Image] = []
	var spots: Array[Rect2i] = []
	var union: Rect2i = Rect2i()
	var mid: Color = Color(ArtPalette.tone(sheet.faction, ArtPalette.FACTION, ArtPalette.LEFT))
	for i: int in names.size():
		var part: StringName = names[i]
		var frame: Image = IsoAtlas.read_png(files[i])
		if sheet.keyed(part):
			frame = TeamRecolour.recolour(frame, mid)
		var at: Vector2i = -sheet.origin(part)
		if part == &"head":
			at = Vector2i((sheet.mount(0) - Vector2(sheet.origin(part))).round())
		var spot: Rect2i = Rect2i(at, frame.get_size())
		union = spot if i == 0 else union.merge(spot)
		frames.append(frame)
		spots.append(spot)
	var canvas: Image = Image.create_empty(union.size.x, union.size.y, false, Image.FORMAT_RGBA8)
	for i: int in frames.size():
		var rect: Rect2i = Rect2i(Vector2i.ZERO, frames[i].get_size())
		canvas.blend_rect(frames[i], rect, spots[i].position - union.position)
	return canvas
