extends Control
## The creature steps forward from its habitat and settles into its own painted idle pose.

const Art = preload("res://scripts/art.gd")
const Evolution = preload("res://scripts/evolution.gd")
const Visuals = preload("res://scripts/visuals.gd")
const CoreArt = preload("res://scripts/presentation/core_art.gd")

var model := ""
var age := 0.0
var creature: Dictionary
var accent: Color
var rarity: Color
var radiance := 0.0
var fit := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	creature = Game.model(model)
	accent = Game.type_color(String(creature["class"]))
	rarity = Game.rarity_color(String(creature["rarity"]))
	radiance = Game.RARITY_ORDER.find(creature["rarity"]) / 3.0
	fit = maxf(1.0, float(Evolution.appearance(creature, 1).get("size", 1.0)))


func _process(delta: float) -> void:
	age += delta
	queue_redraw()


func _draw() -> void:
	if creature.is_empty():
		return
	var bounds := Rect2(Vector2.ZERO, size)
	var center := size * Vector2(0.5, 0.51)
	var ground := size * Vector2(0.5, 0.82)
	var entrance := smoothstep(0.0, 0.78, age)
	var reveal := smoothstep(0.15, 0.84, age)
	var land := smoothstep(0.48, 0.63, age) * (1.0 - smoothstep(0.64, 1.21, age))
	Visuals.biome(self, bounds, String(creature["class"]), Color("#555e61"))
	draw_rect(bounds, Color(0.018, 0.044, 0.059, 0.43))
	for i in 8:
		var height := size.y / 8.0
		draw_rect(Rect2(0, height * i, size.x, height), Color(0.01, 0.02, 0.03, 0.35 * absf(i - 3.5) / 3.5))
	CoreArt.light(self, center, size.y * 0.66, accent, 0.16 + 0.33 * reveal)
	var radius := minf(size.x * 0.42, size.y * 0.39)
	draw_arc(center, radius, 0, TAU, 64, Color(accent, 0.18), 1.0, true)
	draw_arc(center, radius + 4, age * 0.37, age * 0.37 + 1.5, 30, Color(rarity, reveal * 0.78), 1.0, true)
	for i in 12:
		var direction := Vector2.from_angle(i * TAU / 12.0)
		draw_line(center + direction * (radius + 2), center + direction * (radius + 5), Color(accent, 0.28), 1.0)
	draw_set_transform(ground, 0, Vector2(1, 0.24))
	draw_circle(Vector2.ZERO, radius * 0.71, Color("#0a161d"), true, -1, true)
	draw_arc(Vector2.ZERO, radius * (0.71 + land * 0.15), 0, TAU, 40, Color(rarity, 0.30 + 0.38 * land), 1.5, true)
	draw_set_transform(Vector2.ZERO)
	for i in 8 + int(radiance * 10):
		var phase := fposmod(age * (0.45 + i % 3 * 0.08) + i * 0.618, 1.0)
		var p := ground.lerp(center, phase * 1.6) + Vector2(sin(i * 8.71 + phase * 4.0) * radius * (0.52 + phase * 0.45), 0)
		draw_circle(p, 0.7 + float(i % 4 == 0) * 0.65, Color(rarity.lightened(0.4), reveal * sin(phase * PI) * (0.32 + radiance * 0.27)), true, -1, true)

	var spring := sin(entrance * PI) * size.y * 0.11
	var settle: float = land * 0.10
	var scale_for_art := minf(size.x, size.y) / (30.0 * fit) * (lerpf(0.76, 1.0, entrance) - settle)
	var at := ground + Vector2(lerpf(-size.x * 0.22, 0.0, entrance), -6.0 * scale_for_art - spring)
	Art.creature(self, at, creature, scale_for_art, Vector2(0.86, 0.12), age, 0.0, lerpf(0.12, 1.0, reveal))
	draw_rect(bounds.grow(-0.5), Color(accent, 0.48), false)
