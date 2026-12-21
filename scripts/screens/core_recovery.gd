extends Control
## A fragment rises out of its cradle, then its indicator comes on in the manifest.

const CoreArt = preload("res://scripts/presentation/core_art.gd")
const UI = preload("res://scripts/ui.gd")

var core := ""
var age := 0.0
var slots: Array = []
var recovered: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	slots = Game.regions.map(func(region): return String(region["type"]))
	recovered = slots.filter(func(cls): return Game.has_core(cls))
	var title := UI.label("%s CORE" % Game.type_name(core).to_upper(), 12, Game.type_color(core).lightened(0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(title, 8, 12, size.x - 16, 18))
	var count := UI.label("%d OF %d  /  BEACON CORES" % [recovered.size(), slots.size()], 7, UI.DIM)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(count, 6, 180, size.x - 12, 12))


func _process(delta: float) -> void:
	age += delta
	queue_redraw()


func _draw() -> void:
	var col := Game.type_color(core)
	var center := Vector2(size.x / 2.0, 91)
	var lift := smoothstep(0.10, 0.80, age)
	var pulse := smoothstep(0.27, 0.43, age) * (1.0 - smoothstep(0.43, 1.2, age))
	var tip := center + Vector2(0, lerpf(34.0, -2.0, lift) + sin(age * 2.35) * lift * 3.4)
	var ring := center + Vector2(0, 67)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0b1620"))
	draw_rect(Rect2(Vector2.ZERO, size).grow(-0.5), Color(col, 0.34), false)
	CoreArt.light(self, center + Vector2(0, 11), 63, col, 0.22 + 0.17 * lift)

	# The report shows the fragment suspended above the same dock used on the map.
	for direction in [-1, 1]:
		var side := Vector2(direction * 58.0, 0)
		draw_polyline(PackedVector2Array([
			center + side + Vector2(direction * 14, -30), center + side + Vector2(0, -16),
			center + side + Vector2(0, 31), ring + side * 0.62
		]), Color(col, 0.26), 1.0, true)
		for i in 7:
			var p := center + side + Vector2(direction * 4, -12 + i * 7)
			var charge := smoothstep(i * 0.055, 0.56 + i * 0.045, age)
			draw_line(p, p + Vector2(direction * 4, 0), Color(col, 0.15 + 0.6 * charge), 1.0)
	draw_set_transform(ring, 0.0, Vector2(1.0, 0.27))
	draw_circle(Vector2.ZERO, 39, Color("#060e15"), true, -1, true)
	draw_arc(Vector2.ZERO, 39, 0, TAU, 56, Color(col, 0.45), 2.5, true)
	draw_arc(Vector2.ZERO, 32, 0, TAU, 48, Color(col, 0.5 + 0.3 * pulse), 3, true)
	draw_arc(Vector2.ZERO, 24, age * 0.65, age * 0.65 + 2.1, 24, Color(col.lightened(0.5), 0.83), 2, true)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(PackedVector2Array([
		ring + Vector2(-16, -2), ring + Vector2(16, -2), tip + Vector2(7, 16), tip + Vector2(-7, 16)
	]), Color(col, 0.10 * lift))
	for i in 22:
		var seed := fposmod(i * 0.618, 1.0)
		var u := fposmod(seed + age * (0.45 + 0.25 * seed), 1.0)
		var width := (1.0 - u * 0.65) * (13.0 + seed * 28.0)
		var p := ring.lerp(tip, u) + Vector2(sin(i * 8.0 + age * 2.0) * width, 0)
		var a := sin(u * PI) * (0.38 + 0.42 * pulse) * lift
		draw_circle(p, 0.6 + seed * 0.6, Color(col.lightened(0.55), a), true, -1, true)
	if pulse > 0.0:
		draw_arc(tip, 16 + 44 * smoothstep(0.3, 1.18, age), 0, TAU, 64, Color(col, pulse * 0.65), 1.2, true)
	CoreArt.crystal(self, core, tip, lerpf(56, 115, lift), Color.WHITE.lerp(col, 0.28 * (1.0 - lift)) * Color(1, 1, 1, 0.24 + 0.76 * lift))
	for i in slots.size():
		var cls: String = slots[i]
		var x := size.x / 2.0 + (i - (slots.size() - 1) / 2.0) * 20
		var acquired := recovered.has(cls) and (cls != core or age >= 0.7)
		CoreArt.socket(self, cls, Vector2(x, 207), 8.0, acquired, pulse if cls == core else 0.0)
