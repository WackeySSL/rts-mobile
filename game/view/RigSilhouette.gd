class_name RigSilhouette
extends RefCounted
## The silhouettes of one unit rig behind a raised rock wall (ADR 0053 section 7, amendment A7,
## plan P656d3): two hidden Sprite2D children of the rig, copies of its Hull and its Turret, made
## with the rig and pooled with it, so nothing is allocated per frame. They stand at the rig's own
## origin (the shader reads the unit's ground point from it) at the absolute z of
## `WorldSort.Z_SILHOUETTE`, all with the one material of `WorldSort.silhouette_material`.
## `look` reads the near-wall byte of the rig's cell when the tick moved or the walls were rebuilt.
## `step` runs once a frame for each rig near a wall or with its silhouettes on (row 274: no other
## has anything to show or to hide) and shows the sprites while the rig is shown and near a wall. A
## shown silhouette copies the part's texture, region, scale and place, so it follows whatever
## writes the part (heading, recoil, shake, a squad's pose). Enemy and neutral rigs hide with the
## fog (`shown`).
## It copies only when it comes on or a part changed (`stale`, which `UnitRig.touch` sets at every
## write to the Hull or the Turret), and then writes only the properties that differ (plan P893a):
## a Sprite2D setter does not skip an equal value, so each write is a redraw.

const NAMES: Array[String] = ["SilHull", "SilTurret"]  ## The Hull (0) and the Turret (1).

var sprites: Array[Sprite2D] = [null, null]  ## At index 0 (Hull) and 1 (Turret).
var parts: Array[Sprite2D] = [null, null]  ## The rig's own Hull and Turret they copy.
var on: bool = false  ## Whether the silhouettes show.
var near: bool = false  ## Whether the rig's cell is a near-wall cell, as of `tick`.
var tick: int = -1  ## The tick `near` was read at.
var cover: int = -1  ## The `WallLayer.cover_version` it was read from.
## The tile (milli-tiles over a thousand) it was read in, -1 when the unit stood on a tile's edge.
var tile_x: int = -1
var tile_y: int = -1
var stale: bool = true  ## Whether a part may have changed since the sprites last copied it.
var writes: int = 0  ## The property writes so far (a test hook).


## The silhouettes of the Hull `hull` and the Turret `turret` (null for a part the rig lacks) of
## `rig`, as children of it, all drawn with `material`.
static func make(
	rig: Node2D, hull: Sprite2D, turret: Sprite2D, material: ShaderMaterial
) -> RigSilhouette:
	var made: RigSilhouette = RigSilhouette.new()
	for part: int in NAMES.size():
		var from: Sprite2D = hull if part == 0 else turret
		if from == null:
			continue
		var sil: Sprite2D = Sprite2D.new()
		sil.name = NAMES[part]
		sil.centered = false
		sil.region_enabled = true
		sil.visible = false
		sil.z_index = WorldSort.Z_SILHOUETTE
		sil.z_as_relative = false
		sil.material = material
		rig.add_child(sil)
		made.sprites[part] = sil
		made.parts[part] = from
	return made


## For a rig out of the pool: read the cell again, hidden.
func reset() -> void:
	tick = -1
	cover = -1
	near = false
	stale = true
	_hide()


## Reads whether the cell of row `row` in `snap` is near one of `walls`.
@warning_ignore("integer_division")
func look(snap: MatchSnapshot, row: int, walls: WallLayer) -> void:
	tick = snap.tick
	cover = walls.cover_version()
	var x: int = snap.pos_x[row]
	var y: int = snap.pos_y[row]
	near = walls.is_near(snap.cell_of(x, y))
	var inside: bool = x % World.MILLI_PER_TILE != 0 and y % World.MILLI_PER_TILE != 0
	tile_x = x / World.MILLI_PER_TILE if inside else -1
	tile_y = y / World.MILLI_PER_TILE


## Whether a unit at (`x`, `y`), milli-tiles, may be in another cell than the one last read. On a
## tile's edge it says yes: which tile an edge belongs to is `MatchSnapshot.cell_of`'s to say.
@warning_ignore("integer_division")
func left(x: int, y: int) -> bool:
	var tile: int = World.MILLI_PER_TILE
	return x / tile != tile_x or y / tile != tile_y or x % tile == 0 or y % tile == 0


## Brings the silhouettes of the rig of row `row` up to `snap` (see the class comment).
func step(snap: MatchSnapshot, row: int, walls: WallLayer, shown: bool) -> void:
	if snap.tick != tick or walls.cover_version() != cover:
		look(snap, row, walls)
	if not (near and shown):
		if on:
			_hide()
		return
	if on and not stale:
		return
	on = true
	stale = false
	for part: int in NAMES.size():
		if sprites[part] != null:
			_copy(sprites[part], parts[part])


## The stale silhouettes of the first `count` of `rows` (near a wall or on) stepped again after the
## unit layer's pass, on a merge frame (`count` 0 on any other): the pass writes the hull's turn
## after it steps the silhouette, so without this the silhouette would trail the hull by a frame
## there (on a plain frame it does, as before P211).
static func catch_up(
	rigs: Array[Node2D], snap: MatchSnapshot, walls: WallLayer, rows: PackedInt32Array, count: int
) -> void:
	for at: int in count:
		var row: int = rows[at]
		var rig: UnitRig = rigs[row] as UnitRig
		if rig.silhouette.stale:
			rig.silhouette.step(snap, row, walls, rig.visible and rig.lift == 0)


## Copies part `from` to silhouette `sil`, each property only when it differs.
func _copy(sil: Sprite2D, from: Sprite2D) -> void:
	if sil.visible != from.visible:
		sil.visible = from.visible
		writes += 1
	if sil.texture != from.texture:
		sil.texture = from.texture
		writes += 1
	if sil.region_rect != from.region_rect:
		sil.region_rect = from.region_rect
		writes += 1
	if sil.scale != from.scale:
		sil.scale = from.scale
		writes += 1
	# At the rig's origin: the part's place folds into the offset (in the part's own texels).
	var offset: Vector2 = from.offset + from.position / from.scale
	if sil.offset != offset:
		sil.offset = offset
		writes += 1


func _hide() -> void:
	on = false
	for sil: Sprite2D in sprites:
		if sil != null:
			sil.visible = false
