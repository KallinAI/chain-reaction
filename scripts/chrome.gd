extends Control
## Inset metal edges, corner catches and rivets on the existing interactive controls.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	var parent := get_parent() as Control
	parent.mouse_entered.connect(queue_redraw)
	parent.mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var light := Color(0.75, 0.85, 0.87, 0.11)
	var dark := Color(0.01, 0.02, 0.04, 0.45)
	draw_line(Vector2(4, 2), Vector2(w - 4, 2), light)
	draw_line(Vector2(3, h - 2), Vector2(w - 3, h - 2), dark)
	if h > 30 and w > 90:
		for x in [3.0, w - 4]:
			for y in [3.0, h - 4]:
				draw_rect(Rect2(x, y, 1, 1), Color(0.66, 0.69, 0.66, 0.4))
	if h > 80:
		for x in [0.0, w - 7]:
			draw_line(Vector2(x, 0), Vector2(x + 6, 0), Color("#ab9067"))
