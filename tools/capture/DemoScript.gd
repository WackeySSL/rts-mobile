class_name DemoScript
extends Resource
## A demo script for the capture director (plan row C1, ADR 0058 section 6): the match (scenario,
## seed, the computer on both seats at one level), the view flags, the shape, the camera keys and
## the still ticks; from row V1 the scripted orders (DemoCommand), the overlay cards (DemoCard) and
## the golden hash. One `.tres` under `tools/capture/demos/` per shot or cut. Tools only: nothing
## in the game loads it, and every export preset leaves `tools/capture/` out.

const SHAPE_WIDE: StringName = &"wide"
const SHAPE_TALL: StringName = &"tall"
## The frame size of each shape (16:9 and 9:16, the store's 1080p).
const SIZES: Dictionary[StringName, Vector2i] = {
	SHAPE_WIDE: Vector2i(1920, 1080), SHAPE_TALL: Vector2i(1080, 1920)
}

@export var title: String = ""
@export var scenario: ScenarioDef
@export var match_seed: int = 7
## The computer on player 1 and player 2, in that order: two AiDef files. Not `Array[AiDef]`: an
## exported typed default holding a game script can leak at exit in an export (MatchRunner's note).
@export var seats: Array[Resource] = []
@export var level: AiDifficultyDef
## Every view layer shows both sides; the camera is an observer.
@export var reveal_enemies: bool = true
@export var show_hud: bool = false
@export var show_fog: bool = false
@export var shape: StringName = SHAPE_WIDE
## The last tick: a movie ends here, and no key or still may lie after it.
@export var end_tick: int = 900
## The ticks still mode (`--out`) saves a PNG at, in order.
@export var stills: PackedInt32Array = PackedInt32Array()
## In tick order; the first is where the camera starts.
## The three lists below hold CameraKey, DemoCommand and DemoCard resources but are exported as
## `Array[Resource]`, as `seats` is: an exported typed default that holds a script stays in a
## cache GDScript::clear() leaves alone and leaks hundreds of scripts at exit (MatchRunner's note;
## it broke a CI shard). `problems()` checks each entry's type.
@export var camera_keys: Array[Resource] = []
## Scripted orders in tick order (row V1); the computer keeps playing both seats around them.
@export var commands: Array[Resource] = []
## Lower-third cards (row V1).
@export var cards: Array[Resource] = []
## The video's own cards (row V3, VideoCard): the wordmark, the title, the tagline, the end card
## and the captions, drawn by CardLayer over (or, for the wordmark and the end card, instead of)
## the gameplay.
@export var video_cards: Array[Resource] = []
## The runner's last hash at `end_tick`, played headless (tests/tools/test_demo_golden.gd); 0 = no
## golden yet. A sim PR that moves it re-pins it headless (the test's failure message names how).
@export var golden_hash: int = 0


## Loads the script at `path`: {"demo": the DemoScript or null, "problems": what is wrong}. The
## demo is null when the file is missing, is not a DemoScript or has problems. Pure: it prints
## nothing (the director does).
static func load_script(path: String) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {"demo": null, "problems": PackedStringArray(["no file at " + path])}
	var demo: DemoScript = load(path) as DemoScript
	if demo == null:
		return {"demo": null, "problems": PackedStringArray([path + " is not a DemoScript"])}
	var found: PackedStringArray = demo.problems()
	return {"demo": demo if found.is_empty() else null, "problems": found}


## What makes the script unplayable; empty when it is fine.
func problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if scenario == null:
		found.append("no scenario")
	if seats.size() != 2 or not (seats[0] is AiDef and seats[1] is AiDef):
		found.append("seats must name the computer (an AiDef) for player 1 and player 2")
	if level == null:
		found.append("no level")
	if not SIZES.has(shape):
		found.append("shape %s is not wide or tall" % shape)
	if end_tick <= 0:
		found.append("end_tick must be above 0")
	if camera_keys.is_empty():
		found.append("no camera key")
	var last: int = -1
	for entry: Resource in camera_keys:
		var key: CameraKey = entry as CameraKey
		if key == null:
			found.append("a camera key is empty or not a CameraKey")
			continue
		if key.tick <= last:
			found.append("camera key at tick %d is not after %d" % [key.tick, last])
		if key.tick > end_tick:
			found.append("camera key at tick %d is after end_tick" % key.tick)
		if key.zoom <= 0.0 or key.zoom_tall < 0.0:
			found.append("camera key at tick %d has no zoom" % key.tick)
		last = key.tick
	var previous: int = -1
	for tick: int in stills:
		if tick <= previous or tick > end_tick:
			found.append("still at tick %d is out of order or after end_tick" % tick)
		previous = tick
	var order_tick: int = 0
	for entry: Resource in commands:
		var order: DemoCommand = entry as DemoCommand
		if order == null:
			found.append("a command is empty or not a DemoCommand")
			continue
		found.append_array(order.problems())
		if order.tick < order_tick or order.tick > end_tick:
			found.append("command at tick %d is out of order or after end_tick" % order.tick)
		order_tick = order.tick
	for entry: Resource in cards:
		var card: DemoCard = entry as DemoCard
		if card == null or card.from_tick >= card.to_tick or card.to_tick > end_tick + 1:
			found.append("a card has no ticks inside the script")
		elif card.title.is_empty() and card.line.is_empty():
			found.append("the card at tick %d has no text" % card.from_tick)
	for entry: Resource in video_cards:
		var video_card: VideoCard = entry as VideoCard
		if video_card == null:
			found.append("a video card is empty or not a VideoCard")
		else:
			found.append_array(video_card.problems(end_tick))
	found.append_array(_full_frame_overlaps())
	if scenario != null:
		var size: Vector2i = scenario.map_size_tiles
		for entry: Resource in camera_keys:
			var key: CameraKey = entry as CameraKey
			if key != null and not Rect2i(Vector2i.ZERO, size).has_point(key.cell):
				found.append("camera key at tick %d aims off the map" % key.tick)
		for entry: Resource in commands:
			var order: DemoCommand = entry as DemoCommand
			if order != null and not Rect2i(Vector2i.ZERO, size).has_point(order.cell):
				found.append("command at tick %d aims off the map" % order.tick)
	return found


## A card drawn over a full-frame card (the wordmark or the end card) would cover the brand: each
## card whose ticks overlap a full-frame card's is a problem.
func _full_frame_overlaps() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for full_entry: Resource in video_cards:
		var full: VideoCard = full_entry as VideoCard
		if full == null or not VideoCard.FULL_FRAME.has(full.kind):
			continue
		for entry: Resource in video_cards:
			var card: VideoCard = entry as VideoCard
			if card == null or card == full:
				continue
			if card.from_tick < full.to_tick and full.from_tick < card.to_tick:
				found.append(
					(
						"the %s card at tick %d overlaps the full-frame %s card at tick %d"
						% [card.kind, card.from_tick, full.kind, full.from_tick]
					)
				)
	return found


## The camera at a fractional tick (a tick plus the runner's alpha) in `in_shape`: the centre in
## world px and the zoom. Before the first key it holds the first, after the last the last.
func camera_at(tick: float, in_shape: StringName) -> Dictionary:
	var before: CameraKey = camera_keys[0] as CameraKey
	var after: CameraKey = before
	for entry: Resource in camera_keys:
		var key: CameraKey = entry as CameraKey
		after = key
		if float(key.tick) > tick:
			break
		before = key
	var weight: float = 0.0
	if after != before:
		var span: float = float(after.tick - before.tick)
		weight = ease(clampf((tick - float(before.tick)) / span, 0.0, 1.0), after.ease_curve)
	var from: Vector2 = cell_px(before.cell)
	return {
		"centre": from.lerp(cell_px(after.cell), weight),
		"zoom": lerpf(before.zoom_for(in_shape), after.zoom_for(in_shape), weight),
	}


## The cards that show at `tick`, in script order.
func cards_at(tick: int) -> Array[DemoCard]:
	var shown: Array[DemoCard] = []
	for entry: Resource in cards:
		var card: DemoCard = entry as DemoCard
		if card.shows_at(tick):
			shown.append(card)
	return shown


## The middle of `cell` in world px (1 tile = 1000 sim units).
static func cell_px(cell: Vector2i) -> Vector2:
	return IsoProjection.ground_to_px(cell.x * 1000 + 500, cell.y * 1000 + 500)
