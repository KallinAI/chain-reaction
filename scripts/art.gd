extends Control
## Creature artwork and procedural fallback, shared by portraits and the battlefield.

const Visuals = preload("res://scripts/visuals.gd")
const Evolution = preload("res://scripts/evolution.gd")
const Motion = preload("res://scripts/creature_motion.gd")
const CreatureFX = preload("res://scripts/creature_fx.gd")
const DrawnAnimation = preload("res://scripts/creature_animation.gd")
const BODY_R := 6.0
const PORTRAIT_AIM := Vector2(0.7, 0.1)
const PORTRAIT_BOUNDS = preload("res://data/portrait_bounds.json")

var mode := "backdrop"
var machine_type := "alkali"
## Set to a creature id to draw that creature instead of its class.
var creature_id := ""
var creature_level := 1:
	set(value):
		if creature_level != value:
			creature_level = value
			queue_redraw()
var demo_attack := false
var accent := Color("#63cfc4")
var animated := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(_delta: float) -> void:
	if animated and is_visible_in_tree() and (mode == "title" or (mode == "portrait" and demo_attack)):
		queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if mode == "portrait":
		draw_rect(Rect2(Vector2.ZERO, size), Color("#101e25"))
		for x in range(0, int(size.x), 6):
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(accent, 0.045))
		draw_arc(size / 2, size.x * 0.4, 0, TAU, 32, Color(accent, 0.2))
		var id := creature_id if Game.models.has(creature_id) else Game.default_model(machine_type)
		if id != "":
			var cd := Game.model(id)
			var age := fmod(t, 3.0)
			var windup := clampf((age - 1.0) / 0.25, 0, 1) if demo_attack and age < 1.25 else 0.0
			var strike := (age - 1.25) / 0.6 if demo_attack and age >= 1.25 and age < 1.85 else -1.0
			_draw_portrait_creature(cd, t, windup, strike)
			if demo_attack and age >= 1.25 and age < 1.65:
				var fly := (age - 1.25) / 0.4
				CreatureFX.motif(self, CreatureFX.style(cd), size * Vector2(0.56 + fly * 0.35, 0.5), 0,
					maxf(1.2, size.x * 0.035), CreatureFX.color(cd), t)
		draw_rect(Rect2(Vector2.ZERO, size), Color(accent, 0.3), false)
		return
	_backdrop(t)


func _draw_portrait_creature(cd: Dictionary, t: float, windup: float, strike: float) -> void:
	var look := Evolution.appearance(cd, creature_level)
	var side := minf(size.x, size.y)
	var base_scale := side / (32.0 * maxf(1.0, float(look.get("size", 1.0))))
	if DrawnAnimation.available(cd):
		var tex := Visuals.texture(String(cd["animation"]["atlas"]))
		if tex != null:
			var regions: Array[Rect2] = []
			for cel in (8 if demo_attack else 1):
				regions.append(DrawnAnimation.region(cd, creature_level, cel))
			var bounds := _portrait_bounds(cd, creature_level)
			var idle: Rect2 = bounds.idle
			var center := idle.get_center()
			var motion: Rect2 = bounds.motion if demo_attack else idle
			var extent := (motion.end - center).max(center - motion.position)
			var span := minf(DrawnAnimation.scale_for(cd, creature_level, base_scale) * 28.0,
				side * 0.42 / maxf(extent.x, extent.y))
			var cel := DrawnAnimation.frame(windup, strike, false, 0.0, t)
			_draw_portrait_shadow(idle, span)
			draw_texture_rect_region(tex, Rect2(size / 2 - center * span, Vector2.ONE * span), regions[cel])
			return
	var tex := Visuals.texture(String(look.get("atlas", "")))
	if tex != null:
		var bounds := _portrait_bounds(cd, creature_level)
		var idle: Rect2 = bounds.idle
		# Leave room around the idle sprite for lunges and mesh deformation.
		var limit := 0.29 if demo_attack else 0.4
		var span := minf(base_scale * clampf(float(look.get("size", 1.0)), 0.6, 1.5) * 28.0,
			side * limit * 2.0 / maxf(idle.size.x, idle.size.y))
		var zoom := span / 28.0
		var pose := Motion.pose(look, PORTRAIT_AIM, t, windup, strike, false, 0.0, true)
		var facing := 1.0 if bool(look.get("faces_right", false)) else -1.0
		var scale := Vector2(facing, 1) * zoom * (pose.scale as Vector2)
		var angle := float(pose.angle)
		var pivot := (Motion.vertex(idle.get_center(), pose) * scale).rotated(angle)
		_draw_portrait_shadow(idle, span)
		draw_set_transform(size / 2 + (pose.offset as Vector2) * zoom - pivot, angle, scale)
		Motion.draw_sprite(self, look, pose, Color.WHITE)
		draw_set_transform(Vector2.ZERO)
		return
	creature(self, size / 2, cd, base_scale, PORTRAIT_AIM, t, 0, 1, creature_level, windup, strike)


func _draw_portrait_shadow(bounds: Rect2, span: float) -> void:
	var side := minf(size.x, size.y)
	var y := bounds.size.y * span / 2.0 + side * 0.04
	draw_colored_polygon(_oval(size / 2 + Vector2(0, y),
		bounds.size.x * span * 0.32, side * 0.035), Color(0, 0, 0, 0.35))


## Framing is baked from the source art. Reading a texture back here stalls WebGL.
static func _portrait_bounds(cd: Dictionary, level: int) -> Dictionary:
	var bounds: Dictionary = PORTRAIT_BOUNDS.data[cd["id"]][Evolution.tier(cd, level)]
	var idle: Array = bounds["idle"]
	var motion: Array = bounds["motion"]
	return {"idle": Rect2(idle[0], idle[1], idle[2], idle[3]),
		"motion": Rect2(motion[0], motion[1], motion[2], motion[3])}


func _backdrop(t: float) -> void:
	var world := Visuals.texture("title-creatures-v1.png")
	if world != null:
		draw_texture_rect(world, Rect2(Vector2.ZERO, size), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0b141c"))
	if mode != "title":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.08, 0.88))
		for x in range(0, int(size.x), 32):
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.3, 0.5, 0.6, 0.035))
	else:
		# Keep the sky quiet behind the title while leaving the scenery richly lit.
		for i in 24:
			var a := 0.22 * (1.0 - i / 24.0)
			draw_rect(Rect2(0, i * 10, size.x, 10), Color(0.01, 0.02, 0.04, a))
		for i in 20:
			var p := Vector2(fmod(i * 97.3 + t * (2 + i % 3), 640), 220 + fmod(i * 13.7 - t * (1 + i % 2), 130))
			draw_circle(p, 0.4 if i % 3 else 0.7, Color(1.0, 0.75, 0.35, 0.15 + 0.15 * sin(t + i)))
	for p in [Vector2(12, 12), Vector2(628, 12), Vector2(12, 348), Vector2(628, 348)]:
		var d := Vector2(1 if p.x < 320 else -1, 1 if p.y < 180 else -1)
		draw_line(p, p + Vector2(d.x * 14, 0), Color(0.7, 0.8, 0.8, 0.3))
		draw_line(p, p + Vector2(0, d.y * 10), Color(0.7, 0.8, 0.8, 0.3))


static func creature(c: CanvasItem, pos: Vector2, cd: Dictionary, s: float, aim: Vector2, t: float, flash := 0.0, alpha := 1.0, level := 1, windup := 0.0, strike := -1.0, channel := false, active := 0.0) -> void:
	var look := Evolution.appearance(cd, level)
	var base: Color = Game.type_color(String(cd.get("class", "")))
	var col := Color.from_hsv(fposmod(base.h + float(look.get("hue", 0.0)), 1.0), base.s, base.v)
	var dark := col.darkened(0.6)
	var lit := col.lerp(Color.WHITE, clampf(flash * 4.0, 0.0, 0.7))
	var z := s * clampf(float(look.get("size", 1.0)), 0.6, 1.5)
	var phase := absi(String(cd.get("id", "")).hash()) % 97
	var bob := sin(t * 3.0 + phase) * 0.6
	var atlas := String(look.get("atlas", ""))
	if DrawnAnimation.available(cd):
		var cel := DrawnAnimation.frame(windup, strike, channel, active, t)
		c.draw_set_transform(pos, 0, Vector2(s, s))
		c.draw_colored_polygon(_oval(Vector2(0, 6), 8, 2.4), Color(0, 0, 0, 0.35 * alpha))
		c.draw_set_transform(Vector2.ZERO)
		if DrawnAnimation.draw(c, pos, cd, level, s, aim, cel, alpha):
			return
	if atlas != "" and Visuals.texture(atlas) != null:
		var pose := Motion.pose(look, aim, t, windup, strike, channel, active)
		c.draw_set_transform(pos, 0, Vector2(s, s))
		var shadow := _oval(Vector2(0, 6), 8 * z / s, 3 * z / s)
		c.draw_colored_polygon(shadow, Color(0, 0, 0, 0.4 * alpha))
		if bool(look.get("glow", false)):
			c.draw_circle(Vector2(0, -1), 11 * z / s, Color(col, 0.08 * alpha))
		var foot := (float(look.get("foot_y", 0.8)) - 0.5) * 28.0 - 4.0
		var ground := 2.0 if String(look.get("motion", "")) in ["flutter", "bell"] else 6.0
		var anchor := Vector2(0, ground * s - foot * z * float(pose.scale.y))
		var facing := -1.0 if (aim.x > 0) != bool(look.get("faces_right", false)) else 1.0
		c.draw_set_transform(pos + anchor + (pose.offset as Vector2) * s, float(pose.angle), Vector2(z * facing, z) * (pose.scale as Vector2))
		Motion.draw_sprite(c, look, pose, Color(1, 1, 1, alpha))
		if flash > 0:
			c.draw_circle(Vector2(aim.x * facing, aim.y) * 9, 1 + flash * 7, Color(col.lightened(0.6), alpha * minf(flash * 4, .8)))
		c.draw_set_transform(Vector2.ZERO)
		return
	var body := String(look.get("body", "orb"))
	c.draw_set_transform(pos, 0, Vector2(s, s))
	c.draw_circle(Vector2(1, 7), 7.0 * z / s, Color(0, 0, 0, 0.4 * alpha))
	c.draw_set_transform(pos + Vector2(0, bob * s), 0, Vector2(z, z))
	if bool(look.get("glow", false)):
		c.draw_circle(Vector2(0, -1), 11.0 + sin(t * 2.0 + phase) * 0.7, Color(col, 0.13 * alpha))
	# Legs and tail sit behind the body.
	var legs := int(look.get("legs", 0))
	for i in legs:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * (2.0 + float(i / 2) * 2.2)
		var step := sin(t * 8.0 + i * 1.7) * 0.8
		c.draw_line(Vector2(x, 3), Vector2(x + side * 2.5, 7.5 + step), Color(dark, alpha), 1.5)
	if bool(look.get("tail", false)):
		var tail := PackedVector2Array()
		for k in 6:
			tail.append(Vector2(4.0 + k * 1.5, 3.0 - k * 0.6 + sin(t * 4.0 + k * 0.9) * k * 0.3))
		c.draw_polyline(tail, Color(dark, alpha), 2.0)
		c.draw_polyline(tail, Color(col, alpha), 1.0)
	var face := _creature_body(c, body, col, dark, lit, t, phase, alpha)
	_creature_pattern(c, String(look.get("pattern", "none")), body, dark, alpha)
	# Spikes along the top, horns on the head, then eyes that follow the aim.
	var spikes := int(look.get("spikes", 0))
	for i in spikes:
		var a := lerpf(-PI * 0.85, -PI * 0.15, (i + 0.5) / float(spikes))
		var d := Vector2.from_angle(a)
		var o := face + Vector2(0, 1) if body == "serpent" else Vector2.ZERO
		c.draw_colored_polygon(PackedVector2Array([o + d * 5.0 + d.orthogonal() * 1.3, o + d * 9.0, o + d * 5.0 - d.orthogonal() * 1.3]), Color(lit.lightened(0.2), alpha))
	var horns := int(look.get("horns", 0))
	if horns == 1:
		c.draw_line(face + Vector2(0, -3.5), face + Vector2(0, -8), Color(dark, alpha), 2.0)
		c.draw_circle(face + Vector2(0, -8), 0.8, Color(lit.lightened(0.4), alpha))
	elif horns >= 2:
		for side in [-1.0, 1.0]:
			c.draw_polyline(PackedVector2Array([face + Vector2(side * 2.5, -3), face + Vector2(side * 4.0, -6.5), face + Vector2(side * 3.0, -8.5)]), Color(dark, alpha), 1.5)
	var eyes := clampi(int(look.get("eyes", 2)), 0, 4)
	var look_at := aim.normalized() * 0.6
	for i in eyes:
		var ex := (i - (eyes - 1) / 2.0) * 3.0
		var ep := face + Vector2(ex, 0)
		c.draw_circle(ep, 1.5, Color(Color.WHITE, alpha))
		c.draw_circle(ep + look_at, 0.75, Color(Color("#10161a"), alpha))
	if flash > 0.0:
		c.draw_circle(aim * 9.0, 1.5 + flash * 8.0, Color(lit.lightened(0.5), alpha * minf(flash * 5.0, 1.0)))
	c.draw_set_transform(Vector2.ZERO)


## Draws the body shape and returns where the face (eyes) goes.
static func _creature_body(c: CanvasItem, body: String, col: Color, dark: Color, lit: Color, t: float, phase: int, alpha: float) -> Vector2:
	var fill := Color(lit, alpha)
	var edge := Color(dark, alpha)
	match body:
		"blob":
			var pts := PackedVector2Array()
			for k in 14:
				var a := k * TAU / 14.0
				var r := BODY_R + sin(a * 3.0 + t * 2.0 + phase) * 0.8
				pts.append(Vector2(cos(a) * r, sin(a) * r * 0.85 + 0.5))
			c.draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			c.draw_polyline(pts, edge, 1.0)
			c.draw_circle(Vector2(-2, -3), 1.5, Color(1, 1, 1, 0.35 * alpha))
			return Vector2(0, -1)
		"beetle":
			var shell := _oval(Vector2(0, 1), 6.0, 5.0)
			c.draw_colored_polygon(shell, fill)
			shell.append(shell[0])
			c.draw_polyline(shell, edge, 1.0)
			c.draw_line(Vector2(0, -3), Vector2(0, 6), edge, 1.0)
			c.draw_circle(Vector2(0, -4), 3.0, Color(col.darkened(0.3), alpha))
			return Vector2(0, -4.5)
		"crawler":
			for k in 3:
				var p := Vector2(-4.5 + k * 4.5, 1.0 + sin(t * 5.0 + k) * 0.5)
				c.draw_circle(p, 3.8 if k < 2 else 4.4, edge)
				c.draw_circle(p, 3.0 if k < 2 else 3.6, fill)
			return Vector2(4.5, 0.5)
		"serpent":
			for k in range(4, -1, -1):
				var p := Vector2(sin(t * 3.0 + k * 1.1) * 2.5, 6.0 - k * 2.8)
				var r := 2.2 + k * 0.5
				c.draw_circle(p, r + 0.8, edge)
				c.draw_circle(p, r, fill)
			return Vector2(sin(t * 3.0 + 4.4) * 2.5, -5.2)
		"crystal":
			var pts := PackedVector2Array([Vector2(0, -8), Vector2(5.5, -1), Vector2(0, 7), Vector2(-5.5, -1)])
			c.draw_colored_polygon(pts, fill)
			c.draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(5.5, -1), Vector2(0, -1)]), Color(1, 1, 1, 0.25 * alpha))
			pts.append(pts[0])
			c.draw_polyline(pts, edge, 1.0)
			c.draw_line(Vector2(-5.5, -1), Vector2(5.5, -1), edge, 1.0)
			return Vector2(0, 1.5)
		"jelly":
			for k in 4:
				var x := -4.5 + k * 3.0
				var tent := PackedVector2Array()
				for j in 4:
					tent.append(Vector2(x + sin(t * 4.0 + k + j) * 0.8, 1.0 + j * 2.2))
				c.draw_polyline(tent, Color(col, alpha * 0.8), 1.0)
			var dome := PackedVector2Array()
			for k in 13:
				var a := PI + k * PI / 12.0
				dome.append(Vector2(cos(a) * BODY_R, sin(a) * BODY_R * 1.1 + 1.5))
			c.draw_colored_polygon(dome, Color(lit, alpha * 0.85))
			c.draw_polyline(dome, edge, 1.0)
			return Vector2(0, -2)
		"bird":
			var flap := sin(t * 6.0 + phase) * 2.0
			for side in [-1.0, 1.0]:
				c.draw_colored_polygon(PackedVector2Array([Vector2(side * 3, -1), Vector2(side * 10, -4 - flap), Vector2(side * 4, 3)]), Color(col.darkened(0.2), alpha))
			var torso := _oval(Vector2(0, 0), 4.5, 5.5)
			c.draw_colored_polygon(torso, fill)
			torso.append(torso[0])
			c.draw_polyline(torso, edge, 1.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-1.2, 0), Vector2(1.2, 0), Vector2(0, 2.5)]), Color(Color("#ffd166"), alpha))
			return Vector2(0, -2.5)
	# orb
	c.draw_circle(Vector2.ZERO, BODY_R + 1.0, edge)
	c.draw_circle(Vector2.ZERO, BODY_R, fill)
	c.draw_circle(Vector2(-2, -2.5), 1.8, Color(1, 1, 1, 0.35 * alpha))
	return Vector2(0, -1)


static func _creature_pattern(c: CanvasItem, pattern: String, body: String, dark: Color, alpha: float) -> void:
	var ink := Color(dark, alpha * 0.55)
	match pattern:
		"spots":
			for p in [Vector2(-2.5, 2), Vector2(2.5, 3), Vector2(0.5, 4.5)]:
				c.draw_circle(p, 0.9, ink)
		"stripes":
			for y in [2.0, 4.0]:
				var w := 4.5 if body != "crystal" else 3.0
				c.draw_line(Vector2(-w, y), Vector2(w, y), ink, 1.0)
		"rings":
			c.draw_arc(Vector2(0, 1.5), 3.5, 0.3, PI - 0.3, 10, ink, 1.0)


static func _oval(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 16:
		var a := k * TAU / 16.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
