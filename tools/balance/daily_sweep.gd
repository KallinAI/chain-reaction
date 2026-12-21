extends SceneTree
## The defense bot plays a run of daily defenses with the squads they issue, to see how many days
## can be won before a change to the daily rules ships.
##   godot --headless --path . --script tools/balance/daily_sweep.gd -- --from=2026-12-17 --days=32
## --daily='{"opening": 2, "max_stage_hp": 1.2}' overrides economy.json "daily" for the sweep only.

var Battle: GDScript
var Bot: GDScript


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var game = root.get_node("Game")
	# Loaded at run time: the battle scripts refer to the Game autoload.
	Battle = load("res://scripts/battle/battle.gd")
	Bot = load("res://scripts/dev/bot.gd")
	game.persist = false
	game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	var first := Time.get_unix_time_from_datetime_string(String(args.get("from", Time.get_date_string_from_system(true))))
	var days := int(args.get("days", "30"))
	if args.has("daily"):
		(game.econ["daily"] as Dictionary).merge(JSON.parse_string(String(args["daily"])), true)
	var cleared := 0
	for d in days:
		var key: String = game.daily_key(first + d * 86400)
		var spec: Dictionary = game.daily_spec(key)
		var stage: Dictionary = game.stage_by_id(String(spec["stage"]))
		var b = Battle.new()
		b.setup(stage, spec["bench"], int(spec["seed"]), int(spec["tier"]), {"pressures": spec["pressures"], "plain": true})
		var t := 0
		while not b.over and t < 400000:
			if t % 6 == 0:
				Bot.step(b)
			b.update(Battle.STEP)
			t += 1
		if b.victory:
			cleared += 1
		print("DAILY %s  %-5s %s  step %d  L%d  %-16s core %2d/%2d  waves %2d/%2d  score %d" % [
			key, spec["stage"], "WIN " if b.victory else "LOSS", int(spec["tier"]) + 1, int(spec["level"]),
			",".join(spec["pressures"]), b.core_hp, b.core_max, b.waves_cleared, b.waves.size(), game.daily_score(b.summary())])
	print("DAILY SWEEP: the bot cleared %d of %d days" % [cleared, days])
	quit(0)
