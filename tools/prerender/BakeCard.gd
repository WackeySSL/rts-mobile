class_name BakeCard
extends RefCounted
## The item card of a pre-rendered building (ADR 0053 sections 4 and 5, plan row P644d): the SVG
## card's plate, grid and faction corner (`ArtIcon.plate`), with the building's own bake on it in
## place of the SVG picture. The picture is the posted shadow, hull and first anim frame, laid at
## their sheet origins as the match draws them (the moving element at rest, as `ArtIcon.card` has
## it), its team key recoloured to the faction's fixed colour through the twin, since no player's
## atlas bakes a card (the Python post never recolours). It is fitted to `ArtIcon.FIT_PX` and
## centred, as the SVG card is. CPU only, with no time and no GPU: the same frames give the same
## bytes on any machine.


## The PNG frames the card is made of, in drawing order: shadow, hull, then the anim's frame 0.
static func sources(sheet: IsoSheetDef) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray([sheet.path(&"shadow", -1)])
	found.append(sheet.path(&"hull", -1))
	if String(ArtPrim.ANIM) in sheet.parts:
		found.append(sheet.path(ArtPrim.ANIM, -1, 0))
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
	var cut: Image = resized(picture.get_region(box), size)
	var at: Vector2i = Vector2i((Vector2.ONE * ArtIcon.SIZE / 2.0 - Vector2(size) / 2.0).round())
	ground.blend_rect(cut, Rect2i(Vector2i.ZERO, size), at)
	return ground


## The shadow, hull and anim frame 0 on one canvas that holds them all, each at its origin, with
## the key in the faction's fixed colour.
static func picture(sheet: IsoSheetDef) -> Image:
	var parts: PackedStringArray = sources(sheet)
	var frames: Array[Image] = []
	var spots: Array[Rect2i] = []
	var union: Rect2i = Rect2i()
	var mid: Color = Color(ArtPalette.tone(sheet.faction, ArtPalette.FACTION, ArtPalette.LEFT))
	for i: int in parts.size():
		var part: StringName = [&"shadow", &"hull", ArtPrim.ANIM][i]
		var frame: Image = IsoAtlas.read_png(parts[i])
		if sheet.keyed(part):
			frame = TeamRecolour.recolour(frame, mid)
		var spot: Rect2i = Rect2i(-sheet.origin(part), frame.get_size())
		union = spot if i == 0 else union.merge(spot)
		frames.append(frame)
		spots.append(spot)
	var canvas: Image = Image.create_empty(union.size.x, union.size.y, false, Image.FORMAT_RGBA8)
	for i: int in frames.size():
		var rect: Rect2i = Rect2i(Vector2i.ZERO, frames[i].get_size())
		canvas.blend_rect(frames[i], rect, spots[i].position - union.position)
	return canvas


## `image` at `size` with Lanczos on premultiplied alpha, so no dark rim comes in from the clear
## texels around the building; unchanged at its own size.
static func resized(image: Image, size: Vector2i) -> Image:
	if image.get_size() == size:
		return image
	var copy: Image = image.duplicate()
	copy.premultiply_alpha()
	copy.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var data: PackedByteArray = copy.get_data()
	for at: int in range(0, data.size(), 4):
		var a: int = data[at + 3]
		for c: int in 3:
			data[at + c] = 0 if a == 0 else mini(255, int(round(data[at + c] * 255.0 / a)))
	copy.set_data(size.x, size.y, false, Image.FORMAT_RGBA8, data)
	return copy
