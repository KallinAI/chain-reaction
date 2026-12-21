extends Control
## End-of-stage results: per-creature XP and level-ups, MVP, salvage banked and cards drafted.

const UI = preload("res://scripts/ui.gd")
const Evolution = preload("res://scripts/evolution.gd")
const CoreRecovery = preload("res://scripts/screens/core_recovery.gd")

var main
var params := {}
var res: Dictionary
var recovery: Control


func _ready() -> void:
	res = params["results"]
	_build()


func _build() -> void:
	var stage: Dictionary = res["stage"]
	var victory: bool = res["victory"]
	var core := String(res.get("core", ""))
	var recovered := core != ""
	var accent := Game.type_color(core).lightened(0.25) if recovered else (UI.GOOD if victory else UI.BAD)
	add_child(UI.backdrop())
	UI.rule(self, 40, 8, 160, accent)
	UI.rule(self, 440, 8, 160, accent)
	var daily: Dictionary = res.get("daily", {})
	var title_text := "STAGE CLEAR" if victory else "MISSION ENDED"
	if not daily.is_empty():
		title_text = "DAILY DEFENSE"
	elif recovered:
		title_text = "CORE RECOVERED"
	elif res.get("ending", false):
		title_text = "BEACON RESTORED"
	var title := UI.label(title_text, 20, UI.WARN if res.get("ending", false) else accent)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(title, 0, 8, 640, 26))
	var sub := "%s     {wave} %d/%d     {core} %d/%d" % [stage["name"], int(res["waves_cleared"]), int(res["waves_total"]), int(res["core_hp"]), int(res["core_max"])]
	add_child(UI.place(UI.rich(sub, 8, UI.DIM, HORIZONTAL_ALIGNMENT_CENTER), 0, 36, 640, 12))
	if not daily.is_empty():
		var line := "SCORE %d     BEST TODAY %d%s" % [int(daily["score"]), int(daily["best"]), "     NEW BEST" if daily["improved"] else ""]
		add_child(UI.place(UI.rich(line, 10, UI.WARN if daily["improved"] else UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER), 0, 48, 640, 14))
	elif String(res.get("mastery", "")) != "":
		var mt := String(res["mastery"])
		var mc := Game.type_color(mt)
		add_child(UI.place(UI.rich("{crown:%s}  %s MASTERY: every %s creature deals +10%% damage, forever." % [UI.hex(mc), Game.type_name(mt).to_upper(), Game.type_name(mt)], 10, mc.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER), 0, 48, 640, 14))
	elif res.get("ending", false):
		var ending := "Eight cores in sync. The last wave breaks and the valley lights up."
		var passage := UI.label(ending, 9, UI.WARN)
		passage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(UI.place(passage, 0, 48, 640, 14))
	elif res.get("first_clear", false):
		var message := "%s core ready for the Beacon" % Game.type_name(core) if recovered else "The route is clear. Your squad can move on."
		var camp_note := UI.label(message, 8, UI.ACCENT)
		camp_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(UI.place(camp_note, 0, 48, 640, 13))
	if not victory and daily.is_empty():
		var fl := UI.label("Your squad keeps its XP. Regroup and try again for free.", 8, UI.DIM)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(UI.place(fl, 0, 48, 640, 12))

	# Squad table. Rows are 22px; squads bigger than 6 get 17px rows with the form beside the name.
	var n_rows := (res["rows"] as Array).size()
	var row := 22 if n_rows <= 6 else 17
	var compact := row < 22
	var table_x := 220 if recovered else 40
	var table_w := 402 if recovered else 560
	add_child(UI.place(UI.panel(), table_x, 64, table_w, 22 + row * n_rows))
	add_child(UI.place(UI.rect(UI.PANEL_DARK), table_x + 1, 65, table_w - 2, 16))
	var columns := [34, 156, 227, 276, 330, 363] if recovered else [34, 160, 260, 340, 410, 480]
	var hx := columns.map(func(x): return x + table_x)
	var heads := ["CREATURE", "{up} LEVEL", "{xp} XP", "{dmg} DAMAGE", "{skull} KILLS", ""]
	for i in heads.size():
		var width: int = columns[i + 1] - columns[i] if i + 1 < columns.size() else table_w - columns[i] - 4
		add_child(UI.place(UI.rich(heads[i], 7, UI.FAINT), hx[i], 68, width, 10))
	var y := 82
	for r in res["rows"]:
		var m: Dictionary = r["m"]
		var col := Game.type_color(m["type"])
		var ps := 16 if compact else 18
		add_child(UI.place(UI.portrait(String(m.get("model", m["type"])), ps, int(m["level"])), table_x + 7, y + (0 if compact else 1), ps, ps))
		var nm := UI.label(String(m["name"]), 9, col.lightened(0.2))
		nm.clip_text = compact
		add_child(UI.place(nm, hx[0], y + (2 if compact else 0), 62 if compact else columns[1] - columns[0] - 5, 12))
		var cd := Game.model(String(m["model"]))
		var form := "%s %s" % [Evolution.form_name(cd, int(m["level"])), Game.type_name(m["type"])]
		if compact:
			var fl := UI.label(Evolution.form_name(cd, int(m["level"])), 7, UI.DIM)
			fl.clip_text = true
			add_child(UI.place(fl, hx[0] + 64, y + 4, columns[1] - columns[0] - 67, 10))
		else:
			add_child(UI.place(UI.label(form, 7, UI.DIM), hx[0], y + 11, columns[1] - columns[0] - 5, 10))
		var lv := "Lv %d" % int(m["level"])
		var lcol := UI.TEXT
		if int(r["levels_gained"]) > 0:
			lv = "Lv %d -> %d  UP!" % [int(r["level_before"]), int(m["level"])]
			lcol = UI.WARN
			if Evolution.tier(cd, int(r["level_before"])) < Evolution.tier(cd, int(m["level"])):
				lv = "Lv %d -> %d EVOLVED" % [int(r["level_before"]), int(m["level"])]
		add_child(UI.place(UI.label(lv, 8 if recovered else 9, lcol), hx[1], y + 3, columns[2] - columns[1] - 3, 12))
		var xp_txt := "+%d" % roundi(float(r["xp"]))
		add_child(UI.place(UI.label(xp_txt, 9, UI.CHARGE), hx[2], y + 3, 80, 12))
		var dmg := "%d" % roundi(float(r["damage"])) if r["deployed"] else "benched"
		add_child(UI.place(UI.label(dmg, 9, UI.TEXT if r["deployed"] else UI.FAINT), hx[3], y + 3, 70, 12))
		add_child(UI.place(UI.label(str(int(r["kills"])), 9, UI.TEXT), hx[4], y + 3, 60, 12))
		if r["mvp"]:
			add_child(UI.place(UI.rich("{crown} MVP", 8 if recovered else 10, UI.WARN), hx[5], y + 2, table_w - columns[5] - 4, 12))
		y += row
	var unspent := "Unspent {bolt}%d  ->  +%d {xp} each" % [int(res["leftover"]), roundi(float(res["leftover_share"]))]
	if not daily.is_empty():
		unspent = "Unspent {bolt}%d counts toward the score. The daily defense leaves the campaign as it was: no XP or salvage." % int(res["leftover"])
	add_child(UI.place(UI.rich(unspent, 8, UI.CHARGE), table_x + 6, y + 2, 540 if not daily.is_empty() else 300, 12))

	# Salvage and draft summary
	var cy := maxi(y + 22, 214)
	add_child(UI.place(UI.panel(), table_x, cy, table_w, 76))
	add_child(UI.place(UI.rich("{salvage} SALVAGE BANKED", 8, UI.ACCENT), table_x + 10, cy + 5, 200, 10))
	var discovery: Dictionary = res.get("discovery", {})
	if not discovery.is_empty():
		var reg := Game.region(String(discovery["region"]))
		var el := UI.rich("{leaf} A NEW COMPANION IS WAITING", 7, Game.type_color(String(reg["type"])).lightened(0.25), HORIZONTAL_ALIGNMENT_RIGHT)
		add_child(UI.place(el, table_x + 134, cy + 5, table_w - 144, 10))
	var earned: Dictionary = res["points"]
	var x := table_x + 10.0
	var cell_w := (table_w - 16.0) / Game.type_order.size()
	if earned.is_empty():
		add_child(UI.place(UI.label("None today: daily runs are scored, not banked." if not daily.is_empty() else "None. Salvage is banked each time a wave is cleared.", 8, UI.DIM), x, cy + 20, table_w - 20, 12))
	var shown := Game.type_order.filter(func(t): return earned.has(t))
	shown.sort_custom(func(a, b): return int(earned[a]) > int(earned[b]))
	for t in shown:
		var col := Game.type_color(t)
		var portrait_size := 14 if recovered else 18
		var text_inset := portrait_size + 3
		add_child(UI.place(UI.portrait(t, portrait_size), x, cy + 20, portrait_size, portrait_size))
		add_child(UI.place(UI.label("+%d" % int(earned[t]), 9, col.lightened(0.2)), x + text_inset, cy + 17, cell_w - text_inset - 2, 12))
		add_child(UI.place(UI.label(Game.type_name(t), 6, UI.DIM), x + text_inset, cy + 29, cell_w - text_inset - 2, 9))
		x += cell_w
	var rx: Dictionary = res.get("reactions", {})
	if rx.is_empty():
		add_child(UI.place(UI.label("No reactions. Aim a compatible pair at the same bend.", 7, UI.DIM), table_x + 10, cy + 44, table_w - 20, 10))
	else:
		var parts := []
		var total := 0
		for r in Game.reactions["reactions"]:
			if rx.has(r["id"]):
				parts.append("%s%s %s x%d" % [UI.salvage_icon(String(r["pair"][0])), UI.salvage_icon(String(r["pair"][1])), r["name"], int(rx[r["id"]])])
				total += int(rx[r["id"]])
		add_child(UI.place(UI.rich("REACTIONS %d   " % total + "   ".join(parts), 7, UI.TEXT), table_x + 10, cy + 44, table_w - 20, 10))
	var drafted: Array = res["cards"]
	if not drafted.is_empty():
		var names := []
		for id in drafted:
			for c in Game.cards:
				if c["id"] == id:
					names.append(String(c["name"]))
		add_child(UI.place(UI.label("Drafted: " + ", ".join(names), 7, UI.FAINT), table_x + 10, cy + 58, table_w - 20, 10))
	if recovered:
		recovery = CoreRecovery.new()
		recovery.core = core
		add_child(UI.place(recovery, 18, 64, 190, 226))

	if String(res.get("run_id", "")) != "":
		var conds := []
		for id in res.get("mutators", []) + res.get("pressures", []):
			conds.append("{%s}%s" % [String(Game.mutator(String(id)).get("icon", "wave")), Game.mutator(String(id))["name"]])
		var rl := UI.rich("RUN %s   %s" % [String(res["run_id"]), "  ".join(conds)], 6, UI.FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
		add_child(UI.place(rl, 300, 22, 300, 10))

	if not discovery.is_empty():
		var note := "A creature is waiting. You can name it and invite it to join your squad."
		add_child(UI.place(UI.wrap_label(note, 460, 8, UI.DIM), 46, 330, 460, 24))

	var continue_text := "MEET CREATURE" if not discovery.is_empty() else "CONTINUE"
	if not daily.is_empty():
		continue_text = "DAILY BOARD"
	if recovered:
		continue_text = "INSTALL CORE"
	add_child(UI.place(UI.primary(UI.button(continue_text, _continue, 9), accent if recovered else UI.ACCENT), 520, 330, 110, 24))


func _continue() -> void:
	if res.has("daily"):
		main.return_to_daily()
		return
	main.goto("hub", {"core_delivery": String(res.get("core", ""))})
