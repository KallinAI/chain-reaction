extends SceneTree
## Difficulty lab runner: the defense bot plays starting positions under fixed seeds and chosen
## conditions, writing one JSON result line per job. tools/balance/lab.py builds the jobs, splits
## them across processes and reports on the results.
##   godot --headless --path . --script tools/balance/lab.gd -- --jobs=jobs.jsonl --out=results.jsonl
##
## A job: {"id", "stage", "tier", "seed", "bench": [{"model", "type", "level", "xp", optional "element" to
## count the creature as that element instead of its model's}], "mastery": [types],
## "mutators": null to let the seed roll them as in the game, or a list to force exactly those,
## "waves": optional wave descriptions from a run log, to report whether the seed still makes them}.

const MAX_TICKS := 400000

# Loaded at run time: the battle scripts refer to the Game autoload, which a --script tree
# only registers after this file compiles.
var Battle: GDScript
var Bot: GDScript
var WaveGen: GDScript
var game
## Ticks between bot decisions (--bot-every). 6 = ten decisions a second.
var bot_every := 6


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	game = root.get_node("Game")
	Battle = load("res://scripts/battle/battle.gd")
	Bot = load("res://scripts/dev/bot.gd")
	WaveGen = load("res://scripts/battle/wave_gen.gd")
	game.persist = false
	game.new_game(["A", "B", "C"])
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	bot_every = maxi(1, int(args.get("bot-every", "6")))
	var jobs := FileAccess.open(String(args.get("jobs", "")), FileAccess.READ)
	var out := FileAccess.open(String(args.get("out", "")), FileAccess.WRITE)
	if jobs == null or out == null:
		push_error("lab.gd needs --jobs=<file> and --out=<file>")
		quit(2)
		return
	var pool: Array = game.mutators["mutators"]
	var per_ring: Dictionary = game.mutators["per_ring"]
	while not jobs.eof_reached():
		var line := jobs.get_line().strip_edges()
		if line == "":
			continue
		out.store_line(JSON.stringify(play(JSON.parse_string(line), pool, per_ring)))
		out.flush()
	quit(0)


func play(job: Dictionary, pool: Array, per_ring: Dictionary) -> Dictionary:
	var stage: Dictionary = game.stage_by_id(String(job["stage"]))
	if stage.is_empty():
		return {"id": job["id"], "error": "unknown stage " + String(job["stage"])}
	var mastery := {}
	for t in job.get("mastery", []):
		mastery[String(t)] = true
	game.save["mastery"] = mastery
	# A forced list replaces the roll. The roll has its own random stream, so a seed generates the
	# same waves under every condition and comparisons stay paired.
	var forced = job.get("mutators")
	if forced is Array:
		game.mutators["mutators"] = pool.filter(func(m): return forced.has(m["id"]))
		var fixed := {}
		for ring in per_ring:
			fixed[ring] = [forced.size(), forced.size()]
		game.mutators["per_ring"] = fixed
	var bench := []
	for m in job["bench"]:
		var model := String(m["model"])
		bench.append({"id": bench.size() + 1, "name": model, "type": String(m["type"]), "model": model,
			"element": game.element_symbol(model), "level": int(m["level"]), "xp": float(m.get("xp", 0.0)),
			"kills": 0, "damage": 0.0, "stages_cleared": 0, "mvps": 0, "deployments": 0})
	var b = Battle.new()
	b.setup(stage, bench, int(job["seed"]), int(job["tier"]))
	for i in (job["bench"] as Array).size():
		var element := String(job["bench"][i].get("element", ""))
		if element != "":
			b.units[i].cls = element
			b._rebuild(b.units[i])
	game.mutators["mutators"] = pool
	game.mutators["per_ring"] = per_ring
	var same_waves = null
	if job.get("waves") is Array:
		same_waves = (job["waves"] as Array).size() == b.waves.size()
		for i in mini((job["waves"] as Array).size(), b.waves.size()):
			same_waves = same_waves and WaveGen.describe(b.waves[i]) == String(job["waves"][i])

	var started := Time.get_ticks_msec()
	var core_by_wave := []
	var first_leak := 0
	var t := 0
	while not b.over and t < MAX_TICKS:
		if t % bot_every == 0:
			Bot.step(b)
		b.update(Battle.STEP)
		t += 1
		if first_leak == 0 and b.core_hp < b.core_max:
			first_leak = b.waves_cleared + 1
		while core_by_wave.size() < b.waves_cleared:
			core_by_wave.append(b.core_hp)
	return {"id": job["id"], "win": b.victory, "core": b.core_hp, "core_max": b.core_max,
		"waves": b.waves_cleared, "waves_total": b.waves.size(), "mutators": b.mutator_ids,
		"first_leak": first_leak, "core_by_wave": core_by_wave, "deploys": b.deploys,
		"same_waves": same_waves, "timeout": not b.over, "ms": Time.get_ticks_msec() - started,
		"data_hash": game.data_hash}
