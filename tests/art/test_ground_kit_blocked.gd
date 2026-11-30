extends GdUnitTestSuite
## Plan row P656c2s (ADR 0053 section 7; Michael, 2026-11-29: rock and scrub must read as blocked
## ground): every rock base of the standard kit carries boulders or stones and every scrub base
## low shrubs, raised detail seen as texels far from the base's own mean tone, as Heron's do. And no
## ground piece of the standard, Heron or Crags (P656c2b) kit draws a dark see-through rim past its
## diamond (the faint seam line along a blend's full side, fixed by `post.py --ground`): the rim is
## as light as the piece just inside its edge.

const KIT: String = "res://assets/art/terrain/kit.tres"
const LOOK_KIT: String = "res://assets/art/terrain/looks/heron/kit.tres"
const CRAGS_KIT: String = "res://assets/art/terrain/looks/crags/kit.tres"
## The share of far-from-mean texels a base must reach; Heron's rock and scrub pass it.
const DETAIL_MIN: float = 0.04
## The rim's mean value over that of the piece just inside its edge; a blend's was 0.76 before.
const RIM_MIN: float = 0.97
const EDGE_IN: float = 1.5  ## post.py's: the edge colour is read this many texels inside.
const RIM_TEXELS_MIN: int = 5  ## Fewer rim texels than this are no line.
## Fainter rim texels are left out: the import's fix_alpha_border recolours them, unseen.
const ALPHA_MIN: float = 0.1


func test_every_standard_rock_and_scrub_base_carries_raised_detail() -> void:
	var kit: TerrainKitDef = load(KIT) as TerrainKitDef
	for terrain: StringName in [&"rock", &"scrub"]:
		var keys: Array[StringName] = []
		for key: StringName in kit.pieces:
			if String(key).begins_with("%s/base/" % terrain):
				keys.append(key)
		assert_int(keys.size()).is_greater_equal(4)
		for key: StringName in keys:
			var detail: float = _detail(_image(kit, key))
			assert_float(detail).override_failure_message("%s %f" % [key, detail]).is_greater(
				DETAIL_MIN
			)


func test_no_ground_piece_draws_a_dark_rim_past_its_diamond() -> void:
	for path: String in [KIT, LOOK_KIT, CRAGS_KIT]:
		var kit: TerrainKitDef = load(path) as TerrainKitDef
		var checked: int = 0
		for key: StringName in kit.pieces:
			if String(key).begins_with("bridge/"):
				continue  # Raised over the water: its dark sides are its look (post.py RAISED).
			var image: Image = _image(kit, key)
			if Vector2i(image.get_size()) != TerrainKitDef.TILE:
				continue  # A wall or a prop, not a ground piece.
			var ratio: float = _rim_ratio(image)
			if ratio < 0.0:
				continue
			checked += 1
			assert_float(ratio).override_failure_message("%s %f" % [key, ratio]).is_greater_equal(
				RIM_MIN
			)
		assert_int(checked).override_failure_message(path).is_greater(50)


func _image(kit: TerrainKitDef, key: StringName) -> Image:
	return (load(kit.dir.path_join(kit.pieces[key])) as Texture2D).get_image()


## How far in from the diamond's edge texel (x, y) lies, texels (negative outside).
func _inside(x: int, y: int) -> float:
	return (1.0 - absf(x + 0.5 - 64.0) / 64.0 - absf(y + 0.5 - 32.0) / 32.0) * 28.6


## The mean value of the see-through texels outside the diamond over that of the texels
## `EDGE_IN` inside the edge along the side's normal, where those are opaque (post.py's
## `ground_edge`); -1 when the piece has too few such texels.
func _rim_ratio(image: Image) -> float:
	var rim: float = 0.0
	var edge: float = 0.0
	var count: int = 0
	var normal: float = Vector2(32.0, 64.0).length()
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			var inside: float = _inside(x, y)
			if inside >= 0.0 or c.a <= ALPHA_MIN or c.a >= 0.8:
				continue
			var sx: float = signf(x + 0.5 - 64.0)
			var sy: float = signf(y + 0.5 - 32.0)
			var step: float = EDGE_IN - inside
			var tx: int = clampi(floori(x + 0.5 - sx * 32.0 / normal * step), 0, 127)
			var ty: int = clampi(floori(y + 0.5 - sy * 64.0 / normal * step), 0, 63)
			var source: Color = image.get_pixel(tx, ty)
			if source.a < 1.0:
				continue
			rim += c.v
			edge += source.v
			count += 1
	if count < RIM_TEXELS_MIN:
		return -1.0
	return rim / maxf(edge, 0.001)


## The share of opaque texels more than 0.12 away (summed RGB) from the piece's mean.
func _detail(image: Image) -> float:
	var sum: Vector3 = Vector3.ZERO
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.9:
				sum += Vector3(c.r, c.g, c.b)
				count += 1
	var mean: Vector3 = sum / maxf(1.0, float(count))
	var far: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.9:
				far += int(absf(c.r - mean.x) + absf(c.g - mean.y) + absf(c.b - mean.z) > 0.12)
	return float(far) / maxf(1.0, float(count))
