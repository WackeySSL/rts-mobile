extends MatchSnapshot
## A snapshot whose free takes `FREE_USEC` of wall time (a busy wait in its predelete), for the
## discard timing of TickJob.

const FREE_USEC: int = 3_000


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		var from: int = Time.get_ticks_usec()
		while Time.get_ticks_usec() - from < FREE_USEC:
			pass
