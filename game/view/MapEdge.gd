class_name MapEdge
extends Sprite2D
## The map's edge (ADR 0035 section 2, plan P216, STYLE.md "Map edge"): the ground ends in
## mist instead of a cut. One RGBA8 picture, one draw call, made once per match from the snapshot's
## terrain and never touched again: a frame does nothing here.
##
## The picture spans the map and `skirt_tiles` of margin on every side, `TEXELS_PER_TILE` texels to
## a tile, filtered linearly, under the iso transform of the fog, so the edge follows the map's
## diamond. Texel centres lie on the tile lines, the edge's included, so the filter never blends
## the translucent veil into the skirt across the edge (that would let the clear colour show as a
## dark seam). Two parts, both from the distance to the nearest edge (`d`, in tiles):
## - Inside, the inner veil: the edge's colour (the cell's ground at `edge_mist`, 35 %, toward
##   `mist_color`) with an alpha falling from 1 at the edge to 0 over `inner_tiles` (2), so the
##   mist share is 35 % at the edge and nothing two tiles in. It lies on the ground at z 4, under
##   every unit, building and bar, so what stands at the edge stays crisp.
## - Outside, the skirt, opaque: the ground goes on as the colour of the
##   nearest edge cell's terrain (the kit's base piece, else `TerrainPalette`; the ground layer
##   draws nothing outside the map), mixed toward `mist_color` by `edge_mist` at the edge, rising
##   to `peak_mist` (85 %) at `peak_tiles` (2) out, then melting into `GroundLayer.OFF_MAP_COLOR`
##   (the clear colour) by `skirt_tiles` (4). Past the corner of the map the distance is the
##   straight one, so the corner is round.

const TEXELS_PER_TILE: int = 2
const BYTES_PER_TEXEL: int = 4

@export var runner: MatchRunner
## The ground layer, for the colour of what the skirt continues: the mean of its kit's base piece
## of each terrain. Unset, or a terrain the kit lacks: `TerrainPalette`.
@export var ground: GroundLayer
## The mist the edge fades toward (STYLE.md "Map edge").
@export var mist_color: Color = Color("46525E")
## The mist share at the edge, on both sides of it.
@export_range(0.0, 1.0) var edge_mist: float = 0.35
## The mist share at `peak_tiles` outside the map.
@export_range(0.0, 1.0) var peak_mist: float = 0.85
## How far into the map the veil reaches, tiles.
@export var inner_tiles: float = 2.0
## Where outside the map the mist peaks, tiles.
@export var peak_tiles: float = 2.0
## The width of the skirt: outside this the picture is the off-map colour, tiles.
@export var skirt_tiles: int = 4

var _serial: int = -1  ## match_serial of the picture.
var _builds: int = 0
var _image: Image = null
var _texture: ImageTexture = null


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sync()


func _process(_delta: float) -> void:
	_sync()


## The picture's CPU side: tests read it, never the texture.
func image() -> Image:
	return _image


## How many times the picture was made: once for a match.
func build_count() -> int:
	return _builds


## The mist share `distance` tiles from the edge, negative inside the map. 0 beyond `inner_tiles`
## inside; `edge_mist` at the edge; `peak_mist` at `peak_tiles` out and after it.
func mist_share(distance: float) -> float:
	if distance <= 0.0:
		return edge_mist * (1.0 - smoothstep(0.0, inner_tiles, -distance))
	return lerpf(edge_mist, peak_mist, smoothstep(0.0, peak_tiles, distance))


## The colour of `terrain` seen `distance` tiles outside the map, as the skirt draws it.
func skirt_color(terrain: Color, distance: float) -> Color:
	var mixed: Color = terrain.lerp(mist_color, mist_share(distance))
	return mixed.lerp(
		GroundLayer.OFF_MAP_COLOR, smoothstep(peak_tiles, float(skirt_tiles), distance)
	)


func _sync() -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null or snap.map_cols <= 0 or snap.match_serial == _serial:
		return
	_serial = snap.match_serial
	_build(snap)


func _build(snap: MatchSnapshot) -> void:
	var cols: int = snap.map_cols
	var rows: int = snap.map_rows
	var margin: int = skirt_tiles
	var width: int = (cols + 2 * margin) * TEXELS_PER_TILE + 1
	var height: int = (rows + 2 * margin) * TEXELS_PER_TILE + 1
	var colors: Array[Color] = []
	var kit: TerrainKitDef = ground.used_kit() if ground != null else null
	for id: StringName in snap.terrain_ids:
		colors.append(_ground_color(kit, id))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(width * height * BYTES_PER_TEXEL)  # Zeroes: clear, the interior's alpha.
	var inner: int = ceili(inner_tiles * TEXELS_PER_TILE)
	# One texel past the veil, at depth `inner_tiles` (alpha 0), so a zero interior texel only ever
	# touches alpha 0 and the filter mixes no black in.
	var left: int = (margin * TEXELS_PER_TILE) + inner + 1
	var right: int = width - left
	for y: int in height:
		var r: float = float(y) / TEXELS_PER_TILE - margin
		var whole: bool = y < left or y >= height - left
		var x: int = 0
		while x < width:
			if not whole and x == left:  # The interior of this row is clear: skip to its far band.
				x = right
			var c: float = float(x) / TEXELS_PER_TILE - margin
			var texel: Color = _texel(snap, colors, c, r)
			var at: int = (y * width + x) * BYTES_PER_TEXEL
			bytes[at] = texel.r8
			bytes[at + 1] = texel.g8
			bytes[at + 2] = texel.b8
			bytes[at + 3] = texel.a8
			x += 1
	_image = Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, bytes)
	_texture = ImageTexture.create_from_image(_image)
	texture = _texture
	transform = (
		IsoProjection
		. cell_to_px()
		. translated_local(Vector2.ONE * (-margin - 0.5 / TEXELS_PER_TILE))
		. scaled_local(Vector2.ONE / TEXELS_PER_TILE)
	)
	_builds += 1


## The colour the ground of `id` has: the mean of the middle of the kit's base piece (variant 0),
## else the palette's.
static func _ground_color(kit: TerrainKitDef, id: StringName) -> Color:
	var path: String = kit.path_of(id, TerrainKit.BASE, &"0") if kit != null else ""
	if path == "" or not ResourceLoader.exists(path):
		return TerrainPalette.colour(id)
	var piece: Image = (load(path) as Texture2D).get_image()
	var middle: Rect2i = Rect2i(
		TerrainKitDef.TILE.x / 4,
		TerrainKitDef.TILE.y / 4,
		TerrainKitDef.TILE.x / 2,
		TerrainKitDef.TILE.y / 2
	)
	var mean: Image = piece.get_region(middle)
	mean.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	var color: Color = mean.get_pixel(0, 0)
	color.a = 1.0
	return color


## One texel at tile coordinates (`c`, `r`), cell 0 spanning [0, 1). A texel's centre lies on a
## multiple of 1/`TEXELS_PER_TILE`, so some centres are on the edge itself: they take the skirt's
## value (opaque, the ground mixed 35 % toward the mist). The veil has that same colour and only its
## alpha falls (1 at the edge, 0 at `inner_tiles`), so the filter never blends two colours and
## cannot dip darker than either side, and the opaque edge hides the ground's own soft rim.
func _texel(snap: MatchSnapshot, colors: Array[Color], c: float, r: float) -> Color:
	var cols: float = float(snap.map_cols)
	var rows: float = float(snap.map_rows)
	var cell_c: int = clampi(floori(c), 0, snap.map_cols - 1)
	var cell_r: int = clampi(floori(r), 0, snap.map_rows - 1)
	var base: Color = colors[snap.terrain[cell_r * snap.map_cols + cell_c]]
	if c <= 0.0 or c >= cols or r <= 0.0 or r >= rows:
		var out_c: float = maxf(maxf(-c, c - cols), 0.0)
		var out_r: float = maxf(maxf(-r, r - rows), 0.0)
		return skirt_color(base, Vector2(out_c, out_r).length())
	var depth: float = minf(minf(c, cols - c), minf(r, rows - r))
	var veil: Color = skirt_color(base, 0.0)
	veil.a = 1.0 - smoothstep(0.0, inner_tiles, depth)
	return veil
