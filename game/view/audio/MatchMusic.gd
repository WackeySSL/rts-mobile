class_name MatchMusic
extends Node
## The in-match music of plan row M4, a child of AudioService that drives its MusicDeck. The
## player's choice is one catalog track, played looped, or `SHUFFLE` (the default): a shuffled
## order of every available track, moving on after `MusicCatalog.shuffle_loops` loops (or when a
## track that does not loop ends), never the same track twice in a row. With no track in the
## build the match plays `battle`, as before M4. Presentation only: the shuffle draws from its own
## `RandomNumberGenerator`, never from the sim's `DetRandom` streams, and nothing here reads or
## writes sim state.

const SHUFFLE: StringName = &"shuffle"
const FALLBACK: StringName = &"battle"
## A playback position this far behind the last one is a loop wrap (seconds).
const WRAP_S: float = 0.5

var choice: StringName = SHUFFLE

var _deck: MusicDeck
var _catalog: MusicCatalog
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


## Starts the music of a match: the chosen track, else the next one of the shuffle.
func start() -> bool:
	var fixed: StringName = _fixed()
	return _play(fixed) if not fixed.is_empty() else _next()


## Another track or a stop took the deck (the menu, a sting): the rotation ends.
func halt() -> void:
	_playing = &""


## A new choice. In a match it is heard at once; Shuffle keeps the current track and goes on
## from it.
func set_choice(id: StringName) -> void:
	choice = id
	if not is_running():
		return
	var fixed: StringName = _fixed()
	if not fixed.is_empty():
		_play(fixed)
	else:
		_loops = 0


## A track heard on its own (the picker's preview in the menu): no rotation.
func preview(id: StringName) -> bool:
	halt()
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
		if _fixed().is_empty() and _loops >= maxi(_catalog.shuffle_loops, 1):
			_next()
			return
	_last_pos = pos


## The chosen track when it is in the build, else empty (Shuffle).
func _fixed() -> StringName:
	if choice == SHUFFLE or _catalog == null or _catalog.find(choice) == null:
		return &""
	return choice


func _next() -> bool:
	var ids: Array[StringName] = []
	if _catalog != null:
		for track: MusicTrackDef in _catalog.available():
			ids.append(track.id)
	if ids.is_empty():
		var took: bool = _deck.play(FALLBACK)
		_playing = FALLBACK if _deck.current() == FALLBACK else &""
		return took
	if _bag.is_empty():
		_bag = _shuffled(ids)
	if _bag[0] == _last:  # A fixed track or a changed catalog left the round's head on it.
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
	var stream: AudioStream = _catalog.stream_for(id)
	if stream == null:
		return false
	var took: bool = _deck.play_stream(id, stream) or _deck.current() == id
	_playing = id if took else &""
	_last = id
	_loops = 0
	_last_pos = 0.0
	return took
