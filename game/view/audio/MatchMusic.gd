class_name MatchMusic
extends Node
## The in-match music of plan row M4, a child of AudioService that drives its MusicDeck: a
## playlist. Every available catalog track is ON unless the player switched it OFF (`set_off`);
## a match plays the ON tracks in a shuffled order, moving on after `MusicCatalog.shuffle_loops`
## loops (or when a track that does not loop ends), never the same track twice in a row. With
## every track OFF it plays all of them; with none in the build, `battle` as before M4. `play_now`
## is the picker's PLAY: in a match that track plays now and the rotation goes on from it; outside
## one it is a preview with no rotation. Presentation only: the shuffle draws from its own
## `RandomNumberGenerator`, never from the sim's streams, and nothing here reads or writes sim
## state.

const FALLBACK: StringName = &"battle"
## A playback position this far behind the last one is a loop wrap (seconds).
const WRAP_S: float = 0.5

var _deck: MusicDeck
var _catalog: MusicCatalog
var _off: Dictionary[StringName, bool] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bag: Array[StringName] = []
var _last: StringName = &""
## The track this node started; empty while the match music is not running.
var _playing: StringName = &""
var _loops: int = 0
var _last_pos: float = 0.0


func setup(deck: MusicDeck, catalog: MusicCatalog) -> void:
	_deck = deck
	_catalog = catalog
	_rng.randomize()


## Tests: a fixed shuffle order.
func seed_for_tests(value: int) -> void:
	_rng.seed = value
	_bag.clear()


func is_running() -> bool:
	return not _playing.is_empty()


func playing() -> StringName:
	return _playing


## The tracks switched OFF (unknown ids are kept but match nothing). In a match, a track that
## goes OFF while it plays gives way to the next ON one.
func set_off(ids: Array[StringName]) -> void:
	_off.clear()
	for id: StringName in ids:
		_off[id] = true
	if is_running() and _off.has(_playing) and not _on_ids().is_empty():
		_next()


func is_on(id: StringName) -> bool:
	return not _off.has(id)


## Starts the music of a match with the next ON track of the shuffle.
func start() -> bool:
	return _next()


## Another track or a stop took the deck (the menu, a sting): the rotation ends.
func halt() -> void:
	_playing = &""


## The picker's PLAY: in a match the track plays now and the rotation goes on from it; outside a
## match it plays alone (a preview), with no rotation.
func play_now(id: StringName) -> bool:
	if is_running():
		return _play(id)
	var stream: AudioStream = _catalog.stream_for(id) if _catalog != null else null
	return stream != null and _deck.play_stream(id, stream)


func _process(_delta: float) -> void:
	if is_running():
		step()


## One check of the deck: a wrap counts a loop, a track that ended starts the next one.
func step() -> void:
	if _deck.current() != _playing:
		var ended: bool = _deck.current().is_empty()
		_playing = &""
		if ended:
			start()
		return
	var pos: float = _deck.front_position()
	if pos + WRAP_S < _last_pos:
		_loops += 1
		if _loops >= maxi(_catalog.shuffle_loops, 1):
			_next()
			return
	_last_pos = pos


## The available tracks that are ON, in catalog order; all of them when every one is OFF.
func _on_ids() -> Array[StringName]:
	var all: Array[StringName] = []
	var on: Array[StringName] = []
	if _catalog != null:
		for track: MusicTrackDef in _catalog.available():
			all.append(track.id)
			if not _off.has(track.id):
				on.append(track.id)
	return on if not on.is_empty() else all


func _next() -> bool:
	var ids: Array[StringName] = _on_ids()
	if ids.is_empty():
		var took: bool = _deck.play(FALLBACK)
		_playing = FALLBACK if _deck.current() == FALLBACK else &""
		return took
	_bag = _bag.filter(func(id: StringName) -> bool: return ids.has(id))
	if _bag.is_empty():
		_bag = _shuffled(ids)
	if _bag[0] == _last:  # A PLAY or a changed list left the round's head on it.
		if _bag.size() > 1:
			_bag.push_back(_bag.pop_front())
		else:
			_bag = _shuffled(ids)
	return _play(_bag.pop_front())


## Fisher-Yates; a new round never opens with the track that closed the last one.
func _shuffled(ids: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = ids.duplicate()
	for i: int in range(out.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var held: StringName = out[i]
		out[i] = out[j]
		out[j] = held
	if out.size() > 1 and out[0] == _last:
		out[0] = out[out.size() - 1]
		out[out.size() - 1] = _last
	return out


func _play(id: StringName) -> bool:
	var stream: AudioStream = _catalog.stream_for(id) if _catalog != null else null
	if stream == null:
		return false
	var took: bool = _deck.play_stream(id, stream) or _deck.current() == id
	_playing = id if took else &""
	_last = id
	_loops = 0
	_last_pos = 0.0
	return took
