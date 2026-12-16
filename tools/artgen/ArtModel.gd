class_name ArtModel
extends Resource
## One art id as simple 3D primitives (ADR 0023 section 5): the source of its SVG frames.
## `assets/art/models/<faction>/<type_id>.tres`; `bash scripts/gen-art.sh` turns it into
## `assets/art/iso/<faction>/<category>/<type_id>_<part>_d<NN>.svg`. Edit the model, never a frame.

const CATEGORIES: Array[StringName] = [&"veh", &"inf", &"bld", &"fx", &"proj"]
## The directions of the hull by category: a vehicle has 16, a squad 8, a building none (one view),
## a projectile 16 headings.
const HULL_DIRECTIONS: Dictionary[StringName, int] = {
	&"veh": 16, &"inf": 8, &"bld": 1, &"fx": 1, &"proj": 16
}
## A projectile's body in flight (plan row P881, `docs/plans/2026-12-01-projectile-look.md`): a
## hull only, centred on the shot's point (its origin), faces +x like a unit, 16 headings, lit by
## `ArtPalette.lit` with no outline (`ArtRender.render`'s `lit`). It has no cast shadow, no item
## card and no team colour, and it is not in `IsoIndex` (the effects page carries it, P882). Its
## file is `assets/art/models/<faction>/proj_<name>.tres` (`ArtGen.proj_paths`).
const PROJ: StringName = &"proj"
const PROJ_PREFIX: String = "proj_"
## The shapes the baked light draws (`ArtRender.render`, `lit`); `sphere`, `rod` and `broken`
## keep the units' three tones.
const PROJ_SHAPES: Array[StringName] = [&"box", &"wedge", &"prism"]
const TURNING_DIRECTIONS: int = 16  ## A turret and a head turn in 16 steps.
## The cast shadow is a frame set of its own (P99b): one frame per hull frame, never authored.
const SHADOW: StringName = &"shadow"
## The pose parts (ADR 0027 section 4): several frames per direction, each a model pose. `walk` and
## `idle` pose the hull of a squad; `anim` poses the primitives of part `anim`, the moving element
## of a building. They follow the hull's directions (a building's `anim` has none). `door` and
## `door_e` pose the primitives of their own part, a building's gate in its opening frames (ADR 0060
## section 8): frame 0 is the first opening step, and the hull draws the shut door.
## `brace` (P864, ADR 0063 section 9) poses the hull of an HQ vehicle in ONE direction, its deploy
## heading (`brace heading <d>`, a hull direction): the frames of its fold-out, `frames` of them.
const POSE_PARTS: Array[StringName] = [&"walk", &"idle", &"brace", &"anim", &"door", &"door_e"]
const BRACE: StringName = &"brace"
const POSE_SOURCE: Dictionary[StringName, StringName] = {
	&"walk": &"hull",
	&"idle": &"hull",
	&"brace": &"hull",
	&"anim": ArtPrim.ANIM,
	&"door": ArtPrim.DOOR,
	&"door_e": ArtPrim.DOOR_E,
}
## The pose parts that are drawn in their rest order: the figures of a squad.
const REST_ORDER: Array[StringName] = [&"walk", &"idle"]
## The damage poses of a building (ADR 0028 section 3): the body at damage stage 1 and 2, each a
## list of moves (`shift`, `turn`, `hide`, `char`) of the hull's groups, frame 0. Each has one frame
## and no direction, and is a part of its own (`<id>_dmg2.svg`), a patch over the top of the body.
## The list is a stage-to-part table (index stage - 1). `dmg1` names stage 1, SKADET, which has no
## picture of its own (ADR 0034): a model with a `dmg1` pose is refused, no `dmg1` frame is written.
const DAMAGE_PARTS: Array[StringName] = [&"dmg1", &"dmg2"]
## A building's head at KRITISK (row 114): all 16 head frames with the `char` moves of the `dmg2`
## pose on the head's groups. Not a patch (no cut, no scale): the head's canvas and anchor, so the
## view swaps the head's base. A part of the sheet only when `ArtDamage.head_moves` is not empty.
const HEAD_DMG2: StringName = &"head_dmg2"
## A `char` of this percent or more builds the face in the charred material: the SVG and the bake
## (`BakeBuilding`) char the same faces.
const CHARRED_FROM: float = 75.0
## A hull group no damage move may touch, as the `anim` groups are not: it holds what moves.
const SEATED_GROUP: StringName = &"mount"
const MIN_FRAMES: int = 2
const MAX_FRAMES: int = 16
## What an emitter is (a smoke, steam, flame, exhaust or launch point; `damage`, where a scar sits
## and damage smoke starts; `hang`, a vehicle's bracket, on the camera side; `burn2`, where a
## KRITISK fire burns, on the broken part, P754; `dock`, the ground point a docked tanker stands
## at, ADR 0060 section 10) and what a vehicle leaves on the ground.
const EMITTER_KINDS: Array[StringName] = [
	&"smoke",
	&"steam",
	&"flame",
	&"exhaust",
	&"launch",
	&"damage",
	&"hang",
	&"dmg_gas",
	&"dmg_spark",
	&"burn2",
	&"dock",
]
## The typed damage points of a building (ADR 0029 section 5): fire and smoke, a gas jet, sparks.
const DAMAGE_POINTS: Array[StringName] = [&"damage", &"dmg_gas", &"dmg_spark"]
## The emitters that may name a group (`group=<name>`), the ambient ones a stage can break.
const AMBIENT: Array[StringName] = [&"smoke", &"steam", &"flame"]
## The burn points (P754, Michael 2026-11-29: fire comes from the broken parts, at KRITISK only): on
## a building `burn2 x y z group=<g>`, where `g` holds stage 2's damage geometry; on a vehicle
## `burn2 x y z`, on the hull's damaged part. 1 to `MAX_BURN` of them; without any, a building
## burns at `ArtDamage.burn_defaults` and the game falls back to the `damage` points.
const BURN: StringName = &"burn2"
const MAX_BURN: int = 4
const MARKS: Array[StringName] = [&"tracks", &"wheels"]

@export var art_id: StringName = &""  ## The unit or building type id; the file name too.
@export var faction: StringName = &""  ## `fossil` or `renew`; never shown in the game.
@export var category: StringName = &"veh"
@export var footprint: int = 0  ## n of an n x n building; 0 for a unit.
## The silhouette in one line (svg-art-style: describe it in words before you model it).
@export var silhouette: String = ""
## The pivot of the turret or head part, in the hull's frame: the part's own origin sits there.
@export var mount: Vector3 = Vector3.ZERO
## One primitive per entry, see `ArtPrim`.
@export var prims: PackedStringArray = PackedStringArray()
## The detail level of the model, 0 to 3 (ADR 0050 section 1; `ArtDetail` lists what each draws).
## 0 is the flat three-tone look and every existing model's. A primitive's `detail=` overrides it.
@export var detail: int = 0
## The face decals, one line each (see `ArtDecal`); `ArtDetail` draws them from level 2 (P631).
@export var decals: PackedStringArray = PackedStringArray()
## The poses, one line each: `<part> <frames>` says that a pose part has that many frames per
## direction (2 to 16), `<part> <frame> <group> shift|turn ...` is a move of a group in one frame
## (see `ArtMove`). Frames without a move for a group show it at rest. No pose, no poses.
@export var poses: PackedStringArray = PackedStringArray()
## A squad's ground travel per walk cycle, in milli-tiles (ADR 0027 section 5); 0 without `walk`.
@export var stride_milli: int = 0
## The time of one frame of the `anim` part, ms; 0 without `anim`.
@export var anim_ms: int = 0
## Where things come out, one per entry: `<kind> <x> <y> <z>` in tiles of the model's frame, a kind
## of `EMITTER_KINDS`. The sheet turns each point with every hull frame.
@export var emitters: PackedStringArray = PackedStringArray()
## What a vehicle's running gear leaves on the ground: `tracks`, `wheels` or empty.
@export var marks: StringName = &""
## A vehicle's damage scar scale, 1000 for the battle tank's hull top (ADR 0028 section 4); 0 none.
@export var scar_milli: int = 0
## What the `anim` element does at KRITISK (ADR 0029 section 3): `run` where its carrier still
## stands in `dmg2`, `hide` where it fell; empty for a model without `anim` or damage.
@export var anim_kritisk: StringName = &""
## An aircraft's lift (ADR 0036 section 15, P245): how far above its ground point the hull is drawn,
## world px at zoom 1. `fly_px` for high air (a vehicle's, 16 directions); `low_fly_px` for a
## low-flying squad (an `inf` model's, 8 directions), never both. Both 0 for a model that does not
## fly.
@export var fly_px: int = 0
@export var low_fly_px: int = 0
## Art that only a mission's scenario loads (P728's captives, ADR 0056 section 18): its sheet says
## so (`IsoSheetDef.mission_only`) and `IsoAtlas` leaves it off a page unless the build names it.
@export var mission_only: bool = false


## Whether this is an aircraft's model: it has a lift (mirrors `IsoSheetDef.flies`).
func flies() -> bool:
	return fly_px > 0 or low_fly_px > 0


## The parts the model has, in file order: hull, turret, head.
func parts() -> Array[StringName]:
	var found: Array[StringName] = []
	for part: StringName in ArtPrim.PARTS:
		if not primitives(part).is_empty():
			found.append(part)
	return found


## The parts that have frames: the model's own, its rotor (one frame from above, row 209), its pose
## parts and the cast shadow, last.
func frame_parts() -> Array[StringName]:
	var found: Array[StringName] = parts()
	if not ArtRotor.hubs(self).is_empty():
		found.append(ArtPrim.ROTOR)
	found.append_array(pose_parts())
	found.append_array(damage_parts())
	if not ArtDamage.head_moves(self).is_empty():
		found.append(HEAD_DMG2)
	if category != PROJ:
		found.append(SHADOW)
	return found


## The damage poses that change the picture: those with a move, or with a primitive that appears at
## that stage or before, in the order of `DAMAGE_PARTS`.
func damage_parts() -> Array[StringName]:
	var found: Array[StringName] = []
	# Stage 1 (SKADET) has no picture (ADR 0034), so index 0 is skipped.
	for i: int in range(1, DAMAGE_PARTS.size()):
		var changes: bool = not pose_moves(DAMAGE_PARTS[i], 0).is_empty()
		for prim: ArtPrim in _hull_prims():
			changes = changes or (prim.damage > 0 and prim.damage <= i + 1)
		if changes:
			found.append(DAMAGE_PARTS[i])
	return found


## The pose parts the model has, in the order of `POSE_PARTS`.
func pose_parts() -> Array[StringName]:
	var found: Array[StringName] = []
	for part: StringName in POSE_PARTS:
		if pose_frames(part) > 0:
			found.append(part)
	return found


## The frames per direction a pose part says it has, 0 when it has none.
func pose_frames(part: StringName) -> int:
	for line: String in poses:
		var words: PackedStringArray = line.split(" ", false)
		if words.size() == 2 and StringName(words[0]) == part and words[1].is_valid_int():
			return words[1].to_int()
	return 0


## The frames per direction of a part of `frame_parts`: 1 unless it is a pose part.
func frames(part: StringName) -> int:
	return ArtRotor.FRAMES if part == ArtPrim.ROTOR else maxi(pose_frames(part), 1)


## The valid moves of a pose part in `frame`, in the order of their lines.
func pose_moves(part: StringName, frame: int) -> Array[ArtMove]:
	var found: Array[ArtMove] = []
	for line: String in poses:
		var move: ArtMove = ArtMove.parse(line)
		if move != null and move.part == part and move.frame == frame:
			found.append(move)
	return found


## The primitives that draw `frame` of `part`: the part's own, the pose parts' with their moves of
## that frame (a door's hidden rows left out), the cast shadow's all of them at rest.
func frame_prims(part: StringName, frame: int) -> Array[ArtPrim]:
	if part == SHADOW:
		return shadow_prims()
	if part == HEAD_DMG2:
		var charred: Array[ArtPrim] = []
		for prim: ArtPrim in primitives(&"head"):
			charred.append(prim.moved(ArtDamage.head_moves(self)))
		return charred
	if part not in POSE_PARTS:
		return primitives(part)
	var found: Array[ArtPrim] = []
	var by: Array[ArtMove] = pose_moves(part, frame)
	for prim: ArtPrim in primitives(POSE_SOURCE[part]):
		var posed: ArtPrim = prim.moved(by)
		if not posed.hidden:
			found.append(posed)
	return found


## The primitives of a squad's pose part at rest, in the order of `frame_prims`: the draw order and
## the tops of its frames follow them (`ArtRender.render`), so a leg that swings or lifts is never
## drawn over its own body. Empty for every other part, and for `anim`, whose element turns round.
func frame_rest(part: StringName) -> Array[ArtPrim]:
	var found: Array[ArtPrim] = []
	if part in REST_ORDER:
		found = primitives(POSE_SOURCE[part])
	return found


## The valid emitters in file order: [kind, point in tiles, group]. An ambient one (`smoke`,
## `steam`, `flame`) may end in `group=<name>`: the group a stage can move or hide (`ArtDamage`).
func emitter_list() -> Array[Array]:
	var found: Array[Array] = []
	for line: String in emitters:
		var words: PackedStringArray = line.split(" ", false)
		var grouped: bool = words.size() == 5 and words[4].begins_with("group=")
		var ok: bool = (words.size() == 4 or grouped) and StringName(words[0]) in EMITTER_KINDS
		for i: int in range(1, 4 if words.size() > 3 else words.size()):
			ok = ok and words[i].is_valid_float()
		ok = ok and (not grouped or StringName(words[0]) in AMBIENT or StringName(words[0]) == BURN)
		var group: String = words[4].trim_prefix("group=") if grouped else ""
		ok = ok and (not grouped or group.is_valid_identifier())
		if ok:
			found.append(
				[
					StringName(words[0]),
					Vector3(words[1].to_float(), words[2].to_float(), words[3].to_float()),
					StringName(group)
				]
			)
	return found


## The valid primitives of `part` that are drawn intact, in the model's order: those tagged
## `damage=K` are left out, they appear in `damage_prims` only.
func primitives(part: StringName) -> Array[ArtPrim]:
	var found: Array[ArtPrim] = []
	for prim: ArtPrim in _parsed():
		if prim.part == part and prim.damage == 0:
			found.append(prim)
	return found


## The hull primitives at damage `stage` (1 or 2): every hull primitive that is drawn from that
## stage on or before it, placed by the stage's moves, without the hidden ones.
func damage_prims(stage: int) -> Array[ArtPrim]:
	var found: Array[ArtPrim] = []
	var by: Array[ArtMove] = pose_moves(DAMAGE_PARTS[stage - 1], 0)
	for prim: ArtPrim in _hull_prims():
		if prim.damage <= stage:
			var posed: ArtPrim = _posed(prim, by)
			if not posed.hidden:
				found.append(posed)
	return found


## The pairs of untouched primitives (a posed copy each) that the stage draws in the other order
## than the intact body does (ADR 0028 section 3). The stage is drawn in its own greedy order,
## `ArtRender._order`, so taking away or moving one primitive can swap two others that overlap on
## the screen; the cut must then cover where those two overlap.
func damage_swaps(stage: int) -> Array[Array]:
	var posed: Array[ArtPrim] = damage_prims(stage)
	var intact: Array[ArtPrim] = primitives(&"hull")
	var rank: Dictionary[int, int] = {}
	var seen: Array[int] = ArtRender.draw_order(intact, 0.0)
	for at: int in seen.size():
		rank[intact[seen[at]].key()] = at
	var order: Array[int] = ArtRender.draw_order(posed, 0.0)
	var found: Array[Array] = []
	for i: int in order.size():
		for j: int in range(i + 1, order.size()):
			var first: ArtPrim = posed[order[i]]
			var second: ArtPrim = posed[order[j]]
			var untouched: bool = first.damage == 0 and second.damage == 0
			untouched = untouched and first.moves.is_empty() and second.moves.is_empty()
			if untouched and rank[first.key()] > rank[second.key()]:
				found.append([first, second])
	return found


## The hull primitives that the stage changes, as [intact, posed] pairs: a moved, turned, hidden or
## charred one (the intact one and the posed one, which is null when hidden), an added one (a null
## intact one). A `damage=K` primitive that a move hides is still listed as added, with its posed
## copy, whose outline is then drawn by nothing: the cut stays conservative there. The cut line is
## the lowest of their outlines.
func damage_changes(stage: int) -> Array[Array]:
	var found: Array[Array] = []
	var by: Array[ArtMove] = pose_moves(DAMAGE_PARTS[stage - 1], 0)
	for prim: ArtPrim in _hull_prims():
		if prim.damage > stage:
			continue
		var posed: ArtPrim = _posed(prim, by)
		if prim.damage > 0:
			found.append([null, posed])
		elif posed != prim:
			found.append([prim, null if posed.hidden else posed])
	return found


## The primitive as a stage's moves place it: `blow` turns the panes it takes (the first of the
## group's `glass` primitives in `blow_order`) into `hole`, and nothing else about them. A primitive
## that only `blow` moves touches and the blow does not take comes back as itself, unchanged.
func _posed(prim: ArtPrim, by: Array[ArtMove]) -> ArtPrim:
	var posed: ArtPrim = prim.moved(by)
	if posed == prim:
		return prim
	var only_blow: bool = true
	var taken: bool = false
	var order: Array[int] = []
	if prim.material == &"glass":
		order = ArtDamage.blow_order(self, prim.group)
	for move: ArtMove in posed.moves:
		only_blow = only_blow and move.kind == &"blow"
		if move.kind == &"blow" and order.has(prim.key()):
			taken = (
				taken or order.find(prim.key()) < roundi(order.size() * move.blow_percent / 100.0)
			)
	if taken:
		posed.material = &"hole"
	return posed if taken or not only_blow else prim


## Every valid hull primitive, also those that appear at a damage stage, in the model's order.
func _hull_prims() -> Array[ArtPrim]:
	var found: Array[ArtPrim] = []
	for prim: ArtPrim in _parsed():
		if prim.part == &"hull":
			found.append(prim)
	return found


## Every valid primitive in the model's order, each with the index of its line.
func _parsed() -> Array[ArtPrim]:
	var found: Array[ArtPrim] = []
	var seed: int = ArtDamage.seed_of(art_id)
	for i: int in prims.size():
		for prim: ArtPrim in ArtPrim.parse_all(prims[i]):
			prim.index = i
			prim.seed = seed
			found.append(prim)
	return found


## Every primitive in the hull's frame, a turret's or head's moved to its mount (straight ahead)
## and the `anim` element at rest: what casts the shadow. A door casts none: it lies in its wall,
## and the hull draws the shut door.
func shadow_prims() -> Array[ArtPrim]:
	var found: Array[ArtPrim] = []
	for part: StringName in ArtPrim.ALL_PARTS:
		if part in ArtPrim.DOORS:
			continue
		for prim: ArtPrim in primitives(part):
			if part in [&"turret", &"head"]:
				prim.centre += Vector2(mount.x, mount.y)
				prim.z0 += mount.z
			found.append(prim)
	return found


## The height of the muzzle above the ground, in tiles: the centre height of the primitive of the
## firing part (the turret or head; a squad's or a gun-less vehicle's hull) that reaches farthest
## along +x. 0 for a building without a head.
func muzzle_z() -> float:
	var part: StringName = &"hull"
	for turning: StringName in [&"turret", &"head"]:
		if not primitives(turning).is_empty():
			part = turning
	var forward: ArtPrim = null
	for prim: ArtPrim in primitives(part):
		if forward == null or prim.aabb().end.x > forward.aabb().end.x:
			forward = prim
	if forward == null or (part == &"hull" and category == &"bld"):
		return 0.0
	return forward.aabb().get_center().z + (0.0 if part == &"hull" else mount.z)


## The direction of the default view (Spec 04): `d06` for the Derrick League, `d10` for the Lumen
## Accord.
func default_dir() -> int:
	return 6 if faction == &"fossil" else 10


## The direction indices of a part's frames (0 to 15 as `d00` to `d15`); `[-1]` is the one view of a
## building body. A squad has the even ones. The shadow and the pose parts have the hull's.
func directions(part: StringName) -> Array[int]:
	if part == ArtPrim.ROTOR:  # Seen from straight above: one frame for every heading.
		return [-1]
	if part == BRACE:  # One heading: the deploy heading's direction.
		return [ArtMove.brace_heading(poses)] if pose_frames(BRACE) > 0 else []
	var count: int = (
		HULL_DIRECTIONS.get(category, 1)
		if part in [&"hull", SHADOW] or part in POSE_PARTS
		else (1 if part in DAMAGE_PARTS else TURNING_DIRECTIONS)
	)
	var found: Array[int] = []
	for i: int in count:
		found.append(i * roundi(16.0 / count) if count > 1 else -1)
	return found


## What is wrong with the model, one text per problem; empty when it is fine to generate.
func problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if art_id == &"" or not ArtPalette.KEYS.has(faction) or category not in CATEGORIES:
		found.append("%s: art_id, faction or category is not valid" % art_id)
	found.append_array(_proj_problems())
	if (footprint > 0) != (category == &"bld") or footprint > 3:
		found.append("%s: only a building has a footprint, 1 to 3" % art_id)
	for line: String in prims:
		var parsed: Array[ArtPrim] = ArtPrim.parse_all(line)
		var prim: ArtPrim = parsed[0] if not parsed.is_empty() else null
		var known: bool = not parsed.is_empty()
		for each: ArtPrim in parsed:
			known = known and ArtPalette.has_material(faction, each.material)
		if not known:
			found.append("%s: not a primitive or an unknown material: %s" % [art_id, line])
		elif prim.damage > 0 and (prim.part != &"hull" or category != &"bld"):
			found.append(
				"%s: damage= is for the hull primitives of a building: %s" % [art_id, line]
			)
		elif prim.group != &"" and prim.part == &"turret":
			found.append(
				(
					"%s: group= is for hull, head and anim primitives, which poses move: %s"
					% [art_id, line]
				)
			)
	if detail < 0 or detail > ArtPrim.MAX_DETAIL:
		found.append("%s: detail is 0 to %d, not %d" % [art_id, ArtPrim.MAX_DETAIL, detail])
	found.append_array(_decal_problems())
	if primitives(&"hull").is_empty():
		found.append("%s: no hull primitive" % art_id)
	if mount == Vector3.ZERO and parts().size() > 1:
		found.append("%s: a turret or head part needs a mount" % art_id)
	found.append_array(_pose_problems())
	if not ArtDamage.head_moves(self).is_empty() and damage_changes(2).is_empty():
		found.append("%s: a head char needs a hull change in dmg2, a patch to swap under" % art_id)
	if found.is_empty() and not damage_parts().is_empty():
		found.append_array(ArtGen.damage_problems(self))
	return found


## What is wrong with the decals: a line that is not one, or one whose primitive line is not a
## single box, wedge or prism.
func _decal_problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for line: String in decals:
		var decal: ArtDecal = ArtDecal.parse(line)
		var parsed: Array[ArtPrim] = []
		if decal != null and decal.prim < prims.size():
			parsed = ArtPrim.parse_all(prims[decal.prim])
		if decal == null:
			found.append("%s: not a decal: %s" % [art_id, line])
		elif parsed.size() != 1 or parsed[0].shape not in [&"box", &"wedge", &"prism"]:
			found.append("%s: a decal sits on one box, wedge or prism line: %s" % [art_id, line])
	return found


## What is wrong with the poses, the tags and the emitters.
func _pose_problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var headers: Dictionary[StringName, int] = {}
	for line: String in poses:
		var move: ArtMove = ArtMove.parse(line)
		var words: PackedStringArray = line.split(" ", false)
		var header: bool = words.size() == 2 and StringName(words[0]) in POSE_PARTS
		if words.size() == 3 and StringName(words[0]) == BRACE and words[1] == "heading":
			continue  # Checked below with the header.
		if move != null and move.part in DAMAGE_PARTS:
			found.append_array(_damage_problems(move, line))
		elif move != null:
			if move.frame >= pose_frames(move.part) or not _groups(move.part).has(move.group):
				found.append("%s: no such frame or group: %s" % [art_id, line])
		elif (
			header
			and words[1].is_valid_int()
			and words[1].to_int() in range(MIN_FRAMES, MAX_FRAMES + 1)
		):
			headers[StringName(words[0])] = headers.get(StringName(words[0]), 0) + 1
		else:
			found.append("%s: not a header (2 to 16 frames) or a move: %s" % [art_id, line])
	for part: StringName in headers:
		if headers[part] > 1:
			found.append("%s: more than one %s header" % [art_id, part])
		if part == BRACE:
			if category != &"veh":
				found.append("%s: a brace pose is a vehicle's" % art_id)
		elif part in ArtPrim.DOORS:
			if category != &"bld":
				found.append("%s: a %s pose is a building's" % [art_id, part])
		elif (part == ArtPrim.ANIM) == (category == &"inf"):
			found.append(
				"%s: walk and idle are a squad's, anim a building's or a vehicle's" % art_id
			)
	found.append_array(_brace_problems())
	found.append_array(ArtRotor.problems(self))
	for part: StringName in [ArtPrim.ANIM] + ArtPrim.DOORS:
		if (pose_frames(part) > 0) == primitives(part).is_empty():
			found.append("%s: %s primitives and a %s pose go together" % [art_id, part, part])
	# A door lies in its wall (ADR 0060 sections 8 and 9): `door` on the +y side of the footprint's
	# middle, `door_e` on the +x side.
	for prim: ArtPrim in primitives(ArtPrim.DOOR):
		if prim.aabb().get_center().y <= 0.0:
			found.append("%s: a door lies on the +y wall: %s" % [art_id, prim.line])
	for prim: ArtPrim in primitives(ArtPrim.DOOR_E):
		if prim.aabb().get_center().x <= 0.0:
			found.append("%s: a door_e lies on the +x wall: %s" % [art_id, prim.line])
	if stride_milli < 0 or (stride_milli != 0) != (pose_frames(&"walk") > 0):
		found.append("%s: stride_milli is above 0 with a walk pose, and 0 without" % art_id)
	if anim_ms < 0 or (anim_ms != 0) != (pose_frames(ArtPrim.ANIM) > 0):
		found.append("%s: anim_ms is above 0 with an anim pose, and 0 without" % art_id)
	var stray: int = 0
	for line: String in emitters:
		var words: PackedStringArray = line.split(" ", false)
		if (
			words.size() == 5
			and words[4].begins_with("group=")
			and StringName(words[0]) not in AMBIENT
			and StringName(words[0]) != BURN
		):
			stray += 1
			found.append(
				"%s: group= is allowed on smoke, steam, flame and burn2 only: %s" % [art_id, line]
			)
	if emitter_list().size() + stray != emitters.size():
		found.append("%s: an emitter is a kind of %s and three numbers" % [art_id, EMITTER_KINDS])
	if scar_milli < 0 or (scar_milli > 0 and category != &"veh"):
		found.append("%s: scar_milli is 0 or above, and a vehicle's" % art_id)
	var staged: Array[StringName] = damage_parts()
	found.append_array(_anim_kritisk_problems(staged))
	var kinds: Array[StringName] = []
	for emitter: Array in emitter_list():
		kinds.append(emitter[0])
	if category != &"inf" and kinds.count(&"hang") > (1 if category == &"veh" else 0):
		found.append("%s: hang is a vehicle's, one at most" % art_id)
	for emitter: Array in emitter_list():
		if emitter[0] == &"dock" and (category != &"bld" or emitter[1].z != 0.0):
			found.append("%s: a dock is a building's ground point (z 0)" % art_id)
	if kinds.count(&"dock") > 1:
		found.append("%s: one dock at most" % art_id)
	found.append_array(_point_problems(kinds))
	found.append_array(_burn_problems())
	var hull_groups: PackedStringArray = PackedStringArray()
	for prim: ArtPrim in _hull_prims():
		hull_groups.append(prim.group)
	for emitter: Array in emitter_list():
		if emitter[2] != &"" and not hull_groups.has(emitter[2]):
			found.append(
				"%s: an emitter names a group no hull primitive has: %s" % [art_id, emitter]
			)
	if (
		fly_px < 0
		or low_fly_px < 0
		or (fly_px > 0 and category != &"veh")
		or (low_fly_px > 0 and category != &"inf")
		or (fly_px > 0 and low_fly_px > 0)
	):
		found.append(
			"%s: fly_px is a vehicle's and low_fly_px a squad's, 0 or above, never both" % art_id
		)
	if marks != &"" and (marks not in MARKS or category != &"veh"):
		found.append("%s: marks are tracks or wheels, of a vehicle" % art_id)
	return found


## What is wrong with the counts of the damage, `dmg_gas` and `dmg_spark` points: a vehicle has
## one `damage`, a squad none, a building without damage poses two at most; a building with damage
## poses (`ArtDamage.staged`) has 2 to 4 typed ones.
func _point_problems(kinds: Array[StringName]) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var typed: int = 0
	for kind: StringName in DAMAGE_POINTS:
		typed += kinds.count(kind)
	if category != &"bld" and typed > kinds.count(&"damage"):
		found.append("%s: dmg_gas and dmg_spark points are a building's" % art_id)
	elif category == &"inf" and (typed > 0 or kinds.has(&"hang")):
		found.append("%s: damage and hang points are for buildings and vehicles" % art_id)
	elif not ArtDamage.staged(self):
		if typed > (1 if category == &"veh" else 2):
			found.append("%s: a vehicle has one damage point, a building two at most" % art_id)
		if typed > kinds.count(&"damage"):
			found.append("%s: dmg_gas and dmg_spark need a building with damage poses" % art_id)
	else:
		if typed < 2 or typed > 4:
			found.append("%s: a building with damage poses has 2 to 4 damage points" % art_id)
	return found


## What is wrong with `anim_kritisk`: a word that is not `run` or `hide`, one on a model without an
## `anim` element and a `dmg2`, or none on a model that has both (the model says which, ADR 0029
## section 3). That `run` has ink under it is `ArtDamage.problems`.
func _anim_kritisk_problems(staged: Array[StringName]) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var carries: bool = not primitives(ArtPrim.ANIM).is_empty() and staged.has(&"dmg2")
	if anim_kritisk == &"":
		if carries and category == &"bld":
			found.append(
				"%s: anim_kritisk is run or hide for a building with anim and dmg2" % art_id
			)
		return found
	if anim_kritisk not in [&"run", &"hide"]:
		found.append("%s: anim_kritisk is run or hide" % art_id)
	elif primitives(ArtPrim.ANIM).is_empty() or not staged.has(&"dmg2"):
		found.append("%s: anim_kritisk is for a building with an anim and a dmg2" % art_id)
	return found


## What is wrong with a move of a damage pose: not a building, not frame 0, not a group of the hull,
## or a group that holds the moving element (an `anim` group or the group `mount`), which must stay
## seated (ADR 0028 section 3).
func _damage_problems(move: ArtMove, line: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if move.part == DAMAGE_PARTS[0]:
		found.append(
			"%s: SKADET has no picture, a dmg1 pose is refused (ADR 0034): %s" % [art_id, line]
		)
	if category != &"bld" or move.frame != 0:
		found.append("%s: a damage pose is a building's, frame 0: %s" % [art_id, line])
	var hull_groups: PackedStringArray = PackedStringArray()
	var team: bool = false
	var glass: bool = false
	for prim: ArtPrim in _hull_prims():
		hull_groups.append(prim.group)
		if prim.group == move.group:
			team = team or prim.material == ArtPalette.TEAM
			glass = glass or (prim.material == &"glass" and prim.damage == 0)
	# A head group takes `char` only (row 114): any other move would change the head's silhouette.
	var on_head: bool = ArtDamage.head_groups(self).has(String(move.group))
	if on_head:
		for prim: ArtPrim in primitives(&"head"):
			team = team or (prim.group == move.group and prim.material == ArtPalette.TEAM)
		if hull_groups.has(move.group):
			found.append("%s: a group on the hull and the head: %s" % [art_id, line])
		if move.kind != &"char" or move.char_percent < CHARRED_FROM:
			found.append(
				"%s: a head group takes char of %d or more only: %s" % [art_id, CHARRED_FROM, line]
			)
	# A charred team face must leave the key band (ADR 0029 section 5), said once for the group.
	if (
		move.kind == &"char"
		and team
		and not ArtPalette.char_leaves_band(faction, move.char_percent)
	):
		found.append("%s: a charred team face stays in the key band: %s" % [art_id, line])
	if move.kind == &"blow" and not glass:
		found.append("%s: blow needs intact glass in the group: %s" % [art_id, line])
	if not hull_groups.has(move.group) and not on_head:
		found.append("%s: no such hull group: %s" % [art_id, line])
	elif move.group == SEATED_GROUP or _groups(ArtPrim.ANIM).has(move.group):
		found.append(
			"%s: a damage move may not touch the moving element or mount: %s" % [art_id, line]
		)
	return found


## The groups the primitives of a pose part carry.
func _groups(part: StringName) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for prim: ArtPrim in primitives(POSE_SOURCE[part]):
		found.append(prim.group)
	return found


## What is wrong with the brace pose: a `brace heading` line without frames or twice, or a heading
## that is not one of the hull's directions (the view shows the frames in the one direction the
## vehicle turns to, so the art and the view must agree on it).
func _brace_problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var lines: int = 0
	for line: String in poses:
		var words: PackedStringArray = line.split(" ", false)
		if words.size() == 3 and StringName(words[0]) == BRACE and words[1] == "heading":
			lines += 1
	if pose_frames(BRACE) == 0:
		if lines > 0:
			found.append("%s: a brace heading needs a brace pose" % art_id)
		return found
	if lines != 1:
		found.append("%s: a brace pose has one `brace heading <d>` line, not %d" % [art_id, lines])
	elif ArtMove.brace_heading(poses) not in directions(&"hull"):
		found.append("%s: the brace heading is a hull direction (0 to 15), not a number" % art_id)
	return found


## What is wrong with the burn points: one on a squad, too many, a vehicle's with a group, or a
## building's whose group holds no primitive that stage 2 adds and draws.
func _burn_problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var burns: Array[Array] = []
	for emitter: Array in emitter_list():
		if emitter[0] == BURN:
			burns.append(emitter)
	if burns.is_empty():
		return found
	if category == &"inf" or burns.size() > MAX_BURN:
		found.append("%s: 1 to %d burn2 points, on a building or a vehicle" % [art_id, MAX_BURN])
		return found
	var broken: Dictionary[StringName, bool] = {}
	if category == &"bld" and damage_parts().has(&"dmg2"):
		for prim: ArtPrim in damage_prims(2):
			if prim.damage > 0 and prim.group != &"":
				broken[prim.group] = true
	for emitter: Array in burns:
		var group: StringName = emitter[2]
		if category == &"veh" and group != &"":
			found.append("%s: a vehicle's burn2 has no group: %s" % [art_id, emitter[1]])
		elif category == &"bld" and not broken.has(group):
			found.append(
				"%s: burn2 %s needs a group of stage 2's damage geometry" % [art_id, emitter[1]]
			)
	return found


## A projectile's rules: its id starts with `PROJ_PREFIX` (and only a projectile's does), it is a
## hull with no team colour, no pose (so no `char`), no emitter and no lift (`PROJ`), and it holds
## only what `ArtRender`'s baked light draws: boxes, wedges and prisms of a lit material, with no
## detail level, decal or damage stage (each of those adds the units' three tones).
func _proj_problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if String(art_id).begins_with(PROJ_PREFIX) != (category == PROJ):
		found.append(
			"%s: a %s id is a projectile's and only a projectile's" % [art_id, PROJ_PREFIX]
		)
	if category != PROJ:
		return found
	if parts() != [&"hull"] or not poses.is_empty() or not emitters.is_empty() or flies():
		found.append("%s: a projectile is a hull, with no pose, emitter or lift" % art_id)
	if detail > 0 or not decals.is_empty():
		found.append("%s: a projectile has no detail level or decal" % art_id)
	for prim: ArtPrim in _parsed():
		if prim.material == ArtPalette.TEAM:
			found.append("%s: a projectile has no team colour" % art_id)
		elif prim.material == ArtPalette.INTERIOR:
			found.append("%s: a projectile has no interior: %s" % [art_id, prim.line])
		if prim.shape not in PROJ_SHAPES:
			found.append("%s: a projectile is boxes, wedges and prisms: %s" % [art_id, prim.line])
		if prim.detail >= 0 or prim.damage > 0:
			found.append("%s: a projectile prim has no detail or damage: %s" % [art_id, prim.line])
	return found
