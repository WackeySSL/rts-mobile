class_name PagedView
extends Container
## What `MenuScreen.bind_pager` needs of a paged body (ADR 0066 section 6): a room to fill, a page
## to turn and a `page_changed` word for the footer's "n / N". `PagedList` (fixed-height rows) and
## `PagedText` (flowed text) are the two kinds.

signal page_changed(page: int, pages: int)

## Height (px) the screen uses above and below the body inside the same room: taken off the room.
var reserved_px: float = 0.0


## The room the body may use, in px (the screen's measured width and the height under its title).
func set_room(_room: Vector2) -> void:
	pass


## Turns by `step` pages, held at the first and the last.
func go(_step: int) -> void:
	pass
