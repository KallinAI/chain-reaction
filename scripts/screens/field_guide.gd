extends Control
## Field guide entries are grouped by element. Each Carbon build has its own forms and home.

const Evolution = preload("res://scripts/evolution.gd")
const UI = preload("res://scripts/ui.gd")

var main
var params := {}
var cls := ""
var viewing_model := ""
var selected_builds := {}
var catalog_scroll: ScrollContainer
var catalog_list: Control
var catalog_ids: Array = []
var catalog_rows := {}
var catalog_generation := 0


func _ready() -> void:
	cls = String(params.get("class", ""))
	if cls == "":
		cls = String(Game.type_order[0])
	_rebuild()


func _rebuild() -> void:
	catalog_generation += 1
	catalog_rows.clear()
	catalog_scroll = null
	catalog_list = null
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_child(UI.backdrop())

	# Top bar
	add_child(UI.place(UI.rect(UI.PANEL_DARK), 0, 0, 640, 20))
	add_child(UI.place(UI.label("FIELD GUIDE / RESIDENTS", 9, UI.TEXT), 8, 3, 240, 14))
	var rid := ""
	for home in Game.regions:
		if home.type == cls:
			rid = home.id
	var cost := Game.recruit_cost()
	var text := "%s salvage  %d" % [Game.type_name(cls), Game.points(cls)]
	var hint := UI.label(text, 8, UI.CHARGE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(hint, 175, 4, 244, 12))
	var recruit := UI.button("Meet a creature  /  %d" % cost, _recruit.bind(rid), 8)
	recruit.disabled = Game.points(cls) < cost or Game.candidates(rid).is_empty()
	recruit.tooltip_text = "Spend %d local salvage to attract one new creature. Wins here also attract creatures for free." % cost
	if Game.candidates(rid).is_empty():
		recruit.tooltip_text = "Win more defenses here to unlock more species." if Game.region_cleared(rid) < 6 else "You have every creature available here."
	add_child(UI.place(recruit, 428, 2, 152, 16))
	add_child(UI.place(UI.button("Back", func(): main.goto("hub"), 8), 590, 2, 44, 16))

	# Left: element families, with how many of their species you've met
	add_child(UI.place(UI.panel(), 4, 24, 196, 332))
	add_child(UI.place(UI.label("01 / ELEMENT FAMILIES", 7, UI.ACCENT), 10, 28, 180, 10))
	for i in Game.type_order.size():
		var t: String = Game.type_order[i]
		var col := Game.type_color(t)
		var y := 42 + i * 39
		var b := UI.button("", _select.bind(t), 8)
		b.toggle_mode = true
		b.set_pressed_no_signal(t == cls)
		add_child(UI.place(b, 8, y, 188, 36))
		b.add_child(UI.place(UI.portrait(t, 28), 4, 4, 28, 28))
		b.add_child(UI.place(UI.label(Game.type_name(t), 9, col.lightened(0.2)), 38, 2, 100, 12))
		var ids := Game.guide_species(t)
		var total := ids.size()
		var met_count := Game.guide_met_count(ids)
		var met := UI.rich("{book}%d/%d" % [met_count, total], 10, UI.TEXT if met_count > 0 else UI.FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
		b.add_child(UI.place(met, 118, 2, 64, 14))
		var sub := "%d species  /  %d met" % [total, met_count] if total > 0 else "no species yet"
		b.add_child(UI.place(UI.label(sub, 6, UI.GOOD if total > 0 and met_count == total else UI.DIM), 38, 17, 146, 9))

	# Right: species for the selected class
	add_child(UI.place(UI.panel(), 206, 24, 430, 332))
	var col := Game.type_color(cls)
	add_child(UI.place(UI.label("02 / CREATURE FIELD GUIDE  -  %s" % Game.type_name(cls).to_upper(), 7, UI.ACCENT), 212, 28, 300, 10))
	var ids := Game.guide_species(cls)
	var have := UI.rich("{book} %d of %d met" % [Game.guide_met_count(ids), ids.size()], 8, col.lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(UI.place(have, 460, 27, 170, 12))
	var t_def: Dictionary = Game.types[cls]
	add_child(UI.place(UI.wrap_label("%s class / %s Strong vs %s." % [t_def["name"], t_def["blurb"], ", ".join((t_def["strong"] as Array).map(func(x): return Game.type_name(x)))], 418, 7, UI.DIM), 212, 41, 418, 20))

	if ids.is_empty():
		var msg := UI.wrap_label("No %s creatures have turned up on the planet yet." % Game.type_name(cls), 380, 9, UI.TEXT)
		add_child(UI.place(msg, 230, 120, 380, 80))
	else:
		# Two species per row; scrolls when a class has more than four creatures.
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(UI.place(scroll, 212, 64, 424, 276))
		var list := Control.new()
		list.custom_minimum_size = Vector2(418, ceili(ids.size() / 2.0) * 138)
		scroll.add_child(list)
		catalog_scroll = scroll
		catalog_list = list
		catalog_ids = ids
		scroll.get_v_scroll_bar().value_changed.connect(func(_value: float): _visible_rows())
		_visible_rows()

	if viewing_model != "":
		_field_guide()


func _visible_rows() -> void:
	catalog_generation += 1
	var generation := catalog_generation
	if not is_instance_valid(catalog_scroll):
		return
	var first := maxi(0, floori(catalog_scroll.scroll_vertical / 138.0) - 1)
	var last := mini(ceili(catalog_ids.size() / 2.0), first + 5)
	for index in catalog_rows.keys():
		if index < first or index >= last:
			catalog_rows[index].queue_free()
			catalog_rows.erase(index)
	for row in range(first, last):
		if catalog_rows.has(row):
			continue
		await get_tree().process_frame
		if not is_inside_tree() or generation != catalog_generation:
			return
		var holder := Control.new()
		catalog_list.add_child(UI.place(holder, 0, row * 138, 418, 138))
		catalog_rows[row] = holder
		for column in 2:
			var index := row * 2 + column
			if index < catalog_ids.size():
				_species(holder, String(catalog_ids[index]), column * 212, 0)


func _species(parent: Control, primary: String, x: float, y: float) -> void:
	var element := Game.element_for_model(primary)
	var builds: Array = element.get("models", [primary])
	var met_builds := builds.filter(func(build): return Game.has_met(String(build)))
	var first: String = String(met_builds[0]) if not met_builds.is_empty() else primary
	var id := String(selected_builds.get(primary, first))
	var md: Dictionary = Game.model(id)
	var col := Game.type_color(cls)
	var rc := Game.rarity_color(String(md["rarity"]))
	var met := Game.has_met(id)
	var card := UI.panel()
	card.add_theme_stylebox_override("panel", UI.sb(Color("#12222a"), rc.darkened(0.25) if met else UI.BORDER))
	parent.add_child(UI.place(card, x, y, 206, 132))
	# Element tile, periodic-table style. Species you haven't met are silhouettes.
	var portrait := UI.portrait(id, 34)
	if not met:
		portrait.modulate = Color(0.04, 0.07, 0.09)
	parent.add_child(UI.place(portrait, x + 6, y + 6, 34, 34))
	parent.add_child(UI.place(UI.rect(UI.PANEL_DARK), x + 26, y + 28, 16, 12))
	var sym := UI.label(Game.element_symbol(id) if met else "?", 7, col.lightened(0.35))
	sym.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(UI.place(sym, x + 26, y + 28, 16, 12))
	parent.add_child(UI.place(UI.label(String(md["name"]) if met else "???", 10, UI.TEXT if met else UI.FAINT), x + 46, y + 5, 100, 14))
	var rl := UI.label(String(md["rarity"]).to_upper(), 6, rc)
	parent.add_child(UI.place(rl, x + 46, y + 20, 60, 9))
	if builds.size() > 1:
		var index := builds.find(id)
		var next_build := UI.button("Build %d/%d >" % [index + 1, builds.size()],
			_select_build.bind(primary, String(builds[(index + 1) % builds.size()])), 6)
		parent.add_child(UI.place(next_build, x + 46, y + 30, 70, 13))
	if met:
		var evolves := Evolution.forms(md).size() > 1
		var forms := UI.button("EVOLUTIONS" if evolves else "PROFILE", _view_forms.bind(id), 6)
		forms.tooltip_text = "View forms and attack movements." if evolves else "View this creature's attack and active ability."
		parent.add_child(UI.place(forms, x + 140, y + 22, 60, 14))
		var owned := Game.owned_count(id)
		var ol := UI.label("with you: %d" % owned if owned > 0 else "met, not kept", 6, UI.DIM)
		ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		parent.add_child(UI.place(ol, x + 120, y + 7, 80, 9))
		parent.add_child(UI.place(UI.wrap_label(String(md["desc"]), 192, 7, UI.DIM), x + 8, y + 44, 192, 30))
		parent.add_child(UI.place(UI.rich(Game.creature_summary(md), 7, UI.TEXT), x + 8, y + 78, 192, 10))
		parent.add_child(UI.place(UI.label(Game.creature_traits(md), 6, UI.DIM), x + 8, y + 89, 192, 9))
	else:
		parent.add_child(UI.place(UI.wrap_label("Not met yet.", 192, 7, UI.FAINT), x + 8, y + 44, 192, 30))
	var rarity := String(md["rarity"])
	if not Game.is_roaming(rarity):
		var homes := Game.homes_of(id)
		if not homes.is_empty():
			var rid := String(homes[0])
			var text := "{leaf} Lives in %s" % Game.region(rid)["name"]
			if Game.region_cleared(rid) < Game.rarity_gate(rarity):
				text += " / shows up once %d of its stages are clear" % Game.rarity_gate(rarity)
			var where := UI.rich(text, 7, col.lightened(0.2) if met else UI.DIM)
			where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			where.tooltip_text = "Win defenses in %s to meet it." % Game.region(rid)["name"]
			parent.add_child(UI.place(where, x + 8, y + 104, 192, 24))


	else:
		var note := "Roams any region after %d defenses there." % Game.rarity_gate(rarity)
		parent.add_child(UI.place(UI.wrap_label(note, 190, 7, UI.DIM), x + 8, y + 104, 192, 24))


func _recruit(rid: String) -> void:
	if Game.recruit(rid):
		main.goto("hub")


func _select_build(primary: String, id: String) -> void:
	selected_builds[primary] = id
	call_deferred("_rebuild")


func _select(t: String) -> void:
	cls = t
	call_deferred("_rebuild")


func _view_forms(id: String) -> void:
	viewing_model = id
	call_deferred("_rebuild")


func _close_forms() -> void:
	viewing_model = ""
	call_deferred("_rebuild")


func _field_guide() -> void:
	var cd := Game.model(viewing_model)
	var col := Game.type_color(String(cd["class"]))
	var shade := UI.rect(Color(0, 0, 0, 0.82))
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(shade, 0, 0, 640, 360))
	add_child(UI.place(UI.panel(), 40, 42, 560, 276))
	var forms := Evolution.forms(cd)
	var evolves := forms.size() > 1
	var title := "EVOLUTION FIELD GUIDE" if evolves else "CREATURE PROFILE"
	add_child(UI.place(UI.label("%s / %s" % [String(cd["name"]).to_upper(), title], 10, col.lightened(0.25)), 54, 50, 480, 16))
	add_child(UI.place(UI.button("Close", _close_forms, 7), 548, 50, 40, 18))
	var progression := "Four forms at levels 1, 25, 50 and 75." if evolves else "Single form. Gains strength with each level."
	add_child(UI.place(UI.label(progression, 7, UI.DIM), 54, 72, 530, 12))
	for i in forms.size():
		var form: Dictionary = forms[i]
		var x := 52 + i * 135 if evolves else 257
		add_child(UI.place(UI.rect(UI.PANEL_DARK), x, 94, 126, 156))
		if evolves:
			add_child(UI.place(UI.label("LEVEL %d" % int(form["level"]), 7, col.lightened(0.3)), x + 8, 100, 90, 12))
		var portrait := UI.portrait(viewing_model, 104, int(form["level"]))
		portrait.demo_attack = true
		add_child(UI.place(portrait, x + 11, 111, 104, 104))
		var name_label := UI.wrap_label(String(form["name"]), 118, 8, UI.TEXT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(UI.place(name_label, x + 4, 214, 118, 24))
		if evolves:
			add_child(UI.place(UI.label("FORM %d / %d" % [i + 1, forms.size()], 6, UI.FAINT), x + 39, 238, 76, 10))
	var active: Dictionary = cd["active"]
	add_child(UI.place(UI.label("SIGNATURE ABILITY / %s" % String(active["name"]).to_upper(), 8, UI.ACCENT), 54, 262, 530, 12))
	add_child(UI.place(UI.wrap_label(String(active["desc"]), 530, 7, UI.DIM), 54, 281, 530, 27))
