extends Control
## Command center: planetary map, next mission, region route, discoveries and the ready squad.

const UI = preload("res://scripts/ui.gd")
const SurveyMap = preload("res://scripts/screens/survey_map.gd")
const CompanionReveal = preload("res://scripts/screens/companion_reveal.gd")

const CENTER := SurveyMap.CENTER

var main
var params := {}
var survey: SurveyMap
var guide_buttons := {}
var stage_buttons := {}
var progress_buttons := {}
var journal_button: Button
var guide_button: Button
var mission_button: Button
var map_heading: Label
var map_hint: Label
var survey_hint := ""
var next_stage: Dictionary
## The region on the local recruitment card.
var discovery_region := ""
var find_name: LineEdit
var find_keep: Button
var find_release: Button
var find_decided := false
var joined_notice: Control


func _ready() -> void:
	next_stage = Game.recommended_stage()
	add_child(UI.backdrop())
	add_child(UI.place(UI.panel(), 8, 40, 360, 312))
	survey = SurveyMap.new()
	survey.recommended = next_stage
	var core := String(params.get("core_delivery", ""))
	if core != "" and Game.has_core(core):
		survey.delivery = core
	add_child(UI.place(survey, 0, 0, 640, 360))
	_build()

func _build() -> void:
	add_child(UI.place(UI.rect(UI.PANEL_DARK), 0, 0, 640, 32))
	add_child(UI.place(UI.label("COMMAND CENTER", 13, UI.TEXT), 12, 6, 140, 20))
	var status := UI.rich("{check} %d/%d REGIONS SECURED" % [Game.regions_completed(), Game.regions.size()], 8, UI.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(UI.place(status, 150, 11, 150, 12))
	if Game.pressures_open():
		var best := Game.daily_best(Game.daily_key())
		var daily := UI.button("Daily  %d" % best if best > 0 else "Daily defense", func(): main.open_daily(), 8)
		daily.tooltip_text = "Everyone gets the same squad and one pressure. Retry for free to beat your daily score."
		add_child(UI.place(daily, 306, 6, 82, 20))
	journal_button = UI.button("Journal", func(): main.goto("journal"), 8)
	journal_button.tooltip_text = "Story and field notes from your journey."
	add_child(UI.place(journal_button, 394, 6, 62, 20))
	var species := []
	for cls in Game.type_order:
		species.append_array(Game.guide_species(cls))
	var guide_text := "{book} GUIDE %d/%d" % [Game.guide_met_count(species), species.size()]
	guide_button = UI.primary(UI.rich_button(guide_text, func(): main.goto("guide"), 8), UI.ACCENT)
	UI.set_button_rich(guide_button, guide_text, UI.BG)
	add_child(UI.place(guide_button, 462, 6, 112, 20))
	add_child(UI.place(UI.button("Menu", func(): main.goto("title"), 8), 580, 6, 48, 20))
	map_heading = UI.label("PLANETARY SURVEY", 8, UI.ACCENT)
	add_child(UI.place(map_heading, 18, 48, 132, 12))
	add_child(UI.place(UI.label("Win a defense to meet a creature.", 8, UI.CHARGE), 202, 48, 160, 12))
	var current := Game.current_region()
	survey_hint = "Choose a direction. The glowing stage suits your squad."
	if current != "":
		survey_hint = "Finish %s to open the next direction." % Game.region(current)["name"]
	elif Game.regions_completed() >= Game.regions.size():
		survey_hint = "All regions secured. Return to the beacon."
	map_hint = UI.label(survey_hint, 7, UI.DIM)
	add_child(UI.place(map_hint, 18, 64, 340, 12))
	_stage_nodes()
	_region_guides()
	_mission_card()
	_region_progress()
	_discovery_card()
	_squad_strip()
	_core_tooltips()
	if not Game.pending_find().is_empty():
		_find_dialog()


func _stage_nodes() -> void:
	for st in Game.stages:
		if bool(st.get("finale", false)):
			_finale_node(st)
			continue
		var col := Game.stage_color(st)
		var done: bool = Game.save["cleared"].has(st["id"])
		var open := Game.stage_unlocked(st)
		var sub := 1 if String(st["id"]).ends_with("b") else 0
		var pos := _node_pos(Game.region_index(String(st["region"])), int(st["ring"]), sub)
		var label := "%d%s" % [int(st["ring"]), "B" if sub == 1 else "A"]
		if bool(st.get("boss_stage", false)):
			label = "{core}"
		elif bool(st.get("mastery", false)):
			label = "{crown}"
		var b := UI.rich_button(label if open else "{lock}", _open_stage.bind(st), 6)
		b.add_theme_stylebox_override("normal", UI.sb(col if done else col.darkened(0.7), UI.ACCENT if st == next_stage else col, 1))
		b.add_theme_stylebox_override("hover", UI.sb(col.darkened(0.3), Color.WHITE, 1))
		b.add_theme_stylebox_override("disabled", UI.sb(col.darkened(0.85), col.darkened(0.55), 1))
		b.disabled = not open
		UI.set_button_rich(b, label if open else "{lock}", UI.BG if done else col.lightened(0.3))
		b.tooltip_text = _stage_tip(st)
		add_child(UI.place(b, pos.x - 8, pos.y - 6, 16, 12))
		stage_buttons[String(st["id"])] = b


func _stage_tip(st: Dictionary) -> String:
	var tip := "%s / %s\n%s" % [st["name"], Game.stage_place(st), st["blurb"]]
	if not Game.stage_unlocked(st):
		tip += "\n" + Game.unlock_hint(st)
	elif Game.save["cleared"].has(st["id"]):
		tip += "\nCleared. Replay to train your creatures."
	if bool(st.get("boss_stage", false)):
		tip += "\nDefeat the Warden to recover this region's element core."
	if bool(st.get("mastery", false)):
		tip += "\nDefeat the Behemoth: +10% damage for this class, forever."
	return tip


func _mission_card() -> void:
	if next_stage.is_empty():
		return
	var col := Game.stage_color(next_stage)
	var card := UI.panel()
	card.add_theme_stylebox_override("panel", UI.sb(UI.PANEL, col.darkened(0.2)))
	add_child(UI.place(card, 376, 40, 256, 116))
	add_child(UI.place(UI.rect(col), 377, 41, 3, 112))
	var heading := "NEXT MISSION" if Game.current_region() != "" else "SUGGESTED DIRECTION"
	if bool(next_stage.get("finale", false)):
		heading = "BEACON RESTORED" if Game.save["cleared"].has(next_stage["id"]) else "RETURN TO THE BEACON"
	add_child(UI.place(UI.label(heading, 7, UI.ACCENT), 388, 48, 232, 10))
	add_child(UI.place(UI.label(String(next_stage["name"]), 13, col.lightened(0.3)), 388, 62, 232, 18))
	var reg := Game.region(String(next_stage.get("region", "")))
	var chain := _ordered_stages(String(next_stage.get("region", "")))
	var sub := "%s / STAGE %d OF %d" % [reg.get("name", "Crash Site"), chain.find(next_stage) + 1, chain.size()]
	if bool(next_stage.get("finale", false)):
		sub = "ALL EIGHT CORES RECOVERED"
	add_child(UI.place(UI.label(sub, 7, UI.DIM), 388, 84, 232, 10))
	var blurb := UI.wrap_label(String(next_stage.blurb), 232, 8, UI.TEXT)
	blurb.max_lines_visible = 2
	add_child(UI.place(blurb, 388, 99, 232, 28))
	var action := "REPLAY FINALE" if Game.save["cleared"].has(next_stage["id"]) else "ASSEMBLE SQUAD"
	mission_button = UI.primary(UI.button(action, _open_stage.bind(next_stage), 9), col)
	mission_button.tooltip_text = _stage_tip(next_stage)
	add_child(UI.place(mission_button, 388, 130, 232, 20))


func _ordered_stages(rid: String) -> Array:
	var chain := Game.region_stages(rid)
	chain.sort_custom(func(a, b): return Game._stage_order(a) < Game._stage_order(b))
	return chain


func _region_progress() -> void:
	add_child(UI.place(UI.panel(), 376, 164, 256, 66))
	var rid := String(next_stage.get("region", ""))
	if rid == "":
		add_child(UI.place(UI.label("EIGHT CORES / ONE BEACON", 8, UI.ACCENT), 388, 172, 232, 12))
		for i in Game.type_order.size():
			var cls: String = Game.type_order[i]
			var core := UI.rich("{core}", 12, Game.type_color(cls) if Game.has_core(cls) else UI.FAINT)
			add_child(UI.place(core, 392 + i * 28, 190, 22, 16))
		add_child(UI.place(UI.label("Keep the Beacon online through the final wave.", 7, UI.DIM), 388, 214, 232, 10))
		return
	var chain := _ordered_stages(rid)
	var title := String(Game.region(rid).get("name", "THE BEACON"))
	add_child(UI.place(UI.label(title.to_upper(), 8, UI.ACCENT), 388, 172, 178, 12))
	var route := []
	var completed := Game.region_cleared(rid)
	for st: Dictionary in chain:
		var id := String(st["id"])
		route.append({"id":id, "label":"%d%s" % [int(st["ring"]), "B" if id.ends_with("b") else "A"],
			"action":_open_stage.bind(st), "open":Game.stage_unlocked(st), "done":Game.save["cleared"].has(id), "tip":_stage_tip(st)})
	var count := UI.label("%d/%d" % [completed, route.size()], 8, UI.DIM)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(count, 576, 172, 44, 12))
	for i in route.size():
		var entry: Dictionary = route[i]
		var b := UI.button(entry["label"], entry["action"], 7)
		b.disabled = not entry["open"]
		b.tooltip_text = entry["tip"]
		if entry["done"]:
			b.add_theme_color_override("font_color", UI.GOOD)
		var width := 230.0 / route.size()
		add_child(UI.place(b, 388 + i * width, 191, width - 3, 16))
		progress_buttons[entry["id"]] = b
	var cls := String(Game.region(rid)["type"])
	var note := "Core docked / Behemoth at 3B" if Game.has_core(cls) else "Warden at 2A guards the %s core" % Game.type_name(cls)
	var core_note := UI.label(note, 7, UI.DIM)
	if cls == survey.delivery:
		core_note.text = "Installing the %s core…" % Game.type_name(cls)
		survey.core_docked.connect(func(_cls): core_note.text = note)
	add_child(UI.place(core_note, 388, 214, 232, 10))


## The guide offers extra encounters in any visited region.
func _discovery_card() -> void:
	discovery_region = String(next_stage.get("region", ""))
	if discovery_region.is_empty():
		discovery_region = Game.save.route.back()
	var reg := Game.region(discovery_region)
	var cls := String(reg.get("type", Game.type_order[0]))
	add_child(UI.place(UI.panel(), 376, 238, 256, 64))
	add_child(UI.place(UI.label("LOCAL CREATURES / %s" % String(reg.get("name", "")).to_upper(), 7, UI.ACCENT), 388, 244, 190, 10))
	add_child(UI.place(UI.button("Guide", func(): main.goto("guide", {"class": cls}), 6), 580, 242, 40, 14))
	var residents := Game.region_residents(discovery_region)
	var unmet := residents.filter(func(id): return not Game.has_met(String(id)))
	var id := String(unmet[0]) if not unmet.is_empty() else String(residents[0])
	var portrait := UI.portrait(id, 36)
	if not Game.has_met(id):
		portrait.modulate = Color(0.05, 0.08, 0.09)
	add_child(UI.place(portrait, 388, 260, 36, 36))
	add_child(UI.place(UI.label("%d of %d met" % [Game.guide_met_count(residents), residents.size()], 10, Game.type_color(cls).lightened(0.3)), 434, 258, 140, 14))

	var find := UI.button("Guide  ·  %d salvage" % Game.points(cls), func(): main.goto("guide", {"class": cls}), 8)
	find.tooltip_text = "Win here to meet a creature. Spend %d local salvage in the guide for an extra encounter." % Game.recruit_cost()
	add_child(UI.place(find, 434, 278, 182, 18))


func _squad_strip() -> void:
	add_child(UI.place(UI.panel(), 376, 310, 256, 42))
	add_child(UI.place(UI.label("YOUR SQUAD", 6, UI.ACCENT), 386, 314, 90, 9))
	var squad := Game.bench_machines()
	var joined: Dictionary = params.get("joined", {})
	var target := Rect2()
	var count := UI.label("%d/%d ready / %d owned" % [squad.size(), Game.bench_size(), (Game.save["machines"] as Array).size()], 6, UI.DIM)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(count, 476, 314, 146, 9))
	for i in squad.size():
		var m: Dictionary = squad[i]
		var portrait := UI.portrait(String(m["model"]), 22, int(m["level"]))
		portrait.tooltip_text = "%s / %s / Lv %d" % [m["name"], Game.form_name(String(m["model"]), int(m["level"])), m["level"]]
		add_child(UI.place(portrait, 386 + i * 29, 326, 22, 22))
		portrait.mouse_filter = Control.MOUSE_FILTER_PASS
		if not joined.is_empty() and joined["id"] == m["id"]:
			target = Rect2(portrait.position, Vector2(22, 22))
	if not joined.is_empty():
		_joined_feedback(joined, target if target.has_area() else Rect2(563, 314, 57, 10))


func _joined_feedback(companion: Dictionary, target: Rect2) -> void:
	var col := Game.type_color(String(companion["type"])).lightened(0.18)
	var trim := UI.panel()
	trim.add_theme_stylebox_override("panel", UI.sb(Color(0, 0, 0, 0), col, 0))
	add_child(UI.place(trim, target.position.x - 2, target.position.y - 2, target.size.x + 4, target.size.y + 4))
	trim.modulate.a = 0.0
	joined_notice = Control.new()
	joined_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joined_notice.modulate.a = 0.0
	add_child(UI.place(joined_notice, 385, 266, 236, 34))
	var plate := UI.panel()
	plate.add_theme_stylebox_override("panel", UI.sb(Color("#10242a"), col))
	joined_notice.add_child(UI.place(plate, 0, 0, 236, 34))
	joined_notice.add_child(UI.place(UI.portrait(String(companion["model"]), 26), 4, 4, 26, 26))
	joined_notice.add_child(UI.place(UI.label(String(companion["name"]), 11, col), 38, 4, 188, 14))
	joined_notice.add_child(UI.place(UI.label("JOINED YOUR SQUAD" if (Game.save["bench"] as Array).has(companion["id"]) else "JOINED YOUR ROSTER", 7, UI.TEXT), 38, 20, 188, 10))
	var arrive := create_tween().set_parallel(true)
	arrive.tween_property(joined_notice, "position:y", 276.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	arrive.tween_property(joined_notice, "modulate:a", 1.0, 0.22)
	arrive.chain().tween_property(trim, "modulate:a", 1.0, 0.22)
	arrive.chain().tween_interval(1.5)
	arrive.chain().tween_property(joined_notice, "modulate:a", 0.0, 0.35)
	arrive.tween_property(trim, "modulate:a", 0.0, 0.35)
	arrive.chain().tween_callback(joined_notice.queue_free)
	arrive.tween_callback(trim.queue_free)


func _core_tooltips() -> void:
	for i in Game.regions.size():
		var region: Dictionary = Game.regions[i]
		var cls := String(region["type"])
		var socket := Control.new()
		socket.mouse_filter = Control.MOUSE_FILTER_PASS
		var title := "%s core\n" % Game.type_name(cls)
		if cls == survey.delivery:
			socket.tooltip_text = title + "Connecting to the Beacon"
			survey.core_docked.connect(func(_cls): socket.tooltip_text = title + "Connected to the Beacon")
		else:
			var status := "Connected to the Beacon" if Game.has_core(cls) else "Held by the Warden at %s 2A" % region["name"]
			socket.tooltip_text = title + status
		var pos := SurveyMap.manifest_position(i)
		add_child(UI.place(socket, pos.x - 9, pos.y - 8, 18, 16))


func _region_guides() -> void:
	for i in Game.regions.size():
		var reg: Dictionary = Game.regions[i]
		var rid := String(reg["id"])
		if Game.region_cleared(rid) == 0:
			continue
		var residents := Game.region_residents(rid)
		var met := residents.filter(func(id): return Game.has_met(String(id))).size()
		var pos := CENTER + Vector2.from_angle(-PI / 2.0 + i * TAU / Game.regions.size() + 0.38) * 98.0
		var b := UI.rich_button("{book}%d/%d" % [met, residents.size()], func(): main.goto("guide", {"class": reg["type"]}), 6)
		b.tooltip_text = "%s / %d of %d local species met" % [reg["name"], met, residents.size()]
		add_child(UI.place(b, pos.x - 15, pos.y - 6, 30, 12))
		guide_buttons[rid] = b


func _finale_node(st: Dictionary) -> void:
	var open := Game.stage_unlocked(st)
	var ship := Button.new()
	ship.focus_mode = Control.FOCUS_NONE
	ship.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if open else Control.CURSOR_ARROW
	ship.pressed.connect(_open_stage.bind(st))
	ship.disabled = not open
	for state in ["normal", "disabled", "pressed"]:
		ship.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	ship.add_theme_stylebox_override("hover", UI.sb(Color(UI.WARN, 0.08), Color(UI.WARN, 0.8), 0))
	ship.tooltip_text = "%s\n%s" % [st["name"], "Prepare the beacon mission." if open else Game.unlock_hint(st)]
	add_child(UI.place(ship, CENTER.x - 26, CENTER.y - 17, 52, 34))
	stage_buttons[String(st["id"])] = ship


## A field find keeps its place in the queue until the player adopts it or lets it go.
func _find_dialog() -> void:
	var find := Game.pending_find()
	var id := String(find["model"])
	var md := Game.model(id)
	var col := Game.type_color(String(md["class"]))
	var rarity := String(md["rarity"])
	var stage := Game.stage_by_id(String(find.get("stage", "")))
	var home := String(Game.region(String(find["region"])).get("name", "the wilds"))
	survey.hold_delivery = true
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(layer, 0, 0, 640, 360))
	layer.add_child(UI.place(UI.rect(Color(0.024, 0.043, 0.067, 0.85)), 0, 0, 640, 360))
	var p := UI.panel()
	p.add_theme_stylebox_override("panel", UI.sb(Color("#14232d"), col.darkened(0.25)))
	layer.add_child(UI.place(p, 80, 48, 480, 264))
	layer.add_child(UI.place(UI.label(home.to_upper(), 8, col.lightened(0.32)), 96, 60, 448, 12))
	var origin := "Your salvage attracted a visitor. Give it a name to recruit it."
	if not stage.is_empty():
		origin = "A creature approached after %s." % String(stage["name"])
	layer.add_child(UI.place(UI.label(origin, 8, UI.DIM), 96, 77, 448, 12))
	UI.rule(layer, 96, 94, 448, Color(col, 0.48))

	var encounter := CompanionReveal.new()
	encounter.model = id
	layer.add_child(UI.place(encounter, 96, 105, 180, 155))
	var title := UI.label(String(md["name"]), 19, col.lightened(0.45))
	layer.add_child(UI.place(title, 292, 106, 251, 26))
	var detail := "%s  /  %s%s" % [Game.element_symbol(id), rarity.capitalize(), "  /  New species" if bool(find.get("new", false)) else ""]
	layer.add_child(UI.place(UI.label(detail, 9, Game.rarity_color(rarity)), 293, 138, 250, 12))
	var description := UI.wrap_label(String(md["desc"]), 252, 9, UI.TEXT)
	layer.add_child(UI.place(description, 292, 161, 252, 52))
	layer.add_child(UI.place(UI.rich(Game.creature_summary(md), 8, UI.DIM), 292, 212, 252, 16))
	layer.add_child(UI.place(UI.label("Name your companion", 8, UI.DIM), 292, 230, 252, 10))
	find_name = LineEdit.new()
	find_name.text = Game.random_names(1)[0]
	find_name.max_length = 16
	find_name.select_all_on_focus = true
	find_name.add_theme_font_size_override("font_size", 10)
	layer.add_child(UI.place(find_name, 292, 242, 252, 20))
	find_name.text_submitted.connect(func(_t): _keep_find())
	find_name.call_deferred("grab_focus")
	find_release = UI.button("Let it go", _release_find, 8)
	find_release.tooltip_text = "Win another defense in %s to meet it again." % home
	layer.add_child(UI.place(find_release, 96, 275, 100, 22))
	find_keep = UI.primary(UI.button("BRING ALONG", _keep_find, 9), col)
	layer.add_child(UI.place(find_keep, 410, 274, 134, 24))
	title.modulate.a = 0.22
	var reveal := create_tween()
	reveal.tween_property(title, "modulate:a", 1.0, 0.45).set_delay(0.23).set_trans(Tween.TRANS_SINE)


func _keep_find() -> void:
	if find_decided:
		return
	find_decided = true
	var n := find_name.text.strip_edges()
	_leave_find(Game.befriend(n if n != "" else Game.random_names(1)[0]))


func _release_find() -> void:
	if find_decided:
		return
	find_decided = true
	Game.let_go()
	_leave_find({})


func _leave_find(joined: Dictionary) -> void:
	var delivery := survey.delivery if survey.delivery_age < SurveyMap.INSTALL_AT else ""
	main.goto("hub", {"joined": joined, "core_delivery": delivery})


func _node_pos(region_idx: int, ring: int, sub: int = 0) -> Vector2:
	return SurveyMap.stage_position(region_idx, ring, sub)


func _open_stage(s: Dictionary) -> void:
	main.goto("bench", {"stage": s})
