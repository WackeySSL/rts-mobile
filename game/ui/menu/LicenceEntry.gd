class_name LicenceEntry
extends RefCounted
## One row of the Licences screen (ADR 0043 section 7): a title for its button and the full text.
## A `credit` row belongs on the CREDITS tab (the game's own art and audio, the CC BY lines and the
## AI notes), any other on the LICENCES tab (ADR 0066, plan row NS18).

var title: String = ""
var text: String = ""
var credit: bool = false


static func make(entry_title: String, entry_text: String, is_credit: bool = false) -> LicenceEntry:
	var entry: LicenceEntry = LicenceEntry.new()
	entry.title = entry_title
	entry.text = entry_text
	entry.credit = is_credit
	return entry
