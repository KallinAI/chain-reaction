extends Node
## Headless test suites. Usually run through tools/test.py, which picks suites from what changed
## and runs balance stages in parallel. Direct use:
##   godot --headless --path . -- --autotest --test=unit,creatures
##   godot --headless --path . -- --autotest --test=creatures --creature=K
##   godot --headless --path . -- --autotest --test=balance --stage=n2 --runs=8 --squad=Na:6,Cu:5,Cl:6
##   godot --headless --path . -- --autotest --test=campaign
##   godot --headless --path . -- --autotest --test=campaign --econ=bench_size:6   (override economy.json numbers)
##
## Suites (each prints its own time):
##   unit      Creature data validation, every attack building block (synthetic test creatures),
##             upgrades, draft timing, unlocks, discoveries, replay determinism, saves, migration,
##             defeat. A few seconds.
##   creatures Every creature, each capstone path, plus its active, in a short fight. Seconds.
##             ("machines" still works as a name for it.)
##   balance   The bot plays full stages (--stage=, --ring=, --runs=, --squad=, --tier=). Slow per stage.
##   campaign  The bot plays the whole campaign, recruiting as it goes. Slowest.
## Never writes the real save; logs go to user://runs_dev.

const Battle = preload("res://scripts/battle/battle.gd")
const Bot = preload("res://scripts/dev/bot.gd")
const RunLog = preload("res://scripts/battle/run_log.gd")
const Replay = preload("res://scripts/dev/replay.gd")
const Schema = preload("res://scripts/creature_schema.gd")
const Evolution = preload("res://scripts/evolution.gd")
const Motion = preload("res://scripts/creature_motion.gd")
const DrawnAnimation = preload("res://scripts/creature_animation.gd")

const DEFAULT_SUITES := ["unit", "creatures"]
const RUNS := 5
const MAX_TICKS := 400000

var fails := 0
var opts := {}


func _ready() -> void:
	Game.persist = false
	var suites: Array = DEFAULT_SUITES.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test="):
			suites = Array(a.trim_prefix("--test=").split(","))
		elif a.begins_with("--") and a.contains("="):
			opts[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	# --econ=bench_size:6,deploy_step:0.4 overrides economy.json numbers for this run (balance experiments).
	for pair in String(opts.get("econ", "")).split(",", false):
		var key := pair.get_slice(":", 0)
		_check(Game.econ.has(key), "--econ: economy.json has '%s'" % key)
		Game.econ[key] = float(pair.get_slice(":", 1))
		print("economy override: %s = %s" % [key, Game.econ[key]])
	# --tier-hp=1,1.1,1.2,... tries another set of per-region health steps (economy.json "tier_hp").
	if opts.has("tier-hp"):
		Game.econ["tier_hp"] = Array(String(opts["tier-hp"]).split(",", false)).map(func(v): return float(v))
		print("economy override: tier_hp = %s" % str(Game.econ["tier_hp"]))
	for suite in suites:
		var t0 := Time.get_ticks_msec()
		print("\n=== %s ===" % suite)
		match suite:
			"unit":
				_suite_unit()
			"creatures", "machines":
				_suite_creatures()
			"balance":
				_suite_balance()
			"campaign":
				_suite_campaign()
			_:
				_check(false, "unknown suite '%s'" % suite)
		print("--- %s took %.1fs" % [suite, (Time.get_ticks_msec() - t0) / 1000.0])
	print("\nAUTOTEST DONE (%d check failures)" % fails)
	get_tree().quit(1 if fails > 0 else 0)


# --- unit -------------------------------------------------------------------

func _suite_unit() -> void:
	_check_creature_data()
	_check_creature_presentation()
	_check_element_roster()
	_check_drawn_animation()
	_check_building_blocks()
	_check_reactions()
	_check_battle_cleanup()
	_check_grid_lanes_conditions()
	_check_upgrades()
	_check_draft_timing()
	_check_unlocks_and_discoveries()
	_check_recruitment()
	_check_stage_end_banked()
	_check_starters()
	_check_replay()
	_check_save_location()
	_check_save_roundtrip()
	_check_cloud_adopt()
	_check_missing_creature()
	_check_defeat()
	_check_natives()
	_check_boss_mechanics()
	_check_relocation()
	_check_pressures()
	_check_daily()
	_check_defense_sound()


## Every creature file in data/creatures parses and validates, and the validator catches mistakes.
func _check_creature_data() -> void:
	for e in Game.creature_errors:
		print("    " + String(e))
	_check(Game.creature_errors.is_empty(), "all %d creature files are valid (%d problems)" % [Game.models.size(), Game.creature_errors.size()])
	var bad := {"id": "bad", "class": "plasma", "name": "x", "rarity": "common", "desc": "", "stats": {"damage": "lots"},
		"attack": {"delivery": "laser", "effects": [{"type": "splash", "radius": 10, "size": 3}]},
		"active": {"name": "a", "desc": "", "effects": []},
		"upgrades": [{"name": "p", "tiers": [{"name": "t", "desc": "", "mods": {"splash.size": 1, "dmg": 0.1}}]}]}
	var errs := "\n".join(Schema.validate(bad, "res://data/creatures/bad.json"))
	var caught := true
	for want in ["class: 'plasma'", "stats.damage", "attack.delivery", "attack.effects[0].size", "mods.splash.size", "mods.dmg", "active.effects", "needs exactly 2 paths", "needs exactly 4 tiers"]:
		if not errs.contains(want):
			caught = false
			print("    validator missed: " + want)
	_check(caught, "the validator reports bad classes, deliveries, parameters and modifiers")
	var template = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/_TEMPLATE.json"))
	var t_errs := Schema.validate(template, "res://data/creatures/NEW.json") if template is Dictionary else ["unparseable"]
	for e in t_errs:
		print("    " + String(e))
	_check(t_errs.is_empty(), "data/creatures/_TEMPLATE.json is a valid starting point")
	# Card modifiers use the same vocabulary as upgrades.
	var card_errs := []
	for c in Game.cards:
		var dotted := {}
		for k in c["mods"]:
			if String(k).contains(".") or Schema.PERCENT_MODS.has(k) or Schema.FLAT_STAT_MODS.has(k):
				dotted[k] = c["mods"][k]
		Schema.check_mods(dotted, "cards.json: " + String(c["id"]), func(where, msg): card_errs.append("%s: %s" % [where, msg]))
		for i in (c.get("add_effects", []) as Array).size():
			Schema._check_effect(c["add_effects"][i], "cards.json: %s.add_effects[%d]" % [c["id"], i], false, func(where, msg): card_errs.append("%s: %s" % [where, msg]))
	for e in card_errs:
		print("    " + String(e))
	_check(card_errs.is_empty(), "every card modifier and added effect is valid (%d cards)" % Game.cards.size())


func _check_creature_presentation() -> void:
	var styles := {}
	var painted_cells := {}
	var valid_forms := true
	for id in Game.models:
		var cd := Game.model(id)
		if id in DrawnAnimation.ROSTER:
			styles[String(cd["look"].get("attack_style", ""))] = true
		var seen := {}
		var forms := Evolution.forms(cd)
		var fixed: bool = cd["rarity"] in ["rare", "legendary"]
		valid_forms = valid_forms and forms.size() == (1 if fixed else 4)
		for f in forms:
			var look := Evolution.appearance(cd, int(f["level"]))
			seen[look] = true
			var atlas := String(look.get("atlas", ""))
			var slot := "%s:%d" % [atlas, int(look.get("sprite", 0))]
			if DrawnAnimation.available(cd):
				atlas = cd["animation"]["atlas"]
				slot = "%s:row%d" % [atlas, Evolution.tier(cd, int(f["level"]))]
			valid_forms = valid_forms and not atlas.is_empty() and ResourceLoader.exists("res://assets/art/" + atlas)
			valid_forms = valid_forms and not painted_cells.has(slot)
			painted_cells[slot] = true
		valid_forms = valid_forms and seen.size() == forms.size()
	_check(valid_forms, "every creature form has its own available active artwork cell")
	_check(styles.size() == DrawnAnimation.ROSTER.size(), "the original creatures retain their individual attack signatures")
	var boundaries := true
	var evolving := Game.model("Fe")
	for pair in [[1, 0], [24, 0], [25, 1], [49, 1], [50, 2], [74, 2], [75, 3], [99, 3], [100, 3]]:
		boundaries = boundaries and Evolution.tier(evolving, pair[0]) == pair[1]
	_check(boundaries and Evolution.next_level(evolving, 74) == 75 and Evolution.next_level(evolving, 75) == 0 and Evolution.next_level(evolving, 100) == 0, "evolution thresholds are exactly 25, 50 and 75")
	var moving := true
	for motion in Schema.MOTIONS:
		var look := {"motion": motion}
		var idle := Motion.pose(look, Vector2.RIGHT, 0.1, 0, -1, false, 0)
		var winding := Motion.pose(look, Vector2.RIGHT, 0.1, 1, -1, false, 0)
		var striking := Motion.pose(look, Vector2.RIGHT, 0.1, 0, 0.2, false, 0)
		moving = moving and idle != winding and winding != striking
	_check(moving, "procedural fallback rigs preserve distinct idle, windup and strike poses")
	var b = _solo_battle("Fe")
	var u = b.units[0]
	var enemy := Battle.Enemy.new()
	enemy.pos = u.pos + Vector2(25, 0)
	enemy.hp = 10000
	enemy.max_hp = 10000
	enemy.etype = "transition"
	b.enemies.append(enemy)
	u.cooldown = 0
	b._update_unit(u, Battle.STEP)
	_check(u.windup_left > 0 and b.shots.is_empty(), "a creature winds up before releasing its attack")
	for i in 35:
		b._update_unit(u, Battle.STEP)
	_check(u.shot_count == 1 and not b.shots.is_empty() and u.attack_left > 0, "windup releases projectiles and enters recovery")
	u.level = 24
	u.live_xp = 0
	b._gain_xp(u, Game.xp_to_next(24))
	_check(u.level == 25 and u.evolution_flash > 0 and Evolution.form_name(u.cd, u.level) == "Ironcurl", "crossing an evolution level changes form and starts the transformation")
	var old_save := Game.make_machine("Fe", "Old Friend")
	old_save["level"] = 75
	_check(Evolution.form_name(Game.model(old_save["model"]), old_save["level"]) == "Lodestar Guard" and old_save["name"] == "Old Friend", "existing companions evolve from saved levels while keeping their names")
	var invalid := Game.model("Fe").duplicate(true)
	invalid["evolutions"][1]["level"] = 24
	invalid["evolutions"][2]["look"]["sprite"] = 20
	var errors := "\n".join(Schema.validate(invalid, "res://data/creatures/Fe.json"))
	_check(errors.contains("evolutions[1].level") and errors.contains("evolutions[2].look.sprite"), "validation catches incorrect evolution thresholds and atlas cells")


func _check_element_roster() -> void:
	_check(Game.elements.size() == 118 and Game.elements[1]["symbol"] == "H" and Game.elements[118]["symbol"] == "Og"
		and Game.elements_by_model.size() == Game.models.size()
		and Game.elements.values().all(func(entry): return not entry.get("models", []).is_empty()),
		"all 118 elements have a playable species and every build belongs to one element")
	Game.new_game(["Graphite", "Fullerene", "Nanotube", "Diamond"], ["Gr", "Fu", "Nt", "Dm"])
	for m in Game.save["machines"]:
		m["element"] = m["model"]
		m["level"] = 42
		m["xp"] = 3.0
	Game._normalize()
	_check(Game.elements[6]["models"] == ["Gr", "Fu", "Nt", "Dm"]
		and Game.save["machines"].all(func(m):
			return m["element"] == "C" and m["level"] == 42 and m["xp"] == 3.0)
		and Game.bench_machines().map(func(m): return m["model"]) == ["Gr", "Fu", "Nt", "Dm"]
		and Game.bench_machines()[3]["name"] == "Diamond",
		"legacy Carbon companions share element C and retain their builds, names, squad slots and progress")
	var retiered := ["Cs", "Ba", "Au", "Sb", "Dm", "F", "Xe", "Po"]
	_check(retiered.all(func(id): return Game.model(id)["rarity"] == "uncommon" and Evolution.forms(Game.model(id)).size() == 4),
		"the eight former rares are uncommon and retain their four forms")

	for id in ["Tc", "Og"]:
		var b = _solo_battle(id)
		var u = b.units[0]
		u.level = 24
		u.m["level"] = 24
		var before: float = b.stat_damage(u)
		b._gain_xp(u, Game.xp_to_next(24))
		b.charge = 0
		var result := Game.apply_results(b.summary())
		_check(u.level == 25 and u.level_flash > 0 and u.evolution_flash == 0 and b.stat_damage(u) > before
			and u.m["level"] == 25 and result["rows"][0]["levels_gained"] == 1
			and Evolution.form(u.cd, 25) == Evolution.form(u.cd, 1),
			"%s gains power and banks XP across level 25 with a single form" % id)
	_check(Game.model("Tc")["upgrades"].size() == 2 and Game.model("Og")["upgrades"].is_empty(),
		"rare creatures keep upgrade paths and legendary creatures have a fixed kit")

	var scan = _solo_battle("Tc")
	var scout = scan.units[0]
	var ally = Battle.Unit.new()
	ally.uid = 1
	ally.cd = Game.model("Fe")
	ally.cls = "transition"
	var traced := Battle.Enemy.new()
	traced.hp = 1000
	traced.etype = "noble"
	scan._apply_effect(scout, traced, scan._effect(scout, "tracer"))
	traced.tracer["left"] = 0.2
	scan.deal(ally, traced, 10.0, true)
	var dot_did_not_refresh: bool = is_equal_approx(float(traced.tracer["left"]), 0.2)
	var hit: float = scan.deal(ally, traced, 10.0)
	_check(dot_did_not_refresh and is_equal_approx(hit, 11.8) and traced.tracer["left"] == 2.0,
		"Technetium's tracer amplifies damage and only direct allied hits refresh it")

	var beam = _solo_battle("Og")
	var legend = beam.units[0]
	var focus := Battle.Enemy.new()
	focus.hp = 1.0
	focus.etype = "noble"
	focus.pos = legend.pos + Vector2(25, 0)
	beam.enemies.append(focus)
	legend.beam_targets = [focus]
	legend.beam_target = focus
	legend.ramp = 3.0
	beam._update_beam(legend, 0.1)
	_check(not focus.alive and beam._burst_queue.size() == 1
		and is_equal_approx(float(beam._burst_queue[0]["dmg"]), beam.stat_damage(legend) * 0.85 * 3.0)
		and not beam.buy_upgrade(legend, 0),
		"Oganesson releases stored beam power on the focus kill and rejects upgrade purchases")

	var reaches := []
	for armor in [0.0, 2.0]:
		var arc = _solo_battle("Ts")
		var weaver = arc.units[0]
		weaver.cooldown = 0.0
		var first := Battle.Enemy.new()
		first.pos = weaver.pos + Vector2(40, 0)
		first.etype = "halogen"
		first.hp = 1000
		first.armor = armor
		var across := Battle.Enemy.new()
		across.pos = first.pos + Vector2(50, 0)
		across.etype = "halogen"
		across.hp = 1000
		var far := Battle.Enemy.new()
		far.pos = across.pos + Vector2(50, 0)
		far.etype = "halogen"
		far.hp = 1000
		arc.enemies.append(first)
		arc.enemies.append(across)
		arc.enemies.append(far)
		arc._fire_chain(weaver)
		reaches.append([across.hp < 1000, far.hp < 1000])
		first.dots.clear()
		across.dots.clear()
		far.dots.clear()
	_check(reaches == [[false, false], [true, false]], "Tennessine extends only the jump after a hit that stripped armor")


func _check_drawn_animation() -> void:
	var classes := {}
	var usable := true
	for id in DrawnAnimation.ROSTER:
		var cd := Game.model(id)
		usable = usable and DrawnAnimation.available(cd)
		classes[cd["class"]] = true
		for level in Evolution.LEVELS:
			var first := DrawnAnimation.region(cd, level, 0)
			var release := DrawnAnimation.region(cd, level, 3)
			usable = usable and first.has_area() and release.has_area() and first != release
			var right := DrawnAnimation.emitter(cd, level, Vector2.RIGHT)
			var left := DrawnAnimation.emitter(cd, level, Vector2.LEFT)
			usable = usable and not right.is_zero_approx() and is_equal_approx(right.x, -left.x) and is_equal_approx(right.y, left.y)
	_check(usable and classes.size() == 8 and DrawnAnimation.ROSTER.size() == 32, "all 32 creatures have drawn attacks in four forms, with mirrored anatomical emitters")
	var bad := Game.model("Na").duplicate(true)
	bad["animation"]["anchors"] = [0.8]
	bad["animation"]["emitters"][3] = ["mouth", 0.5]
	var errors := "\n".join(Schema.validate(bad, "res://data/creatures/Na.json"))
	_check(errors.contains("animation.anchors") and errors.contains("animation.emitters[3][0]"), "animation validation locates invalid pivots and anatomical emitters")
	for id in DrawnAnimation.ROSTER:
		var b = _solo_battle(id)
		var u = b.units[0]
		var enemy := Battle.Enemy.new()
		enemy.pos = u.pos + Vector2(25, 0)
		enemy.hp = 10000
		enemy.max_hp = 10000
		enemy.etype = "transition"
		b.enemies.append(enemy)
		u.cooldown = 0
		b._update_unit(u, Battle.STEP)
		_check(u.windup_left > 0 and b.shots.is_empty() and u.beam_targets.is_empty(), "%s performs its drawn windup before damage is released" % id)
		for i in 24:
			b._update_unit(u, Battle.STEP)
		var delivery := String(u.atk["delivery"])
		if delivery in ["bolt", "lob", "line"]:
			_check(not b.shots.is_empty() and b.shots[0].origin.is_equal_approx(b.attack_origin(u)), "%s releases its projectile from its anatomical emitter" % id)
		elif delivery == "beam":
			_check(not u.beam_targets.is_empty(), "%s starts channeling after its drawn windup" % id)
		else:
			_check(u.shot_count > 0 and enemy.hp < enemy.max_hp and u.attack_left > 0, "%s releases its %s and enters recovery" % [id, delivery])
		u.level = 99
		u.live_xp = 0
		u.evolution_flash = 0
		b._gain_xp(u, Game.xp_to_next(99))
		_check(u.level == 100 and u.evolution_flash == 0 and Evolution.tier(u.cd, u.level) == 3, "%s keeps its fourth form at level 100" % id)
		u.beam_targets.clear()
		u.beam_target = null
		for e in b.enemies:
			e.dots.clear()
			e.damage_by.clear()


func _solo_battle(id: String):
	Game.new_game(["A", "B", "C"])
	var m := Game.make_machine(id, id)
	m["level"] = 4
	Game.save["machines"] = [m]
	Game.save["bench"] = [m["id"]]
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 777)
	b.charge = 100000
	b.act("deploy", {"unit": 0, "cell": _cell_args(Bot.best_cell(b, b.units[0]))})
	return b


## Synthetic creatures (not from data/) so every delivery, effect, active target and passive runs at
## least once, whatever the designer's creatures happen to use.
func _check_building_blocks() -> void:
	var effects := []
	for t in Schema.EFFECTS:
		effects.append({"type": t})
	effects[1]["chance"] = 0.5
	effects[2]["every"] = 2
	var tier := func(n: int, mods: Dictionary, extra := {}) -> Dictionary:
		var d := {"name": "T%d" % n, "desc": "test", "mods": mods}
		d.merge(extra)
		return d
	var path := {"name": "Test", "tiers": [
		tier.call(1, {"damage": 0.2, "rate": 0.1}),
		tier.call(2, {"splash.radius": 5, "attack.targets": 1, "dot.dps": 1, "crit": 0.05}),
		tier.call(3, {}, {"add_effects": [{"type": "slow", "amount": 0.2}], "add_passives": [{"type": "income", "charge": 1}]}),
		tier.call(4, {"active.cooldown": -0.5, "range": 0.1, "speed": 0.1, "aura.strength": 0.2, "armor_pierce": 1}),
	]}
	var targets: Array = Schema.ACTIVE_TARGETS
	var ids := []
	var valid := true
	for d in Schema.DELIVERIES:
		var id := "_t_" + String(d)
		var cd := {
			"id": id, "class": Schema.CLASSES[ids.size() % Schema.CLASSES.size()], "name": "Test " + String(d), "rarity": "common", "desc": "test",
			"stats": {"damage": 14, "rate": 1.5, "range": 85, "crit": 0.1},
			"attack": {"delivery": d, "targets": 2, "effects": effects.duplicate(true)},
			"active": {"name": "Test", "desc": "test", "cost": 1, "cooldown": 1.0, "target": targets[ids.size() % targets.size()], "duration": 2.0,
				"effects": [{"type": "damage"}, {"type": "buff", "damage": 0.5, "rate": 0.5, "targets": 1, "jumps": 1, "ramp_full": true, "aura": 1.0},
					{"type": "shards", "count": 4}, {"type": "field", "radius": 0}, {"type": "stun"}, {"type": "nova"}]},
			"passives": [{"type": "aura", "damage": 0.1, "rate": 0.1, "radius": 200}, {"type": "income"}],
			"upgrades": [path.duplicate(true), path.duplicate(true)],
		}
		var errs := Schema.validate(cd, "res://test/%s.json" % id)
		for e in errs:
			print("    " + String(e))
		valid = valid and errs.is_empty()
		Game.models[id] = Schema.with_defaults(cd)
		ids.append(id)
	_check(valid, "a creature using every delivery, effect, active effect and passive validates")

	var bad := []
	var income := 0
	for id in ids:
		var b = _solo_battle(id)
		var u = b.units[0]
		if id == ids[0]:
			var r0: float = b._effect(u, "splash")["radius"]
			var slows: int = u.atk["effects"].filter(func(e): return e["type"] == "slow").size()
			for i in 4:
				b.act("upgrade", {"unit": 0, "path": 0})
			var slows_after: int = u.atk["effects"].filter(func(e): return e["type"] == "slow").size()
			_check(is_equal_approx(float(b._effect(u, "splash")["radius"]), r0 + 5.0) and slows_after == slows + 1 and b._passive(u, "income")["charge"] > 0,
				"upgrades tune effect parameters (splash.radius) and add effects (slow)")
			b._apply_card({"id": "t", "scope": String(u.cls), "rarity": "common", "name": "t", "desc": "t", "mods": {"splash.radius": 9}, "add_effects": [{"type": "stun", "time": 0.1}]})
			_check(is_equal_approx(float(b._effect(u, "splash")["radius"]), r0 + 14.0), "cards tune the same parameters (splash.radius +9)")
		else:
			for i in 4:
				b.act("upgrade", {"unit": 0, "path": 1})
			for i in 2:
				b.act("upgrade", {"unit": 0, "path": 0})
		var fired := false
		var t := 0
		while t < 3600 and not b.over and b.waves_cleared < 3:
			if b.can_call_wave() and b.wave_idx < 3:
				b.act("wave")
			# Hold fire until the active has gone off once: strong test creatures otherwise kill
			# everything the tick it enters range, before a targeted active can find anyone.
			if not fired and _approaching(b, u):
				u.cooldown = maxf(u.cooldown, 0.1)
				fired = b.act("active", {"unit": 0})
			b.update(Battle.STEP)
			t += 1
		income += int(b.earned.get("income", 0))
		if u.damage <= 0.0 or not fired:
			bad.append("%s (%s active): dmg %d, active %s" % [id, u.active["target"], roundi(u.damage), "fired" if fired else "never fired"])
	_check(bad.is_empty(), "every delivery deals damage and every active target type fires%s" % ("" if bad.is_empty() else " " + str(bad)))
	_check(income > 0, "income passives pay out on wave clear")
	for id in ids:
		Game.models.erase(id)


func _check_reactions() -> void:
	Game.new_game(["A", "B", "C"])
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 777)
	b.charge = 100000
	# Sodium and Chlorine covering the same stretch should set off Salt Bursts.
	var na_cell: Vector2i = Bot.best_cell(b, b.units[0])
	b.act("deploy", {"unit": 0, "cell": _cell_args(na_cell)})
	b.act("deploy", {"unit": 2, "cell": _cell_args(Bot.best_cell(b, b.units[2]))})
	var t := 0
	while not b.over and b.wave_idx < b.total_waves() and t < 60000 and not b.reaction_counts.has("salt"):
		if b.can_call_wave():
			b.act("wave")
		b.update(Battle.STEP)
		t += 1
	_check(int(b.reaction_counts.get("salt", 0)) > 0, "Sodium + Chlorine trigger Salt Bursts (%s)" % JSON.stringify(b.reaction_counts))
	_check(Game.reaction_for("halogen", "alkali").get("id", "") == "salt" and Game.reaction_for("alkali", "noble").is_empty(), "reaction lookup works both ways; non-reacting pairs return nothing")
	var classes := []
	for t2 in Game.type_order:
		if Game.reactions_for([t2] + Game.type_order).size() > 0:
			classes.append(t2)
	_check(classes.size() == 8, "every class takes part in at least one reaction")


func _check_battle_cleanup() -> void:
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 777)
	b.units[0].supporters.append(b.units[1])
	b.units[1].supporters.append(b.units[0])
	var target := Battle.Enemy.new()
	b.units[0].beam_target = target
	b.units[0].beam_targets.append(target)
	target.residue[b.units[0].cls] = {"src": b.units[0]}
	var supporter_ref: WeakRef = weakref(b.units[1])
	var target_ref: WeakRef = weakref(target)
	target = null
	b = null
	_check(supporter_ref.get_ref() == null and target_ref.get_ref() == null, "releasing a battle frees linked supporters and their beam targets")


func _check_grid_lanes_conditions() -> void:
	# A lane that turns straight back along its own road leaves a dead-end stub enemies walk out and back.
	var reversals := []
	for s in Game.stages:
		for lane in [s["path"]] + (s.get("extra_paths", []) as Array):
			for i in range(1, lane.size() - 1):
				var d1 := Vector2(lane[i][0] - lane[i - 1][0], lane[i][1] - lane[i - 1][1])
				var d2 := Vector2(lane[i + 1][0] - lane[i][0], lane[i + 1][1] - lane[i][1])
				if is_zero_approx(d1.cross(d2)) and d1.dot(d2) < 0.0:
					reversals.append("%s at %s" % [s["id"], str(lane[i])])
	_check(reversals.is_empty(), "no stage lane doubles back on itself %s" % str(reversals))
	# Parallel roads one tile apart leave a strip no 2x2 creature fits in. Diagonal maps are exempt.
	var strips := []
	for s in Game.stages:
		var diagonal := false
		for lane in [s["path"]] + (s.get("extra_paths", []) as Array):
			for i in range(1, lane.size()):
				diagonal = diagonal or (lane[i][0] != lane[i - 1][0] and lane[i][1] != lane[i - 1][1])
		if diagonal:
			continue
		var sb = Battle.new()
		sb.setup(s, Game.bench_machines(), 1)
		var usable := {}
		for c in sb.placement_cells:
			for y in Battle.FOOTPRINT.y:
				for x in Battle.FOOTPRINT.x:
					usable[c + Vector2i(x, y)] = true
		for y in Battle.GRID_SIZE.y:
			for x in Battle.GRID_SIZE.x:
				var c := Vector2i(x, y)
				if sb.blocked_cells.has(c) or usable.has(c):
					continue
				var between: bool = (sb.blocked_cells.has(c + Vector2i.LEFT) and sb.blocked_cells.has(c + Vector2i.RIGHT)) \
					or (sb.blocked_cells.has(c + Vector2i.UP) and sb.blocked_cells.has(c + Vector2i.DOWN))
				if between and sb.cell_center([x, y]).distance_to(sb.path[sb.path.size() - 1]) > 60.0:
					strips.append("%s at %s" % [s["id"], str(c)])
	_check(strips.is_empty(), "no stage has a one-tile strip between roads %s" % str(strips))
	# On 3B the second lane is 320 px shorter, so an enemy there can lead while having walked less.
	var lb = Battle.new()
	lb.setup(Game.stage_by_id("sw3b"), Game.bench_machines(), 5)
	var lu = lb.units[0]
	lu.pos = Vector2(200, 200)
	var walked := Battle.Enemy.new()
	walked.lane = 0
	walked.dist = 600.0
	var nearer := Battle.Enemy.new()
	nearer.lane = 1
	nearer.dist = 500.0
	for e in [walked, nearer]:
		e.pos = lu.pos + Vector2(10, 0)
		e.hp = 100
		lb.enemies.append(e)
	lu.target_mode = "first"
	var first_pick = lb.pick_target(lu)
	lu.target_mode = "last"
	var last_pick = lb.pick_target(lu)
	_check(lb.lane_len(1) < lb.lane_len(0) and first_pick == nearer and last_pick == walked, "first and last targeting rank enemies by distance left to the reactor across lanes")
	Game.new_game(["A", "B", "C"])
	var st := Game.stage_by_id("nw1")
	var b = Battle.new()
	b.setup(st, Game.bench_machines(), 99)
	b.charge = 100000
	var u = b.units[0]
	var before: float = b.stat_damage(u)
	var range_before: float = b.stat_range(u)
	var cell: Vector2i = Bot.best_cell(b, u)
	var charge_before: int = b.charge
	var cost: int = b.deploy_cost(u)
	_check(b.act("deploy", {"unit": 0, "cell": _cell_args(cell)}) and u.pos == b.placement_position(cell)
		and b.charge == charge_before - cost, "grid deployment snaps to a footprint and spends Charge once")
	_check(is_equal_approx(b.stat_damage(u), before) and is_equal_approx(b.stat_range(u), range_before), "terrain no longer grants vent damage or range bonuses")
	var rejected := true
	charge_before = b.charge
	for overlap in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
		rejected = rejected and not b.act("deploy", {"unit": 1, "cell": _cell_args(overlap)})
	for outside in [Vector2i(-1, 0), Vector2i(23, 4), Vector2i(4, 15), Vector2i(100, 100)]:
		rejected = rejected and not b.act("deploy", {"unit": 1, "cell": _cell_args(outside)})
	var road: Vector2i = b.blocked_cells.keys()[0]
	rejected = rejected and not b.act("deploy", {"unit": 1, "cell": _cell_args(road)})
	_check(rejected and b.charge == charge_before and not b.units[1].deployed and b.occupied_cells.size() == 4,
		"overlapping, path and out-of-bounds placements never spend Charge or occupy cells")
	var next: Vector2i = _cell_near(b, u.pos)
	_check(b.act("deploy", {"unit": 1, "cell": _cell_args(next)}) and b.occupied_cells.size() == 8,
		"neighboring creatures have separate footprints")
	var insufficient = Battle.new()
	insufficient.setup(st, Game.bench_machines(), 99)
	insufficient.charge = 0
	_check(not insufficient.deploy(insufficient.units[0], cell) and insufficient.occupied_cells.is_empty(), "unaffordable drops leave the creature in reserve")
	var all_maps := true
	var full_bench := Game.bench_machines().duplicate(true)
	while full_bench.size() < Game.bench_size():
		full_bench.append(Game.make_machine("Na", "Grid tester"))
	for stage in Game.stages:
		var grid = Battle.new()
		grid.setup(stage, full_bench, 99)
		grid.charge = 1000000
		all_maps = all_maps and grid.placement_cells.size() > 20
		for creature in grid.units:
			var spot: Vector2i = Bot.best_cell(grid, creature)
			all_maps = all_maps and spot.x >= 0 and grid.deploy(creature, spot)
	_check(all_maps, "all 49 maps offer open ground and can fit a full squad of eight")

	var lanes_stage := Game.stage_by_id("n3")
	var b2 = Battle.new()
	b2.setup(lanes_stage, Game.bench_machines(), 5)
	var lane_counts := {}
	for w in b2.waves:
		for g in w["groups"]:
			lane_counts[int(g.get("lane", 0))] = true
	_check(b2.lanes.size() == 2 and lane_counts.size() == 2, "each region's last two stages have two lanes and both get enemies")

	var m1 := Game.roll_mutators(Game.stage_by_id("n2"), 1234, 3)
	var m2 := Game.roll_mutators(Game.stage_by_id("n2"), 1234, 3)
	_check(m1 == m2 and m1.size() >= 1, "conditions are decided by the seed (%s)" % str(m1))

	var b3 = Battle.new()
	b3.setup(st, Game.bench_machines(), 99, 0)
	# Progress elsewhere must never inflate this stage's enemies, traits or Charge economy.
	for done in Game.stages.slice(0, 24):
		Game.save["cleared"][done["id"]] = true
	Game.save["route"] = ["nw"]
	var b4 = Battle.new()
	b4.setup(st, Game.bench_machines(), 99, 0)
	_check(is_equal_approx(b3.hp_mult, b4.hp_mult) and b3.waves == b4.waves and is_equal_approx(b3.econ_f, b4.econ_f) and b3.charge == b4.charge,
		"clearing other stages does not change a replay's HP, enemy traits, waves or Charge economy")
	var later = Battle.new()
	later.setup(Game.stage_by_id("nw1b"), Game.bench_machines(), 99, 0)
	_check(later.hp_mult > b4.hp_mult, "the next stage gets harder through its own settings")
	var late_region = Battle.new()
	late_region.setup(st, Game.bench_machines(), 99, 6)
	_check(late_region.waves.size() > b4.waves.size(), "later regions still use their harder wave sets")


func _check_upgrades() -> void:
	Game.new_game(["A", "B", "C"])
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines())
	b.charge = 100000
	var u = b.units[0]
	b.act("deploy", {"unit": 0, "cell": _cell_args(Bot.best_cell(b, u))})
	for i in 3:
		b.act("upgrade", {"unit": 0, "path": 0})
	for i in 3:
		b.act("upgrade", {"unit": 0, "path": 1})
	var ok_cross: bool = u.tiers[0] == 3 and u.tiers[1] == 2
	b.act("upgrade", {"unit": 0, "path": 0})
	_check(ok_cross and u.tiers[0] == 4 and u.tiers[1] == 2 and not b.upgrade_info(u, 1)["can"], "upgrade paths: one path to tier 4, the other capped at 2 (%s)" % str(u.tiers))
	var dmg_before: float = b.stat_damage(b.units[1])
	b.act("deploy", {"unit": 1, "cell": _cell_args(Bot.best_cell(b, b.units[1]))})
	b.act("upgrade", {"unit": 1, "path": 0})
	_check(b.stat_damage(b.units[1]) > dmg_before or b.upgrade_tiers(b.units[1]) == 1, "an upgrade is bought and applied")
	var spent: int = int(b.ledger_out.get("upgrade", 0))
	# Each path's own tier costs (or upgrades.json's), scaled by the run's economy factor (econ_f).
	var expected := 0
	for buy in [[0, 0, 0], [0, 0, 1], [0, 0, 2], [0, 1, 0], [0, 1, 1], [0, 0, 3], [1, 0, 0]]:
		var costs: Array = b.upgrade_paths(b.units[buy[0]])[buy[1]].get("costs", Game.upgrades["costs"])
		expected += roundi(float(costs[buy[2]]) * b.econ_f)
	_check(spent == expected, "upgrades charge the listed tier costs (%d spent, %d expected)" % [spent, expected])


func _check_draft_timing() -> void:
	Game.new_game(["A", "B", "C"])
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines())
	b.charge = 100000
	for i in 3:
		b.act("deploy", {"unit": i, "cell": _cell_args(Bot.best_cell(b, b.units[i]))})
	var offered_mid_wave := false
	var early_draft := false
	var t := 0
	while b.offer.is_empty() and t < 120000:
		if b.can_call_wave() and b.field_clear():
			b.act("wave")
		b.update(Battle.STEP)
		if not b.offer.is_empty() and not b.field_clear():
			offered_mid_wave = true
		if not b.offer.is_empty() and b.waves_cleared < b.draft_every():
			early_draft = true
		t += 1
	_check(not b.offer.is_empty() and b.field_clear() and not offered_mid_wave and not early_draft and b.waves_cleared == b.draft_every(),
		"the draft opens after wave %d (every %d waves), only once the field is clear" % [b.waves_cleared, b.draft_every()])
	_check(b.offer.size() == int(Game.econ["draft_size"]), "it offers %d cards" % b.offer.size())
	var first_offer: Array = b.offer.map(func(c): return c["id"])
	b.reroll()
	_check(b.offer.all(func(c): return not first_offer.has(c["id"])), "a reroll shows cards you haven't seen this stage")
	var card := func(id: String) -> Dictionary: return Game.cards.filter(func(c): return c["id"] == id)[0]
	var cls: String = b.units[0].cls
	var element_card: Dictionary = Game.cards.filter(func(c): return c["scope"] == cls and not (c.get("add_effects", []) as Array).is_empty())[0]
	_check(b.card_units(card.call("g_overdrive")).size() == b.units.size(), "an every-creature card strengthens the whole squad")
	_check(b.card_units(element_card).all(func(u): return u.cls == cls) and b.card_units(element_card).has(b.units[0]),
		"an element card strengthens only that element's creatures")
	_check(b.card_units(card.call("g_bulk")).is_empty(), "an economy card strengthens no single creature")
	b.act("wave")
	_check(b.offer.is_empty(), "calling the next wave closes the draft")
	var leaked_offer := false
	while b.wave_idx < 3 and t < 120000:
		if b.can_call_wave():
			b.act("wave")
		b.update(Battle.STEP)
		if not b.offer.is_empty() and not b.field_clear():
			leaked_offer = true
		t += 1
	_check(not leaked_offer, "no draft is ever open while enemies are on the field")


## New games start with 3 random companions: commons, different elements, at most one support creature.
func _check_starters() -> void:
	var rules: Dictionary = Game.starter_rules
	var trios := {}
	var bad := []
	for i in 300:
		var t := Game.roll_starters()
		trios[",".join(t)] = true
		var classes := {}
		var support := 0
		for id in t:
			var cd := Game.model(String(id))
			classes[cd["class"]] = true
			if (cd["passives"] as Array).any(func(p): return String(p.get("type", "")) == "aura"):
				support += 1
			if not (rules.get("rarities", ["common"]) as Array).has(String(cd["rarity"])):
				bad.append("%s is %s" % [id, cd["rarity"]])
		if Game.reactions_for(classes.keys()).is_empty():
			bad.append("%s has no reaction" % str(t))
		var late := t.filter(func(id): return (rules.get("late_bloomers", []) as Array).has(id)).size()
		if t.size() != int(rules.get("count", 3)) or classes.size() != t.size() or support > int(rules.get("max_support", 1)) or late > int(rules.get("max_late_bloomers", 99)):
			bad.append(",".join(t))
	_check(bad.is_empty(), "random starters: %d commons of different elements with a reacting pair, at most %d support and %d late bloomer (%s)" % [int(rules.get("count", 3)), int(rules.get("max_support", 1)), int(rules.get("max_late_bloomers", 99)), str(bad.slice(0, 3))])
	_check(trios.size() > 20, "starting trios vary (%d different in 300 rolls)" % trios.size())
	var pick := Game.roll_starters()
	Game.new_game(["A", "B", "C"], pick)
	_check(Game.bench_machines().map(func(m): return String(m["model"])) == pick and pick.all(func(id): return Game.has_met(String(id))),
		"a new game starts with the rolled trio (%s), all met" % ",".join(pick))
	Game.new_game(["A", "B", "C"], ["I", "Fu", "Ca"])
	var rec := Game.recommended_stage()
	var rt := Game.stage_type(rec)
	_check(Game.type_mult("halogen", rt) > 1.0 or Game.type_mult("carbon", rt) > 1.0, "the suggested first stage is one the squad counters (Sporefin, Buckyorb, Chalkshell -> %s)" % rec.get("name", "?"))


## Clears a stage the way a won battle does (Game.apply_results), without playing it.
func _win(id: String) -> Dictionary:
	return Game.apply_results({"stage": Game.stage_by_id(id), "victory": true, "rows": [], "leftover": 0,
		"points": {}, "core_hp": 20, "core_max": 20, "waves_cleared": 15, "waves_total": 15})


func _first_stage(rid: String) -> Dictionary:
	return Game.region_stages(rid).filter(func(st): return String(st.get("requires", "")) == "")[0]


func _check_unlocks_and_discoveries() -> void:
	Game.new_game(["A", "B", "C"])
	var finale := Game.stage_by_id("beacon")
	var steps := 0
	for reg in Game.regions:
		var chain := _region_chain(reg.id)
		for stage in chain:
			_check(Game.stage_unlocked(stage) and not Game.stage_unlocked(finale), "free launch " + stage.id)
			_win(stage.id)
			if not Game.pending_find().is_empty():
				Game.befriend("Friend")
			steps += 1
			_check(Game.region_complete(reg.id) == (stage == chain.back()), "region needs exactly six wins")
			if stage != chain.back():
				_check(Game.current_region() == reg.id and Game.recommended_stage().region == reg.id, "keep the active route")
	_check(steps == 48 and Game.cores() == 8 and Game.stage_unlocked(finale) and _win("beacon").ending, "all eight cores lead to the finale")
	_check(not _win("beacon").ending, "a replay does not trigger first-clear rewards")
	_recruit_all()
	for reg in Game.regions:
		while not Game.candidates(reg.id).is_empty():
			var count: int = Game.save.machines.size()
			_win(reg.id + "3b")
			_recruit_all()
			if Game.save.machines.size() != count + 1:
				_check(false, "a replay should recruit one remaining eligible creature")
				return
	_check(Game.save.machines.size() == Game.models.size(), "all species and builds are reachable through victories")


func _check_recruitment() -> void:
	Game.new_game(["A","B","C"])
	var first := _win("nw1")
	_check(not first.discovery.is_empty() and Game.model(first.discovery.model).rarity == "common", "first clear finds a common local")
	_check(Game.pending_find() == first.discovery and Game.has_met(first.discovery.model), "encounter waits for a decision")
	Game.let_go()
	_check(Game.candidates("nw").has(first.discovery.model), "a released creature remains available")
	Game.save.points.transition = Game.recruit_cost()
	_check(Game.recruit("nw") and Game.points("transition") == 0 and not Game.recruit("nw"), "salvage pays once for an extra encounter")
	Game.befriend("Scout")
	_check(not Game.recruit("nw"), "cannot spend salvage twice")
	_check(not Game.adopt_save('{"game":"chemicality","machines":[{}]}') and not Game.adopt_save('{"machines":[{}]}'), "reject combined and shooter saves")



func _check_stage_end_banked() -> void:
	# Not nw1: the replay checks log that stage, and run logs are shared between test processes.
	var stage := _first_stage("se")
	for victory: bool in [false, true]:
		# A fresh stake each time, so the check holds whatever a stage costs.
		Game.new_game(["A", "B", "C"])
		var screen = load("res://scripts/screens/stage_screen.gd").new()
		screen.main = get_parent()
		screen.params = {"stage": stage}
		add_child(screen)
		screen.battle.finish(victory)
		var banked: bool = Game.save.total_stages == 1 and Game.save.cleared.has(stage.id) == victory and Game.pending_find().is_empty() != victory
		screen.free()
		_check(banked, "a %s stage is saved as it ends, before the results screen" % ("won" if victory else "lost"))


func _check_replay() -> void:
	# A bot run cut short with a retreat (also an action) still exercises every logged action type.
	Game.new_game(["A", "B", "C"])
	var log := RunLog.new()
	var id := Game.next_run_id()
	log.open(id, "nw1")
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines())
	b.logger = log.write
	b.log_start(id)
	var t := 0
	while not b.over and t < MAX_TICKS:
		Bot.step(b)
		if b.wave_idx >= 7 and b.field_clear():
			b.act("retreat")
			break
		b.update(Battle.STEP)
		t += 1
	log.close({"stage": "nw1", "victory": b.victory})
	var data := Replay.load_run(log.path)
	var r := Replay.run_headless(data)
	_check(r["match"], "replay of %s reproduces the run exactly (%d actions, tick %d)" % [id, (data["actions"] as Array).size(), b.tick])
	if not r["match"]:
		print("      expected %s\n      replayed %s" % [JSON.stringify(r["expected"]), JSON.stringify(r["actual"])])


func _check_save_location() -> void:
	_check(ProjectSettings.get_setting("application/config/custom_user_dir_name.web") == "godot/app_userdata/ChainReaction", "Chain Reaction has independent saves")

func _check_save_roundtrip() -> void:
	Game.new_game(["A", "B", "C"])
	Game.save["points"]["noble"] = 42
	Game.save["cores"]["alkali"] = true
	_win("nw1")
	_win("nw1b")
	var finds: Array = (Game.save["finds"] as Array).duplicate(true)
	var before: Array = (Game.save["machines"] as Array).duplicate(true)
	Game.persist = true
	Game.save_path = "user://autotest_save.json"
	Game.save_game()
	Game.load_game()
	var after: Array = Game.save["machines"]
	var ok: bool = after.size() == before.size() and Game.points("noble") == 42 and Game.has_core("alkali") and Game.save["finds"] == finds and finds.size() == 2
	for i in mini(before.size(), after.size()):
		for key in ["id", "name", "type", "model", "level", "kills", "mvps"]:
			if before[i][key] != after[i][key] or typeof(before[i][key]) != typeof(after[i][key]):
				ok = false
				print("  mismatch %s.%s: %s vs %s" % [before[i]["name"], key, before[i][key], after[i][key]])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.persist = false
	Game.save_path = Game.SAVE_PATH
	_check(ok, "save round-trip preserves creatures, salvage, cores and the pending reveal queue")


## A cloud save replaces this one on disk without being uploaded back as a new save.
func _check_cloud_adopt() -> void:
	Game.new_game(["A", "B", "C"])
	_win("nw1")
	_win("nw2b")
	var cloud_text := Game.save_text()
	Game.new_game(["D", "E", "F"])
	var uploads := [0]
	var count := func(): uploads[0] += 1
	Game.saved.connect(count)
	Game.persist = true
	Game.save_path = "user://autotest_cloud.json"
	var adopted := Game.adopt_save(cloud_text)
	var on_disk := FileAccess.get_file_as_string(Game.save_path)
	Game.save_game()
	var rejected := not Game.adopt_save("{}") and not Game.adopt_save("not json")
	Game.saved.disconnect(count)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.persist = false
	Game.save_path = Game.SAVE_PATH
	_check(adopted and Game.save["machines"][0]["name"] == "A" and Game.save["machines"][0]["id"] is int and on_disk.contains("\"A\""),
		"a cloud save replaces the local one on disk with numbers restored")
	_check(uploads[0] == 1, "adopting a cloud save doesn't upload it back; a normal save does")
	_check(rejected and Game.save["machines"][0]["name"] == "A", "an empty or unreadable cloud save leaves the current save alone")
	_check(Game.save_summary(cloud_text) == "2 stages cleared, 3 creatures", "a save summary counts cleared stages and creatures (%s)" % Game.save_summary(cloud_text))


## A save that names a creature whose data file is gone loads with its class's first creature.
func _check_missing_creature() -> void:
	Game.new_game(["A", "B", "C"])
	Game.save["machines"][0]["model"] = "Zz"
	Game.persist = true
	Game.save_path = "user://autotest_missing.json"
	Game.save_game()
	Game.load_game()
	var m: Dictionary = Game.save["machines"][0]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.persist = false
	Game.save_path = Game.SAVE_PATH
	_check(m["model"] == Game.default_model(String(m["type"])), "a removed creature falls back to %s on load" % Game.default_model(String(m["type"])))


func _check_defeat() -> void:
	# Nobody deployed: waves must leak, drain the core, and end the stage as a loss.
	Game.new_game(["A", "B", "C"])
	var b = Battle.new()
	b.setup(Game.stages[0], Game.bench_machines())
	var t := 0
	while not b.over and t < MAX_TICKS:
		if b.can_call_wave():
			b.act("wave")
		b.update(Battle.STEP)
		t += 1
	var res := Game.apply_results(b.summary())
	_check(b.over and not b.victory and b.core_hp == 0 and not res["victory"], "core-lost path (ended at wave %d)" % b.wave_idx)


# --- creatures --------------------------------------------------------------

## Each creature at level 5 with one path at tier 4 (its capstone) and the other at tier 2, next to an
## ally, through 4 quick waves; fires its active once. Catches broken creatures fast.
## --creature=K (or --model=K) runs just one.
func _suite_creatures() -> void:
	var only := String(opts.get("creature", opts.get("model", "")))
	if only != "" and not Game.models.has(only):
		_check(false, "no creature '%s' (is data/creatures/%s.json valid? see the warnings above)" % [only, only])
	for id in Game.models:
		if only != "" and id != only:
			continue
		var paths: Array = Game.model(String(id))["upgrades"]
		for p in range(-1, 0) if paths.is_empty() else range(paths.size()):
			var r := _machine_scenario(String(id), p)
			var upgraded: bool = r["tiers"] == [0, 0] if p < 0 else r["tiers"][p] == 4
			var ok: bool = r["damage"] > 0.0 and upgraded and r["active"]
			# An aura must reach and buff the ally deployed beside it (support damage needs the ally to land hits).
			if r["aura"]:
				ok = ok and r["ally_buffed"]
			_check(ok, "%-3s %-11s %s: %d dmg, %d kills%s%s" % [id, Game.model_name(String(id)), r["capstone"], roundi(r["damage"]), r["kills"],
				(", %d support" % roundi(r["support"]) if r["support"] > 0.0 else (", aura buffs ally" if r["ally_buffed"] else (", AURA NEVER REACHED ALLY" if r["aura"] else ""))), "" if r["active"] else ", ACTIVE NEVER FIRED"])


func _machine_scenario(model_id: String, path: int) -> Dictionary:
	Game.new_game(["A", "B", "C"])
	Game.save["machines"] = []
	Game.save["bench"] = []
	var ally := Game.default_model("transition") if Game.model(model_id)["class"] != "transition" else Game.default_model("alkali")
	for spec in [[model_id, 5], [ally, 1]]:
		var m := Game.make_machine(String(spec[0]), String(spec[0]))
		m["level"] = int(spec[1])
		Game.save["machines"].append(m)
		Game.save["bench"].append(m["id"])
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 4242)
	b.charge = 100000
	var u = b.units[0]
	b.act("deploy", {"unit": 0, "cell": _cell_args(Bot.best_cell(b, u))})
	b.act("deploy", {"unit": 1, "cell": _cell_args(_cell_near(b, u.pos))})
	var capstone := "fixed kit"
	if path >= 0:
		capstone = "capstone " + String(b.upgrade_paths(u)[path]["tiers"][3]["name"])
		for i in 4:
			b.act("upgrade", {"unit": 0, "path": path})
		for i in 2:
			b.act("upgrade", {"unit": 0, "path": 1 - path})
	var used_active := false
	var ally_buffed := false
	var buddy = b.units[1]
	for t in 2700:
		if b.can_call_wave() and b.wave_idx < 4:
			b.act("wave")
		# Strong creatures kill enemies on the tick they enter range, so try as they approach.
		if not used_active and _approaching(b, u):
			used_active = b.act("active", {"unit": 0})
		b.update(Battle.STEP)
		if buddy.supporters.has(u) and buddy.buff_dmg + buddy.buff_range + buddy.buff_rate + buddy.buff_crit > 0.0:
			ally_buffed = true
		if b.over:
			break
	return {"damage": u.damage, "kills": u.kills, "support": u.support, "tiers": u.tiers, "active": used_active, "capstone": capstone,
		"aura": b.has_aura(u), "ally_buffed": ally_buffed}


func _approaching(b, u) -> bool:
	var r: float = b.stat_range(u) + 40.0
	for e in b.enemies:
		if e.alive and u.pos.distance_to(e.pos) <= r:
			return true
	return false


func _cell_args(cell: Vector2i) -> Array:
	return [cell.x, cell.y]


func _cell_near(b, pos: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := INF
	for cell in b.placement_cells:
		var distance: float = b.placement_position(cell).distance_to(pos)
		if b.can_deploy_at(cell) and distance < bd:
			bd = distance
			best = cell
	return best


# --- natives, bosses, relocation, pressures, salvage replays, the daily ------------------------

const DefenseSfx = preload("res://scripts/battle/defense_sfx.gd")


## A defense in the region of `cls`, as the Nth region started, with one creature deployed.
func _region_battle(cls: String, tier: int, opts := {}):
	Game.new_game(["A", "B", "C"])
	var rid := String(Game.regions.filter(func(r): return r["type"] == cls)[0]["id"])
	var b = Battle.new()
	b.setup(_first_stage(rid), Game.bench_machines(), 777, tier, opts)
	b.charge = 100000
	# Right beside the lane, where natives and bosses can reach it.
	b.act("deploy", {"unit": 0, "cell": _cell_args(_cell_near(b, b.pos_at(b.lane_len(0) * 0.4, 0)))})
	return b


func _spawn_enemy(b, kind: String, etype: String, wave := 6):
	b._spawn({"kind": kind, "wave": wave, "etype": etype, "elite": false, "boss": kind in ["titan", "warden", "behemoth", "colossus"], "affixes": []})
	var e = b.enemies[-1]
	e.max_hp = 1000000.0
	e.hp = e.max_hp
	e.speed = 0.0
	return e


## The lane distance closest to a point, to stand an enemy next to a creature.
func _dist_near(b, pos: Vector2) -> float:
	var best := 0.0
	var bd := INF
	var d := 0.0
	while d < b.lane_len(0):
		var gap: float = b.pos_at(d, 0).distance_to(pos)
		if gap < bd:
			bd = gap
			best = d
		d += 2.0
	return best


func _stand(b, e, pos: Vector2) -> void:
	e.dist = _dist_near(b, pos)
	e.pos = b.pos_at(e.dist, e.lane)


func _check_natives() -> void:
	for t in Game.type_order:
		var nt: Dictionary = Game.native_traits.get(t, {})
		_check(nt.has("id") and nt.has("name") and String(nt.get("desc", "")) != "", "%s natives have a trait with a name and description" % t)
	_check(Game.native_from(1) > Game.native_from(2) and Game.native_from(2) > Game.native_from(3) and Game.native_from(3) > 1, "native traits arrive earlier in later rings")
	var steps: Array = Game.econ["tier_hp"]
	var rising := steps.size() == Game.regions.size() and float(steps[0]) == 1.0
	var keys: Array = Game.econ["tier_waves"]
	for i in range(1, steps.size()):
		var toughness := float(steps[i]) * float(Game.waves[keys[i]]["hp_scale"])
		rising = rising and toughness > float(steps[i - 1]) * float(Game.waves[keys[i - 1]]["hp_scale"])
	_check(rising, "every region started later is tougher than the one before it (tier_hp x wave set)")

	# A save's first region keeps its natives and bosses plain, starting with the opening defense.
	Game.new_game(["A", "B", "C"])
	var opening = Battle.new()
	opening.setup(_first_stage("n"), Game.bench_machines(), 777)
	var plain_native = _spawn_enemy(opening, "crawler", opening.region_type, 12)
	var plain_boss = _spawn_enemy(opening, "titan", opening.region_type, 12)
	_check(opening.gentle and plain_native.trait_id == "" and plain_boss.mech.is_empty(), "the opening defense has no native traits or boss mechanics")

	var b = _region_battle("alkali", 3)
	var u = b.units[0]
	var from: int = b.native_from
	var early = _spawn_enemy(b, "crawler", "alkali", from - 1)
	var native = _spawn_enemy(b, "crawler", "alkali", from)
	var visitor = _spawn_enemy(b, "crawler", "noble", from)
	var boss = _spawn_enemy(b, "warden", "alkali", from)
	_check(not b.gentle and from == Game.native_from(2) and early.trait_id == "" and native.trait_id == "volatile" and visitor.trait_id == ""
		and boss.trait_id == "" and String(boss.mech.get("id", "")) == "rally", "only the region's own natives carry its trait, from the ring's wave; bosses get a mechanic instead")
	# Every stage of a save's first region stays plain, whenever it is played.
	var second = Battle.new()
	second.setup(Game.stage_by_id("n3b"), Game.bench_machines(), 777, 0)
	_check(second.gentle and _spawn_enemy(second, "crawler", second.region_type, 12).trait_id == ""
		and _spawn_enemy(second, "behemoth", second.region_type, 12).mech.is_empty(), "the rest of a save's first region has no native traits or boss mechanics either")
	native.split = 1
	_stand(b, native, u.pos)
	var guard_radius := float(native.trait_def["radius"])
	_check(native.pos.distance_to(u.pos) <= guard_radius, "test setup: the native stands within its burst of the creature")
	b._kill(native, u)
	var child = b.enemies[-1]
	var dazed: float = u.daze_time
	_check(dazed > 0.0 and child.trait_id == "volatile", "a Volatile native dazes creatures near where it dies, and its split young inherit the trait")
	_stand(b, child, u.pos)
	b._kill(child, u)
	_check(is_equal_approx(u.daze_time, dazed), "a creature just dazed shrugs off the next burst")
	var target = _spawn_enemy(b, "crawler", "noble", from)
	_stand(b, target, u.pos)
	var shots: int = u.shot_count
	var hp_before: float = target.hp
	for i in 20:
		b._update_unit(u, Battle.STEP)
	_check(u.shot_count == shots and target.hp == hp_before and not b.use_active(u), "a dazed creature can't attack or use its active")
	for i in 400:
		b.update(Battle.STEP)
	_check(u.daze_time <= 0.0 and target.hp < hp_before, "the daze wears off and the creature attacks again")

	b = _region_battle("alkaline", 3)
	native = _spawn_enemy(b, "crawler", "alkaline")
	native.speed = 30.0
	b._update_enemies(Battle.STEP)
	var calm: float = native.speed
	native.hp = native.max_hp * (float(native.trait_def["threshold"]) + 0.05)
	b._update_enemies(Battle.STEP)
	var still_calm: bool = is_equal_approx(native.speed, calm)
	native.hp = native.max_hp * (float(native.trait_def["threshold"]) - 0.05)
	b._update_enemies(Battle.STEP)
	var flared: float = native.speed
	b._update_enemies(Battle.STEP)
	_check(is_equal_approx(calm, 30.0) and is_equal_approx(flared, 30.0 * (1.0 + float(native.trait_def["speed"]))) and flared > calm and still_calm and is_equal_approx(native.speed, flared), "a Flaring native speeds up once, at low health")

	b = _region_battle("transition", 3)
	u = b.units[0]
	native = _spawn_enemy(b, "crawler", "transition")
	native.max_hp = 100.0
	native.hp = 100.0
	var capped: float = b.deal(u, native, 100000.0)
	_check(is_equal_approx(capped, 100.0 * float(native.trait_def["cap"])) and capped < 100.0 and native.alive, "no single hit takes more than the Tempered cap of a native's health")
	b.deal(u, native, 100000.0, true)
	_check(not native.alive, "damage over time ignores the Tempered cap")

	b = _region_battle("metalloid", 3)
	u = b.units[0]
	u.passives = [{"type": "aura", "radius": 90.0, "damage": 0.5, "range": 0.0, "crit": 0.0, "rate": 0.0, "strength": 1.0}]
	b.act("deploy", {"unit": 1, "cell": _cell_args(_cell_near(b, u.pos + Vector2(40, 0)))})
	native = _spawn_enemy(b, "crawler", "metalloid")
	_stand(b, native, u.pos)
	b.update(Battle.STEP)
	_check(u.jammed and b.units[1].deployed and not b.use_active(u) and b.units[1].buff_dmg == 0.0, "a Jamming native locks nearby actives and silences their auras")
	native.dist = 0.0
	native.pos = b.pos_at(0.0, 0)
	b.update(Battle.STEP)
	_check(not u.jammed and b.units[1].buff_dmg > 0.0, "the jam lifts once the native has moved on")

	b = _region_battle("carbon", 3)
	u = b.units[0]
	var pair_a = _spawn_enemy(b, "crawler", "carbon")
	var pair_b = _spawn_enemy(b, "crawler", "carbon")
	var loner = _spawn_enemy(b, "crawler", "carbon")
	pair_a.dist = 60.0
	pair_b.dist = 70.0
	loner.dist = 200.0
	b._update_enemies(Battle.STEP)
	var sheltered: float = b.deal(u, pair_a, 100.0)
	var exposed: float = b.deal(u, loner, 100.0)
	_check(pair_a.bonded and pair_b.bonded and not loner.bonded and is_equal_approx(sheltered, exposed * 0.7), "Bonded natives take 30% less while another is close")

	b = _region_battle("halogen", 3)
	u = b.units[0]
	var near_one = _spawn_enemy(b, "crawler", "halogen")
	var far_one = _spawn_enemy(b, "crawler", "halogen")
	near_one.pos = u.pos + Vector2(30, 0)
	far_one.pos = u.pos + Vector2(90, 0)
	var close_hit: float = b.deal(u, near_one, 100.0)
	var long_hit: float = b.deal(u, far_one, 100.0)
	_check(is_equal_approx(long_hit, close_hit * 0.65) and is_equal_approx(b.deal(u, far_one, 100.0, true), close_hit), "Shrouded natives shrug off part of a long shot, but not damage over time")

	b = _region_battle("noble", 3)
	u = b.units[0]
	native = _spawn_enemy(b, "crawler", "noble")
	visitor = _spawn_enemy(b, "crawler", "alkali")
	native.dist = 100.0
	for e in [native, visitor]:
		b._slow(e, 0.5, 2.0)
		b._stun(e, 1.0)
		b._apply_effect(u, e, {"type": "knockback", "distance": 30.0})
	_check(native.slow == 0.0 and native.stun_time == 0.0 and is_equal_approx(native.dist, 100.0) and visitor.slow == 0.5 and visitor.stun_time > 0.0, "Inert natives can't be slowed, stunned or knocked back; other enemies still can")

	b = _region_battle("radioactive", 3)
	u = b.units[0]
	native = _spawn_enemy(b, "crawler", "radioactive")
	_stand(b, native, u.pos)
	var rate: float = b.stat_rate(u)
	b._kill(native, u)
	b._update_threats(Battle.STEP)
	var fallout := float(native.trait_def["slow"])
	_check(b.hazards.size() == 1 and fallout > 0.0 and is_equal_approx(u.chill, fallout) and is_equal_approx(b.stat_rate(u), rate * (1.0 - fallout)), "an Irradiating native leaves fallout that slows the attacks of creatures in it")
	b._update_threats(10.0)
	b._update_threats(Battle.STEP)
	_check(b.hazards.is_empty() and u.chill == 0.0, "the fallout fades")
	for i in Battle.MAX_HAZARDS + 10:
		var extra = _spawn_enemy(b, "crawler", "radioactive")
		b._kill(extra, u)
	_check(b.hazards.size() == Battle.MAX_HAZARDS, "fallout patches are capped")

	Game.new_game(["A", "B", "C"])
	var finale = Battle.new()
	finale.setup(Game.stage_by_id("beacon"), Game.bench_machines(), 777)
	var mixed := true
	for t in Game.type_order:
		mixed = mixed and _spawn_enemy(finale, "crawler", String(t), finale.native_from).trait_id == String(Game.native_traits[t]["id"])
	_check(mixed, "at the beacon every enemy carries its own element's trait")


func _check_boss_mechanics() -> void:
	var used := {}
	for key in Game.waves:
		if Game.waves[key] is Dictionary and Game.waves[key].has("boss"):
			used[String(Game.waves[key]["boss"])] = true
	for st in Game.stages:
		if st.has("boss"):
			used[String(st["boss"])] = true
	var ids := {}
	for kind in used:
		var mech: Dictionary = Game.boss_mechs.get(kind, {})
		ids[String(mech.get("id", ""))] = true
		_check(mech.has("id") and String(mech.get("desc", "")) != "", "the %s has a mechanic with a description" % kind)
	_check(ids.size() == used.size(), "every boss has a different mechanic")

	var b = _region_battle("alkali", 1)
	var u = b.units[0]
	var boss = _spawn_enemy(b, "titan", "alkali")
	boss.speed = 10.0
	_stand(b, boss, u.pos)
	boss.mech_cd = 0.0
	b._update_enemies(Battle.STEP)
	var held: float = boss.dist
	_check(boss.mech_windup > 0.0 and u.daze_time == 0.0, "the Titan rears up before it stomps")
	for i in 30:
		b._update_enemies(Battle.STEP)
	_check(is_equal_approx(boss.dist, held), "it holds still while it winds up")
	u.daze_guard = 5.0
	for i in 40:
		b._update_enemies(Battle.STEP)
	_check(u.daze_time > 0.0 and boss.mech_windup < 0.0 and boss.mech_cd > 0.0 and boss.dist > held, "the stomp dazes creatures in reach, even ones that just shook off a daze, then it walks on")
	boss.dist = 0.0
	boss.pos = b.pos_at(0.0, 0)
	boss.mech_cd = 0.0
	b._update_enemies(Battle.STEP)
	_check(boss.mech_windup < 0.0, "it doesn't stomp with nobody in reach")

	b = _region_battle("alkali", 3)
	boss = _spawn_enemy(b, "warden", "alkali", 15)
	b.wave_stats[15] = {"total": 1, "resolved": 0, "killed": 0, "leaked": 0, "done": false}
	b._update_enemies(Battle.STEP)
	_check(b.pending.is_empty(), "the Warden holds its pack back until it is hurt")
	boss.hp = boss.max_hp * 0.6
	b._update_enemies(Battle.STEP)
	var first_pack: int = b.pending.size()
	b._update_enemies(Battle.STEP)
	_check(first_pack >= 3 and first_pack <= 10 and b.pending.size() == first_pack and int(b.wave_stats[15]["total"]) == 1 + first_pack
		and b.pending.all(func(p): return int(p["wave"]) == 15 and not p["boss"]), "at 66% health the Warden calls one pack into its own wave")
	boss.hp = boss.max_hp * 0.1
	b._update_enemies(Battle.STEP)
	b._update_enemies(Battle.STEP)
	_check(b.pending.size() == 2 * first_pack and boss.mech_step == 2, "and a second at 33%, then no more")

	b = _region_battle("alkali", 6)
	u = b.units[0]
	boss = _spawn_enemy(b, "behemoth", "alkali")
	boss.speed = 12.0
	b._slow(boss, 0.5, 5.0)
	b.apply_dot(u, boss, 5.0, 5.0)
	boss.hp = boss.max_hp * 0.7
	var start: float = boss.dist
	b._update_enemies(Battle.STEP)
	_check(boss.charge_time > 0.0 and boss.slow == 0.0 and boss.dots.is_empty() and is_equal_approx(boss.dist - start, 12.0 * float(boss.mech["speed"]) * Battle.STEP) and float(boss.mech["speed"]) > 1.0, "the Behemoth shakes off slows and damage over time and charges")
	b._slow(boss, 0.5, 5.0)
	b._stun(boss, 2.0)
	_check(boss.slow == 0.0 and boss.stun_time == 0.0, "nothing holds it while it charges")
	for i in 200:
		b._update_enemies(Battle.STEP)
	b._slow(boss, 0.5, 5.0)
	_check(boss.charge_time <= 0.0 and boss.slow == 0.5 and boss.mech_step == 1, "the charge ends and it can be slowed again")

	Game.new_game(["A", "B", "C"])
	b = Battle.new()
	b.setup(Game.stage_by_id("beacon"), Game.bench_machines(), 777)
	b.charge = 100000
	for i in 2:
		b.act("deploy", {"unit": i, "cell": _cell_args(Bot.best_cell(b, b.units[i]))})
	boss = _spawn_enemy(b, "colossus", "noble")
	boss.damage_by[0] = 50.0
	boss.damage_by[1] = 900.0
	boss.mech_cd = 0.0
	b._update_enemies(Battle.STEP)
	_check(boss.mech_target == b.units[1] and b.units[1].daze_time == 0.0, "the Colossus marks the creature that has hurt it most")
	for i in 80:
		b._update_enemies(Battle.STEP)
	_check(b.units[1].daze_time > 2.0 and b.units[0].daze_time == 0.0 and boss.mech_target == null, "and knocks that one out")


func _check_relocation() -> void:
	var b = _solo_battle(String(Game.starters[0]))
	var u = b.units[0]
	b.act("upgrade", {"unit": 0, "path": 0})
	var tiers: Array = u.tiers.duplicate()
	var old: Vector2i = u.cell
	var spots: Array = b.placement_cells.filter(func(c): return b.placement_error(c, u) == "" and c != old)
	spots.sort_custom(func(x, y): return Vector2(x - old).length() > Vector2(y - old).length())
	var far: Vector2i = spots[0]
	var cost: int = b.move_cost(u)
	var deploy_price: int = roundi((float(Game.econ["deploy_base"]) + float(Game.econ["deploy_per_level"]) * Game.level_growth(u.level)) * b.econ_f)
	_check(cost > 0 and cost < deploy_price, "moving costs less than deploying (%d vs %d)" % [cost, deploy_price])
	var before: int = b.charge
	var deploys: int = b.deploys
	_check(b.act("move", {"unit": 0, "cell": _cell_args(far)}), "a deployed creature can be moved to open ground")
	_check(u.cell == far and u.pos == b.placement_position(far) and b.charge == before - cost and u.tiers == tiers and b.deploys == deploys
		and u.cooldown >= float(Game.econ["move_settle"]), "it pays the move cost, keeps its upgrades and settles in before attacking")
	_check(b.placement_error(old) == "" and b.placement_error(far) != "" and b.unit_at(u.pos) == u, "its old ground is free and its new ground is taken")
	var nudge: Array = b.placement_cells.filter(func(c): return absi(c.x - far.x) + absi(c.y - far.y) == 1 and b.placement_error(c, u) == "")
	if not nudge.is_empty():
		_check(b.placement_error(nudge[0]) != "" and b.act("move", {"unit": 0, "cell": _cell_args(nudge[0])}), "a creature can shift onto ground its own footprint covers")
	var here: Vector2i = u.cell
	var path_cell := Vector2i(int(b.stage["path"][1][0]), int(b.stage["path"][1][1]))
	_check(not b.act("move", {"unit": 0, "cell": _cell_args(here)}) and not b.act("move", {"unit": 0, "cell": _cell_args(path_cell)}), "it can't move onto its own spot or the path")
	b.charge = cost - 1
	_check(not b.act("move", {"unit": 0, "cell": _cell_args(old)}) and u.cell == here, "it can't move without the Charge")
	Game.new_game(["A", "B", "C"])
	var reserve = Battle.new()
	reserve.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 777)
	reserve.charge = 100000
	_check(not reserve.act("move", {"unit": 0, "cell": _cell_args(Bot.best_cell(reserve, reserve.units[0]))}), "a creature in reserve can't be moved")

	# A logged run with pressures and a move replays exactly.
	Game.new_game(["A", "B", "C"])
	var log := RunLog.new()
	var id := Game.next_run_id()
	log.open(id, "se1")
	var run = Battle.new()
	run.setup(Game.stage_by_id("se1"), Game.bench_machines(), 4242, 3, {"pressures": ["p_hardened", "p_stampede"]})
	run.logger = log.write
	run.log_start(id)
	var moved := false
	var t := 0
	while not run.over and t < MAX_TICKS:
		Bot.step(run)
		if not moved and run.wave_idx >= 2 and run.units[0].deployed:
			var mover = run.units[0]
			var open: Array = run.placement_cells.filter(func(c): return run.placement_error(c, mover) == "" and c != mover.cell)
			run.charge += run.move_cost(mover)
			moved = run.act("move", {"unit": 0, "cell": _cell_args(open[0])})
		if run.wave_idx >= 4 and run.waves_cleared >= 3:
			run.act("retreat")
			break
		run.update(Battle.STEP)
		t += 1
	log.close({"stage": "se1", "victory": run.victory})
	var data := Replay.load_run(log.path)
	# The test hands the mover its fare, which a replay can't know about; give the replay the same.
	var replayed = Battle.new()
	replayed.setup(data["stage"], data["bench"], int(data["seed"]), int(data["tier"]), data["opts"])
	var actions: Array = data["actions"]
	var i := 0
	while not replayed.over and replayed.tick <= run.tick + 5:
		while i < actions.size() and int(actions[i]["tick"]) <= replayed.tick:
			if String(actions[i]["action"]) == "move":
				replayed.charge += replayed.move_cost(replayed.units[0])
			replayed.act(String(actions[i]["action"]), actions[i]["args"])
			i += 1
		if replayed.over:
			break
		replayed.update(Battle.STEP)
	_check(moved and data["opts"]["pressures"] == ["p_hardened", "p_stampede"] and int(data["tier"]) == 3
		and replayed.tick == run.tick and replayed.charge == run.charge and replayed.core_hp == run.core_hp and replayed.waves_cleared == run.waves_cleared
		and replayed.units[0].cell == run.units[0].cell, "a run with pressures and a move replays exactly from its log (tick %d)" % run.tick)


func _check_pressures() -> void:
	var seen := {}
	for m in Game.mutators["mutators"]:
		seen[String(m["id"])] = true
	var sound := true
	for p in Game.pressures():
		sound = sound and not seen.has(String(p["id"])) and float(p.get("bonus", 0.0)) > 0.0 and String(p.get("desc", "")) != "" and Game.mutator(String(p["id"])) == p
		seen[String(p["id"])] = true
	_check(sound and Game.pressures().size() >= 4, "every pressure has its own id, a description and a bonus")
	Game.new_game(["A", "B", "C"])
	_check(not Game.pressures_open(), "pressures stay out of a new game's first launch")
	var stage := Game.stage_by_id("se1")
	var base = Battle.new()
	base.setup(stage, Game.bench_machines(), 99, 2)
	var hard = Battle.new()
	hard.setup(stage, Game.bench_machines(), 99, 2, {"pressures": ["p_hardened", "p_brittle_core", "no_such_pressure"]})
	_check(hard.pressure_ids == ["p_hardened", "p_brittle_core"] and hard.mutator_ids == base.mutator_ids and hard.waves.size() == base.waves.size(), "unknown pressures are dropped and the run's rolled conditions stay the same")
	_check(is_equal_approx(hard.hp_mult, base.hp_mult * 1.3) and hard.core_max == base.core_max / 2, "pressures change the fight: tougher enemies, half a reactor")
	var bonus := Game.pressure_bonus(hard.pressure_ids)
	_check(is_equal_approx(bonus, 0.45) and is_equal_approx(float(hard.rules["xp_mult"]), float(base.rules.get("xp_mult", 1.0)) * 1.45)
		and is_equal_approx(hard._mod_all("points_mult"), base._mod_all("points_mult") + 0.45), "and pay for it in XP and salvage")
	_check(hard.summary()["pressures"] == hard.pressure_ids and is_equal_approx(float(hard.summary()["seconds"]), 0.0), "the summary names the pressures and the run's length")
	var lost := Game.apply_results({"stage": stage, "victory": false, "rows": [], "leftover": 0, "points": {}, "core_hp": 0, "core_max": 10,
		"waves_cleared": 2, "waves_total": 15, "pressures": ["p_hardened"]})
	_check(Game.pressure_best("se1") == 0 and lost["pressures"] == ["p_hardened"], "a loss under pressure sets no record")
	Game.apply_results({"stage": stage, "victory": true, "rows": [], "leftover": 0, "points": {}, "core_hp": 10, "core_max": 10,
		"waves_cleared": 15, "waves_total": 15, "pressures": ["p_hardened", "p_plated"]})
	Game.apply_results({"stage": stage, "victory": true, "rows": [], "leftover": 0, "points": {}, "core_hp": 10, "core_max": 10,
		"waves_cleared": 15, "waves_total": 15, "pressures": ["p_hardened"]})
	_check(Game.pressure_best("se1") == 2 and Game.pressures_open(), "a win records the most pressures a stage was cleared under")
	var kept: Dictionary = JSON.parse_string(Game.save_text())
	Game.save = kept
	Game._normalize()
	_check(Game.pressure_best("se1") == 2, "the record survives a save and load")


func _check_daily() -> void:
	_check(Game.daily_key(0) == "1970-01-01" and Game.daily_key(1797379200) == "2026-12-16" and Game.daily_key(1797379200 + 86399) == "2026-12-16"
		and Game.daily_key(1797379200 + 86400) == "2026-12-17", "the daily defense changes at midnight UTC")
	Game.new_game(["A", "B", "C"])
	var cfg: Dictionary = Game.econ["daily"]
	var same := JSON.stringify(Game.daily_spec("2026-12-16")) == JSON.stringify(Game.daily_spec("2026-12-16"))
	var valid := true
	var seeds := {}
	var stages := {}
	for day in 40:
		var spec := Game.daily_spec(Game.daily_key(1797379200 + day * 86400))
		var st := Game.stage_by_id(String(spec["stage"]))
		seeds[int(spec["seed"])] = true
		stages[String(spec["stage"])] = true
		var per_class := {}
		for m in spec["bench"]:
			per_class[m["type"]] = int(per_class.get(m["type"], 0)) + 1
			valid = valid and Game.models.has(String(m["model"])) and int(m["level"]) == int(cfg["level_base"]) + int(cfg["level_per_tier"]) * int(spec["tier"]) and int(m["id"]) < 0
		valid = valid and not st.is_empty() and String(st.get("region", "")) != "" and not st.get("boss_stage", false)
		valid = valid and int(spec["tier"]) >= int(cfg["tiers"][0]) and int(spec["tier"]) <= int(cfg["tiers"][1]) and int(spec["seed"]) > 0
		valid = valid and (spec["bench"] as Array).size() == int(cfg["squad"]) and per_class.values().all(func(n): return n <= int(cfg["per_class"]))
		valid = valid and spec["pressures"].size() == 1
		valid = valid and spec["bench"].slice(0, 2).map(func(m): return m["type"]) == Game.counters_of(Game.stage_type(st))
		valid = valid and (spec["pressures"] as Array).all(func(id): return float(Game.mutator(String(id)).get("bonus", 0.0)) > 0.0)
	_check(same and valid and seeds.size() >= 39 and stages.size() >= 10, "each day's defense is the same for everyone, valid, and different from other days (%d stages over 40 days)" % stages.size())

	# Nothing from the save reaches a daily run: mastery, levels and the squad itself.
	var spec := Game.daily_spec("2026-12-16")
	var stage := Game.stage_by_id(String(spec["stage"]))
	var opts := {"pressures": spec["pressures"], "plain": true}
	var fresh = Battle.new()
	fresh.setup(stage, spec["bench"], int(spec["seed"]), int(spec["tier"]), opts)
	for t in Game.type_order:
		Game.save["mastery"][t] = true
	Game.save["route"] = Game.regions.map(func(r): return r["id"])
	var veteran = Battle.new()
	veteran.setup(stage, Game.daily_spec("2026-12-16")["bench"], int(spec["seed"]), int(spec["tier"]), opts)
	var equal: bool = fresh.charge == veteran.charge and fresh.hp_mult == veteran.hp_mult and fresh.tier == veteran.tier and fresh.waves.size() == veteran.waves.size()
	for i in fresh.units.size():
		equal = equal and is_equal_approx(fresh.stat_damage(fresh.units[i]), veteran.stat_damage(veteran.units[i])) and fresh.units[i].model_id == veteran.units[i].model_id
	var campaign = Battle.new()
	campaign.setup(stage, spec["bench"], int(spec["seed"]), int(spec["tier"]))
	_check(equal and veteran.plain and campaign.stat_damage(campaign.units[0]) > veteran.stat_damage(veteran.units[0]), "a veteran's save and a new one start the daily defense identically")

	_check(fresh.mutator_ids.is_empty() and fresh.pressure_ids == spec.pressures and fresh.units.size() == 8,
		"the daily issues a full squad and only the advertised pressure")
	var opening_cost := 0
	for i in 3:
		opening_cost += fresh.deploy_cost(fresh.units[i])
		_check(fresh.deploy(fresh.units[i], Bot.best_cell(fresh, fresh.units[i])), "daily opening can afford deployment %d" % (i + 1))
	_check(opening_cost + fresh.charge == veteran.charge and fresh.deploys == 3, "the three opening placements pay normal costs")
	var expected_hp := float(cfg.max_stage_hp) * float(fresh.wave_cfg.hp_scale) * float(fresh.enemy_mod.hp_mult) * Game.tier_hp(fresh.tier)
	_check(float(stage.hp_mult) > float(cfg.max_stage_hp) and is_equal_approx(fresh.hp_mult, expected_hp),
		"the two-lane daily caps the map's extra health before tier and pressure scaling")
	var s: Dictionary = cfg["score"]
	var run := {"waves_cleared": 15, "waves_total": 15, "victory": true, "core_hp": 20, "core_max": 20, "leftover": 100000, "seconds": 0.0}
	var ceiling := Game.daily_score(run)
	_check(ceiling == 15 * int(s["wave"]) + int(s["win"]) + int(s["core"]) + int(s["charge_cap"]) + int(s["pace"]), "a perfect run scores every part in full (%d)" % ceiling)
	var hurt := run.duplicate()
	hurt["core_hp"] = 5
	var slow := run.duplicate()
	slow["seconds"] = 100000.0
	var loss := {"waves_cleared": 14, "waves_total": 15, "victory": false, "core_hp": 0, "core_max": 20, "leftover": 100000, "seconds": 0.0}
	_check(Game.daily_score(hurt) < ceiling and Game.daily_score(slow) == ceiling - int(s["pace"]) and Game.daily_score(loss) == 14 * int(s["wave"]), "reactor damage, a slow pace and a loss each cost score")

	Game.new_game(["A", "B", "C"])
	var before := Game.save_text()
	var rows := []
	for m in spec["bench"]:
		rows.append({"m": m, "deployed": true, "damage": 100.0, "support": 0.0, "kills": 3, "xp": 500.0})
	var sum := {"run_id": "D-1", "stage": stage, "victory": true, "leftover": 40, "rows": rows, "points": {"alkali": 50}, "cards": [], "reactions": {},
		"mutators": [], "pressures": spec["pressures"], "seconds": 300.0, "core_hp": 18, "core_max": 20, "waves_cleared": 15, "waves_total": 15}
	var res := Game.apply_daily(sum, "2026-12-16")
	var after: Dictionary = JSON.parse_string(Game.save_text())
	var daily: Dictionary = after["daily"]
	after.erase("daily")
	_check(JSON.stringify(after) == JSON.stringify(JSON.parse_string(before)) and (res["rows"] as Array).all(func(r): return int(r["levels_gained"]) == 0 and int(r["m"]["level"]) == int(spec["level"])),
		"a daily run changes nothing in the campaign: no XP, salvage or clears")
	_check(int(daily["best"]) == Game.daily_score(sum) and res["daily"]["improved"] and int(res["daily"]["score"]) == Game.daily_best("2026-12-16"), "it keeps the day's best score")
	sum["core_hp"] = 2
	res = Game.apply_daily(sum, "2026-12-16")
	_check(not res["daily"]["improved"] and int(res["daily"]["best"]) > int(res["daily"]["score"]) and int(Game.save["daily"]["tries"]) == 2, "a worse run doesn't lower it")
	Game.apply_daily(sum, "2026-12-17")
	_check(Game.daily_best("2026-12-16") == 0 and Game.daily_best("2026-12-17") == Game.daily_score(sum) and int(Game.save["daily"]["tries"]) == 1 and int(Game.save["daily"]["days"]) == 2, "a new day starts a new best")

	# The bot lost the original December 16 draw on wave eight. Play through the boss.
	var log := RunLog.new()
	var id := Game.next_run_id()
	log.open(id, String(stage["id"]))
	var b = Battle.new()
	b.setup(stage, spec["bench"], int(spec["seed"]), int(spec["tier"]), opts)
	b.logger = log.write
	b.log_start(id)
	var t := 0
	while not b.over and t < MAX_TICKS:
		if t % 6 == 0:
			Bot.step(b)
		b.update(Battle.STEP)
		t += 1
	_check(b.victory and b.waves_cleared == b.waves.size(), "the issued squad can clear the December 16 daily")
	log.close({"stage": stage["id"], "victory": b.victory})
	var data := Replay.load_run(log.path)
	var r := Replay.run_headless(data)
	_check(r["match"] and data["opts"]["plain"] and Game.daily_score(b.summary()) > b.waves_cleared * int(s["wave"]),
		"a complete daily victory replays exactly from the log and earns a clear bonus")


func _check_defense_sound() -> void:
	var bank = load(DefenseSfx.BANK_PATH)
	var missing := []
	for cue in DefenseSfx.CUES:
		if bank == null or not bank.clips.has(DefenseSfx.CUES[cue][0]):
			missing.append(cue)
	_check(bank != null and missing.is_empty(), "every defense cue has a baked clip %s" % str(missing))
	# The opening waves of a bot run: everything the battle announces must be a cue the player knows.
	Game.new_game(["A", "B", "C"])
	var heard := {}
	var b = Battle.new()
	b.setup(Game.stage_by_id("se1"), Game.bench_machines(), 31, 3)
	b.cue.connect(func(cue_name): heard[cue_name] = true)
	var t := 0
	while not b.over and t < MAX_TICKS:
		Bot.step(b)
		if b.wave_idx >= 5 and b.waves_cleared >= 4:
			b.act("retreat")
			break
		b.update(Battle.STEP)
		t += 1
	var unknown := heard.keys().filter(func(cue_name): return not DefenseSfx.CUES.has(cue_name))
	for r in Game.reactions["reactions"]:
		if not DefenseSfx.CUES.has("reaction_" + String(r["effect"])):
			unknown.append("reaction_" + String(r["effect"]))
	_check(unknown.is_empty() and heard.has("wave") and heard.has("kill") and heard.has("deploy") and heard.has("wave_clear") and heard.has("defeat"),
		"a defense only raises cues the sound player knows %s (heard %s)" % [str(unknown), str(heard.keys())])
	var cf_before := Game.defense_sound()
	Game.set_defense_sound(false)
	var off := not Game.defense_sound()
	Game.set_defense_sound(true)
	_check(cf_before and off and Game.defense_sound(), "defense sound can be switched off and on")


# --- balance ----------------------------------------------------------------

func _suite_balance() -> void:
	var only := String(opts.get("stage", ""))
	var ring := int(opts.get("ring", "0"))
	var squad := String(opts.get("squad", ""))
	var runs := int(opts.get("runs", str(RUNS)))
	print("%s, %d runs per stage, tier %d (%s waves)" % ["Squad " + squad if squad != "" else "Fresh level-1 starters", runs, _balance_tier(), Game.econ["tier_waves"][_balance_tier()]])
	for stage in Game.stages:
		if only != "" and stage["id"] != only:
			continue
		if ring > 0 and int(stage["ring"]) != ring:
			continue
		var wins := 0
		var core_sum := 0
		var waves_sum := 0
		var leftover_sum := 0
		var cards_sum := 0
		var upgrades_sum := 0
		var reactions_sum := 0
		var secs := 0.0
		var died_at := []
		for i in runs:
			Game.new_game(["A", "B", "C"])
			if squad != "":
				_set_squad(squad)
			var b = _play(stage, Game.bench_machines(), _balance_tier())
			if b.victory:
				wins += 1
			else:
				died_at.append(b.waves_cleared + 1)
			core_sum += b.core_hp
			waves_sum += b.waves_cleared
			leftover_sum += b.charge
			cards_sum += b.cards_bought.size()
			for u in b.units:
				upgrades_sum += b.upgrade_tiers(u)
			for k in b.reaction_counts:
				reactions_sum += int(b.reaction_counts[k])
			secs += b.time
		print("%-18s wins %d/%d  core %4.1f  waves %4.1f  left %3.0f  cards %4.1f  upg %4.1f  react %3.0f  %3.0fs%s" % [
			stage["name"], wins, runs, float(core_sum) / runs, float(waves_sum) / runs, float(leftover_sum) / runs,
			float(cards_sum) / runs, float(upgrades_sum) / runs, float(reactions_sum) / runs, secs / runs, ("  lost at wave " + str(died_at)) if not died_at.is_empty() else ""])


## "Na:6,Cu:5,Cl:6" -> replace the bench with those models at those levels.
func _set_squad(spec: String) -> void:
	Game.save["machines"] = []
	Game.save["bench"] = []
	for part in spec.split(","):
		var bits := part.split(":")
		var m := Game.make_machine(bits[0], bits[0])
		m["level"] = int(bits[1]) if bits.size() > 1 else 1
		Game.save["machines"].append(m)
		Game.save["bench"].append(m["id"])


# --- campaign ---------------------------------------------------------------

func _suite_campaign() -> void:
	print("Defend six stages in every region, then the Beacon.")
	Game.new_game(["Pip", "Rivet", "Moss"])
	var stuck := false
	while Game.regions_completed() < Game.regions.size() and not stuck:
		var rid := Game.current_region()
		if rid == "":
			rid = _pick_region()
			var reg := Game.region(rid)
			print("  -> region %d of 8: %s (%s, %s waves)" % [Game.regions_completed() + 1, reg["name"], Game.type_name(String(reg["type"])), Game.wave_key(_first_stage(rid))])
		for st in _region_chain(rid):
			if Game.save["cleared"].has(st["id"]):
				continue
			if not _campaign_stage(st):
				stuck = true
				break
	if not stuck:
		stuck = not _campaign_stage(Game.stage_by_id("beacon"))
	_check(not stuck, "all regional chapters and the Beacon finale can be completed in one campaign")
	var pts := {}
	for t in Game.type_order:
		if Game.points(t) > 0:
			pts[t] = Game.points(t)
	print("    %s: regions %d/8, cores %d/8, creatures %d, salvage left: %s" % ["STUCK" if stuck else "DONE", Game.regions_completed(), Game.cores(), (Game.save["machines"] as Array).size(), JSON.stringify(pts)])


## Up to 3 tries; if they all fail, replay the two most recently cleared stages for XP and salvage,
## then 3 more tries. Returns whether the stage was cleared.
func _campaign_stage(stage: Dictionary) -> bool:
	for round in 2:
		for attempt in 3:
			if _campaign_play(stage, "try %d" % (round * 3 + attempt + 1)):
				return true
		if round == 0:
			var recent: Array = (Game.save["cleared"] as Dictionary).keys().slice(-2)
			for id in recent:
				_campaign_play(Game.stage_by_id(String(id)), "grind")
	return false


func _campaign_play(stage: Dictionary, tag: String) -> bool:
	if not Game.stage_unlocked(stage):
		return false
	_pick_bench(stage)
	var position := _position(stage, tag) if opts.has("positions") else {}
	var b = _play(stage, Game.bench_machines())
	if opts.has("positions"):
		position["result"] = {"seed": b.run_seed, "win": b.victory, "core": b.core_hp, "core_max": b.core_max,
			"waves": b.waves_cleared, "waves_total": b.waves.size(), "mutators": b.mutator_ids}
		var f := FileAccess.open(String(opts["positions"]), FileAccess.READ_WRITE if FileAccess.file_exists(String(opts["positions"])) else FileAccess.WRITE)
		f.seek_end()
		f.store_line(JSON.stringify(position))
		f.close()
	var res := Game.apply_results(b.summary())
	var squad := []
	for r in res["rows"]:
		squad.append("%s%s L%d" % [r["m"]["model"], "*" if r["mvp"] else "", r["m"]["level"]])
	var career: Array = res["rows"].map(func(r): return _career_xp(r["m"]))
	career.sort()
	var extra := ""
	if res["core"] != "":
		extra = "  CORE %s (%d/8)" % [res["core"], Game.cores()]
	if res["ending"]:
		extra = "  ENDING"
	var react := 0
	for k in res["reactions"]:
		react += int(res["reactions"][k])
	print("%-19s %s %-6s core %2d/%2d  waves %2d/%d  cards %2d  react %4d  xp %5.1fk  [%s]%s" % [
		stage["name"], "WIN " if res["victory"] else "LOSS", tag, res["core_hp"], res["core_max"], res["waves_cleared"], res["waves_total"],
		(res["cards"] as Array).size(), react, float(career[-1]) / 1000.0, " ".join(squad), extra])
	_recruit_all()
	return res["victory"]


## --positions=<file>: each attempt's squad as it starts, for the difficulty lab (tools/balance/lab.py).
func _position(stage: Dictionary, tag: String) -> Dictionary:
	var rid := String(stage.get("region", ""))
	return {"stage": stage["id"], "tag": tag, "tier": Game.region_tier(rid) if rid != "" else 0,
		"regions_done": Game.regions_completed(), "mastery": (Game.save["mastery"] as Dictionary).keys(),
		"bench": Game.bench_machines().map(func(m): return {"model": m["model"], "type": m["type"], "level": m["level"], "xp": m["xp"]})}


## The direction a sensible player picks: where their strongest creatures have the best type matchups.
func _pick_region() -> String:
	var mine: Array = (Game.save["machines"] as Array).duplicate()
	mine.sort_custom(func(a, b): return int(a["level"]) > int(b["level"]))
	mine = mine.slice(0, Game.bench_size())
	var best := ""
	var best_score := -1.0
	for r in Game.regions:
		var rid := String(r["id"])
		if Game.region_complete(rid):
			continue
		var score := 0.0
		for m in mine:
			score += Game.type_mult(String(m["type"]), String(r["type"]))
		if score > best_score:
			best_score = score
			best = rid
	return best


## A region's stages in play order, following each stage's "requires".
func _region_chain(rid: String) -> Array:
	var chain := [_first_stage(rid)]
	var rest := Game.region_stages(rid)
	while chain.size() < rest.size():
		var prev := String(chain[-1]["id"])
		var next := rest.filter(func(st): return String(st.get("requires", "")) == prev)
		if next.is_empty():
			break
		chain.append(next[0])
	return chain


## Every XP point a creature has earned (its level's worth plus progress toward the next).
func _career_xp(m: Dictionary) -> float:
	var total := float(m["xp"])
	for lv in range(1, int(m["level"])):
		total += Game.xp_to_next(lv)
	return total


## Best squad for the stage, the way a sensible player picks: level times type advantage, then a nudge
## for machines that complete a reaction with someone already picked.
func _pick_bench(stage: Dictionary) -> void:
	var rt := Game.stage_type(stage)
	var pool: Array = (Game.save["machines"] as Array).duplicate()
	var picked := []
	var classes := []
	while picked.size() < Game.bench_size() and not pool.is_empty():
		var best = null
		var best_score := -1.0
		for m in pool:
			# About 70% of a region's enemies are its element; the rest are mixed.
			var share := float(Game.econ["region_type_share"]) if rt != "" else 0.0
			var mult := share * (Game.type_mult(m["type"], rt) if rt != "" else 1.0) + (1.0 - share)
			# Strength from level (not the raw level number, so any XP curve picks alike), the creature's own
			# damage output, and type advantage.
			var score := (1.0 + float(Game.econ["level_damage"]) * Game.level_growth(int(m["level"]))) * _base_dps(String(m["model"])) * mult
			if Game.reactions_for(classes + [m["type"]]).size() > Game.reactions_for(classes).size():
				score *= 1.25
			if classes.count(m["type"]) >= 2:
				score *= 0.7
			if score > best_score:
				best_score = score
				best = m
		picked.append(best)
		classes.append(best["type"])
		pool.erase(best)
	Game.save["bench"] = picked.map(func(m): return int(m["id"]))


## A creature's damage per second from its file (support creatures count as an average attacker).
func _base_dps(model_id: String) -> float:
	var cd := Game.model(model_id)
	for p in cd.get("passives", []):
		if String(p.get("type", "")) == "aura":
			return 10.0
	var n := float(maxi(1, int(cd["attack"].get("targets", 1))))
	if String(cd["attack"]["delivery"]) == "pulse":
		n = 3.0
	return float(cd["stats"]["damage"]) * float(cd["stats"]["rate"]) * n


## Accept all guaranteed stage rewards before choosing the next squad.
func _recruit_all() -> void:
	while not Game.pending_find().is_empty():
		Game.befriend(Game.random_names(1)[0])


# --- helpers ----------------------------------------------------------------

## The region wave set for balance runs: --tier=N, otherwise the first region.
func _balance_tier() -> int:
	if opts.has("tier"):
		return int(opts["tier"])
	return 0


func _play(stage: Dictionary, bench: Array, tier: int = -1):
	var b = Battle.new()
	b.setup(stage, bench, 0, tier)
	if opts.has("log"):
		var log := RunLog.new()
		var id := Game.next_run_id()
		log.open(id, String(stage["id"]))
		b.logger = log.write
		b.log_start(id)
		b.ended.connect(func(v): log.close({"stage": stage["id"], "victory": v}))
		print("    log: " + log.path)
	var t := 0
	while not b.over and t < MAX_TICKS:
		Bot.step(b)
		b.update(Battle.STEP)
		t += 1
	if not b.over:
		push_error("Stage %s did not finish in time" % stage["id"])
	return b


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1
