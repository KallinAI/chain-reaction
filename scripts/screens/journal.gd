extends Control
## Defense results, cores and new squad members.

const UI = preload("res://scripts/ui.gd")

var main
var params := {}
var back_button: Button


func _ready() -> void:
	add_child(UI.backdrop())
	add_child(UI.place(UI.rect(UI.PANEL_DARK), 0, 0, 640, 32))
	add_child(UI.place(UI.label("DEFENSE LOG", 13, UI.TEXT), 16, 6, 300, 20))
	back_button = UI.button("Back", func(): main.goto("hub"), 8)
	add_child(UI.place(back_button, 576, 6, 52, 20))
	var notes: Array = Game.save.get("log", [])
	add_child(UI.place(UI.label("Defense and recruitment / newest first", 9, UI.ACCENT), 16, 43, 450, 14))
	var count := UI.label("%d %s" % [notes.size(), "note" if notes.size() == 1 else "notes"], 8, UI.DIM)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(count, 520, 44, 104, 12))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(UI.place(scroll, 16, 66, 608, 278))
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 592
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for i in range(notes.size() - 1, -1, -1):
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.sb(UI.PANEL, UI.ACCENT.darkened(0.4) if i == notes.size() - 1 else UI.BORDER, 12))
		list.add_child(card)
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 6)
		card.add_child(content)
		content.add_child(UI.label("ENTRY %02d%s" % [i + 1, " / LATEST" if i == notes.size() - 1 else ""], 7, UI.ACCENT if i == notes.size() - 1 else UI.FAINT))
		content.add_child(UI.wrap_label(String(notes[i]), 564, 10, UI.TEXT))
	if notes.is_empty():
		list.add_child(UI.wrap_label("Win a defense to begin your log.", 564, 10, UI.DIM))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		main.goto("hub")
