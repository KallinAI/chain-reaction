extends RefCounted
## Optional phase records share a monotonic clock with frame and input timings.
static var enabled := "--trace-performance" in OS.get_cmdline_user_args()
static var phase := "boot"
static var events: Array[Dictionary] = []


static func mark(name: String, detail: Dictionary = {}) -> void:
	phase = name
	if not enabled:
		return
	var event := detail.duplicate()
	event["phase"] = name
	event["at_ms"] = Time.get_ticks_usec() / 1000.0
	events.append(event)
	if events.size() > 512:
		events.pop_front()
	print("TIMING " + JSON.stringify(event))


static func elapsed(name: String, started: int, detail: Dictionary = {}) -> void:
	var event := detail.duplicate()
	event["duration_ms"] = (Time.get_ticks_usec() - started) / 1000.0
	mark(name, event)
