extends RigSilhouette
## The reference of plan P893a's same-picture suite (`tests/view/test_p893_same_picture.gd`):
## the methods P893a changed, with their bodies from before it (OldSilhouette). Not a suite.


## Takes over the sprites and the state of `from`.
static func of(from: RigSilhouette) -> RigSilhouette:
	var made: RigSilhouette = load("res://tests/view/support/p893_old/old_silhouette.gd").new()
	made.sprites = from.sprites
	made.parts = from.parts
	made.on = from.on
	made.near = from.near
	made.tick = from.tick
	made.cover = from.cover
	return made


func step(snap: MatchSnapshot, row: int, walls: WallLayer, shown: bool) -> void:
	if snap.tick != tick or walls.cover_version() != cover:
		tick = snap.tick
		cover = walls.cover_version()
		near = walls.is_near(snap.cell_of(snap.pos_x[row], snap.pos_y[row]))
	if not (near and shown):
		if on:
			_hide()
		return
	on = true
	for part: int in NAMES.size():
		var sil: Sprite2D = sprites[part]
		if sil == null:
			continue
		var from: Sprite2D = parts[part]
		sil.visible = from.visible
		sil.texture = from.texture
		sil.region_rect = from.region_rect
		sil.scale = from.scale
		# At the rig's origin: the part's place folds into the offset (in the part's own texels).
		sil.offset = from.offset + from.position / from.scale
