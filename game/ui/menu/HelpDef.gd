class_name HelpDef
extends Resource
## The player text of the How to play screen (ADR 0044 section 3), `data/help/how_to_play.tres`.

## The groups of the first level, in order; each `HelpSectionDef.group` is one of them.
const GROUPS: Array[StringName] = [&"controls", &"battle", &"base", &"match-menus"]

@export var sections: Array[HelpSectionDef] = []


## The entry with this id in any section, or null.
func entry(entry_id: StringName) -> HelpEntryDef:
	for section: HelpSectionDef in sections:
		for item: HelpEntryDef in section.entries:
			if item.id == entry_id:
				return item
	return null


## The sections of `group_id`, in file order.
func sections_of(group_id: StringName) -> Array[HelpSectionDef]:
	var out: Array[HelpSectionDef] = []
	for section: HelpSectionDef in sections:
		if section.group == group_id:
			out.append(section)
	return out
