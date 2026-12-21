extends Control
## In-stage screen: top bar, map, squad sidebar, selected-creature panel (upgrade paths, targeting,
## active), field draft and wave control. The simulation advances in fixed Battle.STEP ticks so runs
## are deterministic and replayable.
## params: {stage, bot?: bool, pressures?: [ids], daily?: Game.daily_spec(), replay?: {seed, bench, actions}}

const UI = preload("res://scripts/ui.gd")
const FieldRadio = preload("res://scripts/presentation/field_radio.gd")
const Evolution = preload("res://scripts/evolution.gd")
const Battle = preload("res://scripts/battle/battle.gd")
const MapView = preload("res://scripts/battle/map_view.gd")
const RunLog = preload("res://scripts/battle/run_log.gd")

const SIDE_X := 480.0
const TOP_H := 20.0
const SPEEDS := [1, 2, 3]
const MAX_STEPS_PER_FRAME := 40
const TARGET_ICONS := {"first": "first", "last": "last", "strong": "strong", "weak": "weak"}
const RARITY_GEMS := {"common": 1, "rare": 2, "epic": 3}

var main
var params := {}

var battle
var map
## Sound arrives from main once it has loaded in the background (main.defense_sound).
var sfx: Node
var sfx_wait := true
## Dev runs only (params.bot), so the bot script stays out of a normal stage's loading.
var bot: Script
## The day's shared run (Game.daily_spec) when this is the daily defense; it never touches the campaign.
var daily := {}
var run_log
var speed := 1
var paused := false
var selected = null
var placing = null
var dragging_unit = null
var drag_preview: Control
var finished := false
var bot_enabled := false
var replay_mode := false
var replay_actions: Array = []
var replay_index := 0
var accum := 0.0

var lbl_wave: RichTextLabel
var lbl_core: RichTextLabel
var lbl_charge: RichTextLabel
var speed_buttons: Array = []
var pause_button: Button
var settings_button: Button
var squad: Array = [] # [{button, name, sub, status}]
var info_root: Control
var info_name: Label
var info_type: Label
var info_stats: RichTextLabel
var target_button: Button
var path_rows: Array = [] # [{label, pips: [ColorRect], button}]
var active_button: Button
var move_button: Button
var detail_label: Label
var hover_detail := ""
var reserve_hint: Label
var wave_button: Button
var preview_label: RichTextLabel
## The details card shown while hovering a squad row.
var hover_card: Control
var hover_unit = null
var toast_box: VBoxContainer
var radio: FieldRadio
var transmission := ""
var banner: Label
var idle_info: Control
var core_meter: ColorRect
var core_loss_meter: ColorRect
var core_meter_trail := 1.0

var draft_root: Control
var draft_title: RichTextLabel
var draft_reroll: Button
var draft_cards: Array = [] # [{button, gems, cost, name, desc, portrait}]
var draft_tab: Button
var draft_hidden := false
var _last_offer_key := ""
## The draft slot under the mouse; its card's creatures are highlighted in the squad and on the map.
var hover_draft := -1


func _ready() -> void:
	var stage: Dictionary = params["stage"]
	bot_enabled = bool(params.get("bot", false))
	if bot_enabled:
		bot = load("res://scripts/dev/bot.gd")
	var replay: Dictionary = params.get("replay", {})
	replay_mode = not replay.is_empty()
	battle = Battle.new()
	daily = params.get("daily", {})
	if replay_mode:
		battle.setup(stage, replay["bench"], int(replay["seed"]), int(replay.get("tier", -1)), replay.get("opts", {}))
		replay_actions = replay["actions"]
		speed = 3
	else:
		if daily.is_empty():
			battle.setup(stage, Game.bench_machines(), int(params.get("seed", 0)), -1, {"pressures": params.get("pressures", [])})
		else:
			battle.setup(stage, daily["bench"], int(daily["seed"]), int(daily["tier"]), {"pressures": daily["pressures"], "plain": true})
		run_log = RunLog.new()
		var id: String = Game.next_run_id()
		run_log.open(id, String(stage["id"]))
		battle.logger = run_log.write
		battle.log_start(id)
	battle.toast.connect(_on_toast)
	battle.ended.connect(_on_ended)
	battle.offer_changed.connect(_on_offer_changed)
	battle.wave_started.connect(_wave_started)
	_build()
	if replay_mode:
		_on_toast("REPLAY %s" % String(replay.get("run", "")), UI.WARN)
	else:
		if Game.save.get("cleared", {}).is_empty():
			_on_toast("Defend the reactor! Drag a creature beside the path, then start the wave.", UI.WARN)
		else:
			_on_toast("Drag a squad creature onto open ground. Keep paths clear and give creatures room.", UI.DIM)
		_on_toast("Space: wave   Q: active   M: move   T: target   D: draft   1-%d: squad   F: speed   P: pause" % mini(battle.units.size(), 9), UI.DIM)
		for id in battle.mutator_ids + battle.pressure_ids:
			var m := Game.mutator(String(id))
			_on_toast("{%s} %s: %s" % [String(m.get("icon", "wave")), m["name"], m["desc"]], UI.WARN)
		if battle.native_from <= 1:
			_announce_natives()


func _build() -> void:
	add_child(UI.place(UI.rect(UI.BG), 0, 0, 640, 360))

	# Top bar
	add_child(UI.place(UI.rect(UI.PANEL_DARK), 0, 0, 640, TOP_H))
	var scol := Game.stage_color(battle.stage)
	var region: Dictionary = Game.region(String(battle.stage["region"]))
	var title := UI.label("%s / %s" % [battle.stage["name"], String(region.get("dir", "HUB"))], 8, scol)
	add_child(UI.place(title, 8, 4, 180, 12))
	UI.rule(self, 8, 18, 174, scol)
	UI.rule(self, 196, 18, 64, UI.ACCENT)
	UI.rule(self, 268, 17, 64, Color("#293c47"))
	core_loss_meter = UI.rect(Color("#e6a494"))
	add_child(UI.place(core_loss_meter, 268, 17, 64, 2))
	core_meter = UI.rect(UI.GOOD)
	add_child(UI.place(core_meter, 268, 17, 64, 2))
	UI.rule(self, 340, 18, 88, UI.CHARGE)
	lbl_wave = UI.rich("", 9, UI.TEXT)
	add_child(UI.place(lbl_wave, 196, 3, 70, 14))
	lbl_core = UI.rich("", 9, UI.GOOD)
	add_child(UI.place(lbl_core, 268, 3, 70, 14))
	lbl_charge = UI.rich("", 9, UI.CHARGE)
	add_child(UI.place(lbl_charge, 340, 3, 100, 14))
	for i in SPEEDS.size():
		var s: int = SPEEDS[i]
		var b := UI.button("%dx" % s, _set_speed.bind(s), 8)
		b.toggle_mode = true
		add_child(UI.place(b, 446 + i * 24, 2, 22, 16))
		speed_buttons.append(b)
	pause_button = UI.rich_button("{pause}", _toggle_pause, 8)
	pause_button.toggle_mode = true
	add_child(UI.place(pause_button, 520, 2, 22, 16))
	settings_button = UI.button("...", func(): main.open_settings(), 9)
	settings_button.tooltip_text = "Settings / gameplay log sharing"
	add_child(UI.place(settings_button, 546, 2, 22, 16))
	add_child(UI.place(UI.rich_button("{flag} Retreat", _retreat, 8), 572, 2, 64, 16))

	# Map
	map = MapView.new()
	map.battle = battle
	UI.place(map, 0, TOP_H, 480, 340)
	add_child(map)
	map.cell_clicked.connect(_on_cell_clicked)
	map.creature_dropped.connect(_on_creature_dropped)
	map.unit_clicked.connect(_on_unit_clicked)
	map.cancelled.connect(_cancel)

	toast_box = VBoxContainer.new()
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	toast_box.add_theme_constant_override("separation", 0)
	add_child(UI.place(toast_box, 40, TOP_H + 4, 400, 80))

	if not replay_mode and daily.is_empty() and not Game.save.cleared.has(battle.stage.id):
		transmission = Game.defense_contact(battle.stage)
		if not transmission.is_empty() or battle.stage.get("finale", false):
			radio = FieldRadio.new()
			add_child(radio)
	_build_draft()

	banner = UI.outlined(UI.label("", 24, UI.TEXT), 6)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.visible = false
	add_child(UI.place(banner, 0, 140, 480, 40))

	# Sidebar
	add_child(UI.place(UI.rect(UI.PANEL), SIDE_X, TOP_H, 160, 340))
	add_child(UI.place(UI.rect(UI.BORDER), SIDE_X, TOP_H, 1, 340))
	add_child(UI.place(UI.label("01 / DRAG TO DEPLOY", 7, UI.ACCENT), SIDE_X + 6, TOP_H + 2, 140, 10))
	for i in battle.units.size():
		_make_squad_entry(i)

	UI.rule(self, SIDE_X + 6, 186, 148)
	idle_info = Control.new()
	idle_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.place(idle_info, SIDE_X + 6, 192, 148, 108))
	idle_info.add_child(UI.place(UI.label("CONDITIONS", 7, UI.ACCENT), 0, 0, 148, 10))
	var conditions: Array = battle.mutator_ids + battle.pressure_ids
	var cond := ""
	for id in conditions:
		var m := Game.mutator(String(id))
		cond += "{%s} %s   " % [String(m.get("icon", "wave")), m["name"]]
	if not battle.gentle:
		cond += "{skull} %s natives" % (String(battle.native_trait["name"]) if not battle.native_trait.is_empty() else "Every element's")
	if cond == "":
		cond = "Clear skies"
	var cl := UI.rich(cond, 7, UI.WARN if not conditions.is_empty() else UI.DIM)
	cl.tooltip_text = _natives_text()
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	idle_info.add_child(UI.place(cl, 0, 10, 146, 22))
	idle_info.add_child(UI.place(UI.label("REACTIONS IN THIS SQUAD", 7, UI.ACCENT), 0, 34, 148, 10))
	var members := {}
	for u in battle.units:
		if not members.has(u.cls):
			members[u.cls] = u.m["name"]
	var reactions := Game.reactions_for(members.keys())
	var rx := []
	for r in reactions:
		rx.append("%s%s %s" % [UI.salvage_icon(String(r["pair"][0])), UI.salvage_icon(String(r["pair"][1])), r["name"]])
	var rl := UI.rich("  ".join(rx) if not rx.is_empty() else "None. Pair elements that react (see the squad screen).", 6, UI.TEXT if not rx.is_empty() else UI.FAINT)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	idle_info.add_child(UI.place(rl, 0, 44, 146, 34))
	if not rx.is_empty():
		var pair: Array = reactions[0]["pair"]
		var tip := "%s + %s\nCover the same bend to react." % [members[pair[0]], members[pair[1]]]
		var hint := UI.wrap_label(tip, 146, 6, UI.TEXT)
		hint.add_theme_constant_override("line_spacing", 0)
		idle_info.add_child(UI.place(hint, 0, 78, 146, 29))

	info_root = Control.new()
	info_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.place(info_root, SIDE_X, 190, 160, 112))
	info_name = UI.label("", 10, UI.TEXT)
	info_root.add_child(UI.place(info_name, 6, 0, 96, 13))
	target_button = UI.rich_button("", _cycle_target, 6)
	target_button.tooltip_text = "Targeting (T): first along the path, last, strongest, or weakest."
	info_root.add_child(UI.place(target_button, 104, 1, 52, 12))
	info_type = UI.label("", 7, UI.DIM)
	info_root.add_child(UI.place(info_type, 6, 13, 150, 10))
	info_stats = UI.rich("", 7, UI.TEXT)
	info_root.add_child(UI.place(info_stats, 6, 23, 150, 10))
	for p in 2:
		var y := 34 + p * 16
		var lbl := UI.label("", 6, UI.DIM)
		info_root.add_child(UI.place(lbl, 6, y - 1, 52, 9))
		var pips := []
		for k in 4:
			var pip := UI.rect(UI.PANEL_DARK)
			info_root.add_child(UI.place(pip, 6 + k * 12, y + 9, 10, 3))
			pips.append(pip)
		var b := UI.rich_button("", _upgrade.bind(p), 7)
		b.mouse_entered.connect(func(): hover_detail = "path%d" % p)
		b.mouse_exited.connect(func(): hover_detail = "")
		info_root.add_child(UI.place(b, 58, y, 98, 15))
		path_rows.append({"label": lbl, "pips": pips, "button": b})
	active_button = UI.rich_button("", _use_active, 7)
	active_button.mouse_entered.connect(func(): hover_detail = "")
	info_root.add_child(UI.place(active_button, 4, 67, 104, 15))
	move_button = UI.rich_button("", _start_move, 7)
	move_button.tooltip_text = "Move this creature to another spot (M). It keeps its upgrades and needs a moment to settle in."
	move_button.mouse_entered.connect(func(): hover_detail = "move")
	move_button.mouse_exited.connect(func(): hover_detail = "")
	info_root.add_child(UI.place(move_button, 110, 67, 46, 15))
	detail_label = UI.wrap_label("", 148, 6, UI.DIM)
	detail_label.max_lines_visible = 3
	detail_label.clip_text = true
	info_root.add_child(UI.place(detail_label, 6, 84, 148, 26))
	reserve_hint = UI.wrap_label("", 148, 7, UI.DIM)
	reserve_hint.max_lines_visible = 8
	reserve_hint.clip_text = true
	info_root.add_child(UI.place(reserve_hint, 6, 36, 148, 74))

	preview_label = UI.rich("", 6, UI.DIM)
	preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(UI.place(preview_label, SIDE_X + 6, 302, 150, 22))
	wave_button = UI.primary(UI.rich_button("", _on_wave_pressed, 9))
	add_child(UI.place(wave_button, SIDE_X + 4, 325, 152, 31))
	_refresh()


## Squad rows are 26px; squads bigger than 6 get shorter rows so the sidebar still fits.
func _squad_row() -> float:
	return 26.0 if battle.units.size() <= 6 else floorf(154.0 / battle.units.size())


func _make_squad_entry(i: int) -> void:
	var u = battle.units[i]
	var col := Game.type_color(u.cls)
	var b := UI.button("", _on_squad_pressed.bind(i), 8)
	b.toggle_mode = true
	b.set_drag_forwarding(_get_squad_drag.bind(i), Callable(), Callable())
	var row := _squad_row()
	add_child(UI.place(b, SIDE_X + 4, TOP_H + 13 + i * row, 152, row - 2))
	var compact := row < 26.0
	var ps := row - 6.0 if compact else 20.0
	var portrait := UI.portrait(String(u.model_id), int(ps), u.level)
	b.add_child(UI.place(portrait, 2, 2, ps, ps))
	var tx := ps + 6.0 if compact else 28.0
	var nm := UI.label(String(u.m["name"]), 8 if compact else 9, col.lightened(0.2))
	b.add_child(UI.place(nm, tx, -1 if compact else 0, 100, 10 if compact else 12))
	var sub := UI.label("", 6 if compact else 7, col.darkened(0.1))
	b.add_child(UI.place(sub, tx, 8 if compact else 12, 70, 9 if compact else 10))
	var status := UI.rich("", 6 if compact else 7, UI.CHARGE, HORIZONTAL_ALIGNMENT_RIGHT)
	b.add_child(UI.place(status, 84, 8 if compact else 12, 64, 9 if compact else 10))
	var key := UI.label(str((i + 1) % 10), 6 if compact else 7, UI.FAINT)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_child(UI.place(key, 120, 0 if compact else 1, 28, 9 if compact else 10))
	b.mouse_entered.connect(_show_card.bind(u, TOP_H + 13 + i * row))
	b.mouse_exited.connect(_hide_card)
	squad.append({"button": b, "name": nm, "sub": sub, "status": status, "portrait": portrait})


func _get_squad_drag(_at_position: Vector2, i: int) -> Variant:
	var u = battle.units[i]
	if not _can_act() or u.deployed:
		return null
	dragging_unit = u
	placing = u
	selected = u
	map.placing = u
	_set_draft_hidden(true)
	_hide_card()
	drag_preview = UI.portrait(String(u.model_id), 32, u.level)
	drag_preview.position = Vector2(-16, -16)
	squad[i]["button"].set_drag_preview(drag_preview)
	return {"kind": "creature", "unit": u.uid}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and dragging_unit != null:
		if not get_viewport().gui_is_drag_successful():
			selected = null
		placing = null
		dragging_unit = null
		drag_preview = null


## Hovering a squad row shows who the creature is: species, element and its matchups, stats, active.
func _show_card(u, row_y: float) -> void:
	hover_unit = u
	if hover_card != null:
		hover_card.queue_free()
	hover_card = Control.new()
	hover_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Game.type_color(u.cls)
	var t: Dictionary = Game.types[u.cls]
	var w := 204.0
	var h := 150.0
	var bg := UI.panel()
	bg.add_theme_stylebox_override("panel", UI.sb(Color(0.03, 0.07, 0.09, 0.96), col))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_card.add_child(UI.place(bg, 0, 0, w, h))
	hover_card.add_child(UI.place(UI.portrait(String(u.model_id), 40, u.level), 6, 6, 40, 40))
	hover_card.add_child(UI.place(UI.label(String(u.m["name"]), 10, col.lightened(0.25)), 52, 4, w - 58, 14))
	var form := Evolution.form_name(u.cd, u.level)
	var species := form if form == Game.model_name(u.model_id) else "%s (%s)" % [form, Game.model_name(u.model_id)]
	hover_card.add_child(UI.place(UI.label("%s, level %d" % [species, u.level], 7, UI.DIM), 52, 18, w - 58, 10))
	var mult := Game.type_mult(u.cls, battle.region_type) if battle.region_type != "" else 1.0
	var here := "   %s vs this region" % UI.fmt_mult(mult) if mult != 1.0 else ""
	hover_card.add_child(UI.place(UI.rich("%s %s%s" % [UI.salvage_icon(u.cls), Game.type_name(u.cls).to_upper(), here], 8, col.lightened(0.2)), 52, 30, w - 58, 12))
	var names := func(ids: Array) -> String: return ", ".join(ids.map(func(x): return Game.type_name(String(x))))
	var match_txt := "Strong vs %s (x%s)\nWeak vs %s (x%s)" % [names.call(t["strong"]), str(Game.strong_mult), names.call(t["weak"]), str(Game.weak_mult)]
	hover_card.add_child(UI.place(UI.wrap_label(match_txt, w - 12, 7, UI.TEXT), 6, 48, w - 12, 20))
	hover_card.add_child(UI.place(UI.rich(battle.stat_lines(u), 7, UI.TEXT), 6, 70, w - 12, 10))
	hover_card.add_child(UI.place(UI.label(Game.creature_traits(u.cd), 6, UI.DIM), 6, 81, w - 12, 9))
	var act := UI.wrap_label("[Q] %s: %s" % [u.active["name"], u.active["desc"]], w - 12, 6, UI.DIM)
	act.max_lines_visible = 3
	act.clip_text = true
	hover_card.add_child(UI.place(act, 6, 93, w - 12, 26))
	var live := UI.rich("", 7, UI.CHARGE)
	live.name = "Live"
	hover_card.add_child(UI.place(live, 6, 124, w - 12, 20))
	add_child(UI.place(hover_card, SIDE_X - w - 4, clampf(row_y - 8.0, TOP_H + 4.0, 360.0 - h - 4.0), w, h))
	_fill_hover_card(u)


## The card's live line: deploy cost in reserve, or what it has done this stage.
func _fill_hover_card(u) -> void:
	if hover_card == null:
		return
	var live: RichTextLabel = hover_card.get_node("Live")
	if u.deployed:
		var txt := "This stage: {dmg}%d damage  {skull}%d kills" % [roundi(u.damage), u.kills]
		if u.support > 0.0:
			txt += "  {aura}%d support" % roundi(u.support)
		UI.set_rich(live, txt)
	else:
		UI.set_rich(live, "In reserve. Deploy for {bolt}%d." % battle.deploy_cost(u))


func _hide_card() -> void:
	hover_unit = null
	if hover_card != null:
		hover_card.queue_free()
		hover_card = null


func _build_draft() -> void:
	draft_root = Control.new()
	draft_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.place(draft_root, 14, TOP_H + 236, 452, 86))
	var bg := UI.panel()
	bg.add_theme_stylebox_override("panel", UI.sb(Color(0.04, 0.08, 0.1, 0.94), UI.ACCENT))
	draft_root.add_child(UI.place(bg, 0, 0, 452, 86))
	draft_title = UI.rich("", 7, UI.ACCENT)
	draft_root.add_child(UI.place(draft_title, 8, 3, 260, 10))
	draft_reroll = UI.rich_button("", _reroll, 7)
	draft_root.add_child(UI.place(draft_reroll, 316, 2, 72, 12))
	draft_root.add_child(UI.place(UI.button("Hide", func(): _set_draft_hidden(true), 7), 392, 2, 54, 12))
	# One card per draft slot (economy.json "draft_size"), sharing the panel's width.
	var n := int(Game.econ["draft_size"])
	var cw := (440.0 - 4.0 * (n - 1)) / n
	for i in n:
		var b := UI.button("", _buy_card.bind(i), 7)
		b.mouse_entered.connect(_hover_draft_card.bind(i, true))
		b.mouse_exited.connect(_hover_draft_card.bind(i, false))
		draft_root.add_child(UI.place(b, 6 + i * (cw + 4), 17, cw, 64))
		var portrait_holder := Control.new()
		portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(UI.place(portrait_holder, 4, 13, 18, 18))
		var gems := UI.rich("", 7, UI.DIM)
		b.add_child(UI.place(gems, 5, 2, cw - 40, 10))
		var cost := UI.rich("", 7, UI.CHARGE, HORIZONTAL_ALIGNMENT_RIGHT)
		b.add_child(UI.place(cost, cw - 44, 2, 40, 10))
		var nm := UI.label("", 8, UI.TEXT)
		nm.clip_text = true
		b.add_child(UI.place(nm, 25, 15, cw - 29, 13))
		var desc := UI.wrap_label("", cw - 10, 6, UI.DIM)
		b.add_child(UI.place(desc, 5, 31, cw - 10, 32))
		draft_cards.append({"button": b, "gems": gems, "cost": cost, "name": nm, "desc": desc, "portrait": portrait_holder})
	draft_tab = UI.primary(UI.rich_button("", func(): _set_draft_hidden(false), 7), UI.WARN)
	add_child(UI.place(draft_tab, 376, TOP_H + 306, 100, 14))
	_on_offer_changed()


# --- Loop -------------------------------------------------------------------

func _process(delta: float) -> void:
	if sfx_wait:
		sfx = main.defense_sound()
		sfx_wait = sfx == null and main.defense_sound_loading()
		if sfx != null:
			add_child(sfx)
			battle.cue.connect(sfx.play)
			sfx.set_paused(paused)
	if not finished and not paused:
		if bot_enabled:
			bot.step(battle)
		accum += delta * speed
		var n := 0
		while accum >= Battle.STEP and n < MAX_STEPS_PER_FRAME and not battle.over:
			if replay_mode:
				_apply_replay_actions()
				if battle.over:
					break
			battle.update(Battle.STEP)
			accum -= Battle.STEP
			n += 1
		if n >= MAX_STEPS_PER_FRAME:
			accum = 0.0
	map.selected = selected
	map.placing = placing
	var presentation_delta := 0.0 if paused else delta
	map.advance(presentation_delta)
	if radio != null:
		radio.sync(map.reactor.age, 65, SIDE_X * 0.5)
		if placing != null or radio.get_global_rect().has_point(get_global_mouse_position()) or finished:
			radio.hide()
		toast_box.position.y = 66.0 if radio.visible else TOP_H + 4.0
	var hp := float(battle.core_hp) / float(battle.core_max)
	core_meter_trail = maxf(hp, move_toward(core_meter_trail, hp, presentation_delta * 0.66))
	if is_instance_valid(drag_preview):
		drag_preview.visible = not Rect2(map.global_position, map.size).has_point(get_global_mouse_position())
	map.queue_redraw()
	_refresh()
	_age_toasts(delta)


func _apply_replay_actions() -> void:
	while replay_index < replay_actions.size() and int(replay_actions[replay_index]["tick"]) <= battle.tick:
		var a: Dictionary = replay_actions[replay_index]
		replay_index += 1
		battle.act(String(a["action"]), a.get("args", {}))


func _refresh() -> void:
	UI.set_rich(lbl_wave, "{wave} %d/%d" % [battle.wave_idx, battle.total_waves()])
	var core_col: Color = map.reactor.status_color().lerp(Color.WHITE, map.reactor.hit_strength() * 0.6)
	UI.set_rich(lbl_core, "{core} %d/%d" % [battle.core_hp, battle.core_max], core_col)
	UI.set_rich(lbl_charge, "{bolt} %d" % battle.charge)
	core_meter.color = core_col
	core_meter.size.x = 64.0 * float(battle.core_hp) / battle.core_max
	core_loss_meter.size.x = 64.0 * core_meter_trail
	for i in speed_buttons.size():
		speed_buttons[i].set_pressed_no_signal(SPEEDS[i] == speed)
	pause_button.set_pressed_no_signal(paused)

	for i in squad.size():
		var u = battle.units[i]
		var e: Dictionary = squad[i]
		e["portrait"].creature_level = u.level
		UI.set_text(e["sub"], "%s  Lv%d" % [Game.type_name(u.cls), u.level])
		if u.deployed:
			UI.set_rich(e["status"], "{dmg}%d" % roundi(u.damage), UI.DIM)
		else:
			var cost: int = battle.deploy_cost(u)
			UI.set_rich(e["status"], "{bolt}%d" % cost, UI.CHARGE if battle.charge >= cost else UI.BAD)
		e["button"].set_pressed_no_signal(u == placing or u == selected)

	_refresh_info()
	_refresh_draft()
	_refresh_wave_button()
	if hover_unit != null:
		_fill_hover_card(hover_unit)


func _refresh_info() -> void:
	var u = selected
	info_root.visible = u != null
	idle_info.visible = u == null
	if u == null:
		return
	var col := Game.type_color(u.cls)
	UI.set_text(info_name, String(u.m["name"]))
	info_name.add_theme_color_override("font_color", col.lightened(0.2))
	var mult := Game.type_mult(u.cls, battle.region_type) if battle.region_type != "" else 1.0
	var here := " / %s here" % UI.fmt_mult(mult) if mult != 1.0 else ""
	UI.set_text(info_type, "%s / %s / Lv %d%s" % [Evolution.form_name(u.cd, u.level), Game.type_name(u.cls), u.level, here])
	info_type.add_theme_color_override("font_color", UI.WARN if mult > 1.0 else (UI.BAD if mult < 1.0 else UI.DIM))
	UI.set_rich(info_stats, battle.stat_lines(u))
	info_type.tooltip_text = Evolution.progress_text(u.cd, u.level)
	info_name.tooltip_text = Evolution.progress_text(u.cd, u.level)
	UI.set_button_rich(target_button, "{%s} %s" % [TARGET_ICONS[u.target_mode], String(u.target_mode).to_upper()])

	var deployed: bool = u.deployed
	active_button.visible = deployed
	move_button.visible = deployed
	detail_label.visible = deployed
	target_button.visible = deployed
	reserve_hint.visible = not deployed
	var path_count: int = battle.upgrade_paths(u).size()
	for p in path_rows.size():
		var row: Dictionary = path_rows[p]
		var show_path := deployed and p < path_count
		row["label"].visible = show_path
		row["button"].visible = show_path
		for pip in row["pips"]:
			pip.visible = show_path
	if not deployed:
		var cost: int = battle.deploy_cost(u)
		var txt := "%s\nIn reserve. Deploy cost %d Charge. " % [String(u.cd.get("desc", "")), cost]
		txt += "Choose open ground on the grid. Paths and other creatures block placement." if u == placing else "Drag this creature from the squad onto the map."
		UI.set_text(reserve_hint, txt)
		return

	for p in path_count:
		var row: Dictionary = path_rows[p]
		var info: Dictionary = battle.upgrade_info(u, p)
		UI.set_text(row["label"], String(info.get("name", "")).to_upper())
		for k in 4:
			var pip: ColorRect = row["pips"][k]
			if k < int(info["tier"]):
				pip.color = col
			elif k >= int(info["cap"]):
				pip.color = Color("#3a1f24")
			else:
				pip.color = Color("#24343b")
		var b: Button = row["button"]
		match String(info["reason"]):
			"maxed":
				b.disabled = true
				UI.set_button_rich(b, "{check} MAXED")
			"locked":
				b.disabled = true
				UI.set_button_rich(b, "{lock} other path")
			_:
				b.disabled = not info["can"]
				UI.set_button_rich(b, "%s {bolt}%d" % [info["next_name"], int(info["cost"])], UI.TEXT if info["can"] else UI.BAD)

	if placing == u:
		move_button.disabled = false
		UI.set_button_rich(move_button, "Cancel")
	else:
		move_button.disabled = battle.charge < battle.move_cost(u)
		UI.set_button_rich(move_button, "[M] {bolt}%d" % battle.move_cost(u), UI.TEXT if not move_button.disabled else UI.BAD)
	var a: Dictionary = u.active
	if u.daze_time > 0.0 or u.jammed:
		active_button.disabled = true
		UI.set_button_rich(active_button, "Dazed {rate}%.0fs" % ceilf(u.daze_time) if u.daze_time > 0.0 else "Jammed by a native", UI.BAD)
	elif u.active_time > 0.0:
		active_button.disabled = true
		UI.set_button_rich(active_button, "%s  active {rate}%.0fs" % [a["name"], ceilf(u.active_time)])
	elif u.active_cd > 0.0:
		active_button.disabled = true
		UI.set_button_rich(active_button, "%s  {rate}%.0fs" % [a["name"], ceilf(u.active_cd)])
	else:
		active_button.disabled = battle.charge < battle.active_cost(u)
		UI.set_button_rich(active_button, "[Q] %s  {bolt}%d" % [a["name"], battle.active_cost(u)])
	var detail := String(a["desc"])
	if placing == u:
		detail = "Choose open ground for %s. Right-click or Esc cancels." % String(u.m["name"])
	elif hover_detail == "move":
		detail = "Move to another spot for %d Charge. Upgrades stay; it settles in for %.1fs." % [battle.move_cost(u), float(battle.econ.get("move_settle", 1.5))]
	elif hover_detail.begins_with("path"):
		var info: Dictionary = battle.upgrade_info(u, int(hover_detail.trim_prefix("path")))
		if info.has("next_desc"):
			detail = "%s: %s" % [info["next_name"], info["next_desc"]]
			if info["reason"] == "locked":
				detail += " (Only one path can go past tier 2.)"
	UI.set_text(detail_label, detail)


func _hover_draft_card(i: int, on: bool) -> void:
	if on:
		hover_draft = i
	elif hover_draft == i:
		hover_draft = -1


## While a draft card is hovered, its creatures stay bright in the squad list and get a ring on the
## map; the rest of the squad dims.
func _refresh_card_targets() -> void:
	var targets := []
	if draft_root.visible and hover_draft >= 0 and hover_draft < battle.offer.size():
		targets = battle.card_units(battle.offer[hover_draft])
	var dimmed := hover_draft >= 0 and draft_root.visible
	for i in squad.size():
		var lit: bool = not dimmed or targets.has(battle.units[i])
		squad[i]["button"].modulate = Color.WHITE if lit else Color(1, 1, 1, 0.3)
	map.highlighted = targets


func _card_target_text(card: Dictionary) -> String:
	var targets: Array = battle.card_units(card)
	if targets.is_empty():
		return "Helps the whole run (Charge, upgrades or core), not one creature."
	var names := []
	for u in targets:
		names.append(String(u.m["name"]) + ("" if u.deployed else " (benched)"))
	return "Strengthens: " + ", ".join(names)


func _refresh_draft() -> void:
	var has_offer: bool = not battle.offer.is_empty() and not finished
	draft_root.visible = has_offer and not draft_hidden
	draft_tab.visible = has_offer and draft_hidden
	_refresh_card_targets()
	if not has_offer:
		return
	UI.set_rich(draft_title, "FIELD DRAFT / AFTER WAVE %d  -  cards last the rest of this stage" % battle.offer_wave)
	UI.set_button_rich(draft_tab, "{gem} DRAFT (%d)" % battle.offer.size(), UI.BG)
	draft_reroll.disabled = battle.charge < battle.reroll_cost()
	UI.set_button_rich(draft_reroll, "{refresh} {bolt}%d" % battle.reroll_cost())
	for i in draft_cards.size():
		var c: Dictionary = draft_cards[i]
		var b: Button = c["button"]
		b.visible = i < battle.offer.size()
		if not b.visible:
			continue
		var card: Dictionary = battle.offer[i]
		var cost: int = battle.card_cost(card)
		b.disabled = battle.charge < cost
		UI.set_rich(c["cost"], "{bolt}%d" % cost, UI.CHARGE if battle.charge >= cost else UI.BAD)
		b.tooltip_text = "%s\n%s\n%s\nLasts the rest of this stage. Each card you buy makes the next one cost %d%% more." % [card["name"], card["desc"], _card_target_text(card), roundi(float(Game.econ.get("card_cost_step", 0.0)) * 100)]


## Card look: class cards take their class's color; cards for every creature use the accent color.
## Rarity shows as 1-3 gems.
func _on_offer_changed() -> void:
	if draft_cards.is_empty():
		return
	var key := ",".join(battle.offer.map(func(c): return String(c["id"])))
	if key != _last_offer_key and key != "":
		draft_hidden = false
	_last_offer_key = key
	for i in mini(draft_cards.size(), battle.offer.size()):
		var c: Dictionary = draft_cards[i]
		var card: Dictionary = battle.offer[i]
		var scope := String(card["scope"])
		var col := Game.type_color(scope) if scope != "all" else UI.ACCENT
		var rc := Game.rarity_color(String(card["rarity"]))
		var gems := ""
		for g in int(RARITY_GEMS.get(card["rarity"], 1)):
			gems += "{gem:%s}" % UI.hex(rc)
		UI.set_rich(c["gems"], gems + ("  " + Game.type_name(scope).to_upper() if scope != "all" else "  ALL"), col)
		UI.set_text(c["name"], String(card["name"]))
		c["name"].add_theme_color_override("font_color", col.lightened(0.25))
		UI.set_text(c["desc"], String(card["desc"]))
		var holder: Control = c["portrait"]
		for ch in holder.get_children():
			ch.queue_free()
		if scope != "all":
			holder.add_child(UI.place(UI.portrait(scope, 18), 0, 0, 18, 18))
		else:
			holder.add_child(UI.place(UI.icon("aura", 16, col), 1, 1, 16, 16))
		var b: Button = c["button"]
		b.add_theme_stylebox_override("normal", UI.sb(col.darkened(0.78), col.darkened(0.25)))
		b.add_theme_stylebox_override("hover", UI.sb(col.darkened(0.65), col.lightened(0.2)))
		b.add_theme_stylebox_override("pressed", UI.sb(col.darkened(0.55), col.lightened(0.4)))
		b.add_theme_stylebox_override("disabled", UI.sb(col.darkened(0.85), col.darkened(0.6)))


func _refresh_wave_button() -> void:
	var w: int = battle.wave_idx
	var total: int = battle.total_waves()
	var tag: String = battle.next_wave_tag()
	if w < total:
		var desc: String = battle.next_wave_desc().replace("ELITE ", "{crown}").replace("BOSS ", "{skull}")
		UI.set_rich(preview_label, "{wave} NEXT  " + desc, UI.BAD if tag == "BOSS" else (UI.WARN if tag == "ELITE" else UI.DIM))
	else:
		UI.set_rich(preview_label, "Final wave in progress.", UI.BAD)
	var txt := ""
	var enabled := false
	if finished:
		txt = "STAGE OVER"
	elif replay_mode:
		txt = "REPLAY  tick %d" % battle.tick
	elif w >= total:
		txt = "FINAL WAVE"
	elif not battle.can_call_wave():
		txt = "WAVE %d INCOMING..." % w
	elif battle.field_clear():
		txt = "{play} START WAVE %d" % (w + 1)
		enabled = true
	else:
		txt = "{play} CALL WAVE %d  +{bolt}%d" % [w + 1, battle.early_bonus()]
		enabled = true
	wave_button.disabled = not enabled
	UI.set_button_rich(wave_button, txt, UI.BG)


# --- Actions ----------------------------------------------------------------

func _can_act() -> bool:
	return not finished and not replay_mode and not main.settings_open()


func _on_squad_pressed(i: int) -> void:
	if not _can_act() or i >= battle.units.size():
		return
	var u = battle.units[i]
	if u.deployed:
		selected = u
		placing = null
	elif placing == u:
		placing = null
		selected = null
	else:
		placing = u
		selected = u
		_set_draft_hidden(true)


func _on_cell_clicked(cell: Vector2i) -> void:
	if not _can_act():
		return
	if placing != null:
		if battle.act("move" if placing.deployed else "deploy", {"unit": placing.uid, "cell": [cell.x, cell.y]}):
			selected = placing
			placing = null
	else:
		selected = null


func _on_creature_dropped(uid: int, cell: Vector2i) -> void:
	if not _can_act() or dragging_unit == null or dragging_unit.uid != uid:
		return
	placing = dragging_unit
	_on_cell_clicked(cell)


func _on_unit_clicked(u) -> void:
	if replay_mode:
		return
	selected = u
	placing = null


func _cancel() -> void:
	if get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
	placing = null
	selected = null


## Relocating reuses the placement preview: the map treats a deployed `placing` creature as a move.
func _start_move() -> void:
	if not _can_act() or selected == null or not selected.deployed:
		return
	if placing == selected:
		placing = null
		return
	placing = selected
	_set_draft_hidden(true)


func _natives_text() -> String:
	if battle.gentle:
		return ""
	var from: int = battle.native_from
	if battle.native_trait.is_empty():
		return "Every enemy here carries its own element's trait%s. Hover one to read it." % ("" if from <= 1 else " from wave %d" % from)
	return "%s natives are %s%s. %s" % [Game.type_name(battle.region_type), battle.native_trait["name"],
		"" if from <= 1 else " from wave %d" % from, battle.native_trait["desc"]]


func _announce_natives() -> void:
	var text := _natives_text()
	if text != "":
		_on_toast("{skull} " + text, UI.WARN)


func _upgrade(p: int) -> void:
	if _can_act() and selected != null:
		battle.act("upgrade", {"unit": selected.uid, "path": p})


func _use_active() -> void:
	if _can_act() and selected != null and selected.deployed:
		battle.act("active", {"unit": selected.uid})


func _cycle_target() -> void:
	if not _can_act() or selected == null or not selected.deployed:
		return
	var modes: Array = Battle.TARGET_MODES
	var next: String = modes[(modes.find(selected.target_mode) + 1) % modes.size()]
	battle.act("target", {"unit": selected.uid, "mode": next})


func _wave_started(number: int) -> void:
	_set_draft_hidden(true)
	if number == battle.native_from and number > 1 and not replay_mode:
		_announce_natives()
	if radio == null:
		return
	var line := ""
	var final: bool = battle.stage.get("finale", false)
	if final:
		match number:
			4: line = "LOOKOUT  /  The east ridge is lighting up."
			12: line = "LOOKOUT  /  Four cores in sync. Keep those lanes clear."
			22: line = "LOOKOUT  /  All eight are online. One last push!"
	elif number == ceili(battle.total_waves() * 0.5):
		line = transmission
	if not line.is_empty():
		radio.transmit(line, map.reactor.age, true)
		map.signal_received(final and number >= 12)


func _on_wave_pressed() -> void:
	if _can_act():
		battle.act("wave")


func _buy_card(i: int) -> void:
	if _can_act():
		battle.act("card", {"index": i})


func _reroll() -> void:
	if _can_act():
		battle.act("reroll")


func _set_draft_hidden(h: bool) -> void:
	draft_hidden = h


func _set_speed(s: int) -> void:
	speed = s
	battle.log_ui("speed", {"value": s})


func _toggle_pause() -> void:
	paused = not paused
	if sfx != null:
		sfx.set_paused(paused)
	banner.text = "PAUSED"
	banner.visible = paused
	battle.log_ui("pause", {"value": paused})


func _retreat() -> void:
	if not _can_act():
		return
	_on_toast("Retreating. Creatures keep the XP they earned.", UI.WARN)
	battle.act("retreat")


func _unhandled_key_input(event: InputEvent) -> void:
	if main.settings_open():
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_SPACE:
			_on_wave_pressed()
		KEY_Q:
			_use_active()
		KEY_T:
			_cycle_target()
		KEY_M:
			_start_move()
		KEY_F:
			_set_speed(SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()])
		KEY_P:
			_toggle_pause()
		KEY_D:
			_set_draft_hidden(not draft_hidden)
		KEY_ESCAPE:
			_cancel()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			_on_squad_pressed(k.keycode - KEY_1)
		KEY_0:
			_on_squad_pressed(9)
		_:
			return
	get_viewport().set_input_as_handled()


# --- Feedback ---------------------------------------------------------------

func _on_toast(text: String, color: Color) -> void:
	var l := UI.rich(text, 8, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.set_meta("age", 0.0)
	toast_box.add_child(l)
	while toast_box.get_child_count() > 5:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()


func _age_toasts(delta: float) -> void:
	for l in toast_box.get_children():
		var age: float = float(l.get_meta("age")) + delta
		l.set_meta("age", age)
		if age > 4.0:
			l.modulate.a = maxf(0.0, 1.0 - (age - 4.0))
		if age > 5.0:
			toast_box.remove_child(l)
			l.queue_free()


func _on_ended(victory: bool) -> void:
	finished = true
	placing = null
	banner.text = "STAGE CLEAR" if victory else "REACTOR LOST"
	if not victory and battle.core_hp > 0:
		banner.text = "RETREAT"
	banner.add_theme_color_override("font_color", UI.GOOD if victory else UI.BAD)
	banner.visible = true
	if battle.core_hp == 0:
		banner.modulate.a = 0.0
		create_tween().tween_property(banner, "modulate:a", 1.0, 0.30).set_delay(0.55)
	if replay_mode:
		return
	if run_log != null:
		run_log.close({"stage": battle.stage["id"], "victory": victory, "core": battle.core_hp,
			"waves": battle.waves_cleared, "ticks": battle.tick, "seed": battle.run_seed})
	# Bank the outcome now: a tab closed while the banner shows must not lose the clear or the refund.
	var results: Dictionary = Game.apply_results(battle.summary()) if daily.is_empty() else Game.apply_daily(battle.summary(), String(daily["key"]))
	if not daily.is_empty():
		main.cloud.submit_daily(results["daily"], results)
	get_tree().create_timer(1.8).timeout.connect(_go_results.bind(results))


func _go_results(results: Dictionary) -> void:
	if not is_inside_tree():
		return
	main.goto("results", {"results": results})
