extends Control
## Illustrated battlefield. Decoration is deterministic and separate from simulation RNG.

const Art = preload("res://scripts/art.gd")
const Visuals = preload("res://scripts/visuals.gd")
const CreatureFX = preload("res://scripts/creature_fx.gd")
const Evolution = preload("res://scripts/evolution.gd")
const ReactorView = preload("res://scripts/battle/reactor_view.gd")
const BattlefieldTrail = preload("res://scripts/battle/battlefield_trail.gd")
const EnemyView = preload("res://scripts/battle/enemy_view.gd")

signal cell_clicked(cell: Vector2i)
signal creature_dropped(unit_id: int, cell: Vector2i)
signal unit_clicked(unit)
signal cancelled()

var battle = null
var selected = null
var placing = null
## Creatures to ring, e.g. the ones a hovered draft card would strengthen.
var highlighted: Array = []
var hover_cell := Vector2i(-1, -1)
var hover_pos := Vector2(-100, -100)
var font: Font
var trail: BattlefieldTrail
var reactor := ReactorView.new()
var _signal_at := -10.0
var _flyover := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	trail = BattlefieldTrail.new()
	trail.size = size
	trail.battle = battle
	trail.show_behind_parent = true
	add_child(trail)
	reactor.update(0.0, battle.core_hp, battle.core_max)
	battle.reactor_hit.connect(_reactor_impact)


func advance(delta: float) -> void:
	reactor.update(delta, battle.core_hp, battle.core_max)


func _reactor_impact(lane: int, damage: int) -> void:
	var path: PackedVector2Array = battle.lanes[lane]["pts"]
	reactor.impact(path[-2].direction_to(path[-1]), damage)

func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm != null:
		hover_pos = mm.position
		hover_cell = battle.placement_cell_at(mm.position)
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		hover_pos = mb.position
		if placing != null:
			cell_clicked.emit(battle.placement_cell_at(mb.position))
		else:
			var u = battle.unit_at(mb.position)
			if u != null:
				unit_clicked.emit(u)
			else:
				cancelled.emit()
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		cancelled.emit()
		accept_event()


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	hover_pos = at_position
	hover_cell = battle.placement_cell_at(at_position)
	if not data is Dictionary or data.get("kind", "") != "creature":
		return false
	var uid := int(data.get("unit", -1))
	return not battle.over and uid >= 0 and uid < battle.units.size() and not battle.units[uid].deployed \
		and battle.can_deploy_at(hover_cell) and battle.charge >= battle.deploy_cost(battle.units[uid])


func _drop_data(at_position: Vector2, data: Variant) -> void:
	creature_dropped.emit(int(data["unit"]), battle.placement_cell_at(at_position))


func signal_received(flyover: bool) -> void:
	_signal_at = reactor.age
	_flyover = flyover


func _draw_contact(t: float) -> void:
	var p: Vector2 = battle.path[-1]
	for i in 3:
		var a := (t - 0.32 * i) / 1.3
		if a >= 0.0 and a < 1.0:
			draw_arc(p, 14.0 + a * 57.0, 0.0, TAU, 36, Color(0.54, 1.0, 0.87, 0.6 * (1.0 - a)), 1.5, true)
	if not _flyover:
		return
	var near: bool = battle.wave_idx >= 22
	var scale_factor := 1.5 if near else 0.82
	var shadow := Vector2(566.0, 65.0).lerp(Vector2(-90, 272 if near else 165), t / 4.0)
	draw_set_transform(shadow, -0.31, Vector2.ONE * scale_factor)
	draw_colored_polygon(PackedVector2Array([Vector2(-53,0),Vector2(-22,-9),Vector2(7,-58),
		Vector2(14,-58),Vector2(9,-10),Vector2(31,-6),Vector2(44,-20),Vector2(43,-1),
		Vector2(44,20),Vector2(31,6),Vector2(9,10),Vector2(14,58),Vector2(7,58),Vector2(-22,9)]), Color("#08152866"))
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if battle == null:
		return
	var b = battle
	var t := Time.get_ticks_msec() / 1000.0

	_draw_atmosphere(b, t)
	if reactor.age - _signal_at < 4.0:
		_draw_contact(reactor.age - _signal_at)
	trail.draw_entrance_lights(self, reactor.age)
	reactor.draw(self, b.path[-1], size)

	# The terrain stays open. A stronger grid appears only while choosing a position.
	_draw_placement_grid(b)
	if placing != null and Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		hover_pos = get_local_mouse_position()
		hover_cell = b.placement_cell_at(hover_pos)
		var pc: Vector2 = b.placement_position(hover_cell)
		# A deployed creature being placed is a relocation: its own tiles count as free.
		var moving: bool = placing.deployed
		var price: int = b.move_cost(placing) if moving else b.deploy_cost(placing)
		var reason: String = b.placement_error(hover_cell, placing if moving else null)
		if moving and hover_cell == placing.cell:
			reason = "Pick a new spot"
		if reason == "" and b.charge < price:
			reason = "Need %d Charge" % price
		var valid := reason == ""
		var prev_col := Color("#a5e7c5") if valid else Color("#ed8d7c")
		draw_circle(pc, b.stat_range(placing), Color(prev_col, 0.06))
		draw_arc(pc, b.stat_range(placing), 0, TAU, 64, Color(prev_col, 0.5), 1.0)
		var footprint := Rect2(Vector2(hover_cell) * b.TILE, Vector2(b.FOOTPRINT) * b.TILE)
		draw_rect(footprint.grow(-1), Color(prev_col, 0.13))
		draw_rect(footprint.grow(-1), Color(prev_col, 0.85), false, 1)
		_draw_unit_body(pc, placing, 0.75 if valid else 0.35)
		if not valid:
			draw_line(pc + Vector2(-4, -4), pc + Vector2(4, 4), prev_col, 2)
			draw_line(pc + Vector2(4, -4), pc + Vector2(-4, 4), prev_col, 2)
		var hint := "RELEASE TO DEPLOY" if get_viewport().gui_is_dragging() else "CLICK TO DEPLOY"
		if moving:
			hint = "CLICK TO MOVE FOR %d" % price
		if not valid:
			hint = reason
		var hint_width := minf(180, font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 16)
		var label_pos := Vector2(clampf(pc.x - hint_width / 2, 4, 476 - hint_width), clampf(pc.y + 32, 18, 310))
		draw_rect(Rect2(label_pos + Vector2(0, -9), Vector2(hint_width, 14)), Color(0.02, 0.05, 0.07, 0.92))
		_text(label_pos, hint, hint_width, 7, prev_col, HORIZONTAL_ALIGNMENT_CENTER)
	if selected != null and selected.deployed:
		var sc := Game.type_color(selected.m["type"])
		draw_circle(selected.pos, b.stat_range(selected), Color(sc, 0.06))
		draw_arc(selected.pos, b.stat_range(selected), 0, TAU, 48, Color(sc, 0.5), 1.0)

	_draw_puddles(b, t)
	for h in b.hazards:
		var fade: float = clampf(h.time / 0.6, 0.0, 1.0)
		draw_circle(h.pos, h.radius, Color(0.62, 0.9, 0.35, 0.07 * fade))
		draw_arc(h.pos, h.radius, 0, TAU, 32, Color(0.62, 0.9, 0.35, 0.4 * fade), 1.0)

	# Creatures
	for u in b.units:
		if not u.deployed:
			continue
		var col := Game.type_color(u.m["type"])
		for bt in u.beam_targets:
			if bt != null and bt.alive:
				CreatureFX.beam(self, u, bt.pos, b.time)
		if u.level_flash > 0.0:
			draw_circle(u.pos, 14.0, Color(1, 0.82, 0.4, 0.35 * u.level_flash))
		if highlighted.has(u):
			draw_circle(u.pos, 15.0, Color(col, 0.16))
			draw_arc(u.pos, 15.0 + sin(t * 6.0), 0, TAU, 32, Color(col.lightened(0.3), 0.9), 1.5)
		_draw_unit_body(u.pos, u, 1.0)
		if u.active_time > 0.0:
			draw_arc(u.pos, 12.0 + sin(t * 10.0), 0, TAU, 24, Color(col, 0.8), 1.5)
		# Upgrade pips sit at the bottom left and the ready-active dot at the bottom right.
		for k in int(u.tiers[0]):
			draw_rect(Rect2(u.pos + Vector2(-8 + k * 3, 10), Vector2(2, 2)), Color("#ffd166"))
		for k in int(u.tiers[1]):
			draw_rect(Rect2(u.pos + Vector2(-8 + k * 3, 13), Vector2(2, 2)), col.lightened(0.3))
		if b.has_aura(u):
			var ar: float = b.aura_radius(u)
			if ar < 2000.0:
				draw_arc(u.pos, ar, 0, TAU, 48, Color(col, 0.18 + 0.06 * sin(t * 2.0)), 1.0)
		if u.active_cd <= 0.0 and b.charge >= b.active_cost(u):
			draw_circle(u.pos + Vector2(8, 11), 2.0, Color("#ffd166"))
		if u == selected:
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					var corner: Vector2 = u.pos + Vector2(sx * 17, sy * 15)
					draw_line(corner, corner - Vector2(sx * 4, 0), Color("#fff0ce"), 1.5)
					draw_line(corner, corner - Vector2(0, sy * 4), Color("#fff0ce"), 1.5)
		if u.daze_time > 0.0:
			for k in 3:
				var orbit: float = b.time * 5.0 + k * TAU / 3.0
				draw_circle(u.pos + Vector2(cos(orbit) * 8.0, -15.0 + sin(orbit) * 2.5), 1.3, Color("#ffd166"))
		elif u.jammed:
			draw_arc(u.pos, 13.0, 0, TAU, 24, Color(0.75, 0.8, 0.95, 0.55), 1.0)
			draw_line(u.pos + Vector2(-9, -9), u.pos + Vector2(9, 9), Color(0.75, 0.8, 0.95, 0.55), 1.0)
		if u.chill > 0.0:
			draw_arc(u.pos, 11.0, PI * 0.15, PI * 0.85, 12, Color(0.62, 0.9, 0.35, 0.8), 1.5)

	# Enemies
	for e in b.enemies:
		if not e.alive:
			continue
		_draw_enemy(b, e)

	# Every species owns a projectile silhouette and trail.
	for shot in b.shots:
		CreatureFX.projectile(self, shot, b.time)

	# Effects
	for f in b.fx:
		var k: float = f.time / f.max_time
		var a := 1.0 - k
		match f.kind:
			"ring":
				draw_arc(f.pos, f.radius * (0.4 + 0.6 * k), 0, TAU, 32, Color(f.color, a), 1.5)
			"blast":
				for j in 8:
					var dir := Vector2.from_angle(j * TAU / 8 + f.pos.x)
					draw_line(f.pos + dir * f.radius * k * 0.8, f.pos + dir * f.radius * (k + 0.2), Color(f.color.lightened(0.4), a), 1)
				draw_circle(f.pos, f.radius * (0.5 + 0.5 * k), Color(f.color, 0.25 * a))
				draw_arc(f.pos, f.radius * (0.5 + 0.5 * k), 0, TAU, 32, Color(f.color, 0.8 * a), 1.5)
			"flare":
				draw_circle(f.pos, f.radius * k, Color(f.color, 0.16 * a))
				draw_arc(f.pos, f.radius * k, 0, TAU, 40, Color(f.color, 0.9 * a), 2.0)
			"signature":
				CreatureFX.burst(self, f, b.time)
			"arc":
				if f.style != "":
					CreatureFX.arc(self, f, b.time)
					continue
				draw_polyline(f.points, Color(f.color, a), 2.0)
				draw_polyline(f.points, Color(1, 1, 1, a), 1.0)
			"text":
				var fs: int = f.size
				var wd := 40.0 + fs * 6.0
				var tp: Vector2 = f.pos + Vector2(-wd / 2.0, -4 - k * (10.0 + fs))
				if fs > 7:
					draw_string_outline(font, tp, f.text, HORIZONTAL_ALIGNMENT_CENTER, wd, fs, 3, Color(0, 0, 0, 0.8 * a))
				_text(tp, f.text, wd, fs, Color(f.color, a), HORIZONTAL_ALIGNMENT_CENTER)

	# Lower map telemetry never intercepts placement input.
	draw_rect(Rect2(0, 326, 190, 14), Color(0.025, 0.06, 0.08, 0.88))
	draw_rect(Rect2(370, 326, 110, 14), Color(0.025, 0.06, 0.08, 0.88))
	_text(Vector2(8, 336), "%s // %s" % [b.run_id if b.run_id != "" else "SECTOR", String(b.stage["id"]).to_upper()], 88, 6, Color("#8ba7a5"))
	var pip := minf(9.0, 92.0 / maxf(1.0, b.total_waves()))
	for i in b.total_waves():
		var wc := Color("#77d9c6") if i < b.waves_cleared else Color("#30464e")
		if i == b.wave_idx - 1 and not b.field_clear():
			wc = Color("#e3bd6b")
		var wv: Dictionary = b.waves[i]
		var hgt := 5.0 if (wv["boss"] or wv["elite"]) else 3.0
		draw_rect(Rect2(96 + i * pip, 334 - hgt, pip - 2.0, hgt), wc if not wv["boss"] else wc.lerp(Color("#ff6b6b"), 0.5))
	_text(Vector2(370, 336), "%02d HOSTILES" % b.enemies.size(), 100, 6, Color("#8ba7a5"), HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_hover_info(b)


func _draw_placement_grid(b) -> void:
	var active := placing != null
	var alpha := 0.14 if active else 0.035
	var grid_color := Color(0.67, 0.83, 0.78, alpha)
	for x in b.GRID_SIZE.x + 1:
		draw_line(Vector2(x * b.TILE, 0), Vector2(x * b.TILE, b.GRID_SIZE.y * b.TILE), grid_color)
	for y in b.GRID_SIZE.y + 1:
		draw_line(Vector2(0, y * b.TILE), Vector2(b.GRID_SIZE.x * b.TILE, y * b.TILE), grid_color)
	if not active:
		return
	for cell in b.blocked_cells:
		draw_rect(Rect2(Vector2(cell) * b.TILE, Vector2.ONE * b.TILE).grow(-1), Color(0.8, 0.3, 0.23, 0.07))
	for u in b.units:
		if u.deployed:
			var rect := Rect2(Vector2(u.cell) * b.TILE, Vector2(b.FOOTPRINT) * b.TILE).grow(-1)
			draw_rect(rect, Color(0.96, 0.7, 0.35, 0.07))
			draw_rect(rect, Color(0.96, 0.7, 0.35, 0.35), false)


func _draw_atmosphere(b, t: float) -> void:
	var col := Game.type_color(b.region_type) if b.region_type != "" else Color("#8cc9ce")
	for i in 22:
		var p := Vector2(fposmod(i * 71.3 + t * (2 + i % 3), 480), fposmod(i * 41.7 - t * (1 + i % 2), 340))
		draw_circle(p, 0.5 if i % 3 else 0.8, Color(col.lightened(0.3), 0.12 + 0.12 * sin(t + i)))


func _draw_unit_body(pos: Vector2, u, alpha: float) -> void:
	var windup: float = 1.0 - u.windup_left / battle.windup_duration(u) if u.windup_left >= 0 else 0.0
	var strike: float = 1.0 - u.attack_left / 0.55 if u.attack_left > 0 else -1.0
	Art.creature(self, pos, u.cd, u.visual_scale, u.aim, battle.time, u.flash, alpha, u.level, windup, strike, not u.beam_targets.is_empty(), u.active_pose)
	if u.evolution_flash > 0:
		draw_arc(pos, 18 + (2.4 - u.evolution_flash) * 6, 0, TAU, 40, Color(CreatureFX.color(u.cd), u.evolution_flash / 2.4), 1.5)


func _draw_enemy(b, e) -> void:
	EnemyView.draw(self, b, e, _hovering_enemy(e))


func _hovering_enemy(e) -> bool:
	var reach := maxf(e.radius + 3.0, EnemyView.BODY_LENGTHS[e.kind] * 0.42)
	return e.alive and e.pos.distance_squared_to(hover_pos) <= reach * reach


func _draw_puddles(b, _t: float) -> void:
	for puddle in b.puddles:
		CreatureFX.field(self, puddle, b.time)


func _draw_hover_info(b) -> void:
	var lines := []
	for e in b.enemies:
		if _hovering_enemy(e):
			var d: Dictionary = Game.enemies[e.kind]
			var s := "%s  %s  %d/%d HP" % [d["name"], Game.type_name(e.etype).to_upper(), ceili(e.hp), ceili(e.max_hp)]
			if e.armor > 0.0:
				s += "  armor %d" % roundi(e.armor)
			if e.shield > 0.0:
				s += "  shield %d" % ceili(e.shield)
			lines.append([s, Game.type_color(e.etype)])
			if e.kind == "shardwing":
				lines.append(["Banks on bends and dives in bursts", Color("#8deadd")])
			if e.trait_id != "":
				lines.append(["%s: %s" % [e.trait_def["name"], e.trait_def["desc"]], Color("#ffb38a")])
			if not e.mech.is_empty():
				lines.append(["%s: %s" % [e.mech["name"], e.mech["desc"]], Color("#ff9a80")])
			var effects := PackedStringArray()
			if e.stun_time > 0.0:
				effects.append("Stunned")
			elif e.slow_time > 0.0:
				effects.append("Slowed")
			if not e.dots.is_empty():
				effects.append("Damage over time")
			if not e.tracer.is_empty():
				effects.append("Traced")
			if not effects.is_empty():
				lines.append([" / ".join(effects), Color("#c7d6d2")])
			if not e.residue.is_empty():
				var names := []
				for cls in e.residue:
					names.append(Game.type_name(String(cls)))
				lines.append(["Residue: " + ", ".join(names), Color("#c7d6d2")])
			if e.elite or e.boss or not e.affixes.is_empty():
				var tags: Array = e.affixes.map(func(a): return String(Game.affixes[a]["name"]))
				if e.boss:
					tags.push_front("BOSS")
				elif e.elite:
					tags.push_front("ELITE")
				lines.append([" / ".join(tags), Color("#ffd166")])
			for u in b.units:
				if u.deployed:
					var m := Game.type_mult(u.m["type"], e.etype)
					if m != 1.0:
						lines.append(["%s deals %s" % [u.m["name"], "x" + ("%.1f" % m).trim_suffix(".0")], Color("#ffd166") if m > 1.0 else Color("#8a93a5")])
			break
	if lines.is_empty():
		return
	var h := 4.0 + 10.0 * lines.size()
	var top := Vector2(4, size.y - h - 4)
	var w := 182.0
	for line in lines:
		w = maxf(w, font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x)
	w = minf(w, size.x - 16.0)
	draw_rect(Rect2(top, Vector2(w + 8.0, h)), Color(0, 0, 0, 0.75))
	for i in lines.size():
		_text(top + Vector2(4, 10 + i * 10), lines[i][0], w, 7, lines[i][1])


func _text(pos: Vector2, s: String, width: float, fsize: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos, s, align, width, fsize, col)
