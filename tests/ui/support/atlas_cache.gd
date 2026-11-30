extends RefCounted
## B17: a suite that builds a match per case bakes the sorted world's atlas once per distinct input
## (`WorldSort._cache_key`: art ids, faction and triad per player, neutral and select sheets, wall
## look, bake scale, wall shade) per suite run, not once per case. Not a suite.
## `begin()` in the suite's `before()` sets `WorldSort.bake_through`; `end(self, max_bakes)` in its
## `after()` clears it, logs the bakes, the hits and the peak bytes held, and asserts the bakes.
## The scan (tests/project/test_atlas_cache_scan.gd) keeps it out of the suites that check the bake
## itself or count objects, orphans or RIDs within a case, and checks each `begin` has its `end`.

## Two atlases at most (a lesson-outer, profile-inner loop needs one; a beat list across lessons
## two): one atlas is two pages of up to 4096 x 4096.
const CAP: int = 2

static var _active: RefCounted = null  ## The cache of the running suite, null between suites.

var bakes: int = 0  ## Atlases built (a miss).
var hits: int = 0  ## Atlases handed back.
var peak_bytes: int = 0  ## The most the held atlases' pages took at once (RGBA8).
var _order: Array[String] = []  ## The held keys, the least recent first.
var _held: Dictionary[String, IsoAtlas] = {}


## The cache on, for the suite about to run. A cache left on by a suite without `end` fails here.
static func begin() -> void:
	if _active != null:
		push_error("AtlasCache: the last suite did not call end()")
	var cache: RefCounted = new()
	_active = cache
	WorldSort.bake_through = cache.through


## The cache off and empty; logs it and asserts `suite` baked at most `max_bakes` atlases.
static func end(suite: GdUnitTestSuite, max_bakes: int) -> void:
	var cache: RefCounted = _active
	_active = null
	WorldSort.bake_through = Callable()
	if cache == null:
		suite.fail("AtlasCache: end() without begin()")
		return
	var name: String = suite.get_script().resource_path.get_file()
	print(
		(
			"atlas_cache %s: %d bakes, %d hits, peak %d bytes"
			% [name, cache.bakes, cache.hits, cache.peak_bytes]
		)
	)
	(
		suite
		. assert_int(cache.bakes)
		. override_failure_message(
			"%s baked %d atlases, at most %d expected" % [name, cache.bakes, max_bakes]
		)
		. is_less_equal(max_bakes)
	)


## The cache of the running suite, null between suites.
static func active() -> RefCounted:
	return _active


## The atlas of `key`: the held one, else `build`'s, held in place of the least recent.
func through(key: String, build: Callable) -> IsoAtlas:
	if _held.has(key):
		hits += 1
		_order.erase(key)
		_order.append(key)
		return _held[key]
	bakes += 1
	var made: IsoAtlas = build.call()
	_held[key] = made
	_order.append(key)
	while _order.size() > CAP:
		_held.erase(_order.pop_front())
	var held_bytes: int = 0
	for atlas: IsoAtlas in _held.values():
		held_bytes += bytes_of(atlas)
	peak_bytes = maxi(peak_bytes, held_bytes)
	return made


## The pages of `atlas` in bytes, at four per texel.
static func bytes_of(atlas: IsoAtlas) -> int:
	var total: int = 0
	for texture: Texture2D in atlas.textures():
		total += texture.get_width() * texture.get_height() * 4
	return total
