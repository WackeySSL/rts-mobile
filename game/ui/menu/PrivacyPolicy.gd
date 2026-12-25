class_name PrivacyPolicy
extends RefCounted
## The privacy policy's text for the game (row 285): the packed copy of
## `docs/store/privacy-policy.md`, the page on our website (a test keeps the two byte-equal), cut
## into the blocks a `PagedText` shows. It reads the few Markdown marks that page uses: one `#`
## title (the screen has its own), `##` headings, `- ` lists, `**bold**`, and paragraphs whose lines
## are joined for the phone.

const PATH: String = "res://assets/legal/privacy-policy.md"
const MISSING: String = "The privacy policy is not packed with this build."
const BULLET: String = "\u2022 "


static func text() -> String:
	return FileAccess.get_file_as_string(PATH) if FileAccess.file_exists(PATH) else MISSING


## One block per paragraph (or list), in order, the first under a heading carrying its title: so a
## page ends between paragraphs, not inside one. A list joins the sentence that opens it with a
## colon.
static func blocks(markdown: String) -> Array[PagedText.Block]:
	var out: Array[PagedText.Block] = []
	var title: String = ""
	var open: bool = false  # The last block still takes lines.
	for raw: String in markdown.replace("\r\n", "\n").split("\n"):
		var line: String = raw.strip_edges().replace("**", "")
		var item: bool = line.begins_with("- ")
		if line.is_empty() or line.begins_with("#"):
			open = false
			if line.begins_with("## "):
				title = line.trim_prefix("## ")
			continue
		if item:
			line = BULLET + line.trim_prefix("- ")
			open = open or (not out.is_empty() and out[-1].body.ends_with(":"))
		if open:
			out[-1].body += ("\n" if item else " ") + line
		else:
			out.append(PagedText.Block.new(title, line))
			title = ""
			open = true
	return out
