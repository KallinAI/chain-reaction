extends RefCounted
## Shared look-and-feel: palette, theme, and small builders for code-built UI.
## Everything is laid out in the 640x360 base resolution.

const Art = preload("res://scripts/art.gd")
const Icons = preload("res://scripts/icons.gd")
const Chrome = preload("res://scripts/chrome.gd")

const BG := Color("#0b141c")
const PANEL := Color("#17232e")
const PANEL_DARK := Color("#0a131b")
const BORDER := Color("#405363")
const TEXT := Color("#e5e9db")
const DIM := Color("#91aaa9")
const FAINT := Color("#627e85")
const ACCENT := Color("#e2bf82")
const GOOD := Color("#7bd88f")
const BAD := Color("#ff6b6b")
const WARN := Color("#ffd166")
const CHARGE := Color("#5ec8ff")


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 9
	t.set_stylebox("normal", "Button", sb(Color("#233440"), Color("#4b6472")))
	t.set_stylebox("hover", "Button", sb(Color("#354956"), ACCENT))
	t.set_stylebox("pressed", "Button", sb(Color("#3d4b50"), ACCENT))
	t.set_stylebox("hover_pressed", "Button", sb(Color("#306268"), Color("#c0ffdf")))
	t.set_stylebox("disabled", "Button", sb(Color("#122029"), Color("#263c45")))
	var focus := sb(Color(0, 0, 0, 0), ACCENT)
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", FAINT)
	t.set_stylebox("panel", "Panel", sb(PANEL, BORDER))
	t.set_stylebox("normal", "LineEdit", sb(Color("#0b0e12"), Color("#3a4456")))
	t.set_stylebox("focus", "LineEdit", sb(Color("#0b0e12"), Color("#8da0c4")))
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "TooltipPanel", sb(Color("#0b0e12"), Color("#5a6880"), 4))
	t.set_font_size("font_size", "TooltipLabel", 8)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return t


static func sb(bg: Color, border: Color, margin := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	s.border_width_bottom = 2
	s.border_width_top = 1
	s.shadow_color = Color(0.01, 0.03, 0.05, 0.35)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = margin + 1
	s.content_margin_right = margin + 1
	s.content_margin_top = maxi(margin - 2, 1)
	s.content_margin_bottom = maxi(margin - 2, 1)
	return s


## Position and size a control. The size is applied again once the control is in the tree:
## before that it measures with the default 16px font and gets clamped too large.
static func place(c: Control, x: float, y: float, w: float, h: float) -> Control:
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)
	if not c.is_inside_tree():
		c.set_deferred("size", Vector2(w, h))
	return c


static func label(text: String, size := 9, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrap_label(text: String, width: float, size := 9, color := TEXT) -> Label:
	var l := label(text, size, color)
	# Clipping makes a wrapping label report zero height inside containers, so it vanishes.
	l.clip_text = false
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.size.x = width
	return l


static func outlined(l: Label, outline := 3) -> Label:
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l


static func button(text: String, cb: Callable, size := 9) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	b.add_child(Chrome.new())
	return b


static func rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func panel() -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(Chrome.new())
	return p


static func backdrop(mode := "backdrop") -> Control:
	var a := Art.new()
	a.mode = mode
	place(a, 0, 0, 640, 360)
	return a


## Portrait of a class (class id) or of one creature (creature id).
static func portrait(tid: String, side := 28.0, level := 1) -> Control:
	var a := Art.new()
	a.mode = "portrait"
	var cls := tid
	if Game.models.has(tid) and not Game.types.has(tid):
		a.creature_id = tid
		cls = String(Game.model(tid)["class"])
	a.creature_level = level
	a.machine_type = cls
	a.accent = Game.type_color(cls)
	a.size = Vector2(side, side)
	return a


static func primary(b: Button, col := ACCENT) -> Button:
	b.add_theme_stylebox_override("normal", sb(col.darkened(0.1), col.lightened(0.2)))
	b.add_theme_stylebox_override("hover", sb(col.lightened(0.15), Color.WHITE))
	b.add_theme_stylebox_override("pressed", sb(col.darkened(0.2), col))
	b.add_theme_color_override("font_color", BG)
	b.add_theme_color_override("font_hover_color", BG)
	b.add_theme_color_override("font_pressed_color", BG)
	return b


static func rule(parent: Control, x: float, y: float, w: float, col := BORDER) -> void:
	parent.add_child(place(rect(col), x, y, w, 1))


static func meter(parent: Control, x: float, y: float, w: float, value: float, col := ACCENT) -> void:
	parent.add_child(place(rect(PANEL_DARK), x, y, w, 2))
	parent.add_child(place(rect(col), x, y, maxf(0, w * clampf(value, 0, 1)), 2))


static func fmt_mult(m: float) -> String:
	return "x" + ("%.1f" % m).trim_suffix(".0")


static func set_text(c, text: String) -> void:
	if c.text != text:
		c.text = text


# --- Icons ------------------------------------------------------------------

## A pixel icon (see icons.gd) tinted `color`.
static func icon(name: String, side := 8.0, color := TEXT) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Icons.tex(name)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(side, side)
	r.size = Vector2(side, side)
	r.modulate = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Text with inline icons: "{bolt}45  {core}20/20". "{salvage:#8fdc5a}" tints that icon.
## Icons default to the text color. Update later with set_rich().
static func rich(text: String, size := 9, color := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = false
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.horizontal_alignment = align
	r.clip_contents = false
	r.add_theme_font_size_override("normal_font_size", size)
	r.set_meta("size", size)
	r.set_meta("color", color)
	set_rich(r, text)
	return r


static func set_rich(r: RichTextLabel, text: String, color = null) -> void:
	if color != null:
		r.set_meta("color", color)
	var col: Color = r.get_meta("color")
	var key := text + "|" + col.to_html()
	if r.has_meta("key") and String(r.get_meta("key")) == key:
		return
	r.set_meta("key", key)
	r.clear()
	var size: int = r.get_meta("size")
	var icon_side := maxi(7, size - 1)
	r.push_color(col)
	var i := 0
	while i < text.length():
		var open := text.find("{", i)
		var close := text.find("}", open) if open >= 0 else -1
		if open < 0 or close < 0:
			r.add_text(text.substr(i))
			break
		r.add_text(text.substr(i, open - i))
		var token := text.substr(open + 1, close - open - 1)
		var parts := token.split(":")
		if Icons.has(parts[0]):
			var icol := Color(parts[1]) if parts.size() > 1 else col
			r.add_image(Icons.tex(parts[0]), icon_side, icon_side, icol, INLINE_ALIGNMENT_CENTER)
		else:
			r.add_text("{" + token + "}")
		i = close + 1
	r.pop()


## A button whose label is rich text (so it can hold icons). Update with set_button_rich().
static func rich_button(text: String, cb: Callable, size := 9, align := HORIZONTAL_ALIGNMENT_CENTER) -> Button:
	var b := button("", cb, size)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var r := rich(text, size, TEXT, align)
	r.fit_content = false
	r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_left = 3
	r.offset_right = -3
	b.add_child(r)
	b.set_meta("rich", r)
	return b


static func set_button_rich(b: Button, text: String, color := TEXT) -> void:
	set_rich(b.get_meta("rich"), text, FAINT if b.disabled else color)


static func hex(c: Color) -> String:
	return "#" + c.to_html(false)


## "{salvage:#color}" token for a class.
static func salvage_icon(type_id: String) -> String:
	return "{salvage:%s}" % hex(Game.type_color(type_id))
