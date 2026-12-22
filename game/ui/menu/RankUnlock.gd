class_name RankUnlock
extends RefCounted
## What a rank opens, in words (row 273): a row of `ProgressionDef.unlocks` ({rank, kind, id}) as
## the map's own name or "Hard opponent", and as the result screen's news of it. Static; the words
## are `RankText`'s, the level names `MapSelectText`'s.


## What `row` opens: "River Valley", "Hard opponent". Empty for an empty row.
static func words(row: Dictionary, maps: MapCatalog) -> String:
	if row.is_empty():
		return ""
	if row[&"kind"] == &"map":
		return _map(row, maps)
	return _tr(RankText.OPPONENT) % _level(row)


## The news that `row` is open now: "New map open: River Valley", "New opponent open: Hard".
static func news(row: Dictionary, maps: MapCatalog) -> String:
	if row.is_empty():
		return ""
	if row[&"kind"] == &"map":
		return _tr(RankText.NEW_MAP) % _map(row, maps)
	return _tr(RankText.NEW_OPPONENT) % _level(row)


static func _map(row: Dictionary, maps: MapCatalog) -> String:
	var id: StringName = row[&"id"] as StringName
	var title: String = maps.title(id) if maps != null else ""
	return title if title != "" else str(id)


static func _level(row: Dictionary) -> String:
	MapSelectText.register()
	var id: StringName = row[&"id"] as StringName
	var word: StringName = MapSelect.LEVEL_TEXT.get(id, &"") as StringName
	return _tr(word).capitalize() if word != &"" else str(id)


static func _tr(key: StringName) -> String:
	RankText.register()
	return TranslationServer.translate(key)
