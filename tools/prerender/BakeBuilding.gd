class_name BakeBuilding
extends RefCounted
## A building's bake geometry (ADR 0053 sections 5 and 7, plan row P644b): the building's `ArtModel`
## stays the source of its silhouette and of its damage rules, so its primitives are built as they
## are (`BakeMesh.art_prim` for boxes, wedges, prisms and broken walls, a cylinder for a rod, two
## domes for a sphere), and the `_detail.tres` parts are the surface detail laid on them. The
## `dmg2` pose is the `ArtModel`'s own (`damage_prims(2)`): its hidden primitives are left out, a
## charred one is built in `CHAR`, and a detail part follows its `group`: left out when the stage
## hides, shifts or turns the group, built in `CHAR` when the stage chars it. The detail model's
## `kritisk_char` groups are charred at `dmg2` too.

## The detail model's material for a charred face (not in the key band).
const CHAR: StringName = &"char"
## The parts baked as an element alone, one PNG per frame over the body: the `anim` loop and the
## doors (`door`, `door_e`: ADR 0060 section 8, plan row P799b).
const ELEMENTS: Array[StringName] = [&"anim", ArtPrim.DOOR, ArtPrim.DOOR_E]
const ROD_SEGS: int = 6
const SPHERE_SEGS: int = 20  ## Around; half as many from pole to pole.


## The building's primitives of sheet part `part` and the detail parts that go with them, into
## `m`: `hull` the intact body, `head` or `turret` the part that turns on it (P646b; its own
## primitives and the detail parts of that part, baked per direction), `dmg2` its KRITISK pose,
## `head_dmg2` the head with its KRITISK char (row 114, every direction), `shadow` the body with
## the `anim` element at rest (`ArtModel.shadow_prims`), a part of `ELEMENTS` (`anim`, a door) the
## element alone in frame `frame`.
static func build(
	art: ArtModel, detail: DetailModel, part: StringName, m: BakeMesh, frame: int = 0
) -> void:
	var posed: bool = part == &"dmg2"
	var prims: Array[ArtPrim] = art.primitives(&"hull")
	var detail_part: StringName = &"hull"
	match part:
		&"head", &"turret":
			prims = art.primitives(part)
			detail_part = part
		&"dmg2":
			prims = art.damage_prims(2)
		ArtModel.HEAD_DMG2:  # the head with its charred groups (row 114), a head's detail on it
			prims = art.frame_prims(part, 0)
			detail_part = &"head"
		&"shadow":
			prims = art.shadow_prims()
		_ when part in ELEMENTS:
			prims = art.frame_prims(part, frame)
	var moves: Array[ArtMove] = []
	if part == ArtModel.HEAD_DMG2:
		moves = ArtDamage.head_moves(art)
	if posed:
		moves = art.pose_moves(&"dmg2", 0)
		for group: String in detail.kritisk_char:
			moves.append(ArtMove.parse("dmg2 0 %s char 100" % group))
	for prim: ArtPrim in prims:
		var charred: bool = prim.char_percent >= ArtModel.CHARRED_FROM
		charred = charred or (posed and detail.kritisk_char.has(String(prim.group)))
		emit(m, prim, CHAR if charred else prim.material)
	if part in ELEMENTS:
		return  # the element is the ArtModel's alone: a detail part does not follow its poses
	detail.build(
		detail_part,
		m,
		-1.0,
		func(piece: DetailPart) -> StringName: return pose_material(piece, moves)
	)


## What a detail part is built in at a stage with `moves`: its own material, `CHAR` when a move
## chars its group, &"" (left out) when a move hides, shifts or turns it.
static func pose_material(piece: DetailPart, moves: Array[ArtMove]) -> StringName:
	var found: StringName = piece.material
	if piece.group == &"":
		return found
	for move: ArtMove in moves:
		if move.group != piece.group:
			continue
		if move.kind == &"char" and move.char_percent >= ArtModel.CHARRED_FROM:
			found = CHAR
		elif move.kind in [&"hide", &"shift", &"turn"]:
			return &""
	return found


## One `ArtPrim` in `mat`.
static func emit(m: BakeMesh, prim: ArtPrim, mat: StringName) -> void:
	match prim.shape:
		# A rod's ends and a sphere's centre go where the pose's moves put them (`ArtPrim.place`),
		# as every other shape's points do in `BakeMesh.art_prim`.
		&"rod":
			var radius: float = maxf(prim.width, ArtPrim.MIN_ROD_PX) * 0.5 / BakeRig.px_per_unit()
			var a: Vector3 = prim.place(prim.rod_a)
			var b: Vector3 = prim.place(prim.rod_b)
			BakeShapes.cylinder(m, mat, a, b, radius, ROD_SEGS, 0.0, -1.0)
		&"sphere":
			var r: float = prim.size.x * 0.5
			var c: Vector3 = prim.place(Vector3(prim.centre.x, prim.centre.y, prim.z0 + r))
			sphere(m, mat, c, r)
		_:
			m.art_prim(mat, prim)


## A smooth sphere of radius `r` at `c` (grid frame), `SPHERE_SEGS` around.
static func sphere(m: BakeMesh, mat: StringName, c: Vector3, r: float) -> void:
	var rows: int = SPHERE_SEGS >> 1
	var flat: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	for i: int in rows:
		for j: int in SPHERE_SEGS:
			var n00: Vector3 = _on_sphere(i, j, rows)
			var n01: Vector3 = _on_sphere(i, j + 1, rows)
			var n10: Vector3 = _on_sphere(i + 1, j, rows)
			var n11: Vector3 = _on_sphere(i + 1, j + 1, rows)
			if i > 0:
				m.tri(mat, [c + n00 * r, c + n10 * r, c + n01 * r], [n00, n10, n01], flat)
			if i < rows - 1:
				m.tri(mat, [c + n01 * r, c + n10 * r, c + n11 * r], [n01, n10, n11], flat)


static func _on_sphere(i: int, j: int, rows: int) -> Vector3:
	var lat: float = PI * float(i) / rows
	var lon: float = TAU * float(j) / SPHERE_SEGS
	return Vector3(sin(lat) * cos(lon), sin(lat) * sin(lon), cos(lat))
