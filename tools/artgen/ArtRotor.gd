class_name ArtRotor
extends RefCounted
## The main rotor of an aircraft (row 209, `docs/plans/2026-12-15-spinning-rotors.md`): the `rotor`
## part's primitives drawn once from straight above, about the first hub, which the view turns at
## every hub (`AirLayer`). Under the dimetric 2:1 projection a horizontal disc maps as a 45 degree
## turn, a scale of sqrt 2 and a vertical squash by 0.5, so the `plan` frame is the ground plane at
## `ArtRender.TILE_PX` a tile, model x to the right and model y down: the view turns it by the blade
## angle plus 45 degrees under a node scaled (1, 0.5), and it matches the dimetric frames exactly.
##
## A hub is a `disc` of the part with axis z: its centre is the hub, its diameter the blur of the
## blades. Every rotor of a model is the same (the Hoist Crew's three), so the frame is drawn about
## the first hub from the rods that start at it or pass through it. The blades take the material's
## top tone, a lighter root and a darker tip band, with no gradient, so no highlight turns with
## them. A `prism` of the part at the hub (axis z) is its cap, drawn over the blade roots. The blur
## disc, a frame of its own (`BLUR`), lies under them at `BLUR_OPACITY`. The hull's cast shadow
## gains one soft disc per hub, `SHADOW_SCALE` of the blade circle, at `SHADOW_OPACITY` inside the
## shadow group.

## The blur disc: 12 to 18 % of the tint, no gradient, no filter (the art lens).
const BLUR_OPACITY: String = "0.15"
const ROOT_SHARE: float = 0.3  ## The root band: from the hub to this share of the radius.
const TIP_SHARE: float = 0.82  ## The tip band: from this share of the radius to the tip.
## The least blade width at 2x in the plan frame. The view squashes the frame by (1, 0.5), so a
## blade lying along screen x keeps half of it: 8 is 2 px at zoom 1 at every angle (the art lens).
const MIN_BLADE_PX: float = 8.0
const AT_HUB: float = 0.05  ## Tiles: a rod this close to the hub is one of its blades.
const SHADOW_SCALE: float = 0.85  ## The shadow disc, a bit smaller than the blade circle.
const SHADOW_OPACITY: String = "0.5"  ## Inside the shadow group's 35 %.
const SHADOW_POINTS: int = 24
const BAND_STEPS: int = 32  ## The pieces a blade is cut in to find its bands.
## The frames of the part: the blades, which the view turns, and the blur disc under them, whose
## opacity it follows the speed with (0 at idle, whole at full speed).
const BLADES: int = 0
const BLUR: int = 1
const FRAMES: int = 2
## The sheet's emitter at each hub: where the view turns the frame, for every hull direction.
const EMITTER: StringName = &"rotor"


## The hubs of the model's rotors, in the model's frame (tiles): the centre of each `disc` of the
## `rotor` part with axis z, in file order. Empty for a model without a rotor.
static func hubs(model: ArtModel) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for prim: ArtPrim in _hub_discs(model):
		found.append(Vector3(prim.centre.x, prim.centre.y, prim.z0 + prim.size.z / 2.0))
	return found


## The radius of the blade circle (tiles): half the first hub disc's diameter; 0 without a rotor.
static func radius(model: ArtModel) -> float:
	var discs: Array[ArtPrim] = _hub_discs(model)
	return discs[0].size.x / 2.0 if not discs.is_empty() else 0.0


## Frame `frame` of the `rotor` part, in px from the hub: `BLADES` (the blades about the first hub)
## or `BLUR` (the blur disc, whose opacity the view follows the speed with).
static func frame(model: ArtModel, frame_index: int) -> Array[ArtRender.Poly]:
	var out: Array[ArtRender.Poly] = []
	var discs: Array[ArtPrim] = _hub_discs(model)
	if discs.is_empty():
		return out
	var reach: float = radius(model)
	if frame_index == BLUR:
		var blur: ArtRender.Poly = _ring(Vector2.ZERO, reach * ArtRender.TILE_PX)
		blur.fill = ArtPalette.tone(model.faction, discs[0].material, ArtPalette.TOP)
		blur.fill_opacity = BLUR_OPACITY
		out.append(blur)
		return out
	var hub: Vector2 = discs[0].centre
	for prim: ArtPrim in _rods_at(model, hub):
		out.append_array(_blade(model.faction, prim, hub, reach))
	for prim: ArtPrim in model.primitives(ArtPrim.ROTOR):
		if prim.shape == &"prism" and prim.axis == 2 and prim.centre.distance_to(hub) <= AT_HUB:
			out.append(_cap(model.faction, prim, hub))
	return out


## What is wrong with the model's rotor, one text per problem: a `rotor` part only on an aircraft,
## with at least one hub disc, every hub disc the same size, at least one blade at the first, every
## blade at its hub's height, and every other hub with the first's blades (the view draws the first
## rotor at each hub).
static func problems(model: ArtModel) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var all: Array[ArtPrim] = model.primitives(ArtPrim.ROTOR)
	if all.is_empty():
		return found
	var discs: Array[ArtPrim] = _hub_discs(model)
	if not model.flies() or discs.is_empty():
		found.append("%s: a rotor is an aircraft's and needs a hub disc (axis z)" % model.art_id)
		return found
	for disc: ArtPrim in discs:
		if not disc.size.is_equal_approx(discs[0].size):
			found.append("%s: every rotor is the same: %s" % [model.art_id, disc.line])
	if frame(model, BLADES).is_empty():
		found.append("%s: the first rotor has no blade at its hub" % model.art_id)
	var first: PackedStringArray = _blade_keys(model, discs[0])
	for disc: ArtPrim in discs:
		var hub_z: float = disc.z0 + disc.size.z / 2.0
		for rod: ArtPrim in _rods_at(model, disc.centre):
			if absf(rod.rod_a.z - hub_z) > AT_HUB or absf(rod.rod_b.z - hub_z) > AT_HUB:
				found.append("%s: a blade off its hub's height: %s" % [model.art_id, rod.line])
		if _blade_keys(model, disc) != first:
			found.append("%s: a rotor unlike the first: %s" % [model.art_id, disc.line])
	return found


## The soft shadow discs of the hubs for the model turned by `yaw` degrees, in screen px: each the
## blade circle by `SHADOW_SCALE`, dropped as `ArtShadow` drops a point, in black.
static func shadow(model: ArtModel, yaw: float) -> Array[ArtRender.Poly]:
	var out: Array[ArtRender.Poly] = []
	var reach: float = radius(model) * SHADOW_SCALE
	for hub: Vector3 in hubs(model):
		var turned: Vector3 = ArtRender.rotate(hub, yaw)
		var ground: Vector2 = Vector2(turned.x + ArtShadow.REACH * turned.z, turned.y)
		var poly: ArtRender.Poly = ArtRender.Poly.new()
		for k: int in SHADOW_POINTS:
			var rim: Vector2 = ground + ArtMesh.dir(k * 360.0 / SHADOW_POINTS) * reach
			poly.points.append(ArtRender.project(Vector3(rim.x, rim.y, 0.0)))
		poly.fill = ArtShadow.COLOUR
		poly.fill_opacity = SHADOW_OPACITY
		out.append(poly)
	return out


## The blades of the first rotor: a rod that starts at the hub is one, one through it two.
static func blade_count(model: ArtModel) -> int:
	var discs: Array[ArtPrim] = _hub_discs(model)
	var count: int = 0
	if discs.is_empty():
		return count
	var hub: Vector2 = discs[0].centre
	for prim: ArtPrim in _rods_at(model, hub):
		var a: Vector2 = Vector2(prim.rod_a.x, prim.rod_a.y)
		var b: Vector2 = Vector2(prim.rod_b.x, prim.rod_b.y)
		var ends_out: bool = a.distance_to(hub) > AT_HUB and b.distance_to(hub) > AT_HUB
		count += 2 if ends_out else 1
	return count


## The `disc` primitives of the `rotor` part with axis z, in file order.
static func _hub_discs(model: ArtModel) -> Array[ArtPrim]:
	var found: Array[ArtPrim] = []
	for prim: ArtPrim in model.primitives(ArtPrim.ROTOR):
		if prim.shape == &"disc" and prim.axis == 2:
			found.append(prim)
	return found


## The blade rods of the rotor at `hub`: those that start at it or pass through it.
static func _rods_at(model: ArtModel, hub: Vector2) -> Array[ArtPrim]:
	var found: Array[ArtPrim] = []
	for prim: ArtPrim in model.primitives(ArtPrim.ROTOR):
		if prim.shape == &"rod" and _near_hub(prim, hub):
			found.append(prim)
	return found


## The blades at the hub disc `disc` as sorted texts of their ends from the hub (0.01 tiles), so
## two rotors compare equal when they carry the same blades.
static func _blade_keys(model: ArtModel, disc: ArtPrim) -> PackedStringArray:
	var keys: PackedStringArray = PackedStringArray()
	var hub: Vector3 = Vector3(disc.centre.x, disc.centre.y, 0.0)
	for rod: ArtPrim in _rods_at(model, disc.centre):
		var ends: PackedStringArray = PackedStringArray()
		for end: Vector3 in [rod.rod_a, rod.rod_b]:
			var at: Vector2 = Vector2(end.x - hub.x, end.y - hub.y).snapped(Vector2.ONE * 0.01)
			ends.append("%.2f,%.2f" % [at.x, at.y])
		ends.sort()
		keys.append("|".join(ends))
	keys.sort()
	return keys


## Whether the rod starts at `hub` or passes through it (seen from above).
static func _near_hub(prim: ArtPrim, hub: Vector2) -> bool:
	var a: Vector2 = Vector2(prim.rod_a.x, prim.rod_a.y)
	var b: Vector2 = Vector2(prim.rod_b.x, prim.rod_b.y)
	return Geometry2D.get_closest_point_to_segment(hub, a, b).distance_to(hub) <= AT_HUB


## One blade rod seen from above, cut into its bands (root, middle, tip by the distance from the
## hub), one quad a band, at least `MIN_BLADE_PX` wide.
static func _blade(
	faction: StringName, prim: ArtPrim, hub: Vector2, reach: float
) -> Array[ArtRender.Poly]:
	var out: Array[ArtRender.Poly] = []
	var a: Vector2 = (Vector2(prim.rod_a.x, prim.rod_a.y) - hub) * ArtRender.TILE_PX
	var b: Vector2 = (Vector2(prim.rod_b.x, prim.rod_b.y) - hub) * ArtRender.TILE_PX
	if a.is_equal_approx(b):
		return out
	var side: Vector2 = (b - a).normalized().orthogonal() * maxf(prim.width, MIN_BLADE_PX) / 2.0
	var tones: PackedStringArray = PackedStringArray(
		[
			ArtPalette.edge(faction, prim.material, true),
			ArtPalette.tone(faction, prim.material, ArtPalette.TOP),
			ArtPalette.tone(faction, prim.material, ArtPalette.RIGHT),
		]
	)
	var start: float = 0.0
	var band: int = _band(a, reach)
	for step: int in range(1, BAND_STEPS + 1):
		var t: float = float(step) / BAND_STEPS
		var next: int = _band(a.lerp(b, minf(t + 0.5 / BAND_STEPS, 1.0)), reach)
		if step == BAND_STEPS or next != band:
			var from: Vector2 = a.lerp(b, start)
			var to: Vector2 = a.lerp(b, t)
			var poly: ArtRender.Poly = ArtRender.Poly.new()
			poly.points = PackedVector2Array([from + side, to + side, to - side, from - side])
			poly.fill = tones[band]
			out.append(poly)
			start = t
			band = next
	return out


## The band of a point at `at` px from the hub: 0 root, 1 middle, 2 tip.
static func _band(at: Vector2, reach: float) -> int:
	var share: float = at.length() / maxf(reach * ArtRender.TILE_PX, 1e-6)
	if share < ROOT_SHARE:
		return 0
	return 2 if share >= TIP_SHARE else 1


## The hub cap `prim` (a prism, axis z) seen from above, about `hub`: its ring of `sides` corners
## (its size is across the flats), in the material's top tone.
static func _cap(faction: StringName, prim: ArtPrim, hub: Vector2) -> ArtRender.Poly:
	var poly: ArtRender.Poly = ArtRender.Poly.new()
	var centre: Vector2 = (prim.centre - hub) * ArtRender.TILE_PX
	var corner: float = prim.size.x / 2.0 / cos(PI / prim.sides) * ArtRender.TILE_PX
	for k: int in prim.sides:
		poly.points.append(centre + ArtMesh.dir(k * 360.0 / prim.sides) * corner)
	poly.fill = ArtPalette.tone(faction, prim.material, ArtPalette.TOP)
	return poly


## A ring of `SHADOW_POINTS` about `centre` (px), `radius_px` wide.
static func _ring(centre: Vector2, radius_px: float) -> ArtRender.Poly:
	var poly: ArtRender.Poly = ArtRender.Poly.new()
	for k: int in SHADOW_POINTS:
		poly.points.append(centre + ArtMesh.dir(k * 360.0 / SHADOW_POINTS) * radius_px)
	return poly
