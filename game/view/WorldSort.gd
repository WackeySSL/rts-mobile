class_name WorldSort
extends Node2D
## The sorted world (ADR 0023 section 2, plan P114): one node at z 10 with `y_sort_enabled`, whose
## children the engine sorts by their y every frame, so a unit standing south of a thing is drawn
## after it. A unit rig stands at its projected ground point (`UnitLayer`); a building stands at
## its footprint centre's (`BuildingLayer`, P115), which sorts a unit east or south of an n x n
## footprint in front of it and one north or west behind it. Everything drawn at its z is a region
## of the one per-match atlas in white, so the whole list is one draw call however types, owners
## and depths interleave. A rig's other children draw at their own z (shadow, ring, cargo bar).
## The node also owns the atlas of the match: `bake` rasterises the frames of every type the
## scenario registers, each player in its faction's art and its own triad (`IsoPlayerArt`,
## `IsoAtlas`), and `sync` does it again for a match whose art or players differ from what the
## atlas holds, so a restart of the same scenario costs nothing. A sprite is dressed once (`dress`)
## and shows another frame by a region (`show_frame`): a sheet's px are 2x art, so a region draws
## at 0.5 / texels, per axis (`texels`). A part with several frames per direction (ADR 0027
## section 4) takes the frame number as the last argument; a layer that changes it at a rate
## keeps `base_of` from the time it dresses or turns the sprite and calls `show_base`, a table
## read with no string; `frame_count_at` is the length to wrap the frame number by. The players of
## the atlas are the owners 1..N in order; `slot_of` maps an owner to its place, one past the ends
## to the nearest. A scenario that lists no factions gives each player the faction of the first of
## its spawns whose type has a sheet (the Derrick League when none has).
## The neutral damage sheet (ADR 0028 section 4, `IsoAtlas.NEUTRAL_SHEET`) is baked after the type
## sheets for every scenario once its file exists: `neutral_sheet` is it (null before), and
## `neutral_base` the base of one of its parts for an owner, resolved once per bake. The select
## sheet of the selection mark's ticks (`IsoAtlas.MARK_SHEET`, UF2) is a second neutral sheet,
## baked after it the same way: `mark_sheet` is it, and `neutral_base` answers for its parts too.
## Pre-rendered frames (ADR 0053 section 4, P644a2) are recoloured to each player's triad mid by
## the node's `TeamRecolourPass` (a RefCounted, not a child), synchronously inside `bake`: the
## readback is done before the frame that called `sync` is drawn, so no frame shows the sentinel.
## Under the dummy renderer they stay in the sentinel.

const Z_SORT: int = 10  ## Unit rigs and buildings.
const Z_SHADOW: int = 2  ## A rig's Shadow, under the rings (3) and the fog (4).
const Z_RING: int = 3
## A unit's silhouette behind a raised rock wall (ADR 0053 A7): over the sorted world and the
## walls in it, under the aircraft (20) and the bars.
const Z_SILHOUETTE: int = 11
const SILHOUETTE_SHADER: String = "res://game/view/silhouette.gdshader"
## The health bars' z (`HealthBarLayer` in the scenes), after the sorted world. What is untextured
## and rides a rig, as the cargo bar, draws here too, so the sorted world stays one atlas batch.
const Z_BARS: int = 30
const ART_SCALE: float = 0.5  ## World px per px of the 2x art, before the bake scale.
const FACTION_FILE: String = "res://data/factions/%s.tres"
const DEFAULT_FACTION: StringName = &"fossil"
const TEAM_LOOK: String = "res://data/team_look.tres"  ## The neutral triad (B36).
## The triads a player can wear (ADR 0023 section 5): player 1 the first, player 2 the second,
## unless the scenario says otherwise (`ScenarioDef.team_triads`, `triad_index`).
const TRIADS: Array[Array] = [
	["#FF9446", "#E8681F", "#B04B12"],
	["#62D6EE", "#1FA6C8", "#137C99"],
	["#F26A5E", "#CF3A2E", "#922219"],
	["#7AA2F7", "#3F6FE0", "#27479E"],
	["#FFDA6B", "#E6B52E", "#A47D13"],
	["#F083CF", "#C9439F", "#8C2A6E"],
	["#FFFFFF", "#DCE2E6", "#A3ACB3"],
	["#6E737A", "#44494F", "#26292D"],
]

## Tests only; production leaves it empty. Set, a bake whose `_cache_key` is not empty goes through
## it: `bake_through.call(_cache_key, build)` returns the atlas (`build` makes a new one).
static var bake_through: Callable = Callable()

@export var runner: MatchRunner
## The scale asked of the atlas; the bake lowers it until one page holds the frames.
@export var bake_scale: float = 1.0

var atlas: IsoAtlas = IsoAtlas.new()  ## Empty until the first `bake`.
## The team recolour of PNG frames: owned, not a child (it draws on the server, and the y-sort's
## children stay the sprites), freed with the node.
var recolour_pass: TeamRecolourPass = TeamRecolourPass.new()
## Where the neutral sheet is read from; a test points it at a crafted sheet.
var neutral_path: String = IsoAtlas.NEUTRAL_SHEET
## Where the select sheet is read from; a test points it elsewhere.
var mark_path: String = IsoAtlas.MARK_SHEET
## Sheets baked beside the index's (a test's crafted art, as `neutral_path`); the id filter applies,
## and one replaces the index's sheet of its art id (P245: the shipped Torchjet has art now).
var extra_sheets: Array[IsoSheetDef] = []
## Raised walls (ADR 0053 A5, `WallLayer`): look -> the look's wall pieces (piece key -> image), set
## by `WallLayer` only while its `walls_enabled` is on. Unset, no band is baked and the atlas is
## what it was. `wall_shade` is the fog's explored alpha, which the dim colour of a piece is
## made with (P742).
var wall_loader: Callable = Callable()
var wall_shade: int = 140
## The silhouette look (`WallCover.LOOK_A`, `LOOK_B`): the shader's `look`, for the look gate.
var silhouette_look: int = WallCover.LOOK_B
## The relief the layers lift their objects by (ADR 0055 section 9): empty, so lift 0, until
## `WallLayer` sets one. `relief_version` counts the sets, so a layer that placed static objects
## places them again.
var relief: ReliefField = ReliefField.new()
var relief_version: int = 0
var _sheets: Dictionary[StringName, IsoSheetDef] = {}  ## The baked art ids.
## Type id to the art id it wears, for the types that wear another's (`UnitDef.art_type_id`).
var _art_alias: Dictionary[StringName, StringName] = {}
var _silhouette: ShaderMaterial = null  ## The one material of every silhouette, made on demand.
var _arts: Array[IsoPlayerArt] = []  ## Owner n is entry n - 1; the neutral arts after them (B36).
var _players: int = 0  ## The owners' arts at the front of `_arts`.
## A mission's neutral art per faction (B36): the atlas player an owner of 0 draws a sheet of that
## faction with, in the grey `neutral_triad`.
var _neutral_slots: Dictionary[StringName, int] = {}
var _muzzles: PackedFloat32Array = PackedFloat32Array()  ## Per weapon index of the match, px.
var _neutral: IsoSheetDef  ## The neutral sheet of this bake, null when there is none.
var _mark: IsoSheetDef  ## The select sheet of this bake, null when there is none.
## Part -> the base of that part of the neutral sheet for each player slot (one view per part).
var _neutral_bases: Dictionary[StringName, PackedInt32Array] = {}
var _key: String = ""  ## The art and players the atlas holds.
var _serial: int = -1  ## match_serial last synced.


func _init() -> void:
	y_sort_enabled = true
	z_index = Z_SORT
	z_as_relative = false


## The material every silhouette sprite shares, so they are one draw call (A7): the shader of
## `silhouette.gdshader` with the projection's 32 and 16. `WallLayer` gives it the wall mask.
func silhouette_material() -> ShaderMaterial:
	if _silhouette == null:
		_silhouette = ShaderMaterial.new()
		_silhouette.shader = load(SILHOUETTE_SHADER) as Shader
		_silhouette.set_shader_parameter("half_w", float(IsoProjection.HALF_W))
		_silhouette.set_shader_parameter("half_h", float(IsoProjection.HALF_H))
		_silhouette.set_shader_parameter("look", silhouette_look)
		_silhouette.set_shader_parameter("team_sat_min", WallCover.TEAM_SAT_MIN)
		_silhouette.set_shader_parameter("body_colour", WallCover.BODY)
		_silhouette.set_shader_parameter("silhouette_alpha", WallCover.ALPHA_A)
		_silhouette.set_shader_parameter("veil_alpha", WallCover.ALPHA_B)
		_silhouette.set_shader_parameter("hatch_alpha", WallCover.HATCH_ALPHA)
		_silhouette.set_shader_parameter("hatch_period", WallCover.HATCH_PERIOD)
	return _silhouette


## Gives the layers `field` to lift by (`WallLayer`, on a new match or a rebuilt map).
func set_relief(field: ReliefField) -> void:
	relief = field
	relief_version += 1


## Whether type `type` of `snap` has a footprint: a building, which no unit rig stands for.
static func is_building(snap: MatchSnapshot, type: int) -> bool:
	return type >= 0 and type < snap.type_foot_w.size() and snap.type_foot_w[type] > 0


## Whether type `type` of `snap` is an aircraft (the layer bit AIR or LOW_AIR): `AirLayer` draws its
## rows, not a rig of the sorted world.
static func is_flyer(snap: MatchSnapshot, type: int) -> bool:
	return (
		type >= 0
		and type < snap.type_layer_bit.size()
		and (snap.type_layer_bit[type] & (World.Layer.AIR | World.Layer.LOW_AIR)) != 0
	)


## Whether a row of type `type` has no rig in `UnitLayer`: a building (`BuildingLayer`) or a flyer.
static func is_rigless(snap: MatchSnapshot, type: int) -> bool:
	return is_building(snap, type) or is_flyer(snap, type)


## The index into TRIADS of the triad `player` wears: its entry of the scenario's `team_triads`,
## else its own place (player 1 the first, wrapping after eight). The neutral player answers
## player 1's here; its units, its minimap marks and its markers wear the grey (B36, B36b).
static func triad_index(triads: PackedInt32Array, player: int) -> int:
	var at: int = maxi(player, 1)
	return posmod(triads[at] if at < triads.size() else at - 1, TRIADS.size())


## Bakes the atlas for the runner's match when its `match_serial` is new and its scenario's art or
## players are not what the atlas already holds. A layer calls it before it reads the atlas.
func sync() -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap != null and snap.match_serial != _serial:
		_serial = snap.match_serial
		bake(runner.scenario)
		_muzzles = _muzzle_table(snap)


## The atlas of `scenario`: every sheet of a type it registers, for each player in its faction's
## art and the player's triad. A mission-only sheet (a captive, `IsoSheetDef.mission_only`) bakes
## only when one of the scenario's types wears it: its art id goes to the build's `include` and to
## the key (B34). Nothing is baked again when that is what the atlas already holds.
func bake(scenario: ScenarioDef) -> IsoAtlas:
	var ids: Dictionary[StringName, bool] = art_ids(scenario)
	_art_alias = art_aliases(scenario)
	var sheets: Array[IsoSheetDef] = []
	var replaced: Dictionary[StringName, bool] = {}  # An extra sheet stands for the shipped one.
	for sheet: IsoSheetDef in extra_sheets:
		replaced[sheet.art_id] = true
	for sheet: IsoSheetDef in IsoAtlas.load_sheets():
		if ids.has(sheet.art_id) and not replaced.has(sheet.art_id):
			sheets.append(sheet)
	for sheet: IsoSheetDef in extra_sheets:
		if ids.has(sheet.art_id):
			sheets.append(sheet)
	var include: Array[StringName] = mission_only_ids(sheets)
	var arts: Array[IsoPlayerArt] = player_arts(scenario, sheets)
	var players: int = arts.size()
	var neutrals: Array[StringName] = neutral_factions(scenario, sheets)
	arts.append_array(neutral_arts(neutrals))
	var cross: Dictionary[StringName, PackedInt32Array] = cross_players(scenario, players, sheets)
	# After the art-id filter and after `player_arts`, whose faction lookup reads the type sheets.
	var neutral: IsoSheetDef = IsoAtlas.load_neutral_sheet(neutral_path)
	var mark: IsoSheetDef = IsoAtlas.load_neutral_sheet(mark_path)
	var key: String = (
		"%s|%s|%s|%s" % [ids.keys(), arts.map(_describe), _neutral_key(neutral), _neutral_key(mark)]
	)
	var walls: Dictionary[StringName, Image] = _wall_pieces(scenario)
	if not walls.is_empty():
		key += "|walls %s %d" % [_look_of(scenario), walls.size()]
	key += "|include %s" % [include]  # `_cache_key` reads `_key`, so both keys hold it.
	key += "|cross %s" % [cross]
	if key != _key:
		_key = key
		_arts = arts
		_players = players
		_neutral_slots.clear()
		for index: int in neutrals.size():
			_neutral_slots[neutrals[index]] = players + index
		_sheets.clear()
		for sheet: IsoSheetDef in sheets:
			_sheets[sheet.art_id] = sheet
		var baked: Array[IsoSheetDef] = sheets.duplicate()
		if neutral != null:
			baked.append(neutral)
			if neutral_clash(ids, neutral):
				push_error("WorldSort: a type has the neutral sheet's art id %s" % neutral.art_id)
		if mark != null:
			baked.append(mark)
		var build: Callable = func() -> IsoAtlas:
			var made: IsoAtlas = IsoAtlas.build(
				baked,
				arts,
				bake_scale,
				false,
				Callable(),
				walls,
				wall_shade,
				_recolour_player,
				include,
				cross
			)
			print(made.report())  # `atlas_bake_ms` for the log of CI and the web preview's console.
			return made
		var shared: String = _cache_key()
		atlas = (
			bake_through.call(shared, build)
			if bake_through.is_valid() and shared != ""
			else build.call()
		)
		_neutral_bases.clear()
		_neutral = _resolve_neutral(neutral)
		_mark = _resolve_neutral(mark)
	return atlas


## What the atlas of this bake is made of, for `bake_through`: "" when a test's crafted sheets,
## neutral or select sheet or wall loader feed it, which a key cannot name.
func _cache_key() -> String:
	var shipped_walls: bool = (
		not wall_loader.is_valid()
		or (wall_loader.get_object() is WallLayer and wall_loader.get_method() == &"load_pieces")
	)
	var shipped_sheets: bool = (
		extra_sheets.is_empty()
		and neutral_path == IsoAtlas.NEUTRAL_SHEET
		and mark_path == IsoAtlas.MARK_SHEET
	)
	if not shipped_sheets or not shipped_walls:
		return ""
	return "%s|%s|%d|%s" % [_key, bake_scale, wall_shade, recolour_pass.get_script().resource_path]


## `strip` (player `player`'s keyed PNG frames, `IsoAtlas`) in the player's triad mid.
func _recolour_player(strip: Image, player: int) -> Image:
	return recolour_pass.recolour(strip, Color(_arts[player].triad[1]))


static func _look_of(scenario: ScenarioDef) -> StringName:
	return scenario.map.ground_look if scenario != null and scenario.map != null else &""


## The wall pieces of the scenario's look, empty without a loader (the flag off).
func _wall_pieces(scenario: ScenarioDef) -> Dictionary[StringName, Image]:
	var walls: Dictionary[StringName, Image] = {}
	if wall_loader.is_valid():
		walls = wall_loader.call(_look_of(scenario))
	return walls


## The atlas base of `part` of the neutral sheet for `owner_id` (every overlay has one view; its
## frames come from `show_base`), resolved once per bake: a table read, no string. -1 without it.
func neutral_base(part: StringName, owner_id: int) -> int:
	if not _neutral_bases.has(part):
		return -1
	return _neutral_bases[part][slot_of(owner_id)]


## The neutral sheet of this bake, null while its file does not exist (P160).
func neutral_sheet() -> IsoSheetDef:
	return _neutral


## The select sheet of this bake (the selection mark's ticks, UF2), null while it is not baked.
func mark_sheet() -> IsoSheetDef:
	return _mark


## The sheet of art id `art_id` in the atlas, null for a type without one.
func sheet(art_id: StringName) -> IsoSheetDef:
	return _sheets.get(_art_alias.get(art_id, art_id))


## The muzzle height of weapon index `weapon` of the match's snapshot, world px at zoom 1: the
## sheet's `muzzle_lift_px` of the first type that carries the weapon and has a sheet. 0 when no
## sheet says (`SpriteLift.muzzle_lift_px` then reads its table). A weapon that types of both
## factions share has the first one's height. Read from the last `sync`, which never bakes here.
func muzzle_px(weapon: int) -> float:
	return _muzzles[weapon] if weapon >= 0 and weapon < _muzzles.size() else 0.0


## The atlas player of `owner_id`: owners 1..N in order, the nearest for one past the ends.
func slot_of(owner_id: int) -> int:
	return clampi(owner_id - 1, 0, maxi(_players - 1, 0))


## The art of `owner_id` (its faction and triad), as `slot_of` picks it; null before the first bake.
## The mine marks bake from it (`MineLayer`).
func art_of(owner_id: int) -> IsoPlayerArt:
	return _arts[slot_of(owner_id)] if not _arts.is_empty() else null


## How many players (owners 1..N) the atlas holds art for; a neutral grey art (B36) is no owner's.
func art_count() -> int:
	return _players


## The mid colour of `owner_id`'s triad, for what stands in for art that is not in the atlas; the
## neutral grey's for owner 0 (B36b).
func mid_colour(owner_id: int) -> Color:
	if owner_id == 0:
		return Color(neutral_triad()[1])
	var art: IsoPlayerArt = art_of(owner_id)
	return Color(art.triad[1]) if art != null else Color.WHITE


## The neutral grey (`TEAM_LOOK`'s `neutral_triad`): light, mid and dark.
static func neutral_triad() -> PackedStringArray:
	return (load(TEAM_LOOK) as TeamLookDef).neutral_triad


## Makes `sprite` the sprite of `part` of `sheet` on the atlas, white, whose origin is the part's
## `IsoSheetDef.origin`: a unit's ground point, a building's footprint centre (for its body and
## its shadow), a turret's or head's pivot. Frames come from `show_frame`.
## A damage patch (`dmg1`, `dmg2`) and a sorted shadow (`IsoAtlas.SORTED_SHADOW`, whose canvas and
## origin are its sheet's `shadow`) are sized by `IsoAtlas.part_scale`: `dress` handles both.
func dress(sprite: Sprite2D, sheet_def: IsoSheetDef, part: StringName) -> void:
	sprite.texture = atlas.texture(IsoAtlas.page_of(part, sheet_def.flies()))
	sprite.region_enabled = true
	sprite.centered = false
	sprite.modulate = Color.WHITE
	if not atlas.is_empty():
		# The engine rounds a raster per axis and stretches the art to it, so a sprite is sized per
		# axis from the raster; a damage patch is baked at IsoAtlas.DAMAGE_SCALE of the bake scale.
		var per_px: Vector2 = texels(sheet_def, part)
		sprite.scale = Vector2(ART_SCALE / per_px.x, ART_SCALE / per_px.y)
		sprite.offset = -Vector2(sheet_def.origin(IsoAtlas.art_part(part))) * per_px


## The texels per px of the 2x art that `part` of `sheet_def` has on the atlas, per axis: what
## `dress` sizes the sprite and its offset by. The ghost's Anim child uses it too, so that all
## writers of one sprite agree below scale 1.0.
func texels(sheet_def: IsoSheetDef, part: StringName) -> Vector2:
	var canvas: Vector2i = sheet_def.frame_size(IsoAtlas.art_part(part))
	return IsoAtlas.texels_per_px(canvas, atlas.part_scale(part))


## Shows frame number `frame` (0 for a part with one frame) of direction `dir` (`d<NN>`, -1 for a
## building's body or `anim`) of `part` for `owner_id`. A frame the owner's faction does not have,
## and a `frame` the part does not have, hide the sprite. It builds one key (`IsoAtlas.base`): call
## it when a sprite is dressed or turns, and change the frames of a pose with `base_of` once and
## `show_base` after it. Returns the base it resolved, so a dress or a turn that keeps it builds
## one key and not two.
func show_frame(
	sprite: Sprite2D,
	sheet_def: IsoSheetDef,
	part: StringName,
	dir: int,
	owner_id: int,
	frame: int = 0
) -> int:
	var base_index: int = base_of(sheet_def, part, dir, owner_id)
	show_base(sprite, base_index, frame)
	return base_index


## The atlas base index (`IsoAtlas.base`) of direction `dir` of `part` for `owner_id`: what a layer
## keeps for a sprite from the time it is dressed or turns, and hands to `show_base`. -1 when the
## owner's faction lacks the frames. A base belongs to the atlas it came from: `sync` makes a new
## one for a new match's art, so ask again after a `sync`, when the sprites are dressed.
func base_of(sheet_def: IsoSheetDef, part: StringName, dir: int, owner_id: int) -> int:
	var slot: int = slot_of(owner_id)
	if owner_id == 0 and _neutral_slots.has(sheet_def.faction):
		slot = _neutral_slots[sheet_def.faction]  # A mission's neutral wears grey (B36).
	return atlas.base(sheet_def.art_id, part, dir, slot)


## How many frames the group at `base_index` (`base_of`) has: what a layer wraps its frame number
## by, so a pose with a new frame count needs no change in the layer. 0 for no base.
func frame_count_at(base_index: int) -> int:
	return atlas.frame_count_at(base_index)


## Takes `node` out of the sort and lets go of the match's pages: every descendant sprite that shows
## a region (the atlas's, whichever bake it is from; Scar and Loose under a Hull too) loses its
## texture, so a pooled rig holds no old page. A Ring has no region and keeps its own texture; a
## take dresses the rig again.
func release(node: Node2D) -> void:
	remove_child(node)
	var stack: Array[Node] = node.get_children()
	while not stack.is_empty():
		var at: Node = stack.pop_back()
		var sprite: Sprite2D = at as Sprite2D
		if sprite != null and sprite.region_enabled:
			sprite.texture = null
		stack.append_array(at.get_children())


## Shows frame `frame` of the group at `base_index` (`base_of`) on `sprite`: a table read, so a
## frame change builds no string, the texture of the region's page and the frame's own offset (a
## directional frame is trimmed to its box, `IsoAtlas.frame_offset`; `dress` writes the offset of
## the whole canvas, which an untrimmed frame has too). The sprite hides when there is no such
## frame. A caller that moves the offset (a damage cut) applies it again after this.
func show_base(sprite: Sprite2D, base_index: int, frame: int) -> void:
	var region: Rect2i = atlas.frame_region(base_index, frame)
	sprite.visible = region.has_area()
	sprite.texture = atlas.texture_at(base_index)  # The region's own page.
	sprite.region_rect = Rect2(region)
	if region.has_area():
		sprite.offset = atlas.frame_offset(base_index, frame)  # A trimmed frame's own offset.


## Resolves every base of the neutral sheet for every player slot (the only place it builds keys),
## and reports a frame that cannot work: one with a key colour (it would not be shared).
func _resolve_neutral(neutral: IsoSheetDef) -> IsoSheetDef:
	if neutral == null or _arts.is_empty():
		return neutral
	for part_name: String in neutral.parts:
		var part: StringName = StringName(part_name)
		var bases: PackedInt32Array = PackedInt32Array()
		for slot: int in _arts.size():
			bases.append(atlas.base(neutral.art_id, part, neutral.directions(part)[0], slot))
		_neutral_bases[part] = bases
		for frame: int in maxi(neutral.frame_count(part), 1):
			var text: String = IsoAtlas.read_text(
				neutral.path(part, neutral.directions(part)[0], frame)
			)
			if has_key_colour(text, _arts):
				push_error("WorldSort: a key colour in a neutral frame of %s" % part)
	return neutral


## Whether a registered type has the art id of `neutral`, which the sheet could not tell apart.
static func neutral_clash(ids: Dictionary[StringName, bool], neutral: IsoSheetDef) -> bool:
	return ids.has(neutral.art_id)


## Whether a player's recolour changes `text`: it holds a key colour, so it would not be shared.
static func has_key_colour(text: String, arts: Array[IsoPlayerArt]) -> bool:
	for art: IsoPlayerArt in arts:
		if art.recolour(text) != text:
			return true
	return false


static func _neutral_key(neutral: IsoSheetDef) -> String:
	return neutral.resource_path if neutral != null else ""


## Every art id the scenario registers: its spawns, its roster and the rosters of its factions.
static func art_ids(scenario: ScenarioDef) -> Dictionary[StringName, bool]:
	var ids: Dictionary[StringName, bool] = {}
	if scenario == null:
		return ids
	var units: Array[UnitDef] = scenario.roster.duplicate()
	for spawn: SpawnDef in scenario.spawns:
		units.append(spawn.unit)
	for faction: FactionDef in scenario.factions:
		if faction != null:
			units.append_array(faction.roster)
	for unit: UnitDef in units:
		if unit != null:
			ids[art_id_of(unit)] = true
	return ids


## The atlas players (0 is owner 1) that must hold the art of a mission's neutral vehicles though
## their faction may differ (B35): per art id that a neutral spawn of the mission wears (in its
## spawns or a trigger's), its faction's grey art after the `players` owners' (B36,
## `neutral_factions`; player 0, whose art `slot_of` gives an owner of 0, when `sheets` lacks its
## sheet) and the seat (`local_player`), who may claim it. A scenario with no mission has none, so
## a skirmish bakes as before.
static func cross_players(
	scenario: ScenarioDef, players: int, sheets: Array[IsoSheetDef] = []
) -> Dictionary[StringName, PackedInt32Array]:
	var found: Dictionary[StringName, PackedInt32Array] = {}
	if scenario == null or scenario.mission == null or players <= 0:
		return found
	var neutrals: Array[StringName] = neutral_factions(scenario, sheets)
	var seat: int = clampi(scenario.local_player - 1, 0, players - 1)
	for spawn: SpawnDef in _neutral_spawns(scenario):
		var id: StringName = art_id_of(spawn.unit)
		# Its grey art (B36) where the sheet is known, else player 0's; and the seat's, who claims it.
		var neutral: int = neutrals.find(_faction_of_id(sheets, id))
		var slots: PackedInt32Array = PackedInt32Array([0 if neutral < 0 else players + neutral])
		if seat != slots[0]:
			slots.append(seat)
		found[id] = slots
	return found


## The factions of the sheets that a mission's neutral spawns wear, sorted: one grey art each (B36),
## at the atlas players after the owners', in this order. None without a mission.
static func neutral_factions(
	scenario: ScenarioDef, sheets: Array[IsoSheetDef]
) -> Array[StringName]:
	var found: Array[StringName] = []
	if scenario == null or scenario.mission == null:
		return found
	for spawn: SpawnDef in _neutral_spawns(scenario):
		var faction: StringName = _faction_of_id(sheets, art_id_of(spawn.unit))
		if faction != &"" and faction not in found:
			found.append(faction)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found


## The grey arts of `factions` (`neutral_factions`): each faction's key triad recoloured to the
## `neutral_triad` of `TEAM_LOOK`, under a faction name no sheet has, so only the sheets
## `cross_players` names bake for it.
static func neutral_arts(factions: Array[StringName]) -> Array[IsoPlayerArt]:
	var arts: Array[IsoPlayerArt] = []
	for faction: StringName in factions:
		var def: FactionDef = load(FACTION_FILE % faction) as FactionDef
		var art: IsoPlayerArt = IsoPlayerArt.make(def.id, def.key_triad, neutral_triad())
		art.faction = StringName("neutral_%s" % faction)
		arts.append(art)
	return arts


## Every neutral spawn of the mission of `scenario`: its own (owner 0) and its triggers' whose group
## is neutral, by the group's owner as the sim reads it (`MissionActions._spawn`), not the spawn's.
static func _neutral_spawns(scenario: ScenarioDef) -> Array[SpawnDef]:
	var found: Array[SpawnDef] = []
	for spawn: SpawnDef in scenario.spawns:
		if spawn != null and spawn.owner == 0 and spawn.unit != null:
			found.append(spawn)
	var owners: Dictionary[StringName, int] = {}
	for group: MissionGroupDef in scenario.mission.groups:
		owners[group.id] = group.owner
	for trigger: MissionTriggerDef in scenario.mission.triggers:
		for action: MissionActionDef in trigger.actions:
			if owners.get(action.group, -1) != 0:
				continue
			for spawn: SpawnDef in action.spawns:
				if spawn != null and spawn.unit != null:
					found.append(spawn)
	return found


## The faction of the sheet of art id `id` among `sheets`, `&""` for none.
static func _faction_of_id(sheets: Array[IsoSheetDef], id: StringName) -> StringName:
	for sheet: IsoSheetDef in sheets:
		if sheet.art_id == id:
			return sheet.faction
	return &""


## The art ids of the mission-only sheets among `sheets` (a scenario's own), sorted: what
## `IsoAtlas.build` must `include` for them to bake (B34).
static func mission_only_ids(sheets: Array[IsoSheetDef]) -> Array[StringName]:
	var found: Array[StringName] = []
	for sheet: IsoSheetDef in sheets:
		if sheet.mission_only and sheet.art_id not in found:
			found.append(sheet.art_id)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found


## The art id `unit` wears: its `art_type_id`, else its own type id.
static func art_id_of(unit: UnitDef) -> StringName:
	return unit.art_type_id if unit.art_type_id != &"" else unit.type_id


## The types of `scenario` that wear another type's art: type id to art id.
static func art_aliases(scenario: ScenarioDef) -> Dictionary[StringName, StringName]:
	var found: Dictionary[StringName, StringName] = {}
	if scenario == null:
		return found
	var units: Array[UnitDef] = scenario.roster.duplicate()
	for spawn: SpawnDef in scenario.spawns:
		units.append(spawn.unit)
	for unit: UnitDef in units:
		if unit != null and unit.art_type_id != &"":
			found[unit.type_id] = unit.art_type_id
	return found


## The art of players 1..N, N the larger of the scenario's player count, its factions and the
## highest spawn owner.
static func player_arts(scenario: ScenarioDef, sheets: Array[IsoSheetDef]) -> Array[IsoPlayerArt]:
	var arts: Array[IsoPlayerArt] = []
	if scenario == null:
		return arts
	var count: int = maxi(scenario.player_count, scenario.factions.size() - 1)
	for spawn: SpawnDef in scenario.spawns:
		count = maxi(count, spawn.owner)
	for player: int in range(1, count + 1):
		var faction: FactionDef = _faction_of(scenario, sheets, player)
		var triad: PackedStringArray = PackedStringArray(
			TRIADS[triad_index(scenario.team_triads, player)]
		)
		arts.append(IsoPlayerArt.make(faction.id, faction.key_triad, triad))
	return arts


static func _faction_of(
	scenario: ScenarioDef, sheets: Array[IsoSheetDef], player: int
) -> FactionDef:
	if player < scenario.factions.size() and scenario.factions[player] != null:
		return scenario.factions[player]
	for spawn: SpawnDef in scenario.spawns:
		for sheet_def: IsoSheetDef in sheets:
			if (
				spawn.owner == player
				and spawn.unit != null
				and art_id_of(spawn.unit) == sheet_def.art_id
			):
				return load(FACTION_FILE % sheet_def.faction) as FactionDef
	return load(FACTION_FILE % DEFAULT_FACTION) as FactionDef


## The muzzle height of each weapon index of `snap`, from the sheets of the types that carry it.
func _muzzle_table(snap: MatchSnapshot) -> PackedFloat32Array:
	var table: PackedFloat32Array = PackedFloat32Array()
	table.resize(snap.weapon_ids.size())
	for type: int in mini(snap.type_ids.size(), snap.type_weapon.size()):
		var weapon: int = snap.type_weapon[type]
		var found: IsoSheetDef = sheet(snap.type_ids[type])
		if found != null and weapon >= 0 and weapon < table.size() and table[weapon] == 0.0:
			table[weapon] = float(found.muzzle_lift_px)
	return table


static func _describe(art: IsoPlayerArt) -> String:
	return "%s%s" % [art.faction, art.triad]
