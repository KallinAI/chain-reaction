extends Control
## Pre-stage squad picker: choose up to Game.bench_size() creatures from your roster for the bench.

const UI = preload("res://scripts/ui.gd")

var main
var params := {}
var stage: Dictionary
var region: Dictionary
var bench: Array = []
var note := ""
## The run's seed is rolled here so the squad screen can show this run's conditions.
var seed_value := 0
var mutator_ids: Array = []
## Optional extra conditions the player has switched on for this launch (Game.pressures).
var pressure_ids: Array = []


func _ready() -> void:
	stage = params["stage"]
	region = Game.region(String(stage["region"]))
	bench = (Game.save["bench"] as Array).duplicate()
	seed_value = (randi() % 2000000000) + 1
	mutator_ids = Game.roll_mutators(stage, seed_value)
	_rebuild()
	main.warm_defense_sound_soon()


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var rtype := Game.stage_type(stage)
	var rcol := Game.stage_color(stage)
	add_child(UI.backdrop())

	# Header
	add_child(UI.place(UI.rect(UI.PANEL_DARK), 0, 0, 640, 20))
	add_child(UI.place(UI.label("%s  -  %s" % [stage["name"], Game.stage_place(stage)], 9, rcol), 8, 3, 400, 14))
	add_child(UI.place(UI.label("FREE LAUNCH", 8, UI.CHARGE), 560, 4, 76, 12))
	var rid := String(stage.get("region", ""))
	var with_pressures := Game.pressures_open() and not Game.pressures().is_empty()
	if rid != "" and note == "" and not with_pressures:
		var residents := Game.region_residents(rid)
		var hint := UI.rich("{leaf} %d of %d local creatures met / win here to meet more" % [Game.guide_met_count(residents), residents.size()], 8, UI.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		add_child(UI.place(hint, 90, 338, 438, 12))

	add_child(UI.place(UI.panel(), 4, 24, 632, 66))
	var briefing := String(stage.blurb)
	add_child(UI.place(UI.wrap_label(briefing, 620, 8, UI.TEXT), 10, 27, 620, 12))
	var counters := ", ".join(Game.counters_of(rtype).map(func(t): return Game.type_name(t))) if rtype != "" else ""
	var resisted := ", ".join(Game.resisted_by(rtype).map(func(t): return Game.type_name(t))) if rtype != "" else ""
	var share := roundi(float(Game.econ["region_type_share"]) * 100.0)
	var l1 := UI.label("Enemies of every element converge on the beacon. Bring your strongest, most varied squad." if rtype == "" else "Enemies here are mostly %s (~%d%%).  Hits harder (x1.5): %s.   Resisted (x0.5): %s." % [Game.type_name(rtype).to_upper(), share, counters, resisted], 8, rcol.lightened(0.2))
	add_child(UI.place(l1, 10, 43, 620, 12))
	var wcfg := Game.wave_config(stage)
	var boss_id := String(stage.get("boss", wcfg["boss"]))
	var boss_name := String(Game.enemies[boss_id]["name"])
	# What the natives and the boss do here. A save's first region has neither.
	var gentle := rid != "" and Game.region_tier(rid) == 0
	var threats := []
	if not gentle:
		var nt: Dictionary = Game.native_traits.get(rtype, {})
		var from := Game.native_from(Game.stage_ring(stage))
		if rtype == "":
			threats.append("Every enemy carries its element's trait%s" % ("" if from <= 1 else " (wave %d on)" % from))
		elif not nt.is_empty():
			threats.append("%s natives%s: %s" % [nt["name"], "" if from <= 1 else " (wave %d on)" % from, nt["desc"]])
		var mech: Dictionary = Game.boss_mechs.get(boss_id, {})
		if not mech.is_empty():
			threats.append("%s %s: %s" % [boss_name, mech["name"], mech["desc"]])
	var l2 := UI.rich("{wave} %d waves   {crown} elites every %dth   {skull} the %s at the end   {salvage} %s" % [int(wcfg["count"]), int(wcfg["elite_every"]), boss_name, "mixed salvage" if rtype == "" else "mostly " + Game.type_name(rtype)], 8, UI.DIM)
	if stage.get("boss_stage", false):
		l2 = UI.rich("{wave} %d waves   {crown} elites every %dth   {skull} the %s guards the %s core   {salvage} mostly %s" % [int(wcfg["count"]), int(wcfg["elite_every"]), boss_name, Game.type_name(rtype), Game.type_name(rtype)], 8, UI.DIM)
	add_child(UI.place(l2, 10, 55, 620, 12))
	var cond := "Drag creatures onto open ground. Keep paths clear; creatures need their own space." if threats.is_empty() else "{skull} " + "   {skull} ".join(threats)
	if stage.get("extra_paths", []).size() > 0:
		cond += "   {wave} Two lanes."
	for id in mutator_ids:
		var m := Game.mutator(String(id))
		cond += "   {%s} %s: %s" % [String(m.get("icon", "wave")), m["name"], m["desc"]]
	var l3 := UI.rich(cond, 7, UI.WARN if not mutator_ids.is_empty() or not threats.is_empty() else UI.DIM)
	l3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(UI.place(l3, 10, 67, 620, 22))

	# Inventory
	add_child(UI.place(UI.label("01 / ROSTER / SELECT YOUR SQUAD", 7, UI.DIM), 8, 94, 310, 10))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(UI.place(scroll, 4, 106, 422, 190 if with_pressures else 220))
	if with_pressures:
		_pressure_row()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(grid)
	for m in Game.save["machines"]:
		grid.add_child(_card(m, rtype))

	# Bench
	add_child(UI.place(UI.panel(), 432, 94, 204, 232))
	var slots := Game.bench_size()
	add_child(UI.place(UI.label("SQUAD  %d/%d" % [bench.size(), slots], 8, UI.TEXT), 438, 97, 120, 12))
	add_child(UI.place(UI.label("READY", 6, UI.FAINT), 596, 99, 34, 10))
	# 30px slots fit 6; bigger squads get compact slots with the matchup beside the name.
	var row := 30 if slots <= 6 else floori(180.0 / slots)
	var compact := row < 30
	for i in slots:
		var y := 110 + i * row
		if i < bench.size():
			var m := Game.machine_by_id(int(bench[i]))
			var col := Game.type_color(m["type"])
			var ps := row - 2 if compact else 24
			add_child(UI.place(UI.portrait(String(m.get("model", m["type"])), ps, int(m["level"])), 438, y + (0 if compact else 2), ps, ps))
			add_child(UI.place(UI.label(String(m["name"]), 9, col.lightened(0.2)), 466 if compact else 470, y - (1 if compact else 0), 110, 12))
			add_child(UI.place(UI.label("%s %s  Lv %d" % [Game.form_name(String(m.get("model", m["element"])), int(m["level"])), Game.type_name(m["type"]), int(m["level"])], 7, UI.DIM), 466 if compact else 470, y + (10 if compact else 12), 120, 10))
			var mult := Game.type_mult(m["type"], rtype) if rtype != "" else 1.0
			if mult != 1.0:
				var ml := UI.label(UI.fmt_mult(mult) if compact else "%s here" % UI.fmt_mult(mult), 7, UI.WARN if mult > 1.0 else UI.BAD)
				if compact:
					ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				add_child(UI.place(ml, 546 if compact else 470, y + (0 if compact else 21), 38 if compact else 100, 10))
			add_child(UI.place(UI.button("remove", _toggle.bind(int(m["id"])), 7), 588, y + (3 if compact else 6), 42, 16))
		else:
			add_child(UI.place(UI.label("%02d / EMPTY SLOT" % (i + 1), 7, UI.FAINT), 445, y + (5 if compact else 8), 120, 10))
	# Reactions this squad can set off.
	var classes := []
	for id in bench:
		var t := String(Game.machine_by_id(int(id)).get("type", ""))
		if t != "" and not classes.has(t):
			classes.append(t)
	var rx := []
	for r in Game.reactions_for(classes):
		rx.append("%s%s %s" % [UI.salvage_icon(String(r["pair"][0])), UI.salvage_icon(String(r["pair"][1])), r["name"]])
	add_child(UI.place(UI.label("REACTIONS", 6, UI.ACCENT), 438, 291, 100, 9))
	var rl := UI.rich("  ".join(rx) if not rx.is_empty() else "None yet: pair elements that react (e.g. Alkali + Halogen).", 6, UI.TEXT if not rx.is_empty() else UI.FAINT)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(UI.place(rl, 438, 300, 194, 24))

	if note != "":
		var nl := UI.label(note, 8, UI.BAD)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(UI.place(nl, 120, 334, 400, 12))

	add_child(UI.place(UI.button("Back", func(): main.goto("hub"), 9), 8, 332, 70, 22))
	var go := UI.primary(UI.button("REPLAY" if Game.save.cleared.has(stage.id) else "LAUNCH", _launch, 10))
	go.tooltip_text = "Defenses cost nothing. Your squad keeps all earned XP."
	go.disabled = bench.is_empty() or not Game.stage_unlocked(stage)
	add_child(UI.place(go, 536, 332, 100, 22))


func _pressure_row() -> void:
	var bonus := roundi(Game.pressure_bonus(pressure_ids) * 100.0)
	var best := Game.pressure_best(String(stage["id"]))
	var head := "02 / PRESSURE / OPTIONAL, FOR MORE XP AND SALVAGE"
	if bonus > 0:
		head = "02 / PRESSURE / +%d%% XP AND SALVAGE THIS RUN" % bonus
	add_child(UI.place(UI.label(head, 7, UI.WARN if bonus > 0 else UI.DIM), 8, 298, 300, 10))
	if best > 0:
		var record := UI.label("BEST HERE: %d" % best, 7, UI.ACCENT)
		record.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(UI.place(record, 310, 298, 114, 10))
	var all: Array = Game.pressures()
	var w := 420.0 / all.size()
	for i in all.size():
		var p: Dictionary = all[i]
		var b := UI.button(String(p["name"]), _toggle_pressure.bind(String(p["id"])), 7)
		b.toggle_mode = true
		b.set_pressed_no_signal(pressure_ids.has(p["id"]))
		b.tooltip_text = "%s\n+%d%% XP and salvage." % [p["desc"], roundi(float(p["bonus"]) * 100.0)]
		add_child(UI.place(b, 5 + i * w, 309, w - 2, 17))


func _toggle_pressure(id: String) -> void:
	if pressure_ids.has(id):
		pressure_ids.erase(id)
	else:
		pressure_ids.append(id)
	call_deferred("_rebuild")


func _card(m: Dictionary, rtype: String) -> Control:
	var col := Game.type_color(m["type"])
	var in_bench := bench.has(int(m["id"]))
	var b := UI.button("", _toggle.bind(int(m["id"])), 8)
	b.toggle_mode = true
	b.set_pressed_no_signal(in_bench)
	b.custom_minimum_size = Vector2(208, 62)
	b.add_child(UI.place(UI.portrait(String(m.get("model", m["type"])), 30, int(m["level"])), 6, 6, 30, 30))
	var name_label := UI.label(String(m["name"]), 10, col.lightened(0.2))
	name_label.clip_text = true
	b.add_child(UI.place(name_label, 43, 4, 120, 14))
	var lv := UI.label("Lv %d" % int(m["level"]), 8, UI.TEXT)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_child(UI.place(lv, 163, 5, 38, 12))
	var t: Dictionary = Game.types[m["type"]]
	var mid := String(m.get("model", m["element"]))
	b.add_child(UI.place(UI.label("%s (%s) / %s" % [Game.form_name(mid, int(m["level"])), mid, t["name"]], 7, UI.DIM), 43, 19, 150, 10))
	var mult := Game.type_mult(m["type"], rtype) if rtype != "" else 1.0
	var ml := UI.label("%s vs region" % UI.fmt_mult(mult), 7, UI.WARN if mult > 1 else (UI.BAD if mult < 1 else UI.DIM))
	b.add_child(UI.place(ml, 43, 30, 96, 10))
	if in_bench:
		b.add_child(UI.place(UI.label("READY", 6, UI.ACCENT), 171, 31, 32, 9))
	UI.meter(b, 7, 46, 194, Game.xp_fraction(m), col)
	var stats := "%s / %d kills / %d MVP" % [t["role"], int(m["kills"]), int(m["mvps"])]
	b.add_child(UI.place(UI.label(stats, 6, UI.FAINT), 7, 50, 194, 10))
	b.tooltip_text = "%s: %s\n%s / %d stages cleared" % [Game.model_name(mid), String(Game.model(mid).get("desc", t["blurb"])), Game.xp_progress(m), int(m["stages_cleared"])]

	return b


func _toggle(id: int) -> void:
	note = ""
	if bench.has(id):
		bench.erase(id)
	elif bench.size() >= Game.bench_size():
		note = "The squad holds %d creatures. Remove one first." % Game.bench_size()
	else:
		bench.append(id)
	call_deferred("_rebuild")


func _launch() -> void:
	if bench.is_empty() or not Game.stage_unlocked(stage):
		return
	main.goto("stage", {"stage": stage, "seed": seed_value, "launch_bench": bench.duplicate(), "pressures": pressure_ids.duplicate()})
