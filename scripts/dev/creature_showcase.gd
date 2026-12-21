extends Control
## Records the actual creature renderer and combat simulation in four close-up panels.
## godot --path . --fixed-fps 30 -- --creature-showcase=/tmp/creature_movie

const Bot = preload("res://scripts/dev/bot.gd")
const Battle = preload("res://scripts/battle/battle.gd")
const Art = preload("res://scripts/art.gd")
const FX = preload("res://scripts/creature_fx.gd")
const Evolution = preload("res://scripts/evolution.gd")
const UI = preload("res://scripts/ui.gd")

var out_dir := "/tmp/creature_movie"
var battles: Array = []
var frame := 0
var form_index := -1
var recording := false


func _ready() -> void:
	Game.persist = false
	DirAccess.make_dir_recursive_absolute(out_dir)
	for i in 4:
		var id: String = ["Li", "Na", "Cu", "Ne"][i]
		Game.new_game(["A", "B", "C"])
		var m := Game.make_machine(id, Game.model_name(id))
		Game.save["machines"] = [m]
		Game.save["bench"] = [m["id"]]
		var b = Battle.new()
		b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 131)
		b.charge = 100000
		var u = b.units[0]
		b.deploy(u, Bot.best_cell(b, u))
		u.pos = Vector2(75 + (i % 2) * 320, 118 + (i / 2) * 158)
		u.cooldown = i * 0.08
		b.lanes[0] = {"pts": PackedVector2Array([u.pos + Vector2(43, -10), u.pos + Vector2(83, -10)]), "cum": [0.0, 40.0], "len": 40.0}
		for j in 4:
			var e := Battle.Enemy.new()
			e.kind = "brute"
			e.etype = "transition"
			e.hp = 10000000
			e.max_hp = e.hp
			e.dist = j * 8
			e.speed = 0
			e.pos = b.pos_at(e.dist)
			e.uid = j
			b.enemies.append(e)
		battles.append(b)


func _process(_dt: float) -> void:
	if recording:
		return
	var index := mini(3, frame / 42)
	if index != form_index:
		form_index = index
		for b in battles:
			var u = b.units[0]
			var goal: int = Evolution.LEVELS[index]
			var xp := 0.0
			for level in range(u.level, goal):
				xp += Game.xp_to_next(level)
			if goal > u.level:
				b._gain_xp(u, xp + 0.01)
	for b in battles:
		for i in 2:
			b.time += Battle.STEP
			b._update_unit(b.units[0], Battle.STEP)
			b._update_shots(Battle.STEP)
			b._update_puddles(Battle.STEP)
			b._update_fx(Battle.STEP)
	queue_redraw()
	recording = true
	call_deferred("capture")


func capture() -> void:
	RenderingServer.force_draw()
	var img := get_viewport().get_texture().get_image()
	img.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir + "/frame_%03d.png" % frame)
	frame += 1
	recording = false
	if frame >= 168:
		for b in battles:
			b.units[0].beam_targets.clear()
			b.units[0].beam_target = null
			for e in b.enemies:
				e.dots.clear()
		print("SHOWCASE DONE: " + out_dir)
		get_tree().quit()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("#0b141c"))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(16, 23), "ELEMENTAL COMPANIONS / ATTACKS + EVOLUTIONS", HORIZONTAL_ALIGNMENT_LEFT, 600, 12, UI.TEXT)
	for i in battles.size():
		var b = battles[i]
		var u = b.units[0]
		var origin := Vector2((i % 2) * 320, 33 + (i / 2) * 158)
		var col := FX.color(u.cd)
		draw_rect(Rect2(origin + Vector2(7, 3), Vector2(306, 148)), Color("#152630"))
		draw_line(origin + Vector2(14, 28), origin + Vector2(300, 28), Color(col, 0.4), 1)
		draw_string(font, origin + Vector2(16, 20), Evolution.form_name(u.cd, u.level), HORIZONTAL_ALIGNMENT_LEFT, 218, 10, col)
		draw_string(font, origin + Vector2(251, 20), "LV %d" % u.level, HORIZONTAL_ALIGNMENT_LEFT, 50, 9, UI.TEXT)
		var windup: float = 1.0 - u.windup_left / b.windup_duration(u) if u.windup_left >= 0 else 0
		var strike: float = 1.0 - u.attack_left / 0.55 if u.attack_left > 0 else -1
		Art.creature(self, u.pos, u.cd, 2.4, u.aim, b.time, u.flash, 1, u.level, windup, strike, not u.beam_targets.is_empty(), u.active_pose)
		for e in b.enemies:
			draw_circle(e.pos, 5, Color("#31454f"))
			draw_arc(e.pos, 5, 0, TAU, 12, Color("#77a3b5"), 1)
		for target in u.beam_targets:
			FX.beam(self, u, target.pos, b.time)
		for s in b.shots:
			FX.projectile(self, s, b.time)
		for f in b.fx:
			if f.kind == "signature":
				FX.burst(self, f, b.time)
			elif f.kind == "arc":
				FX.arc(self, f, b.time)
		var phase := "WINDUP" if u.windup_left >= 0 else ("RELEASE / RECOVERY" if u.attack_left > 0 else "READY")
		if not u.beam_targets.is_empty():
			phase = "CHANNELING"
		draw_string(font, origin + Vector2(16, 139), phase, HORIZONTAL_ALIGNMENT_LEFT, 210, 7, UI.DIM)
		for k in 4:
			draw_circle(origin + Vector2(256 + k * 9, 136), 2, col if k <= Evolution.tier(u.cd, u.level) else UI.BORDER)
