extends Node
## Re-runs a logged stage exactly from its run log (same seed, same squad, same actions on the
## same ticks). Usage:
##   godot --headless --path . -- --replay=R-0007            # verify it reproduces, print a summary
##   godot --path . -- --replay=R-0007 --shots=/tmp/r7       # watch it, screenshot at each wave start

const Battle = preload("res://scripts/battle/battle.gd")
const RunLog = preload("res://scripts/battle/run_log.gd")

var run_id := ""
var headless := true
var shots_dir := ""
var main


func _ready() -> void:
	main = get_parent()
	call_deferred("_run")


func _run() -> void:
	var path := RunLog.find(run_id)
	if path == "":
		print("REPLAY: no log found for %s in user://runs or user://runs_dev" % run_id)
		get_tree().quit(2)
		return
	var data := load_run(path)
	if data.is_empty():
		print("REPLAY: could not parse %s" % path)
		get_tree().quit(2)
		return
	print("REPLAY %s  stage %s  seed %d  %d actions  (%s)" % [run_id, data["stage"]["id"], data["seed"], (data["actions"] as Array).size(), path])
	if String(data["data_hash"]) != Game.data_hash:
		print("  warning: data files changed since this run; the replay may diverge.")
	if headless:
		var r := run_headless(data)
		print("  expected: %s" % JSON.stringify(r["expected"]))
		print("  replayed: %s" % JSON.stringify(r["actual"]))
		print("REPLAY %s" % ("MATCH" if r["match"] else "MISMATCH"))
		get_tree().quit(0 if r["match"] else 1)
		return
	_watch(data)


## Parses a run log into {stage, seed, bench, actions, end, data_hash}.
static func load_run(path: String) -> Dictionary:
	var lines := RunLog.read(path)
	if lines.is_empty() or lines[0].get("ev", "") != "start":
		return {}
	var start: Dictionary = lines[0]
	var bench := []
	for b in start["bench"]:
		bench.append({"id": int(b["id"]), "name": b["name"], "type": b["type"], "model": b["model"],
			"element": Game.element_symbol(String(b["model"])), "level": int(b["level"]), "xp": float(b["xp"]),
			"kills": 0, "damage": 0.0, "stages_cleared": 0, "mvps": 0, "deployments": 0})
	var actions := []
	var end := {}
	for l in lines:
		if l.get("ev", "") == "action":
			var args := {}
			for k in ["unit", "cell", "path", "stat", "mode", "index"]:
				if l.has(k):
					args[k] = l[k]
			actions.append({"tick": int(l["tick"]), "action": l["action"], "args": args})
		elif l.get("ev", "") == "end":
			end = l
	return {"run": start["run"], "stage": Game.stage_by_id(String(start["stage"])), "seed": int(start["seed"]), "tier": int(start.get("tier", -1)),
		"opts": {"pressures": start.get("pressures", []), "plain": bool(start.get("plain", false))},
		"bench": bench, "actions": actions, "end": end, "data_hash": String(start.get("data_hash", ""))}


static func run_headless(data: Dictionary) -> Dictionary:
	var b = Battle.new()
	b.setup(data["stage"], data["bench"], int(data["seed"]), int(data.get("tier", -1)), data.get("opts", {}))
	var actions: Array = data["actions"]
	var end: Dictionary = data["end"]
	var limit: int = int(end.get("tick", 10000000)) + 120 if not end.is_empty() else 600000
	var i := 0
	while not b.over and b.tick <= limit:
		while i < actions.size() and int(actions[i]["tick"]) <= b.tick:
			b.act(String(actions[i]["action"]), actions[i]["args"])
			i += 1
		if b.over:
			break
		b.update(Battle.STEP)
	var actual := {"victory": b.victory, "core": b.core_hp, "waves_cleared": b.waves_cleared, "leftover": b.charge, "tick": b.tick}
	var expected := {}
	if not end.is_empty():
		expected = {"victory": end["victory"], "core": int(end["core"]), "waves_cleared": int(end["waves_cleared"]),
			"leftover": int(end["leftover"]), "tick": int(end["tick"])}
	var ok: bool = not expected.is_empty() and expected["victory"] == actual["victory"] and expected["core"] == actual["core"] \
		and expected["waves_cleared"] == actual["waves_cleared"] and expected["leftover"] == actual["leftover"] and expected["tick"] == actual["tick"]
	return {"match": ok, "expected": expected, "actual": actual}


func _watch(data: Dictionary) -> void:
	await main.goto("stage", {"stage": data["stage"], "replay": {"seed": data["seed"], "tier": data.get("tier", -1), "opts": data.get("opts", {}), "bench": data["bench"], "actions": data["actions"], "run": data["run"]}})
	await get_tree().process_frame
	var screen = main.current
	if shots_dir != "":
		DirAccess.make_dir_recursive_absolute(shots_dir)
		screen.battle.wave_started.connect(func(n): _shot.call_deferred("wave%02d" % n))
	while is_instance_valid(screen) and not screen.battle.over:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	if shots_dir != "":
		await _shot("end")
		print("REPLAY screenshots in " + shots_dir)
		get_tree().quit()


func _shot(label: String) -> void:
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s_%s.png" % [shots_dir, run_id, label])
