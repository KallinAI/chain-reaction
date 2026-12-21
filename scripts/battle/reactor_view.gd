extends RefCounted
## Presentation for the battlefield reactor. The battle supplies health and actual lane impacts.

const CoreArt = preload("res://scripts/presentation/core_art.gd")
const BODY = preload("res://assets/art/expedition/reactor-v1.png")
const STABLE := Color("#79eddf")
const STRAINED := Color("#ffc37a")
const CRITICAL := Color("#ff7367")
const COOLANT := Color("#9bfdc7")

var age := 0.0
var fan_angle := 0.0
var health := 1.0
var remaining := -1
var struck_at := -10.0
var repaired_at := -10.0
var failed_at := -10.0
var incoming := Vector2.ZERO
var hits: Array[Dictionary] = []


func update(delta: float, hp: int, maximum: int) -> void:
	age += delta
	health = clampf(float(hp) / maxf(1.0, maximum), 0.0, 1.0)
	if remaining >= 0:
		if hp > remaining:
			repaired_at = age
		elif remaining > 0 and hp == 0:
			failed_at = age
	remaining = hp
	if hp > 0:
		fan_angle = fposmod(fan_angle + delta * (0.9 + 8.8 * health), TAU)
	while not hits.is_empty() and age - float(hits[0]["age"]) > 0.78:
		hits.pop_front()


func impact(direction: Vector2, damage: int) -> void:
	incoming = direction
	struck_at = age
	hits.append({"age": age, "from": direction, "force": clampf(float(damage) / 4.0, 0.32, 1.0)})
	if hits.size() > 8:
		hits.pop_front()


func status_color() -> Color:
	if health <= 0.25:
		return CRITICAL
	if health <= 0.5:
		return STRAINED
	return STABLE


func hit_strength() -> float:
	return 1.0 - smoothstep(0.0, 0.29, age - struck_at)


func draw(canvas: CanvasItem, endpoint: Vector2, bounds: Vector2) -> void:
	var base := endpoint.clamp(Vector2(36, 48), bounds - Vector2(36, 46))
	var col := status_color()
	var blackout := age - failed_at
	var failure := smoothstep(0.04, 0.66, blackout) if remaining == 0 else 0.0
	var hit := hit_strength()
	var repair := 1.0 - smoothstep(0.08, 0.93, age - repaired_at)
	var erratic := pow(0.5 + 0.5 * sin(age * 10.6 + sin(age * 5.3)), 3.0)
	var power := (0.60 + 0.26 * sin(age * 3.5)) if health > 0.5 else (0.16 + 0.75 * erratic)
	power = minf(1.0, power + repair * 0.58) if remaining != 0 else 0.0

	_foundation(canvas, base, endpoint, col, power)
	var offset := incoming * hit * cos((age - struck_at) * 37) * 5.0 + Vector2(0, 3.5 * failure)
	canvas.draw_set_transform(base + offset, 0.12 * failure + incoming.x * hit * 0.06)
	var shell := Rect2(-31.5, -49.0, 63.0, 68.34)
	canvas.draw_texture_rect(BODY, shell, false, Color.WHITE.lerp(Color("#4a515a"), failure * 0.79).lerp(col.lightened(0.45), hit * 0.15))
	_machinery(canvas, shell, col, power, repair)
	_vents(canvas, shell, col, power)
	canvas.draw_set_transform(Vector2.ZERO)

	_impacts(canvas, base, blackout, repair)
	_readout(canvas, base, col, power)


func _foundation(canvas: CanvasItem, at: Vector2, endpoint: Vector2, col: Color, power: float) -> void:
	if at.distance_to(endpoint) > 1.0:
		canvas.draw_line(endpoint, at, Color("#171e24"), 26, true)
		canvas.draw_line(endpoint, at, Color("#454549"), 21, true)
		canvas.draw_line(endpoint, at, Color(col, 0.24), 1.0, true)
	canvas.draw_set_transform(at + Vector2(0, 3), 0, Vector2(1, 0.69))
	canvas.draw_circle(Vector2(1, 3), 32, Color(0.02, 0.03, 0.05, 0.74), true, -1, true)
	canvas.draw_circle(Vector2.ZERO, 29, Color("#25323a"), true, -1, true)
	canvas.draw_arc(Vector2.ZERO, 27, 0, TAU, 48, Color("#7d7768"), 2, true)
	canvas.draw_arc(Vector2.ZERO, 23.5, 0, TAU, 48, Color("#15202a"), 1, true)
	for i in 12:
		var v := Vector2.from_angle(i * TAU / 12.0)
		canvas.draw_line(v * 24.5, v * 28.5, Color(col, 0.14 + 0.55 * power), 1.25, true)
	canvas.draw_set_transform(Vector2.ZERO)


func _machinery(canvas: CanvasItem, shell: Rect2, col: Color, power: float, repair: float) -> void:
	var chamber := shell.position + shell.size * Vector2(0.505, 0.432)
	var energy := col.lerp(COOLANT, repair * 0.7)
	if power > 0.0:
		CoreArt.light(canvas, chamber, 17, energy, 0.44 * power)
		canvas.draw_rect(Rect2(chamber - Vector2(6.4, 8.3), Vector2(12.8, 16.6)), Color(0.01, 0.07, 0.10, 0.41))
		for coil in 3:
			var thread := PackedVector2Array()
			for k in 11:
				var v := k / 10.0
				var wobble := sin(age * (4.0 + health * 4.0) - v * TAU + coil * TAU / 3.0)
				thread.append(chamber + Vector2(wobble * 5.8 * sin(v * PI * 0.85), (v - 0.5) * 16.7))
			canvas.draw_polyline(thread, Color(energy.lightened(0.4), power * (0.46 + coil * 0.11)), 1.0, true)
		var scan := fposmod(age * 2.8, 1.0)
		var fill_y := chamber.y + lerpf(7.0, -8.0, scan)
		canvas.draw_line(Vector2(chamber.x - 5, fill_y), Vector2(chamber.x + 5, fill_y), Color(energy, power * 0.36), 1.6, true)
	if health <= 0.5:
		var crack := PackedVector2Array([Vector2(-6, -9), Vector2(-2, -4), Vector2(-3, -1), Vector2(1, 1), Vector2(0, 5), Vector2(3, 9)])
		for i in crack.size():
			crack[i] += chamber
		canvas.draw_polyline(crack, Color("#110c13"), 1.5, true)
		canvas.draw_polyline(crack, Color(col, 0.22 + power * 0.63), 0.8, true)
	if health <= 0.25:
		canvas.draw_line(chamber + Vector2(-3, -1), chamber + Vector2(5, -5), Color(col, 0.28 + power * 0.6), 1.0, true)
		canvas.draw_line(chamber + Vector2(1, 1), chamber + Vector2(6, 4), Color(col, 0.3 + power * 0.6), 1.0, true)

	for x in [0.225, 0.781]:
		var fan := shell.position + shell.size * Vector2(x, 0.684)
		for j in 5:
			var heading := fan_angle + j * TAU / 5.0
			var dir := Vector2.from_angle(heading)
			var tip := Vector2(dir.x * 4.8, dir.y * 3.2)
			canvas.draw_line(fan, fan + tip, Color("#a5b4af").lerp(energy, 0.5 * power), 1.0, true)
		canvas.draw_circle(fan, 1.4, Color("#6a7a7f").lerp(energy, 0.65 * power), true, -1, true)
	var top := shell.position + shell.size * Vector2(0.50, 0.083)
	CoreArt.light(canvas, top, 9, energy, 0.6 * power)
	canvas.draw_arc(top, 3.2, 0, TAU, 16, Color(energy, power * 0.83), 1.0, true)


func _vents(canvas: CanvasItem, shell: Rect2, col: Color, power: float) -> void:
	var strain := 1.0 - health
	for side in [0.20, 0.80]:
		var vent := shell.position + shell.size * Vector2(side, 0.274)
		var rate := 0.43 + strain * 0.95
		for i in 6:
			var u := fposmod(i / 6.0 + age * rate + side, 1.0)
			var a := sin(u * PI) * smoothstep(0.22, 1.0, strain)
			var rise := vent + Vector2((side - 0.4) * u * 24.0 + sin(u * 5.5 + i * 4.2) * u * 3.7, -u * (14.0 + strain * 16))
			var smoke := Color("#9c9b8a").lerp(Color("#374347"), strain * 0.76)
			canvas.draw_circle(rise, 1.1 + u * 4.6, Color(smoke, a * 0.34), true, -1, true)
		if remaining > 0:
			canvas.draw_line(vent - Vector2(3, 1), vent + Vector2(3, 1), Color(col, power * 0.74), 1.3, true)


func _impacts(canvas: CanvasItem, base: Vector2, blackout: float, repair: float) -> void:
	for entry in hits:
		var u := clampf((age - float(entry["age"])) / 0.78, 0.0, 1.0)
		var direction: Vector2 = entry["from"]
		var strength: float = entry["force"]
		var origin := base - direction * 19.0 + Vector2(0, -6)
		CoreArt.light(canvas, origin, 9 + 19 * u, CRITICAL, (1.0 - u) * strength * 0.62)
		var heading := (-direction).angle()
		canvas.draw_arc(origin, 3 + 20 * u, heading - 1.1, heading + 1.1, 14, Color("#ffbea0", (1.0 - u) * strength), 1.2, true)
		for i in 6:
			var line := Vector2.from_angle(heading + (i - 2.5) * 0.41)
			var p := origin + line * u * (17 + 7 * (i % 3)) + Vector2(0, -14 * u * (1.0 - u))
			canvas.draw_line(p, p - line * ((1.0 - u) * 4), Color("#ffd38b", 1.0 - u), 1, true)
	if repair > 0.0:
		canvas.draw_arc(base + Vector2(0, -9), 26 + (1.0 - repair) * 15, 0, TAU, 48, Color(COOLANT, repair * 0.75), 1.4, true)
	if remaining == 0:
		var burst := 1.0 - smoothstep(0.03, 0.92, blackout)
		var center := base + Vector2(0, -20)
		CoreArt.light(canvas, center, 45 - burst * 16, CRITICAL, burst * 0.78)
		canvas.draw_arc(center, 27 + (1.0 - burst) * 34, 0, TAU, 56, Color("#ff9a6d", burst * 0.43), 1.8, true)
		for i in 14:
			var v := Vector2.from_angle(i * TAU / 14.0)
			var p := center + v * (1.0 - burst) * (30.0 + i % 3 * 10.0) + Vector2(0, -6.0 * sin(blackout * PI))
			canvas.draw_line(p, p - v * burst * (6.0 + i % 4), Color("#ffc387", burst), 1.4, true)


func _readout(canvas: CanvasItem, base: Vector2, col: Color, power: float) -> void:
	var text := "REACTOR"
	if remaining == 0:
		text = "OFFLINE"
	elif health <= 0.25:
		text = "CRITICAL"
	elif health <= 0.5:
		text = "STRAINED"
	var origin := base + Vector2(-27, 17)
	canvas.draw_rect(Rect2(origin, Vector2(54, 14)), Color("#0c171f"))
	canvas.draw_rect(Rect2(origin, Vector2(54, 14)), Color(col, 0.44 + 0.25 * power), false, 1.0)
	canvas.draw_string(ThemeDB.fallback_font, origin + Vector2(1, 8), text, HORIZONTAL_ALIGNMENT_CENTER, 52, 6, col.lightened(0.3))
	for i in 12:
		var left := clampf(health * 12 - i, 0.0, 1.0)
		var bar := Rect2(origin + Vector2(4 + i * 3.9, 10.5), Vector2(3, 2))
		canvas.draw_rect(bar, Color("#293842"))
		if left > 0.0:
			bar.size.x *= left
			canvas.draw_rect(bar, col)
