class_name MapPreview
extends RefCounted
## The map select's picture of a map (P666b), built from the scenario's data alone, with no sim: a
## top-down image of the map's terrain cells in the minimap's colours (`TerrainPalette`, the table
## behind `MapView.colors`; high ground lighter and cliffs darker, from the map's `heights`), and
## each player's start (its first spawn) marked in the team colour of the scenario's
## `team_triads`. Presentation only: it reads a `ScenarioDef` and never touches
## `game/sim` state. Marks differ in shape as well as colour (touch-ui-rules: never colour alone):
## player 1 is a square, every other player a plus, both with a one-cell ink outline.
## One picture is built per scenario file and kept (`texture_for`), so switching maps is instant.
## A generated map (ADR 0055 section 13, P695b) is drawn from the map `GeneratedMatch` makes for its
## spec, kept per map code and template (`texture_for_spec`): the same code again costs nothing.
## A spec that is refused or makes no map shows the template's own picture.
## It lives in game/view beside `MinimapImage`: it draws a picture of the map, whose colours are
## the map's and the teams' (not the menu theme's), so `game/ui`'s theme-only rule does not apply.

const PX_PER_CELL: int = 4  ## Texels per map cell.
const MARK_RADIUS: int = 3  ## Cells from the start cell to the edge of a mark.
const OUTLINE: int = 1  ## Cells of ink round a mark.
const INK: Color = Color("0B0D10")
const FIRST_PLAYER: int = 1
## The briefing's quiet ground (`quiet`): brightness, contrast and saturation factors.
const QUIET_BRIGHTNESS: float = 0.62
const QUIET_CONTRAST: float = 0.75
const QUIET_SATURATION: float = 0.55

## The generated pictures kept at most (the oldest goes first): each "New map" is a new code.
const SPEC_KEPT_MAX: int = 12

static var _images: Dictionary[String, Image] = {}
static var _textures: Dictionary[String, ImageTexture] = {}
## Keys of the generated pictures in `_textures`, oldest first.
static var _spec_keys: Array[String] = []
## Keys (as in `_textures`) of specs that were refused or made no map, so asking again is free.
static var _refused: Dictionary[String, bool] = {}


## The kept image of the scenario file at `path` (built on first ask), null when the file has no
## map to show.
static func image_for(path: String) -> Image:
	if not _images.has(path):
		var scenario: ScenarioDef = (
			(load(path) as ScenarioDef) if ResourceLoader.exists(path) else null
		)
		var image: Image = build(scenario) if scenario != null else null
		if image == null:
			return null
		_images[path] = image
	return _images[path]


## The kept texture of the scenario file at `path`, null when it has no map to show.
static func texture_for(path: String) -> ImageTexture:
	if not _textures.has(path):
		var image: Image = image_for(path)
		if image == null:
			return null
		_textures[path] = ImageTexture.create_from_image(image)
	return _textures[path]


## The kept texture of the map `spec` makes in the template at `path` (the side pairing sets the
## team colours), built on first ask. Null for a null spec or a template with no map; the
## template's own picture (`texture_for`) when the spec cannot be written as a code, is refused or
## makes no map.
static func texture_for_spec(path: String, spec: MapSpec) -> ImageTexture:
	var code: String = MapCode.encode(spec) if spec != null else ""
	if code.is_empty():
		return texture_for(path)
	var key: String = "%s@%s" % [code, path]
	if _refused.has(key):
		return texture_for(path)
	if not _textures.has(key):
		var image: Image = _spec_image(path, spec)
		if image == null:
			if _refused.size() >= SPEC_KEPT_MAX:
				_refused.clear()
			_refused[key] = true
			return texture_for(path)
		while _spec_keys.size() >= SPEC_KEPT_MAX:
			var oldest: String = _spec_keys.pop_front()
			_textures.erase(oldest)
		_spec_keys.append(key)
		_textures[key] = ImageTexture.create_from_image(image)
	return _textures[key]


## Whether `spec` makes a map in the template at `path` (P698): its picture is built (and kept) on
## the first ask, so the map select's check costs nothing more than its picture.
static func makes_map(path: String, spec: MapSpec) -> bool:
	var code: String = MapCode.encode(spec) if spec != null else ""
	if code.is_empty() or not ResourceLoader.exists(path):
		return false
	if _refused.has("%s@%s" % [code, path]):
		return false
	texture_for_spec(path, spec)
	return _textures.has("%s@%s" % [code, path])


## Drops the kept pictures (tests).
static func forget() -> void:
	_images.clear()
	_textures.clear()
	_spec_keys.clear()
	_refused.clear()


static func _spec_image(path: String, spec: MapSpec) -> Image:
	if not ResourceLoader.exists(path):
		return null
	var template: ScenarioDef = load(path) as ScenarioDef
	var played: ScenarioDef = GeneratedMatch.scenario_for(template, spec)
	return build(played) if played != null else null


## The picture of `scenario`: PX_PER_CELL texels per cell, null for a scenario with no map rows or
## no terrain set.
## `marked` false leaves the starts out (the mission briefing draws its own labelled ones, P709).
static func build(scenario: ScenarioDef, marked: bool = true) -> Image:
	var map: MapDef = scenario.map
	if map == null or map.terrain == null:
		return null
	var size: Vector2i = map.size_tiles()
	if size.x <= 0 or size.y <= 0:
		return null
	var by_symbol: Dictionary[String, Color] = {}
	for def: TerrainDef in map.terrain.terrains:
		by_symbol[def.symbol] = TerrainPalette.colour(def.id)
	var image: Image = Image.create(
		size.x * PX_PER_CELL, size.y * PX_PER_CELL, false, Image.FORMAT_RGBA8
	)
	# No World here: the levels come from the map's data, as the sim derives them (`MapRelief`).
	var height: PackedByteArray = (
		MapRelief.derive(MapRelief.levels(map), size.x, size.y)
		if not map.heights.is_empty()
		else PackedByteArray()
	)
	for y: int in size.y:
		var row: String = map.rows[y]
		for x: int in mini(row.length(), size.x):
			var colour: Color = by_symbol.get(row[x], TerrainPalette.MISSING)
			if not height.is_empty():
				colour = TerrainPalette.shade(colour, height[y * size.x + x])
			image.fill_rect(
				Rect2i(x * PX_PER_CELL, y * PX_PER_CELL, PX_PER_CELL, PX_PER_CELL), colour
			)
	var found: Dictionary[int, Vector2i] = {}
	if marked:
		found = starts(scenario)
	for owner: int in found:
		_mark(image, found[owner], owner, mark_colour(scenario, owner))
	return image


## A quieter copy of `image` for the mission briefing (P709): dimmer, flatter and less saturated,
## so the briefing's markers stand out while water and high ground still read as such.
static func quiet(image: Image) -> Image:
	var copy: Image = image.duplicate() as Image
	copy.adjust_bcs(QUIET_BRIGHTNESS, QUIET_CONTRAST, QUIET_SATURATION)
	return copy


## A copy of `image` with each of `areas` (tile rects) outlined: a one-cell ink edge with the
## markers' light stroke inside it (MissionMarkers' look), for the mission briefing (P709). The
## kept picture is never drawn on.
@warning_ignore("integer_division")
static func with_areas(image: Image, areas: Array[Rect2i]) -> ImageTexture:
	var copy: Image = image.duplicate() as Image
	var px: int = PX_PER_CELL
	for area: Rect2i in areas:
		var outer: Rect2i = Rect2i(area.position * px, area.size * px).grow(px)
		_frame(copy, outer, px, INK)
		_frame(copy, outer.grow(-px), maxi(px / 2, 1), MissionMarkers.COLOUR)
	return ImageTexture.create_from_image(copy)


## A hollow rect of `width` px round the inside of `rect`, clipped to the image.
static func _frame(image: Image, rect: Rect2i, width: int, colour: Color) -> void:
	var bounds: Rect2i = Rect2i(Vector2i.ZERO, image.get_size())
	for edge: Rect2i in [
		Rect2i(rect.position, Vector2i(rect.size.x, width)),
		Rect2i(rect.position + Vector2i(0, rect.size.y - width), Vector2i(rect.size.x, width)),
		Rect2i(rect.position, Vector2i(width, rect.size.y)),
		Rect2i(rect.position + Vector2i(rect.size.x - width, 0), Vector2i(width, rect.size.y)),
	]:
		var clipped: Rect2i = edge.intersection(bounds)
		if clipped.has_area():
			image.fill_rect(clipped, colour)


## The mid tone of the triad player `owner` wears in `scenario` (the minimap's own rule).
static func mark_colour(scenario: ScenarioDef, owner: int) -> Color:
	var triad: Array = WorldSort.TRIADS[WorldSort.triad_index(scenario.team_triads, owner)]
	return Color(triad[1])


## The tone (0 light, 1 mid, 2 dark) of the team colour `WorldSort.TRIADS[index]` at `alpha`: what a
## menu tile paints behind a side (the Skirmish picker, NS13b).
static func triad_colour(index: int, tone: int, alpha: float = 1.0) -> Color:
	return Color(str(WorldSort.TRIADS[index][tone]), alpha)


## The start cell of every player the picture marks: owner to its cell, its first spawn. A mission's
## spawn in a captive site's groups (holding, guard, captives) or a hidden objective's group is
## never a start: it would show an unfound site (ADR 0056 section 14).
static func starts(scenario: ScenarioDef) -> Dictionary[int, Vector2i]:
	var secret: Dictionary[StringName, bool] = _secret_groups(scenario.mission)
	var found: Dictionary[int, Vector2i] = {}
	for spawn: SpawnDef in scenario.spawns:
		if spawn.owner < FIRST_PLAYER or found.has(spawn.owner) or secret.has(spawn.group):
			continue
		found[spawn.owner] = spawn.origin_tile
	return found


## The groups of `rules` whose places the start must not tell (none without a mission).
static func _secret_groups(rules: MissionRulesDef) -> Dictionary[StringName, bool]:
	var secret: Dictionary[StringName, bool] = {}
	if rules == null:
		return secret
	for captive: MissionCaptiveDef in rules.captives:
		for id: StringName in [captive.holding_group, captive.guard_group, captive.group]:
			secret[id] = true
	for objective: MissionObjectiveDef in rules.objectives:
		if objective.starts_hidden:
			secret[objective.group] = true
	secret.erase(&"")  # A spawn in no group is always a start.
	return secret


static func _mark(image: Image, cell: Vector2i, owner: int, colour: Color) -> void:
	var reach: int = MARK_RADIUS + OUTLINE
	_shape(image, cell, reach, owner, INK)
	_shape(image, cell, MARK_RADIUS, owner, colour)


## A square (player 1) or a plus (the others) of `reach` cells round `cell`.
static func _shape(image: Image, cell: Vector2i, reach: int, owner: int, colour: Color) -> void:
	var px: int = PX_PER_CELL
	var middle: Vector2i = cell * px
	var full: int = (reach * 2 + 1) * px
	if owner == FIRST_PLAYER:
		image.fill_rect(Rect2i(middle - Vector2i.ONE * reach * px, Vector2i.ONE * full), colour)
		return
	var arm: int = px * (1 + (reach - MARK_RADIUS))  # The plus is 3 cells thick, 5 with outline.
	image.fill_rect(
		Rect2i(middle + Vector2i(-reach * px, -arm), Vector2i(full, arm * 2 + px)), colour
	)
	image.fill_rect(
		Rect2i(middle + Vector2i(-arm, -reach * px), Vector2i(arm * 2 + px, full)), colour
	)
