extends Control

const Bot = preload("res://scripts/dev/bot.gd")
## Actual combat renderer, four forms. Add --review-class=alkali for a full family.
## godot --path . --fixed-fps 30 -- --drawn-review=/tmp/towers_drawn_review

const Battle = preload("res://scripts/battle/battle.gd")
const Art = preload("res://scripts/art.gd")
const FX = preload("res://scripts/creature_fx.gd")
const Evolution = preload("res://scripts/evolution.gd")
const DrawnAnimation = preload("res://scripts/creature_animation.gd")
const UI = preload("res://scripts/ui.gd")
const PANEL := Vector2(480, 224)
const FRAMES_PER_FORM := 120

var out_dir := "/tmp/towers_drawn_review"
var battles: Array = []
var frame_number := 0
var form_index := -1
var capturing := false
var max_frames := 480
var review_ids: Array = DrawnAnimation.PROTOTYPES.duplicate()
var canvas_size := Vector2i(960, 960)
var review_title := "CREATURE ANIMATION / EIGHT CLASS PROTOTYPES"


func _ready() -> void:
	Game.persist = false
	DirAccess.make_dir_recursive_absolute(out_dir)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--review-frames="):
			max_frames = int(arg.get_slice("=", 1))
		elif arg.begins_with("--review-class="):
			var cls := arg.get_slice("=", 1)
			review_ids = Game.models_of_class(cls)
			review_title = "%s / CREATURE ATTACKS AND FOUR FORMS" % Game.type_name(cls).to_upper()
			canvas_size = Vector2i(960, 512)
	get_tree().root.content_scale_size = canvas_size
	get_tree().root.size = canvas_size
	for i in review_ids.size():
		var id: String = review_ids[i]
		Game.new_game(["A", "B", "C"])
		var m := Game.make_machine(id, Game.model_name(id))
		Game.save["machines"] = [m]
		Game.save["bench"] = [m["id"]]
		var b = Battle.new()
		b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 8192)
		b.charge = 100000
		var u = b.units[0]
		b.deploy(u, Bot.best_cell(b, u))
		var origin := Vector2((i % 2) * PANEL.x, 48 + (i / 2) * PANEL.y)
		u.pos = origin + Vector2(119, 170)
		u.visual_scale = 4.1 if id in ["Ar", "Br"] else 4.8
		u.cooldown = 0.3
		# Space for the large close-up. Only this review fixture changes its range.
		u.mods["range"] = 3.5
		b.lanes[0] = {"pts": PackedVector2Array([u.pos + Vector2(184, -36), u.pos + Vector2(229, -36)]), "cum": [0.0, 45.0], "len": 45.0}
		for j in 4:
			var e := Battle.Enemy.new()
			e.kind = "brute"
			e.etype = "transition"
			e.hp = 10000000
			e.max_hp = e.hp
			e.speed = 0
			e.dist = j * 12
			e.pos = b.pos_at(e.dist)
			e.uid = j
			b.enemies.append(e)
		battles.append(b)


func _process(_dt: float) -> void:
	if capturing:
		return
	var next_form := mini(3, frame_number / FRAMES_PER_FORM)
	if next_form != form_index:
		form_index = next_form
		for b in battles:
			var u = b.units[0]
			u.level = Evolution.LEVELS[form_index]
			u.cooldown = 0.3
			u.windup_left = -1
			u.channel_windup = -1
			u.attack_left = 0
			u.beam_targets.clear()
			u.beam_target = null
			b.shots.clear()
			b.fx.clear()
	for b in battles:
		for i in 2:
			b.time += Battle.STEP
			b._update_unit(b.units[0], Battle.STEP)
			b._update_shots(Battle.STEP)
			b._update_puddles(Battle.STEP)
			b._update_fx(Battle.STEP)
		# Keep enlarged close-up pulses inside their review panel. Gameplay radii are unchanged.
		for effect in b.fx:
			if effect.kind == "signature":
				effect.radius = minf(effect.radius, 64.0)
	queue_redraw()
	capturing = true
	call_deferred("capture")


func capture() -> void:
	RenderingServer.force_draw()
	var img := get_viewport().get_texture().get_image()
	img.resize(canvas_size.x, canvas_size.y, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir + "/frame_%03d.png" % frame_number)
	frame_number += 1
	capturing = false
	if frame_number >= max_frames:
		for b in battles:
			b.units[0].beam_targets.clear()
			b.units[0].beam_target = null
			for e in b.enemies:
				e.dots.clear()
				e.damage_by.clear()
		print("DRAWN REVIEW DONE: %d creatures, four forms, captures: %s" % [review_ids.size(), out_dir])
		get_tree().quit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, canvas_size), Color("#0b141c"))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(18, 27), review_title, HORIZONTAL_ALIGNMENT_LEFT, 900, 17, UI.TEXT)
	for i in battles.size():
		var b = battles[i]
		var u = b.units[0]
		var origin := Vector2((i % 2) * PANEL.x, 48 + (i / 2) * PANEL.y)
		var col := FX.color(u.cd)
		draw_rect(Rect2(origin + Vector2(8, 3), PANEL - Vector2(16, 8)), Color("#152630"))
		draw_string(font, origin + Vector2(20, 24), "%s / %s" % [Game.model_name(u.model_id), Game.type_name(u.cls)], HORIZONTAL_ALIGNMENT_LEFT, 348, 14, col)
		draw_string(font, origin + Vector2(391, 24), "LV %d" % u.level, HORIZONTAL_ALIGNMENT_LEFT, 70, 12, UI.TEXT)
		var windup: float = 1.0 - u.windup_left / b.windup_duration(u) if u.windup_left >= 0 else 0
		var strike: float = 1.0 - u.attack_left / 0.55 if u.attack_left > 0 else -1
		Art.creature(self, u.pos, u.cd, u.visual_scale, u.aim, b.time, u.flash, 1, u.level, windup, strike, not u.beam_targets.is_empty(), u.active_pose)
		for e in b.enemies:
			draw_circle(e.pos, 6, Color("#31454f"))
			draw_arc(e.pos, 6, 0, TAU, 14, Color("#77a3b5"), 1)
		for target in u.beam_targets:
			FX.beam(self, u, target.pos, b.time)
		for s in b.shots:
			FX.projectile(self, s, b.time)
		for f in b.fx:
			if f.kind == "signature":
				FX.burst(self, f, b.time)
			elif f.kind == "arc":
				FX.arc(self, f, b.time)
		draw_string(font, origin + Vector2(20, 205), Evolution.form_name(u.cd, u.level), HORIZONTAL_ALIGNMENT_LEFT, 350, 12, UI.DIM)
		for k in 4:
			draw_circle(origin + Vector2(394 + k * 15, 201), 3, col if k <= form_index else UI.BORDER)
