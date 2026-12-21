extends Control
## Title menu and the new-game intro where you name your first creatures.

const UI = preload("res://scripts/ui.gd")

var main
var params := {}
var edits: Array = []
## The random companions shown on the naming screen, passed to Game.new_game.
var starter_picks: Array = []


var on_menu := false


func _ready() -> void:
	if main != null and main.cloud != null:
		main.cloud.changed.connect(func(): if on_menu: _menu())
	if params.has("starter_picks"):
		_intro(params["starter_picks"])
	else:
		_menu()


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_child(UI.backdrop("title"))


func _menu() -> void:
	_clear()
	on_menu = true
	add_child(UI.place(UI.label("DEFENSE COMMAND   /   SECTOR 08", 7, UI.ACCENT), 24, 20, 300, 12))
	var signal_label := UI.outlined(UI.label("BEACON OFFLINE   /   00:08", 7, UI.TEXT), 2)
	signal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(signal_label, 400, 20, 216, 12))
	var badge := UI.label("A CHEMICALITY GAME", 7, UI.ACCENT)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(badge, 160, 67, 320, 12))
	var title := UI.outlined(UI.label("CHAIN REACTION", 46, UI.TEXT), 2)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(title, 0, 72, 640, 60))
	var sub := UI.outlined(UI.label("Build your squad. Combine the elements. Hold the Beacon.", 9, UI.TEXT), 2)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(sub, 0, 132, 640, 14))
	# Type color strip
	for i in Game.type_order.size():
		add_child(UI.place(UI.rect(Game.type_color(Game.type_order[i])), 240 + i * 20, 152, 16, 3))
	var y := 180
	var cloud = main.cloud if main != null else null
	if cloud != null and cloud.checking:
		var wait := UI.button("SYNCING...", func(): pass, 10)
		wait.disabled = true
		add_child(UI.place(wait, 260, y, 120, 24))
		y += 30
	# In the browser, signing in comes first; playing without an account is the quieter option.
	elif cloud != null and cloud.available() and cloud.account() == "":
		add_child(UI.place(UI.primary(UI.button("SIGN IN", func(): main.open_cloud(), 10)), 260, y, 120, 24))
		y += 30
		if Game.has_save():
			add_child(UI.place(UI.button("Continue as guest", func(): main.goto("hub"), 8), 270, y, 100, 18))
			y += 22
			add_child(UI.place(UI.button("New game", _confirm_new_game, 8), 270, y, 100, 18))
		else:
			add_child(UI.place(UI.button("Play as guest", _open_intro, 8), 270, y, 100, 18))
		y += 22
		add_child(UI.place(UI.button("Settings", func(): main.open_settings(), 8), 270, y, 100, 18))
		add_child(UI.place(UI.button("Leaderboard", func(): main.open_leaderboard(), 8), 270, y + 22, 100, 18))
		if Game.has_save() and Game.pressures_open():
			add_child(UI.place(UI.button("Daily defense", func(): main.open_daily(), 8), 270, y + 44, 100, 18))
		y = -1
	elif Game.has_save():
		add_child(UI.place(UI.primary(UI.button("CONTINUE", func(): main.goto("hub"), 10)), 260, y, 120, 24))
		y += 30
		add_child(UI.place(UI.button("New game", _confirm_new_game, 9), 260, y, 120, 20))
	else:
		add_child(UI.place(UI.primary(UI.button("NEW GAME", _open_intro, 10)), 260, y, 120, 24))
		y += 30
	if y >= 0:
		add_child(UI.place(UI.button("Settings", func(): main.open_settings(), 9), 260, y + 24, 120, 20))
		var row := y + 48
		if cloud != null and cloud.available():
			add_child(UI.place(UI.button("Leaderboard", func(): main.open_leaderboard(), 9), 260, row, 120, 20))
			row += 24
		if Game.has_save() and Game.pressures_open():
			add_child(UI.place(UI.button("Daily defense", func(): main.open_daily(), 9), 260, row, 120, 20))
	if cloud != null and cloud.account() != "" and not cloud.checking:
		var who := UI.outlined(UI.label("Signed in as " + cloud.who(), 8, UI.TEXT), 2)
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(UI.place(who, 160, 163, 320, 12))
	var foot := UI.outlined(UI.label("EIGHT REGIONS    /    FORTY-NINE DEFENSES    /    ONE BEACON", 7, UI.TEXT), 2)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(foot, 0, 340, 640, 10))


## Starting over erases the current game, and for a signed-in player the cloud save on every browser.
func _confirm_new_game() -> void:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(box, 0, 0, 640, 360))
	box.add_child(UI.place(UI.rect(Color(0.01, 0.025, 0.04, 0.85)), 0, 0, 640, 360))
	box.add_child(UI.place(UI.panel(), 156, 104, 328, 152))
	box.add_child(UI.place(UI.label("START A NEW GAME?", 14, UI.TEXT), 172, 116, 296, 20))
	UI.rule(box, 172, 142, 296, UI.BAD)
	var progress := Game.save_summary(Game.save_text())
	var text := "This erases your current game (%s)." % progress
	var account: String = main.cloud.account() if main != null and main.cloud != null else ""
	if account != "":
		text += " Your cloud save for %s is replaced too, on every browser." % account
	box.add_child(UI.place(UI.wrap_label(text, 296, 8, UI.TEXT), 172, 150, 296, 50))
	box.add_child(UI.place(UI.button("Cancel", box.queue_free, 9), 172, 222, 120, 22))
	box.add_child(UI.place(UI.primary(UI.button("Erase and start over", _open_intro, 9), UI.BAD), 318, 222, 150, 22))


func _open_intro() -> void:
	main.goto("title", {"starter_picks": Game.roll_starters()})


func _intro(picks: Array) -> void:
	_clear()
	on_menu = false
	edits.clear()
	var story := "The Beacon has gone dark. To bring the valley back online, we need a core from each of the eight regions. At every turn, the natives close in on our reactor.\n\nThree elemental creatures have joined the watch. Name your first squad and choose where to make a stand."
	add_child(UI.place(UI.panel(), 64, 26, 512, 304))
	add_child(UI.place(UI.label("REACTOR WATCH   /   FIRST SQUAD", 8, UI.ACCENT), 80, 34, 480, 12))
	add_child(UI.place(UI.wrap_label(story, 480, 9, UI.TEXT), 80, 52, 480, 80))
	# Who followed you is random each new game (Game.roll_starters).
	starter_picks = picks
	var names := Game.random_names(starter_picks.size())
	for i in starter_picks.size():
		var mid: String = starter_picks[i]
		var tid: String = Game.model(mid)["class"]
		var t: Dictionary = Game.types[tid]
		var col := Game.type_color(tid)
		var y := 142 + i * 47
		add_child(UI.place(UI.rect(UI.PANEL_DARK), 80, y - 2, 480, 43))
		add_child(UI.place(UI.portrait(mid, 34), 84, y + 2, 34, 34))
		add_child(UI.place(UI.label("%s (%s)  -  %s %s" % [Game.model_name(mid), mid, t["name"], t["role"]], 10, col.lightened(0.2)), 124, y - 1, 246, 14))
		add_child(UI.place(UI.wrap_label(String(Game.model(mid)["desc"]), 246, 7, UI.DIM), 124, y + 13, 246, 27))
		var e := LineEdit.new()
		e.text = names[i]
		e.max_length = 16
		e.select_all_on_focus = true
		e.add_theme_font_size_override("font_size", 10)
		add_child(UI.place(e, 380, y + 8, 169, 22))
		edits.append(e)
	add_child(UI.place(UI.primary(UI.button("BEGIN", _begin, 10)), 449, 290, 100, 24))
	add_child(UI.place(UI.button("Back", _menu, 9), 80, 292, 60, 20))


func _begin() -> void:
	var names := []
	for i in edits.size():
		var n: String = edits[i].text.strip_edges()
		names.append(n if n != "" else "Unit %d" % (i + 1))
	Game.new_game(names, starter_picks)
	main.goto("hub")
