extends SceneTree
## godot --headless --path . --script tools/playtest/shardwing_td.gd

var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func run() -> void:
	var game = root.get_node("Game")
	game.persist = false
	game.new_game(["Marble", "Fern", "Luna"], ["Li", "Cl", "Ne"])
	var battle = load("res://scripts/battle/battle.gd").new()
	battle.setup(game.stage_by_id("nw1"), game.bench_machines(), 1234, 0)
	for wave in battle.waves:
		for group in wave.groups:
			check(group.kind != "shardwing", "Keep the first defense grounded")
	var generator = load("res://scripts/battle/wave_gen.gd")
	var rng := RandomNumberGenerator.new()
	for stage in [["nw1b", 0], ["sw3", 0], ["w1", 4], ["n3b", 6]]:
		var cfg: Dictionary = game.wave_config(game.stage_by_id(stage[0]), stage[1])
		var plain := cfg.duplicate(true)
		plain.flock.from = 99
		for trial in 32:
			rng.seed = trial + 1
			var waves = generator.generate(cfg, rng, "transition", 0.35, 2)
			var state := rng.state
			rng.seed = trial + 1
			var original = generator.generate(plain, rng, "transition", 0.35, 2)
			check(rng.state == state, "Changing the flock shifted future rolls")
			var count := 0
			for i in waves.size():
				var wave = waves[i]
				check(pack(wave) == pack(original[i]), "Changed wave budget, elements or lanes")
				for group in wave.groups:
					if group.kind == "shardwing":
						check(not wave.boss and not wave.elite and wave.number >= cfg.flock.from, "Unsafe introduction")
						check(group.count <= cfg.flock.count, "Flock size exceeded")
						count += group.count
			check(count > 0, "Missing flock in %s seed %d" % [stage[0], trial + 1])
	battle._spawn({"kind": "shardwing", "wave": 1, "etype": "transition", "affixes": [], "elite": false, "boss": false})
	var e = battle.enemies[0]
	var low := INF
	var high := 0.0
	for frame in 156:
		var before: float = e.dist
		battle._update_enemies(1.0 / 60.0)
		var ratio: float = 60.0 * (e.dist - before) / e.speed
		low = minf(low, ratio)
		high = maxf(high, ratio)
	check(low > 0 and low < 0.25 and high > 1.75, "Expected a hover then a forward sweep")
	check(is_equal_approx(e.dist, e.speed * 2.6), "Flight must preserve route timing")
	for unit in battle.units:
		unit.pos = e.pos + Vector2.DOWN * 20.0
		check(battle.pick_target(unit) == e, "Ground tower could not acquire flier")
	battle._update_enemies(1.4)
	var landing: Vector2 = battle._lead(e, e.pos + Vector2.LEFT * 30.0, 100.0)
	battle._update_enemies(0.3)
	check(landing.is_equal_approx(e.pos), "Lob lost its lead during a sweep")
	var progress: float = e.dist
	battle._apply_effect(battle.units[0], e, {"type": "knockback", "distance": 14.0})
	check(is_equal_approx(e.dist, progress - 14.0), "Knockback skipped the flier")
	e.stun_time = 0.5
	var held: Vector2 = e.pos
	battle._update_enemies(0.2)
	check(held.is_equal_approx(e.pos), "Flight continued while stunned")
	e.stun_time = 0.0
	e.slow_time = 3.0
	e.slow = 0.5
	var start: float = e.flight_time
	battle._update_enemies(2.6)
	check(is_equal_approx(e.flight_time, start + 1.3), "Slow did not affect flight")
	var hp: int = battle.core_hp
	e.dist = battle.lane_len(e.lane) - 0.01
	battle._update_enemies(0.1)
	check(not e.alive and hp - battle.core_hp == 1, "Flier did not resolve at the reactor")
	print("Shardwing TD: 128 wave sets, targeting, flight timing, effects and leaks. Failures: ", failures)
	quit(1 if failures else 0)


func pack(wave) -> Array:
	var members := []
	for group in wave.groups:
		for i in group.count:
			var kind: String = group.kind
			if kind in ["skitter", "crawler", "shardwing"]:
				kind = "light"
			members.append([kind, group.lane, group.types[i], group.affixes])
	return members
