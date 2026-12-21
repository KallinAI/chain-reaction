extends Control
## The dialogue and the objective share the same lower sightline. Simulation time
## keeps the caption, the three notes and the physical reply in step across pauses.
const UI = preload("res://scripts/ui.gd")
const PANEL_WIDTH := 352
const INK := Color("#07141bf2")
const MINT := Color("#9ff0d2")
const AMBER := Color("#ffd17c")

var speaker := UI.label("", 8, MINT)
var words := UI.wrap_label("", 270, 9, Color("#f3f7ef"))
var until := 0.0
var _hold := 0.0
var _start := 0.0
var _elapsed := 0.0
var _accent := MINT
var _rhythm: Array = []
var _waiting := ""
var _message := ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(UI.place(speaker, 3, 3, 62, 13))
	add_child(UI.place(words, 74, 3, 270, 26))
	hide()


func transmit(line: String, now: float, story := false, rhythm: Array = [], delay := 0.0) -> void:
	# A routine repair or supply hint should never cut a sentence short. The
	# corresponding action always stays visible in the objective underneath.
	if now < _hold and rhythm.is_empty():
		if story:
			_waiting = line
		return
	_waiting = ""
	var split := line.split("  /  ", true, 1)
	var who := "FIELD" if split.size() == 1 else String(split[0])
	speaker.text = "PILOT" if who == "LOG" else who
	_accent = AMBER
	speaker.add_theme_color_override("font_color", _accent)
	_message = split[-1]
	words.text = _message
	size = Vector2(PANEL_WIDTH, maxf(33.0, words.get_minimum_size().y + 8.0))
	words.size.y = size.y - 6.0
	speaker.position.y = size.y * 0.5 - 13.0
	_start = now + delay
	_rhythm = rhythm
	var spoken := _start + (0.0 if rhythm.is_empty() else float(rhythm.back()))
	until = spoken + clampf(1.6 + 0.055 * words.text.length(), 4.2, 9.0)
	_hold = spoken + 3.6 if story else now
	queue_redraw()


func sync(now: float, bottom: float, center := 320.0) -> void:
	if not _waiting.is_empty() and now >= _hold:
		transmit(_waiting, now, true)
	visible = now >= _start and now < until
	if not visible:
		return
	position = Vector2(center - PANEL_WIDTH / 2, bottom - size.y - 3)
	modulate.a = clampf((until - now) * 4.0, 0.0, 1.0)
	if _elapsed < 2.0 or now - _start < 2.0:
		_elapsed = now - _start
		if not _rhythm.is_empty():
			# With audio muted, the spacing of the taps still identifies the sender.
			var taps := _rhythm.bsearch(_elapsed, false)
			UI.set_text(words, _message if taps == _rhythm.size() else "Tap.  ".repeat(taps))
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(0, 0, 2, size.y), _accent)
	draw_line(Vector2(66, 5), Vector2(66, size.y - 5), Color(_accent, 0.33))
	var y := size.y * 0.5 + 6
	draw_line(Vector2(14, y), Vector2(54, y), Color(_accent, 0.25))
	if not _rhythm.is_empty():
		for beat: float in _rhythm:
			var age := _elapsed - beat
			var x := 18.0 + 30.0 * beat
			var length := 2.5 + 3.0 * (1.0 - smoothstep(0.0, 0.3, age))
			if age >= 0:
				draw_line(Vector2(x, y - length), Vector2(x, y + length), _accent, 2.0)
	else:
		for i in 13:
			var h := 0.7 + 3.8 * absf(sin(0.87 * i + minf(_elapsed, 1.4) * 5)) * sin(PI * i / 12.0)
			draw_line(Vector2(16 + i * 3, y - h), Vector2(16 + i * 3, y + h), _accent, 1.0)
