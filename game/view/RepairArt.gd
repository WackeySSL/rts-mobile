class_name RepairArt
extends RefCounted
## The real art of the repair rows on the gallery's Life page (plan P281): a repair building, a
## medic squad and a tank of each faction, baked once per faction through `IsoAtlas` as the Build
## page does, and dressed as rigs (shadow, hull, turret) at zoom 1. View only.

const IDS: Dictionary[StringName, Array] = {
	&"fossil": [&"fossil_weld_shed", &"fossil_patchers", &"heavy_tank"],
	&"renew": [&"renew_drone_dock", &"renew_menders", &"renew_tank"],
}
const TRIAD: PackedStringArray = ["#FF9446", "#E8681F", "#B04B12"]
## The heading of a unit's default view in 16 directions (the Build page's `UNIT_DIRS`).
const DIR16: Dictionary[StringName, int] = {&"fossil": 6, &"renew": 10}

static var _atlases: Dictionary[StringName, IsoAtlas] = {}
static var _recolour: TeamRecolourPass = null


## The atlas of `faction`'s three pieces for the player triad of `TRIAD`, baked on first ask.
static func atlas_of(faction: StringName) -> IsoAtlas:
	if _atlases.has(faction):
		return _atlases[faction]
	if _recolour == null:
		_recolour = TeamRecolourPass.new()
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	var sheets: Array[IsoSheetDef] = []
	for id: StringName in IDS[faction]:
		sheets.append(index.sheet(id))
	var arts: Array[IsoPlayerArt] = [
		IsoPlayerArt.make(faction, PackedStringArray(ArtPalette.KEYS[faction]), TRIAD)
	]
	var recolour: Callable = func(strip: Image, _player: int) -> Image:
		return _recolour.recolour(strip, Color(TRIAD[1]))
	_atlases[faction] = IsoAtlas.build(sheets, arts, 1.0, false, Callable(), {}, 0, recolour)
	return _atlases[faction]


## A rig of `art_id` of `faction` standing at the node's origin: Shadow, Hull and Turret, a building
## in its one picture and a unit facing its faction's default view.
static func rig(faction: StringName, art_id: StringName) -> Node2D:
	var atlas: IsoAtlas = atlas_of(faction)
	var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(art_id)
	var node: Node2D = Node2D.new()
	node.name = String(art_id).to_pascal_case()
	var dir: int = -1
	if sheet.category != &"bld":
		dir = DIR16[faction]  # A squad has the even ones of the 16, as the tank has all.
	for part: StringName in [&"shadow", &"hull", &"turret"]:
		if not sheet.has_part(part):
			continue
		var frame: int = -1 if sheet.category == &"bld" and part != &"turret" else dir
		var sprite: Sprite2D = Sprite2D.new()
		sprite.name = String(part).capitalize()
		sprite.texture = atlas.texture_for(part)
		sprite.region_enabled = true
		sprite.centered = false
		sprite.region_rect = Rect2(atlas.region(sheet.art_id, part, frame, 0))
		var per_px: Vector2 = IsoAtlas.texels_per_px(sheet.frame_size(part), atlas.part_scale(part))
		sprite.scale = Vector2.ONE / per_px
		sprite.offset = -Vector2(sheet.origin(part)) * per_px
		if sheet.has_boxes(part):
			sprite.offset = atlas.frame_offset(atlas.base(sheet.art_id, part, frame, 0), 0)
		if part == &"shadow":
			sprite.z_index = -1
		if part == &"turret":
			sprite.position = sheet.mount(dir)
		node.add_child(sprite)
	return node
