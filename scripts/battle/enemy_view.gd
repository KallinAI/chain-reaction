extends RefCounted
## Ground gaits follow lane distance. Shardwing wingbeats use the simulation clock
## so they continue through a hover but freeze during pause and reproduce on replay.

const Icons = preload("res://scripts/icons.gd")
const ATLAS = preload("res://assets/art/expedition/td-mineral-hostiles-v1.png")
const CELL := 56.0
const BODY_PIXELS := 48.0
const FRAMES := 12
const DIRECTIONS := 8
const SPECIES := {"crawler": 0, "skitter": 1, "brute": 2, "titan": 3, "warden": 4, "behemoth": 5, "colossus": 6, "shardwing": 7}
const STRIDES := {"crawler": 9.0, "skitter": 15.0, "brute": 9.0, "titan": 14.0,
	"warden": 20.0, "behemoth": 14.0, "colossus": 19.0}
const BODY_LENGTHS := {"crawler": 29.0, "skitter": 27.0, "brute": 30.0, "titan": 34.0,
	"warden": 33.0, "behemoth": 34.0, "colossus": 37.0, "shardwing": 39.0}


static func heading(b, e) -> Vector2:
	# A short window blends across corners using this enemy's own lane.
	var window := 24.0 if e.kind == "shardwing" else 6.0
	var near: Vector2 = b.pos_at(e.dist - window, e.lane)
	var far: Vector2 = b.pos_at(e.dist + window, e.lane)
	if near.is_equal_approx(far):
		far = e.pos
	return Vector2.DOWN if near.is_equal_approx(far) else near.direction_to(far)


static func draw(c: CanvasItem, b, e, hovered: bool) -> void:
	var direction := heading(b, e)
	var p: Vector2 = e.pos
	var heavy: bool = e.boss or e.elite
	var length: float = BODY_LENGTHS[e.kind] + (2.0 if e.elite else 0.0)
	# From south through east, each heading has a separate view of the same animated rig.
	var view := posmod(roundi(direction.angle_to(Vector2.DOWN) * DIRECTIONS / TAU), DIRECTIONS)
	var row := (int(SPECIES[e.kind]) * DIRECTIONS + view) >> 1
	var body_size := Vector2.ONE * length * CELL / BODY_PIXELS
	var body := Rect2(-body_size / 2.0, body_size)
	var distance: float = e.dist
	var phase_offset := float(e.uid % 13) * 0.47
	var flinch := clampf(e.flash / 0.06, 0.0, 1.0)
	var tint := Color.WHITE.lerp(Color(1.85, 1.53, 1.25), flinch)
	if e.flared:
		tint = tint.lerp(Color(1.6, 1.4, 0.95), 0.6)

	var drift := sin(distance * 0.27 + phase_offset) * 0.8 if e.kind == "skitter" else 0.0
	var center := p + direction.orthogonal() * drift - direction * flinch * (0.4 if heavy else 0.85)
	var airborne: bool = e.kind == "shardwing"
	var cycle: float = b.time * 2.7 if airborne else distance / float(STRIDES[e.kind])
	var frame := floori(fposmod(cycle + phase_offset / TAU, 1.0) * FRAMES)
	# Rows pair a straight heading with the shorter sequence used during turns.
	var column := FRAMES + (frame >> 1) if view % 2 else frame
	var source := Rect2(Vector2(column, row) * CELL, Vector2.ONE * CELL)
	var shadow := Vector2(0.04, 0.18) * length
	var bank := 0.0
	var dive := 0.0
	if airborne:
		var lift: float = e.flight_lift(e.flight_time) * smoothstep(0.0, 44.0, b.to_core(e))
		shadow.y += lift
		var phase: float = e.sweep_phase(e.flight_time)
		var flare := maxf(0.0, sin(TAU * phase))
		dive = maxf(0.0, -sin(TAU * phase))
		var ground := center + Vector2.DOWN * lift
		var ahead := ground.direction_to(b.pos_at(e.dist + 27.0, e.lane))
		bank = direction.cross(ahead) * 0.46 + sin(e.flight_time * 4.5) * 0.07
		tint = tint.lerp(Color(1.9, 1.48, 0.78), flare)
		_draw_sweep(c, center, direction, flare, dive)
	c.draw_set_transform(center + shadow, 0.0, Vector2(0.94, 0.46))
	c.draw_texture_rect_region(ATLAS, body, source, Color(0.02, 0.015, 0.03, 0.72))
	c.draw_set_transform(center, bank, Vector2(1.0 + 0.05 * flinch, 1.0 - 0.08 * flinch - 0.16 * dive))
	c.draw_texture_rect_region(ATLAS, body, source, tint)

	c.draw_set_transform(Vector2.ZERO)
	if e.bonded:
		var link := Color(Game.type_color(e.etype).lightened(0.35), 0.7)
		c.draw_rect(Rect2(p + Vector2(-length * 0.5, -1), Vector2(2, 2)), link)
		c.draw_rect(Rect2(p + Vector2(length * 0.5 - 2.0, -1), Vector2(2, 2)), link)
	if e.charge_time > 0.0:
		c.draw_arc(p, length * 0.5 + 3.0, 0, TAU, 24, Color(1.0, 0.42, 0.42, 0.85), 1.5)
	if e.shield > 0.0 and e.max_shield > 0.0:
		var radius := length * 0.5 + 1.9
		var charge := clampf(e.shield / e.max_shield, 0.0, 1.0)
		c.draw_arc(p, radius, -PI / 2.0, TAU - PI / 2.0, 40, Color("#193b50"), 1.6, true)
		c.draw_arc(p, radius, -PI / 2.0, TAU * charge - PI / 2.0, maxi(2, ceili(40 * charge)), Color("#83d9ff"), 1.25, true)
	# Use a stable screen-space anchor so the readout stays clear of feet and mineral shells as they turn.
	var top := length * (0.34 if e.kind == "crawler" or e.kind == "brute" else 0.45)
	_draw_readouts(c, e, p - Vector2(0, top + 3.0), length, heavy, hovered)


static func _draw_sweep(c: CanvasItem, center: Vector2, forward: Vector2, flare: float, dive: float) -> void:
	if flare > 0.0:
		var nose := center + forward * (13.0 + 5.0 * flare)
		var tip := nose + forward * 4.0
		var side := forward.orthogonal() * 3.5
		c.draw_polyline(PackedVector2Array([nose - side, tip, nose + side]), Color(1.0, 0.74, 0.28, flare), 1.8, true)
	elif dive > 0.0:
		for side: int in [-1, 1]:
			var tip := center + forward.orthogonal() * side * 6.0 - forward * 3.0
			c.draw_line(tip, tip - forward * 19.0 * dive, Color(0.25, 0.98, 0.93, 0.65 * dive), 1.3, true)


static func _draw_readouts(c: CanvasItem, e, anchor: Vector2, length: float, heavy: bool, hovered: bool) -> void:
	var width := maxf(17.0, length * 0.85) if heavy else 13.0
	var origin := anchor - Vector2(width / 2.0, 0)
	var show_health: bool = e.hp < e.max_hp or heavy or hovered or e.shield > 0.0
	var element_pos := origin - Vector2(5, 0) if show_health else anchor - Vector2(2, 0)
	var element := Rect2(element_pos, Vector2(4, 2))
	c.draw_rect(element.grow(0.75), Color("#0d141b"))
	c.draw_rect(element, Game.type_color(e.etype))
	if e.trait_id != "":
		# A notch over the element pip marks a native that carries its region's trait.
		c.draw_rect(Rect2(element_pos + Vector2(1, -2), Vector2(2, 1)), Color("#fff3c4"))
	if show_health:
		var life := clampf(e.hp / e.max_hp, 0.0, 1.0)
		var bar := Rect2(origin, Vector2(width, 2.0))
		c.draw_rect(bar.grow(0.75), Color("#0d141b"))
		c.draw_rect(Rect2(origin, Vector2(width * life, 2.0)), Color("#ef7566").lerp(Color("#9fd4a7"), life))
	if heavy:
		var mark := Icons.tex("skull" if e.boss else "crown")
		c.draw_texture(mark, element_pos - Vector2(9, 3), Color("#ff9a80") if e.boss else Color("#ffd166"))
