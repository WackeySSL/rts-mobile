extends GdUnitTestSuite
## B17: the atlas a suite's cache (`tests/ui/support/atlas_cache.gd`) shares between matches. It
## outlives the match that baked it (an IsoAtlas is a RefCounted, and nothing on the way out of a
## match frees its pages), the next match draws with it unchanged, a different input is a new
## bake, and the cache holds two atlases at most. This suite sets the hook by hand, not through
## `begin`, so it never asserts its own bake count.

const AtlasCache: GDScript = preload("res://tests/ui/support/atlas_cache.gd")
const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")

var _cache: RefCounted
var _main: Node


func before_test() -> void:
	MenuRig.begin()
	_cache = AtlasCache.new()
	WorldSort.bake_through = _cache.through


func after_test() -> void:
	WorldSort.bake_through = Callable()
	MenuRig.end()
	if is_instance_valid(_main):
		_main.free()
	_main = null


func test_a_hit_after_its_match_is_freed_draws_the_same_pages() -> void:
	_main = await MatchRig.open(self)
	var first: IsoAtlas = _sort().atlas
	var rids: Array[RID] = _rids(first)
	var sizes: Array[Vector2i] = _sizes(first)
	_main.free()
	await await_idle_frame()
	_main = await MatchRig.open(self)
	await await_idle_frame()  # A frame drawn with the shared pages.
	assert_object(_sort().atlas).is_same(first)
	assert_array(_rids(first)).is_equal(rids)
	assert_array(_sizes(first)).is_equal(sizes)
	for rid: RID in rids:
		assert_bool(rid.is_valid()).is_true()
	assert_int(_cache.bakes).is_equal(1)
	assert_int(_cache.hits).is_equal(1)


func test_another_scenario_is_a_new_bake() -> void:
	_main = await MatchRig.open(self)
	var derrick: IsoAtlas = _sort().atlas
	_main.free()
	_main = await MatchRig.open(self, MatchRig.LUMEN)
	assert_object(_sort().atlas).is_not_same(derrick)
	assert_int(_cache.bakes).is_equal(2)


func test_the_cache_holds_two_atlases_and_drops_the_least_recent() -> void:
	var built: Array[IsoAtlas] = []
	var build: Callable = func() -> IsoAtlas:
		built.append(IsoAtlas.new())
		return built.back()
	var a: IsoAtlas = _cache.through("a", build)
	var b: IsoAtlas = _cache.through("b", build)
	assert_object(_cache.through("a", build)).is_same(a)  # Now b is the least recent.
	_cache.through("c", build)
	assert_object(_cache.through("a", build)).is_same(a)
	assert_object(_cache.through("b", build)).is_not_same(b)  # Dropped, built again.
	assert_int(_cache.bakes).is_equal(4)
	assert_int(_cache.hits).is_equal(2)


## Each input the key cannot name makes the bake uncacheable; each one it names changes it.
func test_the_key_names_each_input_or_is_empty() -> void:
	var sort: WorldSort = auto_free(WorldSort.new())
	sort._key = "art"
	var plain: String = sort._cache_key()
	assert_str(plain).is_not_empty()
	sort.bake_scale = 0.5
	assert_str(sort._cache_key()).is_not_equal(plain)
	sort.bake_scale = 1.0
	sort.wall_shade += 1
	assert_str(sort._cache_key()).is_not_equal(plain)
	sort.wall_shade -= 1
	sort._key = "other art"
	assert_str(sort._cache_key()).is_not_equal(plain)
	sort._key = "art"
	assert_str(sort._cache_key()).is_equal(plain)
	sort.extra_sheets = [IsoSheetDef.new()]
	assert_str(sort._cache_key()).is_empty()
	sort.extra_sheets = []
	sort.neutral_path = "res://elsewhere.tres"
	assert_str(sort._cache_key()).is_empty()
	sort.neutral_path = IsoAtlas.NEUTRAL_SHEET
	sort.mark_path = "res://elsewhere.tres"
	assert_str(sort._cache_key()).is_empty()
	sort.mark_path = IsoAtlas.MARK_SHEET
	var walls: WallLayer = auto_free(WallLayer.new())
	sort.wall_loader = walls.load_pieces  # The shipped loader (an instance method): cached.
	assert_str(sort._cache_key()).is_equal(plain)
	sort.wall_loader = func(_look: StringName) -> Dictionary: return {}
	assert_str(sort._cache_key()).is_empty()


func test_without_the_hook_every_bake_is_real() -> void:
	WorldSort.bake_through = Callable()
	_main = await MatchRig.open(self)
	var first: IsoAtlas = _sort().atlas
	_main.free()
	_main = await MatchRig.open(self)
	assert_object(_sort().atlas).is_not_same(first)
	assert_int(_cache.bakes).is_equal(0)


func _sort() -> WorldSort:
	return _main.get_node("WorldSort") as WorldSort


static func _rids(atlas: IsoAtlas) -> Array[RID]:
	var found: Array[RID] = []
	for texture: Texture2D in atlas.textures():
		found.append(texture.get_rid())
	return found


static func _sizes(atlas: IsoAtlas) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for texture: Texture2D in atlas.textures():
		found.append(Vector2i(texture.get_width(), texture.get_height()))
	return found
