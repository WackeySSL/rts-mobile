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
## A crest's soft shadow, its own piece under the rim (row 254): `WallLayer` draws them in one group
## with nearest filtering, so the long shadow shows no seam at the joins.
const RIM_SHADE: StringName = &"wall_rim_shade"
const KINDS: Array[StringName] = [FACE, TOP, RIM]  ## The draw order of a cell's pieces.
const FOAM: StringName = &"foam"
## A ridge look's cast shadow on the ground at the rock's foot (P656c2b): `rock/shadow/<nw|nw_w>`.
const SHADOW: StringName = &"shadow"
const PROP_FOOT: int = 40  ## A sorted prop's origin is this far above its canvas bottom (P689a).
const WATER: StringName = &"water"
const FALLBACK_TOP: StringName = &"grass"  ## The crest top of a terrain that has none.
const RIDGE_CREST: int = 2  ## A ridge look's highest level (P656c2b): two steps in from the edge.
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
## `&""` when that piece is not drawn: always three entries, so a layer indexes by kind.
static func pieces(
	raised: PackedByteArray,
	cols: int,
	col: int,
	row: int,
	kit: TerrainKitDef = null,
	terrain: StringName = TERRAIN
) -> Array[StringName]:
	return [
		face_key(front_mask(raised, cols, col, row)),
		top_key(col, row, kit, terrain),
		rim_key(back_mask(raised, cols, col, row), terrain),
	]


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


## A ridge look's level of every cell (P656c2b, the ridge route): -1 not raised, else the cell's
## distance to the rock's edge capped at `RIDGE_CREST` (0: a raised cell with a cell that is not
## raised among its 8 neighbours, the low edge with a scree foot; 1 one step in; 2 the crest). Off
## the map counts as raised, so a ridge runs on to the map's edge. A cell in from the edge is the
## crest where no edge neighbour lies farther in (`_ridge_level`). Each cell takes the level of the
## canonical one of it and its mirror partner, so both halves are images of each other.
static func ridge_levels(
	raised: PackedByteArray, cols: int, rows: int, symmetry: int
) -> PackedByteArray:
	var near: PackedByteArray = PackedByteArray()
	near.resize(raised.size())
	near.fill(255)
	for step: int in RIDGE_CREST:
		for cell: int in raised.size():
			if raised[cell] == 0 or near[cell] != 255:
				continue
			var col: int = cell % cols
			var row: int = cell / cols
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var c: int = col + dx
					var r: int = row + dy
					if c < 0 or r < 0 or c >= cols or r >= rows:
						continue
					var other: int = r * cols + c
					var lower: bool = raised[other] == 0 if step == 0 else near[other] == step - 1
					if lower and near[cell] == 255:
						near[cell] = step
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(raised.size())
	for cell: int in raised.size():
		var canonical: int = mini(cell, MapSym.partner(cell, cols, rows, symmetry))
		if raised[canonical] == 0:
			levels[cell] = 255
		else:
			levels[cell] = _ridge_level(near, cols, rows, canonical)
	return levels


## The level of raised cell `cell` from its distance `near` to the rock's edge (255: two or more): 0
## on the edge; else the crest when no edge neighbour lies farther in (the ridge's middle line, so a
## band four cells wide peaks along its two middle rows), and 1 below a crest farther in.
static func _ridge_level(near: PackedByteArray, cols: int, rows: int, cell: int) -> int:
	var own: int = near[cell]
	if own == 0:
		return 0
	for step: Vector2i in TerrainKit.EDGE_STEPS:
		var c: int = cell % cols + step.x
		var r: int = cell / cols + step.y
		if c >= 0 and r >= 0 and c < cols and r < rows and near[r * cols + c] > own:
			return 1
	return RIDGE_CREST


## The pieces of raised cell (`col`, `row`) of a ridge look, in draw order (top, fills, face,
## rim), from `levels` (`ridge_levels`, 255 for a cell not raised) and the cell's mirror-safe
## `hash`. The top is `l<level>_<n>` below the crest; on it `h<side>_0` where the crest is two cells
## wide (`_spine_side`: half of one spine on the edge they share), else `c<mask>_0`, the mask the
## crest neighbours on the four edges (ne 1, se 2, sw 4, nw 8), so the spine runs on from cell to
## cell. Every top's e and w corners are rounded off (round 3, Michael 2026-11-30): a corner that
## is not an outer one gets its fill back (`f<level>_<e|w>`, `r` with the back rim's end). A face is
## drawn on a front edge whose neighbour is lower (`<drop>_<se|sw|s>`, an outer e or w corner
## rounded: `_e`, `_w`, `_ew`) after the top, so its rounded s corner covers the top's; a rim on a
## back edge or diagonal whose neighbour is lower (`l<level>_<mask>`). `n` is the hash's pick of
## the kit's variants, and the face takes the same number modulo its own count.
static func ridge_pieces(
	levels: PackedByteArray, cols: int, col: int, row: int, kit: TerrainKitDef, hash: int
) -> Array[StringName]:
	var own: int = levels[row * cols + col]
	var front: int = 0
	var back: int = 0
	front |= 1 if _lower(levels, cols, col + 1, row, own) else 0
	front |= 2 if _lower(levels, cols, col, row + 1, own) else 0
	back |= 1 if _lower(levels, cols, col, row - 1, own) else 0
	back |= 2 if _lower(levels, cols, col - 1, row, own) else 0
	back |= 4 if _lower(levels, cols, col - 1, row - 1, own) else 0
	var top_base: String = "l%d" % own
	if own == RIDGE_CREST:
		top_base = _crest_top(levels, cols, col, row)
	var count: int = 0
	while kit.pieces.has(TerrainKitDef.key(TERRAIN, TOP, StringName("%s_%d" % [top_base, count]))):
		count += 1
	var number: int = hash % maxi(count, 1)
	var top: StringName = TerrainKitDef.key(TERRAIN, TOP, StringName("%s_%d" % [top_base, number]))
	var outer_e: bool = (front & 1) != 0 and (back & 1) != 0
	var outer_w: bool = (front & 2) != 0 and (back & 2) != 0
	var fill_e: StringName = &""
	var fill_w: StringName = &""
	if not outer_e:
		fill_e = _fill(own, "e", (back & 1) != 0)
	if not outer_w:
		fill_w = _fill(own, "w", (back & 2) != 0)
	var face: StringName = &""
	if front != 0:
		# A crest straight above the edge (a band four wide) drops two levels: its own faces.
		var drop: String = "l%d" % own
		if own == RIDGE_CREST and _front_floor(levels, cols, col, row) == 0:
			drop = "l2o"
		var corners: String = ""
		corners += "e" if outer_e and front != 2 else ""
		corners += "w" if outer_w and front != 1 else ""
		var mask: String = FACE_OF[front] + ("_" + corners if corners != "" else "")
		face = _variant(
			kit,
			StringName("%s/%s/%s_%s" % [TERRAIN, FACE, drop, mask]),
			number if corners == "" else 0
		)
	var rim: StringName = &""
	if RIM_OF[back] != "":
		rim = _variant(
			kit, StringName("%s/%s/l%d_%s" % [TERRAIN, RIM, own, RIM_OF[back]]), hash >> 8
		)
	return [top, fill_e, fill_w, face, rim]


static func _fill(own: int, corner: String, rim: bool) -> StringName:
	return TerrainKitDef.key(
		TERRAIN, TOP, StringName("f%d_%s%s" % [own, corner, "r" if rim else ""])
	)


## The base of a crest cell's top key: `h<side>` where the crest is two cells wide across its run
## (`_spine_side`), else `c<mask>` (the spine along the crest's longer run through the cell, x: se
## and nw, y: ne and sw, never across it; a tie keeps both axes, mirror-safe under the transpose).
static func _crest_top(levels: PackedByteArray, cols: int, col: int, row: int) -> String:
	var side: int = _spine_side(levels, cols, col, row)
	if side >= 0:
		return "h%d" % side
	var axis: int = _crest_axis(levels, cols, col, row)
	var crest: int = 0
	var steps: Array[Vector2i] = TerrainKit.EDGE_STEPS
	for edge: int in 4:
		var along_x: bool = steps[edge].x != 0
		if (along_x and axis == 1) or (not along_x and axis == 0):
			continue
		var at: Vector2i = Vector2i(col, row) + steps[edge]
		if _level_at(levels, cols, at.x, at.y) == RIDGE_CREST:
			crest |= 1 << edge
	return "c%d" % crest


## The crest's longer run through crest cell (`col`, `row`): 0 along x, 1 along y, -1 a tie.
static func _crest_axis(levels: PackedByteArray, cols: int, col: int, row: int) -> int:
	var run_x: int = _crest_run(levels, cols, col, row, Vector2i(1, 0))
	var run_y: int = _crest_run(levels, cols, col, row, Vector2i(0, 1))
	if run_x == run_y:
		return -1
	return 0 if run_x > run_y else 1


## The edge (ne 0, se 1, sw 2, nw 3) on which crest cell (`col`, `row`) and its partner share one
## spine (round 3): the crest is exactly two cells wide across the run there, and both cells run
## the same way, so both draw their half of it. -1 for any other crest cell.
static func _spine_side(levels: PackedByteArray, cols: int, col: int, row: int) -> int:
	var axis: int = _crest_axis(levels, cols, col, row)
	if axis < 0:
		return -1
	var across: Vector2i = Vector2i(0, 1) if axis == 0 else Vector2i(1, 0)
	var here: Vector2i = Vector2i(col, row)
	var crest: Array[bool] = []
	for k: int in [-1, 1, -2, 2]:
		var at: Vector2i = here + across * k
		crest.append(_level_at(levels, cols, at.x, at.y) == RIDGE_CREST)
	var side: int = -1
	if crest[0] and not crest[1] and not crest[2]:
		side = 0 if axis == 0 else 3  # The partner is the ne (or nw) neighbour.
	elif crest[1] and not crest[0] and not crest[3]:
		side = 2 if axis == 0 else 1  # The sw (or se) neighbour.
	if side < 0:
		return -1
	var partner: Vector2i = here + TerrainKit.EDGE_STEPS[side]
	return side if _crest_axis(levels, cols, partner.x, partner.y) == axis else -1


## How many crest cells run through cell (`col`, `row`) along `axis` (both ways, the cell counted).
static func _crest_run(
	levels: PackedByteArray, cols: int, col: int, row: int, axis: Vector2i
) -> int:
	var run: int = 1
	for sign: int in [-1, 1]:
		var at: Vector2i = Vector2i(col, row) + axis * sign
		while _level_at(levels, cols, at.x, at.y) == RIDGE_CREST:
			run += 1
			at += axis * sign
	return run


## The lowest raised level among the two front neighbours of a cell, -1 when one is not raised.
static func _front_floor(levels: PackedByteArray, cols: int, col: int, row: int) -> int:
	return mini(_level_at(levels, cols, col + 1, row), _level_at(levels, cols, col, row + 1))


static func _level_at(levels: PackedByteArray, cols: int, col: int, row: int) -> int:
	if col < 0 or row < 0 or col >= cols or row * cols + col >= levels.size():
		return RIDGE_CREST + 1  # Off the map: as high as the ridge, so it runs on.
	var level: int = levels[row * cols + col]
	return -1 if level == 255 else level


static func _lower(levels: PackedByteArray, cols: int, col: int, row: int, own: int) -> bool:
	return _level_at(levels, cols, col, row) < own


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
		TerrainKit.edge_key(kit, terrain, edges, diagonals, Vector2i(col, row)),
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
		for kind: StringName in [RIM, RIM_SHADE, TerrainKit.BLEND]:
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
			if not kit.has_piece(terrain, RIM_SHADE, StringName(mask)):  # Row 254.
				return false
	return not plateau_terrains(kit).is_empty()


## Where piece `key` of an image `size` has the cell's ground centre, texels: a rim is cut from the
## top of the wall canvas (ADR 0055 section 10), so its origin is the wall's; a sorted prop (a tree,
## a house) has x at its middle and y `PROP_FOOT` above its bottom; any other piece x at its middle
## and y 32 above its bottom.
@warning_ignore("integer_division")
static func origin(key: StringName, size: Vector2i) -> Vector2i:
	if String(key).get_slice("/", 1) in [String(RIM), String(RIM_SHADE)]:
		# A crest rim is cut from the top of a taller canvas (48 rows and its head, P688d round 2):
		# the origin is as many rows down as it has over the 48. The rock rim is the whole canvas.
		var head: int = 0
		if size.y < TerrainKitDef.WALL_CANVAS.y:
			head = maxi(size.y - TerrainKitDef.CREST_ROWS, 0)
		return TerrainKitDef.WALL_ORIGIN + Vector2i(0, head)
	if String(key).contains("/%s/" % PropKit.TREE) or String(key).contains("/%s/" % PropKit.RUIN):
		return Vector2i(size.x / 2, size.y - PROP_FOOT)  # P689a: the trunk's foot, the house's centre.
	return Vector2i(size.x / 2, size.y - 32)


## Every key the choice can return, for the atlas to pack: 3 faces, the kit's wall tops, 4 rims.
static func all_keys(kit: TerrainKitDef = null) -> Array[StringName]:
	var def: TerrainKitDef = kit if kit != null else load(KIT_PATH)
	var keys: Array[StringName] = []
	if def.raised_walls:  # A ridge look: every rock face, top and rim piece it lists.
		for key: StringName in def.pieces:
			for kind: StringName in KINDS:
				if String(key).begins_with("%s/%s/" % [TERRAIN, kind]):
					keys.append(key)
		return keys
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
