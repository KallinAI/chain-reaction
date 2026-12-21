extends RefCounted
## Writes one JSON object per line for a single stage run:
##   user://runs/R-0007_nw1_20261128-140312.jsonl   (dev runs go to user://runs_dev)
## The first line is "start" (seed, squad snapshot, generated waves) and the last is "end".
## Every player action is logged with the simulation tick it happened on, so
## `godot --path . -- --replay=R-0007` can re-run the stage exactly.
## Also appends a one-line summary per run to <runs_dir>/index.jsonl.

var run_id := ""
var path := ""
var _file: FileAccess
var _dir := ""
var _browser_logs: JavaScriptObject


func open(id: String, stage_id: String) -> void:
	run_id = id
	_dir = Game.runs_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var stamp := Time.get_datetime_string_from_system(false, false).replace("-", "").replace(":", "").replace("T", "-")
	path = "%s/%s_%s_%s.jsonl" % [_dir, id, stage_id, stamp]
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_error("Could not open run log %s: %s" % [path, FileAccess.get_open_error()])
	if OS.has_feature("web") and Game.persist:
		_browser_logs = JavaScriptBridge.get_interface("VanillaKRunLogs")


## Called by the battle for every event. `tick` is the fixed 1/60s simulation step.
func write(tick: int, time: float, wave: int, ev: String, data: Dictionary) -> void:
	if _file == null:
		return
	var line := {"tick": tick, "t": snappedf(time, 0.01), "w": wave, "ev": ev}
	line.merge(data)
	var serialized := JSON.stringify(line)
	_file.store_line(serialized)
	_file.flush()
	if _browser_logs != null:
		_browser_logs.record(serialized)


func close(summary: Dictionary) -> void:
	if _file == null:
		return
	_file.close()
	_file = null
	var idx := FileAccess.open(_dir + "/index.jsonl", FileAccess.READ_WRITE if FileAccess.file_exists(_dir + "/index.jsonl") else FileAccess.WRITE)
	if idx != null:
		idx.seek_end()
		var entry := {"run": run_id, "file": path.get_file(), "at": Time.get_datetime_string_from_system(false, true)}
		entry.merge(summary)
		idx.store_line(JSON.stringify(entry))
		idx.close()


## Finds a run's log file by id (e.g. "R-0007"), searching real and dev run folders.
## Accepts a direct path too. If several files share an id, the newest wins.
static func find(id: String) -> String:
	if id.ends_with(".jsonl"):
		return id if FileAccess.file_exists(id) else ""
	for dir in ["user://runs", "user://runs_dev"]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		var matches := Array(d.get_files()).filter(func(f): return f.begins_with(id + "_") and f.ends_with(".jsonl"))
		if not matches.is_empty():
			matches.sort()
			return dir + "/" + matches.back()
	return ""


static func read(path: String) -> Array:
	var out := []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "":
			continue
		var d = JSON.parse_string(line)
		if typeof(d) == TYPE_DICTIONARY:
			out.append(d)
	return out
