extends RefCounted
## Crafted mission catalogs for the meta suites (plan P707). Not a test suite. The shipped catalog
## has no missions until the content rows, so the suites build their own: `per_chapter` missions in
## each of two chapters, Ironward (chapter 1) then Facet (chapter 2), with the ids of ADR 0056.


static func mission(chapter: int, place: int, side: StringName, par: int = 0) -> MissionDef:
	var def: MissionDef = MissionDef.new()
	def.id = MissionDef.id_for(chapter, place)
	def.chapter = chapter
	def.place = place
	def.side = side
	def.par_ticks = par
	return def


static func catalog(per_chapter: int, par: int = 0) -> MissionCatalog:
	var result: MissionCatalog = MissionCatalog.new()
	var chapters: Array[MissionChapterDef] = []
	for number: int in [1, 2]:
		var chapter: MissionChapterDef = MissionChapterDef.new()
		chapter.number = number
		chapter.side = MissionDef.SIDES[number - 1]
		var missions: Array[MissionDef] = []
		for place: int in range(1, per_chapter + 1):
			missions.append(mission(number, place, chapter.side, par))
		chapter.missions = missions
		chapters.append(chapter)
	result.chapters = chapters
	return result
