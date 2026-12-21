extends RefCounted
## Species signatures are vector artwork. These never consume the combat random stream.

const Evolution = preload("res://scripts/evolution.gd")
const DrawnAnimation = preload("res://scripts/creature_animation.gd")


static func style(cd: Dictionary) -> String:
	return String(cd.get("look", {}).get("attack_style", "spark"))


static func color(cd: Dictionary) -> Color:
	var hex := String(cd.get("look", {}).get("attack_color", ""))
	return Color(hex) if hex != "" else Game.type_color(String(cd["class"]))


static func _poly(c: CanvasItem, pts: Array, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array(pts), col)


static func _star(c: CanvasItem, r: float, col: Color, count := 5) -> void:
	var pts := PackedVector2Array()
	for i in count * 2:
		pts.append(Vector2.from_angle(i * PI / count - PI / 2) * r * (1.0 if i % 2 == 0 else 0.4))
	c.draw_colored_polygon(pts, col)


static func _leaf(c: CanvasItem, r: float, col: Color) -> void:
	_poly(c, [Vector2(-r, 0), Vector2(-r * 0.2, -r * 0.55), Vector2(r, 0), Vector2(-r * 0.2, r * 0.55)], col)
	c.draw_line(Vector2(-r * 0.7, 0), Vector2(r * 0.7, 0), col.lightened(0.6), 0.7)


static func motif(c: CanvasItem, signature: String, pos: Vector2, angle: float, r: float, col: Color, t: float) -> void:
	c.draw_set_transform(pos, angle)
	var bright := col.lightened(0.55)
	match signature:
		"ember_paw":
			_poly(c, [Vector2(-r * 1.6, -r * 0.7), Vector2(r, 0), Vector2(-r * 1.6, r * 0.7), Vector2(-r * 0.6, 0)], col)
			c.draw_circle(Vector2.ZERO, r * 0.48, bright)
		"salt_glob":
			c.draw_circle(Vector2.ZERO, r, Color(col, 0.8))
			for i in 3:
				var p := Vector2.from_angle(i * TAU / 3 + t * 2) * r * 0.65
				c.draw_rect(Rect2(p - Vector2.ONE * r * 0.25, Vector2.ONE * r * 0.5), bright)
		"magma_horn":
			c.draw_arc(Vector2.ZERO, r, -1.5, 1.5, 12, col, 2)
			c.draw_arc(Vector2(-r * 0.4, 0), r * 0.7, -1.5, 1.5, 10, bright, 1)
		"solar_star":
			_star(c, r * 1.3, col, 6)
			c.draw_circle(Vector2.ZERO, r * 0.55, bright)
		"chalk_tide":
			for i in 3:
				c.draw_arc(Vector2(-i * r * 0.4, 0), r * (0.4 + i * 0.3), -1.1, 1.1, 12, Color(col, 1.0 - i * 0.15), 1)
		"moon_dust":
			_star(c, r, bright, 4)
			c.draw_circle(Vector2(-r, -r), r * 0.25, col)
			c.draw_circle(Vector2(-r * 1.4, r * 0.7), r * 0.2, col)
		"rose_lance":
			_poly(c, [Vector2(r * 2, 0), Vector2(-r, -r * 0.4), Vector2(-r * 0.5, 0), Vector2(-r, r * 0.4)], bright)
			for sy in [-1, 1]:
				c.draw_circle(Vector2(-r * 0.3, sy * r * 0.6), r * 0.35, col)
		"bell_bloom":
			for i in 5:
				c.draw_circle(Vector2.from_angle(i * TAU / 5) * r * 0.55, r * 0.5, col)
			c.draw_circle(Vector2.ZERO, r * 0.32, bright)
		"iron_scale":
			_poly(c, [Vector2(r * 1.6, 0), Vector2(-r * 0.1, -r * 0.8), Vector2(-r, 0), Vector2(-r * 0.1, r * 0.8)], col.darkened(0.28))
			c.draw_line(Vector2(-r * 0.7, 0), Vector2(r * 1.3, 0), bright, 1)
		"copper_arc":
			_poly(c, [Vector2(r * 1.8, -r * 0.2), Vector2(-r * 0.2, -r), Vector2(0, -r * 0.1), Vector2(-r * 1.7, r * 0.7), Vector2(r * 0.5, r * 0.3), Vector2(r * 0.1, -r * 0.1)], col)
		"anvil_feather":
			_leaf(c, r * 1.7, col)
			for i in 4:
				var x := -r + i * r * 0.5
				c.draw_line(Vector2(x, 0), Vector2(x - r * 0.4, -r * 0.45), bright, 0.7)
		"gold_plume":
			_leaf(c, r * 1.3, col)
			c.draw_arc(Vector2(-r * 0.3, 0), r * 0.5, 0, TAU, 12, bright, 0.8)
		"prism_facet":
			_star(c, r * 1.2, col, 3)
			c.draw_line(Vector2(-r, 0), Vector2(r, 0), bright, 1)
		"glass_thread":
			c.draw_line(Vector2(-r * 2.5, 0), Vector2(r * 1.5, 0), bright, 1)
			_poly(c, [Vector2(r, 0), Vector2(0, -r * 0.45), Vector2(-r, 0), Vector2(0, r * 0.45)], Color(col, 0.65))
		"echo_pearl":
			c.draw_circle(Vector2.ZERO, r * 0.55, bright)
			c.draw_arc(Vector2.ZERO, r, -1.4, 1.4, 16, col, 1)
			c.draw_arc(Vector2(-r * 0.6, 0), r * 1.3, -1.2, 1.2, 16, Color(col, 0.5), 1)
		"hex_sigil":
			var pts := PackedVector2Array()
			for i in 7:
				pts.append(Vector2.from_angle(i * TAU / 6) * r)
			c.draw_polyline(pts, col, 1)
			_star(c, r * 0.65, bright, 3)
		"soot_claw":
			for i in 3:
				c.draw_line(Vector2(-r, (i - 1) * r * 0.65), Vector2(r * 1.7, (i - 1) * r * 0.3), bright if i == 1 else col, 1.2)
		"silver_quill":
			_poly(c, [Vector2(r * 2.5, 0), Vector2(-r * 1.2, -r * 0.25), Vector2(-r * 0.7, 0), Vector2(-r * 1.2, r * 0.25)], bright)
		"bucky_ball":
			c.draw_circle(Vector2.ZERO, r * 1.1, col.darkened(0.6))
			for i in 6:
				c.draw_line(Vector2.ZERO, Vector2.from_angle(i * TAU / 6 + t) * r, col, 1)
			c.draw_arc(Vector2.ZERO, r, 0, TAU, 6, bright, 0.8)
		"diamond_fang":
			_poly(c, [Vector2(r * 2, 0), Vector2(0, -r * 0.8), Vector2(-r, 0), Vector2(0, r * 0.8)], col)
			c.draw_line(Vector2.ZERO, Vector2(r * 1.7, 0), Color.WHITE, 1)
		"acid_leaf":
			_leaf(c, r * 1.15, col)
			c.draw_circle(Vector2(-r * 1.2, r * 0.6), r * 0.3, col)
		"venom_vine":
			_leaf(c, r, col)
			c.draw_line(Vector2(-r * 2, 0), Vector2.ZERO, bright, 1)
		"bog_bubble":
			c.draw_circle(Vector2.ZERO, r * 1.3, Color(col, 0.18))
			c.draw_arc(Vector2.ZERO, r * 1.2, 0, TAU, 16, col, 1)
			c.draw_arc(Vector2.ZERO, r * 0.8, -2.8, -1.5, 8, bright, 1)
		"spore_pearl":
			c.draw_circle(Vector2.ZERO, r * 0.65, col)
			for i in 4:
				c.draw_circle(Vector2.from_angle(i * TAU / 4 + t * 2) * r * 1.3, r * 0.25, bright)
		"lantern_current":
			c.draw_circle(Vector2.ZERO, r * 0.7, bright)
			c.draw_arc(Vector2.ZERO, r * 1.3, -1.5, 1.5, 16, col, 1)
		"dream_ripple":
			for i in 3:
				c.draw_arc(Vector2.ZERO, r * (0.4 + i * 0.4), 0.4, TAU - 0.4, 20, Color(col, 1.0 - i * 0.25), 1)
		"mirage_flame":
			for i in 3:
				var p := Vector2(-i * r * 0.65, sin(t * 9 + i) * r * 0.45)
				c.draw_circle(p, r * (0.8 - i * 0.2), Color(col, 1.0 - i * 0.25))
		"galaxy_stream":
			_star(c, r, bright, 4)
			c.draw_arc(Vector2.ZERO, r * 1.5, t, t + 4.0, 20, col, 0.8)
		"ember_spore":
			c.draw_arc(Vector2.ZERO, r, PI, TAU, 12, col, 2)
			c.draw_line(Vector2.ZERO, Vector2(0, r), bright, 1.5)
			c.draw_circle(Vector2(-r * 0.4, -r * 0.5), r * 0.2, bright)
		"moss_wisp":
			_leaf(c, r, col)
			c.draw_arc(Vector2.ZERO, r * 1.4, t, t + 3, 12, Color(col, 0.6), 1)
		"fission_spark":
			for i in 2:
				c.draw_arc(Vector2.ZERO, r, i * PI + t, i * PI + t + 2.4, 12, col, 1)
			c.draw_circle(Vector2.ZERO, r * 0.4, bright)
		"wither_dust":
			for i in 3:
				c.draw_arc(Vector2(i * r * 0.5, (i - 1) * r * 0.6), r * 0.5, 0.3, 4.7, 10, bright if i == 1 else col, 1)
		"foil_ricochet":
			_poly(c, [Vector2(-r, -r), Vector2(r * 1.5, 0), Vector2(-r, r), Vector2(-r * 0.3, 0)], col)
			c.draw_line(Vector2(-r * 0.3, 0), Vector2(r * 1.5, 0), bright, 1)
		"tracer_signal":
			c.draw_arc(Vector2.ZERO, r, t * 4.0, t * 4.0 + PI * 1.55, 16, col, 1)
			c.draw_circle(Vector2.ZERO, r * 0.35, bright)
		"void_discharge":
			c.draw_circle(Vector2.ZERO, r * 0.55, col.darkened(0.5))
			for i in 3:
				var angle_start := i * TAU / 3.0 - t * 3.0
				c.draw_arc(Vector2.ZERO, r, angle_start, angle_start + 1.4, 12, bright, 1)
		_:
			_star(c, r, col, 4)
	c.draw_set_transform(Vector2.ZERO)


static func projectile(c: CanvasItem, s, t: float) -> void:
	var col := color(s.src.cd)
	var signature := style(s.src.cd)
	var dir: Vector2 = s.dir if s.kind == "shard" else (s.target_pos - s.pos).normalized()
	var p: Vector2 = s.pos
	var zoom: float = s.src.visual_scale / 1.35
	var r := (2.5 + Evolution.tier(s.src.cd, s.src.level) * 0.3) * zoom
	if s.kind == "lob":
		var total: float = s.origin.distance_to(s.target_pos)
		var progress := clampf(s.origin.distance_to(s.pos) / maxf(1, total), 0, 1)
		p.y -= sin(progress * PI) * 18 * zoom
		c.draw_circle(s.pos, r * 0.8, Color(0, 0, 0, 0.28))
	for i in 3:
		var q := p - dir * (i + 1) * 3.5 * zoom + dir.orthogonal() * sin(t * 12 + i) * 0.7 * zoom
		c.draw_circle(q, r * (0.55 - i * 0.12), Color(col, 0.5 - i * 0.13))
	motif(c, signature, p, dir.angle(), r, col, t)


static func beam(c: CanvasItem, u, target: Vector2, t: float) -> void:
	var col := color(u.cd)
	var cel := DrawnAnimation.frame(0, -1, true, 0, t)
	var a: Vector2 = u.pos + DrawnAnimation.emitter(u.cd, u.level, u.aim, u.visual_scale, cel) if DrawnAnimation.available(u.cd) else u.pos + u.aim * 8
	var delta: Vector2 = target - a
	var normal := delta.normalized().orthogonal()
	var signature := style(u.cd)
	var zoom: float = u.visual_scale / 1.35
	var width: float = (0.8 + minf(u.ramp, 4.0) * 0.35) * zoom
	for ribbon in 2:
		var pts := PackedVector2Array()
		for i in 25:
			var f := i / 24.0
			var wave := sin(f * 20 - t * 9 + ribbon * PI) * sin(f * PI)
			pts.append(a + delta * f + normal * wave * (2.5 if signature == "venom_vine" else 4.0))
		c.draw_polyline(pts, Color(col, 0.28), width + 3)
		c.draw_polyline(pts, col.lightened(ribbon * 0.3), width)
	for i in 5:
		var f := fmod(t * 1.2 + i / 5.0, 1.0)
		var p := a + delta * f + normal * sin(f * 20 - t * 9) * 2.5
		motif(c, signature, p, delta.angle(), 1.4 + width * 0.4, col, t + i)
	c.draw_circle(target, 2 + sin(t * 17) * 0.6, Color(col.lightened(0.5), 0.8))


static func arc(c: CanvasItem, f, t: float) -> void:
	var alpha: float = 1.0 - f.time / f.max_time
	var col := Color(f.color, alpha)
	if f.style == "copper_arc":
		c.draw_polyline(f.points, Color(col, alpha * 0.25), 4)
		c.draw_polyline(f.points, col, 1.6)
		c.draw_polyline(f.points, Color(1, 0.96, 0.8, alpha), 0.6)
	else:
		c.draw_polyline(f.points, Color(col, alpha * 0.35), 1)
		for i in range(1, f.points.size(), 2):
			motif(c, f.style, f.points[i], t + i, 1.6 + f.tier * 0.2, col, t)


static func burst(c: CanvasItem, f, t: float) -> void:
	var k: float = f.time / f.max_time
	var a := 1.0 - k
	var r: float = f.radius * (0.25 + k * 0.75)
	var col := Color(f.color, a)
	var count: int = 5 + f.tier
	if f.active:
		count += 4
		c.draw_arc(f.pos, r, 0, TAU, 48, Color(col, a * 0.65), 1.2)
		c.draw_arc(f.pos, r * 0.72, t, t + PI * 1.5, 32, Color(col, a * 0.4), 1)
	for i in count:
		var angle: float = i * TAU / count + (0.35 * k if f.active else 0.0)
		var p: Vector2 = f.pos + Vector2.from_angle(angle) * r
		motif(c, f.style, p, angle, (2.0 + f.tier * 0.25) * (1.0 - k * 0.45), col, t)
	if f.style in ["chalk_tide", "dream_ripple", "bell_bloom", "hex_sigil"]:
		c.draw_circle(f.pos, r, Color(col, a * 0.07))
		c.draw_arc(f.pos, r * 0.85, 0, TAU, 40, Color(col, a * 0.7), 1)


static func field(c: CanvasItem, p, t: float) -> void:
	var col := color(p.src.cd)
	var alpha: float = clampf(p.time / p.max_time, 0, 1)
	c.draw_circle(p.pos, p.radius, Color(col, 0.12 * alpha))
	c.draw_arc(p.pos, p.radius, 0, TAU, 32, Color(col, 0.25 * alpha), 0.8)
	for i in 7:
		var angle := i * 2.4
		var distance: float = sqrt((i + 0.5) / 7.0) * p.radius * 0.78
		var at: Vector2 = p.pos + Vector2.from_angle(angle) * distance + Vector2(0, sin(t * 2 + i) * 1.5)
		motif(c, style(p.src.cd), at, t * 0.2 + i, 1.4, Color(col, alpha * 0.65), t)
