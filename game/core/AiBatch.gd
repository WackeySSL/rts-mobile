class_name AiBatch
extends RefCounted
## The AI Commands of one think slot, held until the job of the first tick after the slot's last
## think collects them, and the views of the slot's later seats until their tick (ADR 0038 section
## 1, ADR 0065, accepted). Pure data: no Node, no Resource, no rule. At most one slot is open, so
## one holder per match is enough; the runner's TickJob owns it.

## The Commands of the thinks, in think order and, inside a think, the order they were appended.
var commands: Array[Command] = []
## True from the tick that made the batch until the job that collects or drops it.
var pending: bool = false
## The microseconds the batch's views and thinks took, set by the job that ran them (0 until then).
var usec: int = 0
## The `usec` of the batch the last collect() took, 0 when it took none. The job stamps it into
## the snapshot of the tick that collects (ADR 0038 section 7).
var collected_usec: int = 0
## The threaded hand-off (ADR 0038 section 2). The job fills the two arrays with the due controllers
## and their views (same index), and `views_usec` with the time the views took, then posts the AI
## thread, which thinks into `commands` and sets `usec` to the sum. Both arrays are empty outside
## a batch in flight.
var turn_controllers: Array[AiController] = []
var turn_views: Array[PlayerView] = []
## The adapting seats' strength reads (ADR 0069), one per view (same index; null for a seat that
## adapts to nobody), made with the view and handed to the controller on the AI thread.
var turn_strengths: Array[SideStrength] = []
var views_usec: int = 0
## True from the hand-off to the AI thread until whoever takes its `ai_done` token first (the next
## job's collect, or the runner's wait_idle()) marks it done. Only the thread that takes the token
## reads or writes it, and the two never run at once (the runner waits for the job first).
var awaiting: bool = false
## The open think slot (ADR 0065 sections 1, 2 and 5; job-thread state, outside the World).
## `slot_mask`: one bit per controller index that has thought in the slot, 0 when no slot is open.
## `held`: the Commands of the slot's earlier thinks, kept until the landing tick. The `queued_*`
## arrays are the views built at the slot's start for the later ticks of the slot (same index):
## controller, the tick it thinks on, and the microseconds its view took to build.
var slot_mask: int = 0
var held: Array[Command] = []
var queued_controllers: Array[AiController] = []
var queued_views: Array[PlayerView] = []
var queued_strengths: Array[SideStrength] = []
var queued_tick: PackedInt32Array = PackedInt32Array()
var queued_usec: PackedInt32Array = PackedInt32Array()
## The build time of the views queued by the last build_views() (a slot start), and the build time
## carried in from the queue for the views handed off now, so a view built ahead is charged to the
## think it feeds (ADR 0065 section 6). `views_usec` stays the time of this tick's own views.
var ahead_usec: int = 0
var carried_usec: int = 0


## Drops a pending batch unsent: a restart's new World must not see the old match's Commands, and
## a match that has ended applies nothing more.
func clear() -> void:
	commands.clear()
	pending = false
	usec = 0
	collected_usec = 0
	views_usec = 0
	awaiting = false
	turn_controllers.clear()
	turn_views.clear()
	turn_strengths.clear()
	drop_slot()


## Drops the open slot unsent: the held Commands, the waiting views and the mask.
func drop_slot() -> void:
	slot_mask = 0
	held.clear()
	queued_controllers.clear()
	queued_views.clear()
	queued_strengths.clear()
	queued_tick.clear()
	queued_usec.clear()
	ahead_usec = 0
	carried_usec = 0


## Takes the pending batch's Commands into the slot, and when the slot `lands` moves the slot's
## Commands (earlier thinks first) to the end of `out` (after the human's) and closes it. A batch
## collected after the match's end (`ended`) is dropped with the whole slot: not stamped, not
## recorded, not counted. Returns how many Commands went to `out`. A tick with no batch reads
## `collected_usec` 0; a batch reads its `usec` whether the slot lands or holds (ADR 0065 s6).
func collect(out: Array[Command], ended: bool, lands: bool = true) -> int:
	collected_usec = 0
	if ended:
		commands.clear()
		pending = false
		usec = 0
		drop_slot()
		return 0
	if pending:
		held.append_array(commands)
		collected_usec = usec
		commands.clear()
		pending = false
		usec = 0
	if not lands:
		return 0
	var moved: int = held.size()
	out.append_array(held)
	held.clear()
	slot_mask = 0
	return moved
