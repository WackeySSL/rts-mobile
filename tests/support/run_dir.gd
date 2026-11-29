extends RefCounted
## Test support: a `user://` folder that belongs to one run of one suite, so two runs in the same
## container (two worktrees, two sessions) never share a path. The name carries the process id and
## the microsecond clock; neither is sim code. `make` creates the folder, `remove` deletes it with
## everything below it.


static func make(suite: String) -> String:
	var dir: String = "user://%s_%d_%d" % [suite, OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


## Deletes `dir`, its files and its subfolders; a missing folder is fine.
static func remove(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		remove(dir.path_join(sub))
	for file_name: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file_name))
	DirAccess.remove_absolute(dir)
