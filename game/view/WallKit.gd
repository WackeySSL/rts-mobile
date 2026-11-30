class_name WallKit
extends RefCounted
## The raised rock walls' piece choice (ADR 0053 section 7, amendment A1 and A3, plan P656d2): pure
## and static, no Node and no random. A raised cell draws up to three pieces of the kit's `rock`
## terrain, in this order: its front face, its top and its back rim. A face is drawn where a front
## edge neighbour is not raised, a rim where a back edge neighbour is not raised, and the top
## always. A cell off the map counts as not raised, so a wall at the map's edge shows its face.
## The masks: front bit 1 is (c + 1, r) open (the south-east edge), bit 2 is (c, r + 1) open (the
## south-west edge); back bit 1 is (c, r - 1) open (the north-east edge), bit 2 is (c - 1, r) open
## (the north-west edge), bit 4 is the diagonal (c - 1, r - 1) open.

const TERRAIN: StringName = &"rock"
const TOP: StringName = &"wall_top"
const FACE: StringName = &"wall_face"
const RIM: StringName = &"wall_rim"
const KINDS: Array[StringName] = [FACE, TOP, RIM]  ## The draw order of a cell's pieces.
const FOAM: StringName = &"foam"
const PROP_FOOT: int = 40  ## A sorted prop's origin is this far above its canvas bottom (P689a).
const WATER: StringName = &"water"
const FALLBACK_TOP: StringName = &"grass"  ## The crest top of a terrain that has none.
const KIT_PATH: String = "res://assets/art/terrain/kit.tres"  ## When a caller passes no kit.
## Front mask (0 to 3) -> the face's mask name, "" for none (both neighbours are raised).
const FACE_OF: PackedStringArray = ["", "se", "sw", "s"]
## Back mask (0 to 7) -> the rim's mask name, "" for none. With neither edge neighbour open only the
## diagonal can leave a rim: the inner corner.
const RIM_OF: PackedStringArray = ["", "ne", "nw", "n", "inner_n", "ne", "nw", "n"]


## Whether cell (`col`, `row`) is raised in `raised` (a byte per cell, `cols` wide); off the map no.
static func is_raised(raised: PackedByteArray, cols: int, col: int, row: int) -> bool:
	if col < 0 or row < 0 or col >= cols:
		return false
	var at: int = row * cols + col
	return at < raised.size() and raised[at] != 0


## The front mask of a cell: which of its two front edge neighbours are not raised.
static func front_mask(raised: PackedByteArray, cols: int, col: int, row: int) -> int:
	return (
		int(not is_raised(raised, cols, col + 1, row))
		| (int(not is_raised(raised, cols, col, row + 1)) << 1)
	)


## The back mask of a cell: which back edge neighbours and the back diagonal are not raised.
static func back_mask(raised: PackedByteArray, cols: int, col: int, row: int) -> int:
	return (
		int(not is_raised(raised, cols, col, row - 1))
		| (int(not is_raised(raised, cols, col - 1, row)) << 1)
		| (int(not is_raised(raised, cols, col - 1, row - 1)) << 2)
	)


## The kit key of the face for front mask `mask`, `&""` for none.
static func face_key(mask: int) -> StringName:
	return TerrainKitDef.key(TERRAIN, FACE, StringName(FACE_OF[mask])) if mask != 0 else &""


## The kit key of the top of cell (`col`, `row`): `TerrainKit.variant`, the one hash and stone rule
## of the flat ground, over the kit's `rock/wall_top` variants (`&""` when it has none). No kit: the
## standard one.
static func top_key(
	col: int, row: int, kit: TerrainKitDef = null, terrain: StringName = TERRAIN
) -> StringName:
	var def: TerrainKitDef = kit if kit != null else load(KIT_PATH)
	var number: int = TerrainKit.variant(def, terrain, TOP, col, row)
	return TerrainKitDef.key(terrain, TOP, StringName(str(number))) if number >= 0 else &""


## The kit key of the rim for back mask `mask`, `&""` for none.
static func rim_key(mask: int, terrain: StringName = TERRAIN) -> StringName:
	var name: String = RIM_OF[mask]
	return TerrainKitDef.key(terrain, RIM, StringName(name)) if name != "" else &""


## The keys of the pieces of raised cell (`col`, `row`) in draw order (face, top, rim), a slot
## `&""` when that piece is not drawn: always three entries, so a layer indexes by kind. With a
## cell `hash` (0 or more, a ridge look's, P656c2b) the top is the kit's top variant `hash % count`,
## the face the face variant of the same number modulo the face's count (the top's lip over the face
## shares the face's seed), and the rim `(hash >> 8) % count` of its variants (`<mask>_<n>`).
static func pieces(
	raised: PackedByteArray,
	cols: int,
	col: int,
	row: int,
	kit: TerrainKitDef = null,
	terrain: StringName = TERRAIN,
	hash: int = -1
) -> Array[StringName]:
	var face: StringName = face_key(front_mask(raised, cols, col, row))
	var top: StringName = top_key(col, row, kit, terrain)
	var rim: StringName = rim_key(back_mask(raised, cols, col, row), terrain)
	if hash >= 0 and kit != null:
		var tops: PackedInt32Array = kit.variants_of(terrain, TOP)
		if not tops.is_empty():
			var number: int = tops[hash % tops.size()]
			top = TerrainKitDef.key(terrain, TOP, StringName(str(number)))
			face = _variant(kit, face, number)
		rim = _variant(kit, rim, hash >> 8)
	return [face, top, rim]


## `key` or its variant `<key>_<n>` for `n = number % count`, where the kit lists `<key>_1` to
## `<key>_<count - 1>` without a gap; `&""` stays `&""`.
static func _variant(kit: TerrainKitDef, key: StringName, number: int) -> StringName:
	if key == &"":
		return key
	var count: int = 1
	while kit.pieces.has(StringName("%s_%d" % [key, count])):
		count += 1
	var n: int = number % count
	return key if n == 0 else StringName("%s_%d" % [key, n])


## The terrain whose crest top and rims a cliff cell of `terrain` draws: its own when the kit has
## crest tops for it, else `FALLBACK_TOP`.
static func crest_terrain(kit: TerrainKitDef, terrain: StringName) -> StringName:
	return terrain if not kit.variants_of(terrain, TOP).is_empty() else FALLBACK_TOP


## The pieces of an interior high cell of `terrain` at (`col`, `row`), drawn lifted: its base
## piece and then its blend (`&""` for none). `edges` and `diagonals` are the neighbours' terrain
## ids as `TerrainKit.edge_key` takes them.
static func plateau_pieces(
	kit: TerrainKitDef,
	terrain: StringName,
	col: int,
	row: int,
	edges: Array[StringName],
	diagonals: Array[StringName]
) -> Array[StringName]:
	return [
		TerrainKit.base_key(kit, terrain, col, row),
		TerrainKit.edge_key(kit, terrain, edges, diagonals),
	]


## The foam piece of a water cell whose cliff neighbours are, as flags, `ne`, `nw` and the
## diagonal `n`: both edges `outer_n`, one `side_ne` or `side_nw`, only the diagonal `inner_n`.
## `&""` for none, and for a kit without the piece.
static func foam_key(kit: TerrainKitDef, ne: bool, nw: bool, diagonal: bool) -> StringName:
	var mask: String = ""
	if ne and nw:
		mask = "outer_n"
	elif ne:
		mask = "side_ne"
	elif nw:
		mask = "side_nw"
	elif diagonal:
		mask = "inner_n"
	if mask == "" or not kit.has_piece(WATER, FOAM, StringName(mask)):
		return &""
	return TerrainKitDef.key(WATER, FOAM, StringName(mask))


## The terrains that can stand on high ground: the kit's, less those only low ground takes.
static func plateau_terrains(kit: TerrainKitDef) -> Array[StringName]:
	var found: Array[StringName] = []
	for name: String in kit.terrains:
		if not MapRelief.LOW_ONLY.has(StringName(name)):
			found.append(StringName(name))
	return found


## Every key a relief map's band adds to `all_keys`: the crest tops and rims of each plateau
## terrain, its base and blend pieces (drawn lifted), and the ramp and corner ramp pieces of rock.
## Only the keys the kit has.
static func relief_keys(kit: TerrainKitDef) -> Array[StringName]:
	var keys: Array[StringName] = []
	for terrain: StringName in plateau_terrains(kit):
		for kind: StringName in [TOP, TerrainKit.BASE]:  # Variants: any count.
			for number: int in kit.variants_of(terrain, kind):
				keys.append(TerrainKitDef.key(terrain, kind, StringName(str(number))))
		for kind: StringName in [RIM, TerrainKit.BLEND]:
			for mask: String in kit.masks.get(kind, PackedStringArray()):
				if kit.has_piece(terrain, kind, StringName(mask)):
					keys.append(TerrainKitDef.key(terrain, kind, StringName(mask)))
	for kind: StringName in [RampKit.STRAIGHT, RampKit.CORNER]:  # The ramps (P686b), rock's.
		for mask: String in kit.masks.get(kind, PackedStringArray()):
			if kit.has_piece(RampKit.TERRAIN, kind, StringName(mask)):
				keys.append(TerrainKitDef.key(RampKit.TERRAIN, kind, StringName(mask)))
	return keys


## Whether `kit` has a crest top, every rim and a base piece for each plateau terrain, so a map
## can draw its relief from it (else the standard kit's relief is used).
static func has_relief(kit: TerrainKitDef) -> bool:
	for terrain: StringName in plateau_terrains(kit):
		if (
			kit.variants_of(terrain, TOP).is_empty()
			or kit.variants_of(terrain, TerrainKit.BASE).is_empty()
		):
			return false
		for mask: String in ["ne", "nw", "n", "inner_n"]:
			if not kit.has_piece(terrain, RIM, StringName(mask)):
				return false
	return not plateau_terrains(kit).is_empty()


## Where piece `key` of an image `size` has the cell's ground centre, texels: a rim is cut from the
## top of the wall canvas (ADR 0055 section 10), so its origin is the wall's; a sorted prop (a tree,
## a house) has x at its middle and y `PROP_FOOT` above its bottom; any other piece x at its middle
## and y 32 above its bottom.
@warning_ignore("integer_division")
static func origin(key: StringName, size: Vector2i) -> Vector2i:
	if String(key).contains("/%s/" % RIM):
		return TerrainKitDef.WALL_ORIGIN
	if String(key).contains("/%s/" % PropKit.TREE) or String(key).contains("/%s/" % PropKit.RUIN):
		return Vector2i(size.x / 2, size.y - PROP_FOOT)  # P689a: the trunk's foot, the house's centre.
	return Vector2i(size.x / 2, size.y - 32)


## Every key the choice can return, for the atlas to pack: 3 faces, the kit's wall tops, 4 rims.
static func all_keys(kit: TerrainKitDef = null) -> Array[StringName]:
	var def: TerrainKitDef = kit if kit != null else load(KIT_PATH)
	var keys: Array[StringName] = []
	for mask: String in FACE_OF:
		if mask != "":
			keys.append_array(
				_with_variants(def, TerrainKitDef.key(TERRAIN, FACE, StringName(mask)))
			)
	for variant: int in def.variants_of(TERRAIN, TOP):
		keys.append(TerrainKitDef.key(TERRAIN, TOP, StringName(str(variant))))
	for mask: String in ["ne", "nw", "n", "inner_n"]:
		keys.append_array(_with_variants(def, TerrainKitDef.key(TERRAIN, RIM, StringName(mask))))
	return keys


## `key` and the variants `<key>_1`, `<key>_2`, ... the kit lists after it (a ridge look, P656c2b).
static func _with_variants(kit: TerrainKitDef, key: StringName) -> Array[StringName]:
	var keys: Array[StringName] = [key]
	while kit.pieces.has(StringName("%s_%d" % [key, keys.size()])):
		keys.append(StringName("%s_%d" % [key, keys.size()]))
	return keys
