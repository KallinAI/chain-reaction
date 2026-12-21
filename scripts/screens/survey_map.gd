extends Control
## The campaign atlas. A Warden's core travels along its sector route to the crashed ship.

const UI = preload("res://scripts/ui.gd")
const Visuals = preload("res://scripts/visuals.gd")
const CoreArt = preload("res://scripts/presentation/core_art.gd")

const CENTER := Vector2(188, 203)
const RINGS := [45.0, 69.0, 93.0, 116.0]
const PORT_RADIUS := 38.5
const INSTALL_AT := 1.24
const MANIFEST_START := Vector2(190, 341)
const MANIFEST_STEP := 21.0

signal core_docked(cls: String)

var recommended: Dictionary
var delivery := ""
var hold_delivery := false
var delivery_age := 0.0
var age := 0.0
var sectors: Array[Dictionary] = []
var launch_ready := false
var transmitting := false


static func _heading(index: int) -> float:
	return -PI / 2.0 + index * TAU / Game.regions.size()


static func stage_position(index: int, ring: int, sub: int) -> Vector2:
	var radius := lerpf(RINGS[ring - 1], RINGS[ring], 0.34 if sub == 0 else 0.77)
	var deviation := -0.15 if sub == 0 else 0.15
	return CENTER + Vector2.from_angle(_heading(index) + deviation) * radius


static func manifest_position(index: int) -> Vector2:
	return MANIFEST_START + Vector2(index * MANIFEST_STEP, 0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var globe := TextureRect.new()
	globe.texture = Visuals.texture("biomes-v3.png")
	globe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	globe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	globe.show_behind_parent = true
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/art/planet.gdshader")
	globe.material = material
	var radius: float = RINGS.back()
	add_child(UI.place(globe, CENTER.x - radius, CENTER.y - radius, radius * 2, radius * 2))

	var active := Game.current_region()
	for i in Game.regions.size():
		var home: Dictionary = Game.regions[i]
		var rid := String(home["id"])
		var stages := Game.region_stages(rid)
		stages.sort_custom(func(a, b): return Game._stage_order(a) < Game._stage_order(b))
		var route: Array[Dictionary] = []
		var source := stage_position(i, 2, 0)
		for st in stages:
			var p := stage_position(i, int(st["ring"]), int(String(st["id"]).ends_with("b")))
			route.append({"pos": p, "cleared": Game.save["cleared"].has(st["id"]), "next": st == recommended})
			if bool(st.get("boss_stage", false)):
				source = p
		var cls := String(home["type"])
		sectors.append({
			"class": cls, "color": Game.type_color(cls), "route": route, "source": source,
			"active": active == rid, "locked": active != "" and active != rid and not Game.region_complete(rid),
			"complete": Game.region_complete(rid), "installed": Game.has_core(cls),
		})
	var finale := Game.stage_by_id("beacon")
	launch_ready = not finale.is_empty() and Game.stage_unlocked(finale)
	transmitting = Game.save["cleared"].has("beacon")


func _process(delta: float) -> void:
	age += delta
	if delivery != "" and not hold_delivery:
		var before := delivery_age
		delivery_age += delta
		if before < INSTALL_AT and delivery_age >= INSTALL_AT:
			core_docked.emit(delivery)
	queue_redraw()


func _draw() -> void:
	if sectors.is_empty():
		return
	var font := ThemeDB.fallback_font
	var rim: float = RINGS.back()
	var ring_ink := Color("#52787f")
	draw_arc(CENTER, rim + 1.5, 0, TAU, 112, Color("#10333e"), 3, true)
	draw_arc(CENTER, rim, 0, TAU, 112, Color(ring_ink, 0.78), 1.0, true)
	for radius in RINGS:
		draw_arc(CENTER, radius, 0, TAU, 96, Color(ring_ink, 0.45), 1.0, true)
	for i in 64:
		var dir := Vector2.from_angle(i * TAU / 64)
		draw_line(CENTER + dir * (rim + 1), CENTER + dir * (rim + (4.0 if i % 8 == 0 else 2.4)), Color(ring_ink, 0.66), 1.0)

	var installed := 0
	var delivery_index := -1
	for i in sectors.size():
		var sector := sectors[i]
		var cls: String = sector["class"]
		var col: Color = sector["color"]
		var heading := _heading(i)
		var spread := PI / sectors.size()
		var first := heading - spread
		var last := heading + spread
		var dir := Vector2.from_angle(heading)
		var port := CENTER + dir * PORT_RADIUS
		var edge := Vector2.from_angle(first)
		draw_line(CENTER + edge * RINGS[0], CENTER + edge * rim, Color(ring_ink, 0.45), 1.0, true)
		if sector["locked"]:
			_sector(first, last, Color(0.015, 0.045, 0.061, 0.57))
		elif sector["active"] or sector["complete"]:
			_sector(first, last, Color(col, 0.10 if sector["active"] else 0.045))
			draw_arc(CENTER, rim - 1.0, first + 0.03, last - 0.03, 20, Color(col, 0.83 if sector["active"] else 0.45), 1.6, true)
		var fitted := bool(sector["installed"]) and (cls != delivery or delivery_age >= INSTALL_AT)
		installed += int(fitted)
		if cls == delivery:
			delivery_index = i
		_route(sector, port, fitted)
		var label_at := CENTER + dir * (rim + 10.0)
		label_at.y = minf(label_at.y, 325.0)
		var label_color := col.darkened(0.17) if sector["locked"] else col.lightened(0.24)
		draw_string_outline(font, label_at + Vector2(-40, 3), Game.type_name(cls).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 80, 7, 2, Color("#101b24"))
		draw_string(font, label_at + Vector2(-40, 3), Game.type_name(cls).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 80, 7, label_color)

	_ship(installed)
	_manifest(installed)
	if delivery_index >= 0:
		_transfer(delivery_index)


func _sector(first: float, last: float, col: Color) -> void:
	var points := PackedVector2Array()
	for j in 13:
		points.append(CENTER + Vector2.from_angle(lerpf(first, last, j / 12.0)) * RINGS[3])
	for j in range(12, -1, -1):
		points.append(CENTER + Vector2.from_angle(lerpf(first, last, j / 12.0)) * RINGS[0])
	draw_colored_polygon(points, col)


func _route(sector: Dictionary, port: Vector2, fitted: bool) -> void:
	var col: Color = sector["color"]
	var previous := port
	for step in sector["route"]:
		var point: Vector2 = step["pos"]
		var clear_path := bool(step["cleared"])
		var next := bool(step["next"])
		var ink := Color(col, 0.58 if fitted and clear_path else (0.38 if clear_path else (0.52 if next else 0.16)))
		draw_line(previous, point, Color("#0a141c"), 3.0, true)
		draw_line(previous, point, ink, 1.0, true)
		if next or (fitted and clear_path):
			var phase := fposmod(age * (0.42 if next else 0.54) + point.x * 0.013, 1.0)
			var spark := previous.lerp(point, phase) if next else point.lerp(previous, phase)
			draw_circle(spark, 1.15, Color(col.lightened(0.4), sin(phase * PI) * 0.8), true, -1, true)
		if next:
			draw_arc(point, 10.0 + sin(age * 3.4) * 0.9, 0, TAU, 28, Color(UI.ACCENT, 0.66), 1.0, true)
		previous = point


func _ship(installed: int) -> void:
	var gold := Color("#e2ac5b")
	var charge := installed / float(sectors.size())
	var flicker := 0.5 + 0.5 * sin(age * (2.0 + charge * 1.5))
	var surge := smoothstep(INSTALL_AT, INSTALL_AT + 0.12, delivery_age) * (1.0 - smoothstep(INSTALL_AT + 0.16, INSTALL_AT + 0.87, delivery_age)) if delivery != "" else 0.0
	draw_circle(CENTER, 42.5, Color("#101e27"), true, -1, true)
	draw_circle(CENTER, 32, Color("#0a151e"), true, -1, true)
	draw_arc(CENTER, 42, 0, TAU, 72, Color("#b28e5c"), 1.0, true)
	draw_arc(CENTER, 32, 0, TAU, 60, Color("#33525b"), 1.0, true)
	CoreArt.light(self, CENTER, 37, UI.CHARGE, 0.10 + charge * 0.46 + surge * 0.35)
	if charge > 0.0:
		var fan := age * (0.25 + 0.32 * charge)
		draw_arc(CENTER, 31, fan, fan + TAU * charge, 48, Color(UI.CHARGE, 0.24 + 0.27 * charge), 1.4, true)
	if surge > 0.0:
		draw_arc(CENTER, 39 + (delivery_age - INSTALL_AT) * 37, 0, TAU, 64, Color(Game.type_color(delivery), surge * 0.85), 1.6, true)

	var ship := Visuals.texture("expedition/survey-ship-v1.png")
	var rect := Rect2(CENTER + Vector2(-35, -24), Vector2(70, 47.17))
	draw_texture_rect(ship, rect, false)
	var cockpit := rect.position + rect.size * Vector2(0.262, 0.585)
	var engine := rect.position + rect.size * Vector2(0.813, 0.322)
	if installed > 0:
		var power := 0.48 + charge * 0.42 + surge * 0.38
		CoreArt.light(self, cockpit, 13, UI.CHARGE, power * 0.39)
		draw_polyline(PackedVector2Array([cockpit + Vector2(-7, 2), cockpit + Vector2(-3, -3), cockpit + Vector2(3, -4)]), Color(UI.CHARGE.lightened(0.35), power * (0.7 + flicker * 0.3)), 1.2, true)
		draw_line(engine + Vector2(-1, -2), engine + Vector2(2, 1), Color(gold, power * 0.85), 1.0, true)
		for i in installed:
			var light := rect.position + rect.size * Vector2(0.37 + i * 0.033, 0.596 - i * 0.035)
			var lit := 0.40 + 0.60 * pow(0.5 + 0.5 * sin(age * 4.1 - i * 0.55), 4.0)
			draw_circle(light, 0.72 + surge * 0.38, Color(gold.lightened(0.37), lit), true, -1, true)
	var dish := rect.position + rect.size * Vector2(0.534, 0.143)
	draw_circle(dish, 1.25 + 0.8 * charge, Color(gold, maxf(0.17, pow(flicker, 4.0))), true, -1, true)
	if transmitting:
		draw_arc(dish, 7 + fposmod(age * 10.0, 17.0), -PI * 0.95, -0.20, 30, Color(UI.CHARGE, 0.44), 1.0, true)
	for i in sectors.size():
		var cls: String = sectors[i]["class"]
		var heading := _heading(i)
		var dir := Vector2.from_angle(heading)
		var fitted := bool(sectors[i]["installed"]) and (delivery != cls or delivery_age >= INSTALL_AT)
		if fitted:
			draw_line(CENTER + dir * 31.0, CENTER + dir * PORT_RADIUS, Color(Game.type_color(cls), 0.68), 1.2, true)
		CoreArt.socket(self, cls, CENTER + dir * PORT_RADIUS, 6.6, fitted, surge if cls == delivery else 0.0)


func _manifest(installed: int) -> void:
	var font := ThemeDB.fallback_font
	var counts := "%d / %d" % [installed, sectors.size()]
	var status := "BEACON CORES"
	if transmitting:
		status = "TRANSMITTING"
	elif launch_ready and installed == sectors.size():
		status = "BEACON READY"
	draw_rect(Rect2(12, 332, 352, 17), Color("#0b1820"))
	draw_line(Vector2(13, 331.5), Vector2(363, 331.5), Color("#5b655d"), 1.0)
	draw_string(font, Vector2(21, 344), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UI.ACCENT)
	draw_string(font, Vector2(104, 344), counts, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, UI.TEXT)
	draw_line(Vector2(158, 336), Vector2(158, 346), Color("#4f6268"), 1.0)
	for i in sectors.size():
		var cls: String = sectors[i]["class"]
		var fitted := bool(sectors[i]["installed"]) and (delivery != cls or delivery_age >= INSTALL_AT)
		CoreArt.socket(self, cls, manifest_position(i), 7.5, fitted)


func _transfer(index: int) -> void:
	if delivery_age < 0.1 or delivery_age >= INSTALL_AT:
		return
	var flight := smoothstep(0.12, INSTALL_AT, delivery_age)
	var col := Game.type_color(delivery)
	var port := CENTER + Vector2.from_angle(_heading(index)) * PORT_RADIUS
	var start: Vector2 = sectors[index]["source"]
	var bend := (start + port) / 2.0 + (start - port).orthogonal().normalized() * 13.0
	draw_arc(start, 10 + flight * 9, 0, TAU, 32, Color(col, 0.8 * (1.0 - flight)), 1.0, true)
	var tail := PackedVector2Array()
	for i in 15:
		var u := maxf(0.0, flight - 0.025 * (14 - i))
		tail.append(start.bezier_interpolate(bend, bend, port, u))
	draw_polyline(tail, Color(col, 0.42), 3.0, true)
	draw_polyline(tail, Color(col.lightened(0.4), 0.75), 1.0, true)
	var p := tail[tail.size() - 1]
	CoreArt.light(self, p, 17, col, 0.7)
	CoreArt.crystal(self, delivery, p, lerpf(21, 12, flight))
