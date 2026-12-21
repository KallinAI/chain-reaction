extends RefCounted
## The same painted cores appear in the recovery report, the ship's sockets and the manifest.

const Visuals = preload("res://scripts/visuals.gd")
const SHEET := "expedition/elemental-cores-v1.png"


static func crystal(canvas: CanvasItem, cls: String, center: Vector2, side: float, tint := Color.WHITE) -> void:
	var dims := Vector2.ONE * side
	Visuals.sprite(canvas, SHEET, Visuals.slot(cls), Rect2(center - dims / 2.0, dims), tint)


static func socket(canvas: CanvasItem, cls: String, center: Vector2, radius: float, filled: bool, surge := 0.0) -> void:
	var col := Game.type_color(cls)
	var outline := col.lightened(0.25) if filled else Color("#516269")
	var corners := PackedVector2Array()
	for i in 6:
		corners.append(center + Vector2.from_angle((i + 0.5) * TAU / 6.0) * radius)
	canvas.draw_colored_polygon(corners, Color("#101d21").lerp(col, 0.16 if filled else 0.0))
	corners.append(corners[0])
	canvas.draw_polyline(corners, outline, 1.0, true)
	if filled:
		canvas.draw_circle(center, radius + 2.5 * surge, Color(col, 0.12 + 0.18 * surge), true, -1.0, true)
		crystal(canvas, cls, center, radius * (1.65 + 0.4 * surge))
	else:
		canvas.draw_line(center - Vector2(1.4, 0.0), center + Vector2(1.4, 0.0), Color(outline, 0.7))


static func light(canvas: CanvasItem, center: Vector2, radius: float, col: Color, strength: float) -> void:
	# Nested, soft-edged halos with most of the light at the source.
	for i in range(6, 0, -1):
		var fraction := i / 6.0
		canvas.draw_circle(center, radius * fraction, Color(col, strength * (1.1 - fraction) / 3.4), true, -1.0, true)
