extends Control
## Root of the game. Owns the theme and swaps between screens.
##
## Dev flags (pass after `--`):
##   --autotest          run every stage headlessly with a bot and print balance numbers
##   --demo              fresh in-memory game, jump into a stage with the bot playing
##   --screen=<name>     fresh in-memory game, open a screen (title, hub, bench, stage)
##   --playtest=<dir>    click through the real UI, assert results, save screenshots to <dir>
##   --replay=<RUN_ID>   re-run a logged stage exactly. Add --verify (or run headless) to just check
##                       it reproduces; add --shots=<dir> to screenshot the replay at each wave.

const UI = preload("res://scripts/ui.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Perf = preload("res://scripts/performance.gd")
const SCREEN_RESOURCES = preload("res://data/screen_resources.json")
const SCREENS := {
	"title": "res://scripts/screens/title.gd",
	"hub": "res://scripts/screens/hub.gd",
	"bench": "res://scripts/screens/bench.gd",
	"stage": "res://scripts/screens/stage_screen.gd",
	"results": "res://scripts/screens/results.gd",
	"guide": "res://scripts/screens/field_guide.gd",
	"journal": "res://scripts/screens/journal.gd",
}

signal navigation_finished(screen: String)
var navigating := false
var navigation_id := 0
var resource_cache := {}
var resource_requests := {}
var loading_layer: CanvasLayer
var loading_label: Label
var loading_progress: ProgressBar
var previous_process_mode := Node.PROCESS_MODE_INHERIT
var previous_focus: Control
var draw_finished := 0
var draw_started := 0
var update_started := 0


var current: Control = null
var settings_layer: CanvasLayer
var settings_panel: Control
var sharing_check: CheckButton
var settings_was_paused := false
var cloud
var cloud_box: Control
var cloud_code_edit: LineEdit
var cloud_email_edit: LineEdit
var cloud_summary: Label
var cloud_layer: CanvasLayer
var confirm_link := false
var conflict_layer: CanvasLayer
var name_layer: CanvasLayer
var name_required := false
var board_layer: CanvasLayer
var board_box: Control
var daily_layer: CanvasLayer
const DEFENSE_SFX := "res://scripts/battle/defense_sfx.gd"
enum {SFX_IDLE, SFX_LOADING, SFX_READY, SFX_NONE}
var sfx_state := SFX_IDLE
var sfx_script: Script
var daily_box: Control
var paste_callback: JavaScriptObject


func _ready() -> void:
	Perf.mark("boot.root")
	get_tree().process_frame.connect(func(): update_started = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func(): draw_started = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(_frame_drawn)
	theme = UI.make_theme()
	_fit_window()
	cloud = preload("res://scripts/cloud.gd").new()
	cloud.main = self
	add_child(cloud)
	cloud.changed.connect(_refresh_cloud_box)
	cloud.conflict.connect(_show_conflict)
	cloud.needs_username.connect(func(): open_username(true))
	_listen_for_paste()
	var args := OS.get_cmdline_user_args()
	if "--autotest" in args:
		Game.persist = false
		add_child(load("res://scripts/dev/autotest.gd").new())
		return
	for a in args:
		if a.begins_with("--drawn-review="):
			Game.persist = false
			var drawn_review = load("res://scripts/dev/drawn_review.gd").new()
			drawn_review.out_dir = a.get_slice("=", 1)
			add_child(drawn_review)
			return
		if a.begins_with("--creature-showcase="):
			Game.persist = false
			var showcase = load("res://scripts/dev/creature_showcase.gd").new()
			showcase.out_dir = a.get_slice("=", 1)
			add_child(showcase)
			return
		if a.begins_with("--presentation-test"):
			Game.persist = false
			var presentation = load("res://scripts/dev/presentation_test.gd").new()
			if a.contains("="):
				presentation.out_dir = a.get_slice("=", 1)
			add_child(presentation)
			return
		if a.begins_with("--replay="):
			Game.persist = false
			var rp = load("res://scripts/dev/replay.gd").new()
			rp.run_id = a.trim_prefix("--replay=")
			rp.headless = "--verify" in args or DisplayServer.get_name() == "headless"
			for b in args:
				if b.begins_with("--shots="):
					rp.shots_dir = b.trim_prefix("--shots=")
			add_child(rp)
			return
		if a.begins_with("--playtest"):
			Game.persist = false
			Game.save = {}
			goto("title")
			var pt = load("res://scripts/dev/playtest.gd").new()
			if a.contains("="):
				pt.out_dir = a.get_slice("=", 1)
			add_child(pt)
			return
		if a == "--demo" or a.begins_with("--screen="):
			Game.persist = false
			var picks := []
			for option in args:
				if option.begins_with("--squad="):
					picks = Array(option.trim_prefix("--squad=").split(",", false))
			if picks.size() > Game.bench_size() or not picks.all(func(id): return Game.models.has(id)):
				push_error("Invalid demo squad. Supply up to %d creature IDs." % Game.bench_size())
				get_tree().quit(2)
				return
			Game.new_game(Game.random_names(picks.size() if not picks.is_empty() else Game.starters.size()), picks)
			var stage: Dictionary = Game.stages[0]
			if a == "--demo":
				goto("stage", {"stage": stage, "bot": true})
			else:
				var screen := a.trim_prefix("--screen=")
				goto(screen, {"stage": stage})
			return
	goto("title")


## Open the window at the largest integer multiple of 640x360 that fits the screen.
func _fit_window() -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var s := maxi(1, int(minf(usable.size.x * 0.9 / 640.0, usable.size.y * 0.9 / 360.0)))
	var win := Vector2i(640 * s, 360 * s)
	DisplayServer.window_set_size(win)
	DisplayServer.window_set_position(usable.position + (usable.size - win) / 2)


## Await this when the caller needs the new screen. A newer request cancels the old one.
func goto(screen: String, params: Dictionary = {}) -> bool:
	if not SCREENS.has(screen):
		push_error("Unknown screen: " + screen)
		return false
	close_settings()
	close_daily()
	navigation_id += 1
	var request := navigation_id
	var began := Time.get_ticks_usec()
	if not navigating and is_instance_valid(current):
		previous_process_mode = current.process_mode
		current.process_mode = Node.PROCESS_MODE_DISABLED
	navigating = true
	_show_loading(screen)
	Perf.mark("navigation.request", {"screen": screen, "request": request})
	# Two process ticks guarantee input feedback has drawn before any resource work,
	# including the headless path used to check superseded requests.
	await get_tree().process_frame
	await get_tree().process_frame
	if request != navigation_id:
		return false
	Perf.elapsed("navigation.feedback", began, {"screen": screen, "request": request})
	var path: String = SCREENS[screen]
	var assets: Array = SCREEN_RESOURCES.data[path.get_file().get_basename()].duplicate()
	for file: String in _screen_artwork(screen, params):
		var asset := Visuals.ROOT + file
		if not assets.has(asset):
			assets.append(asset)
	var slice_start := Time.get_ticks_usec()
	for index in assets.size():
		var asset: String = assets[index]
		loading_progress.value = float(index) / maxf(1, assets.size()) * 100.0
		if resource_cache.has(asset):
			continue
		if not resource_requests.has(asset) and ResourceLoader.has_cached(asset):
			resource_cache[asset] = load(asset)
			continue
		var started := Time.get_ticks_usec()
		Perf.mark("navigation.resource", {"path": asset, "screen": screen})
		if not resource_requests.has(asset):
			if ResourceLoader.load_threaded_request(asset, "", false) != OK:
				_navigation_failed(request, asset)
				return false
			resource_requests[asset] = true
		while ResourceLoader.load_threaded_get_status(asset) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			slice_start = Time.get_ticks_usec()
		if resource_cache.has(asset):
			if request != navigation_id:
				return false
			continue
		if ResourceLoader.load_threaded_get_status(asset) != ResourceLoader.THREAD_LOAD_LOADED:
			_navigation_failed(request, asset)
			return false
		resource_cache[asset] = ResourceLoader.load_threaded_get(asset)
		resource_requests.erase(asset)
		if request != navigation_id:
			return false
		if asset.begins_with(Visuals.ROOT) and resource_cache[asset] is Texture2D:
			Visuals.textures[asset.trim_prefix(Visuals.ROOT)] = resource_cache[asset]
		Perf.elapsed("navigation.resource_ready", started, {"path": asset, "screen": screen})
		if resource_cache[asset] is Shader:
			await get_tree().process_frame
			if request != navigation_id:
				return false
			var shader_started := Time.get_ticks_usec()
			resource_cache[asset].get_shader_uniform_list()
			Perf.elapsed("navigation.shader_ready", shader_started, {"path": asset, "screen": screen})
		# Several small resources can finish inside one input frame. A load that took longer already
		# yielded while it was polled, so no screen needs a second frame per file.
		if Time.get_ticks_usec() - slice_start >= 6500:
			await get_tree().process_frame
			if request != navigation_id:
				return false
			slice_start = Time.get_ticks_usec()
	Perf.mark("navigation.script", {"screen": screen})
	var script_start := Time.get_ticks_usec()
	if not resource_cache.has(path):
		resource_cache[path] = load(path)
	Perf.elapsed("navigation.script_ready", script_start, {"screen": screen})
	if resource_cache[path] == null or not resource_cache[path].can_instantiate():
		_navigation_failed(request, path)
		return false
	await get_tree().process_frame
	if request != navigation_id:
		return false
	if screen == "stage" and params.has("launch_bench"):
		if not Game.stage_unlocked(params["stage"]):
			cancel_navigation()
			return false
		Game.save["bench"] = params["launch_bench"]
		Game.save_game()
	Perf.mark("navigation.construct", {"screen": screen})
	var build_start := Time.get_ticks_usec()
	var next: Control = resource_cache[path].new()
	next.set_anchors_preset(Control.PRESET_FULL_RECT)
	next.set("main", self)
	next.set("params", params)
	if is_instance_valid(current):
		current.hide()
		current.queue_free()
	current = next
	current.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(current)
	Perf.elapsed("navigation.constructed", build_start, {"screen": screen})
	loading_progress.value = 100
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if request != navigation_id:
		return false
	current.process_mode = Node.PROCESS_MODE_INHERIT
	previous_focus = null
	navigating = false
	loading_layer.queue_free()
	loading_layer = null
	Perf.elapsed("navigation.interactive", began, {"screen": screen, "request": request})
	navigation_finished.emit(screen)
	return true


func _screen_artwork(screen: String, params: Dictionary) -> Array[String]:
	var files: Array[String] = []
	files.append("title-creatures-v1.png")
	var portraits: Array = []
	if screen == "stage" and params.has("daily"):
		portraits.append_array(params["daily"]["bench"])
	elif screen == "stage" and params.has("replay"):
		portraits.append_array(params["replay"]["bench"])
	elif screen == "stage" and params.has("launch_bench"):
		for id in params["launch_bench"]:
			portraits.append(Game.machine_by_id(int(id)))
	elif screen in ["hub", "bench", "stage"]:
		portraits.append_array(Game.bench_machines())
	if screen == "hub":
		for companion: Dictionary in [params.get("joined", {}), Game.pending_find()]:
			if not companion.is_empty():
				portraits.append(companion)
		if Game.cores() > 0:
			files.append("expedition/elemental-cores-v1.png")
	if screen == "title":
		for id: String in params.get("starter_picks", []):
			portraits.append({"model": id, "level": 1})
	for machine: Dictionary in portraits:
		var cd := Game.model(machine["model"])
		var look := UI.Art.Evolution.appearance(cd, int(machine.get("level", 1)))
		var atlas: String = cd.get("animation", {}).get("atlas", look.get("atlas", ""))
		if atlas != "" and not files.has(atlas):
			files.append(atlas)
	if screen in ["hub", "stage"]:
		files.append("biomes-v3.png")
	if screen == "stage":
		var variant: String = Visuals.ORDER[Visuals.slot(Game.stage_type(params["stage"]))]
		files.append("expedition/trail-%s-v1.png" % variant)
	if screen == "guide":
		for tid: String in Game.type_order:
			var cd := Game.model(Game.default_model(tid))
			var atlas: String = cd.get("animation", {}).get("atlas", cd.get("look", {}).get("atlas", ""))
			if atlas != "" and not files.has(atlas):
				files.append(atlas)
	return files


func _show_loading(screen: String) -> void:
	if not is_instance_valid(loading_layer):
		loading_layer = CanvasLayer.new()
		loading_layer.layer = 19
		add_child(loading_layer)
		var box := Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_STOP
		loading_layer.add_child(UI.place(box, 0, 0, 640, 360))
		box.add_child(UI.place(UI.rect(Color(0.02, 0.04, 0.06, 0.88)), 0, 0, 640, 360))
		loading_label = UI.label("", 12, UI.TEXT)
		loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(UI.place(loading_label, 100, 150, 440, 24))
		loading_progress = ProgressBar.new()
		loading_progress.show_percentage = false
		box.add_child(UI.place(loading_progress, 220, 185, 200, 8))
		box.add_child(UI.place(UI.button("Cancel", cancel_navigation, 9), 280, 212, 80, 22))
	loading_label.text = {"stage": "Preparing tower defense…"}.get(screen, "Opening " + screen.capitalize() + "…")
	loading_progress.value = 0


func cancel_navigation() -> void:
	if not navigating:
		return
	navigation_id += 1
	navigating = false
	if is_instance_valid(current):
		current.process_mode = previous_process_mode
		current.show()
		if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
			previous_focus.grab_focus()
	previous_focus = null
	if is_instance_valid(loading_layer):
		loading_layer.queue_free()
		loading_layer = null
	Perf.mark("navigation.cancelled")
	if current == null:
		goto("title")


func _navigation_failed(request: int, path: String) -> void:
	if request != navigation_id:
		return
	push_error("Could not prepare " + path)
	loading_label.text = "Couldn't open this area. Cancel and try again."
	Perf.mark("navigation.failed", {"path": path})


func _frame_drawn() -> void:
	var now := Time.get_ticks_usec()
	if Perf.enabled and draw_finished > 0 and now - draw_finished >= 50000:
		var prior_phase := Perf.phase
		Perf.mark("frame.long", {"during": prior_phase, "duration_ms": (now - draw_finished) / 1000.0,
			"update_ms": (draw_started - maxi(draw_finished, update_started)) / 1000.0,
			"draw_ms": (now - draw_started) / 1000.0})
		Perf.phase = prior_phase
	draw_finished = now


## On the web, Cmd/Ctrl+V into a text box goes through the page (web/game-shell.html), which
## hands over the pasted text while a LineEdit has focus.
func _listen_for_paste() -> void:
	if not OS.has_feature("web"):
		return
	var page = JavaScriptBridge.get_interface("VanillaKPaste")
	if page == null:
		return
	paste_callback = JavaScriptBridge.create_callback(func(args):
		var box := get_viewport().gui_get_focus_owner()
		if box is LineEdit and box.editable:
			box.insert_text_at_caret(String(args[0]).strip_edges()))
	get_viewport().gui_focus_changed.connect(func(node: Control):
		if node is LineEdit:
			page.listen(paste_callback)
		else:
			page.stop())


func settings_open() -> bool:
	return is_instance_valid(settings_panel)


func open_settings() -> void:
	if navigating or settings_open():
		return
	if current.get("paused") != null:
		settings_was_paused = bool(current.get("paused"))
		current.set("paused", true)
	settings_layer = CanvasLayer.new()
	settings_layer.layer = 20
	add_child(settings_layer)
	settings_panel = Control.new()
	settings_panel.theme = theme
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_layer.add_child(UI.place(settings_panel, 0, 0, 640, 360))
	settings_panel.add_child(UI.place(UI.rect(Color(0.01, 0.025, 0.04, 0.82)), 0, 0, 640, 360))
	settings_panel.add_child(UI.place(UI.panel(), 136, 28, 368, 304))
	settings_panel.add_child(UI.place(UI.label("SETTINGS", 14, UI.TEXT), 152, 40, 300, 20))
	UI.rule(settings_panel, 152, 66, 336, UI.ACCENT)
	sharing_check = CheckButton.new()
	sharing_check.text = "Share gameplay logs"
	sharing_check.add_theme_font_size_override("font_size", 10)
	settings_panel.add_child(UI.place(sharing_check, 150, 74, 194, 26))
	var bridge: JavaScriptObject
	if OS.has_feature("web"):
		bridge = JavaScriptBridge.get_interface("VanillaKRunLogs")
	var available := bridge != null and bool(bridge.available)
	sharing_check.disabled = not available
	sharing_check.button_pressed = available and bool(bridge.enabled)
	if available:
		sharing_check.toggled.connect(func(enabled: bool): bridge.setEnabled(enabled))
	var desc := "Share stage, squad and action logs to help improve the game. Off clears queued uploads; received logs expire after 30 days. Enabling starts with your next stage."
	if not OS.has_feature("web"):
		desc = "Desktop gameplay logs stay on this device. Online sharing can be changed here when playing in a browser."
	elif not available:
		desc = "Online log sharing is unavailable in this session. Your game can continue as usual."
	settings_panel.add_child(UI.place(UI.wrap_label(desc, 330, 8, UI.DIM), 154, 104, 330, 40))
	var sound_check := CheckButton.new()
	sound_check.text = "Defense sound"
	sound_check.add_theme_font_size_override("font_size", 10)
	sound_check.button_pressed = Game.defense_sound()
	sound_check.toggled.connect(Game.set_defense_sound)
	settings_panel.add_child(UI.place(sound_check, 350, 74, 138, 26))
	UI.rule(settings_panel, 152, 150, 336)
	settings_panel.add_child(UI.place(UI.label("CLOUD SAVE", 10, UI.ACCENT), 154, 158, 200, 14))
	cloud_summary = UI.wrap_label("", 330, 8, UI.DIM)
	settings_panel.add_child(UI.place(cloud_summary, 154, 176, 330, 30))
	var manage := UI.button("Sign in & cloud save", open_cloud, 9)
	manage.disabled = not cloud.available()
	settings_panel.add_child(UI.place(manage, 154, 212, 160, 22))
	_refresh_cloud_box()
	settings_panel.add_child(UI.place(UI.button("Done", close_settings, 9), 406, 300, 82, 22))
	sharing_check.grab_focus()


func cloud_open() -> bool:
	return is_instance_valid(cloud_layer)


## Signing in and sync codes get their own panel over Settings.
func open_cloud() -> void:
	if cloud_open():
		return
	cloud_layer = CanvasLayer.new()
	cloud_layer.layer = 21
	add_child(cloud_layer)
	var root := Control.new()
	root.theme = theme
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	cloud_layer.add_child(UI.place(root, 0, 0, 640, 360))
	root.add_child(UI.place(UI.rect(Color(0.01, 0.025, 0.04, 0.6)), 0, 0, 640, 360))
	root.add_child(UI.place(UI.panel(), 136, 28, 368, 304))
	root.add_child(UI.place(UI.label("CLOUD SAVE", 14, UI.TEXT), 152, 40, 300, 20))
	UI.rule(root, 152, 66, 336, UI.ACCENT)
	cloud_box = Control.new()
	root.add_child(UI.place(cloud_box, 154, 74, 334, 222))
	root.add_child(UI.place(UI.button("Back", close_cloud, 9), 406, 300, 82, 22))
	confirm_link = false
	cloud.say("")
	_refresh_cloud_box()


func close_cloud() -> void:
	if cloud_open():
		cloud_layer.queue_free()
	cloud_layer = null
	cloud_box = null
	cloud_code_edit = null
	cloud_email_edit = null


func _cloud_note() -> String:
	if cloud.checking:
		return "Checking the cloud..."
	return String({"synced": "Saved to the cloud.", "pending": "Uploading your latest progress...", "offline": "Can't reach the cloud right now. Progress will upload when it can.",
		"conflict": "Choose which save to keep.", "missing": "This code no longer has a save. Unlink and create a new one.",
		"signed-out": "You were signed out. Sign in again to keep syncing."}.get(cloud.status(), ""))


## Refreshes the Settings summary and, when open, the cloud save panel.
func _refresh_cloud_box() -> void:
	if is_instance_valid(cloud_summary):
		var summary := "Cloud saves are available when playing in a browser."
		if OS.has_feature("web") and not cloud.available():
			summary = "Cloud saves are unavailable in this session. Your game is still saved in this browser."
		elif cloud.account() != "":
			summary = "Signed in as %s. %s" % [cloud.who(), _cloud_note()]
		elif cloud.code() != "":
			summary = "Linked with sync code %s. %s" % [cloud.code(), _cloud_note()]
		elif cloud.available():
			summary = "Sign in to keep your save in the cloud and play it in any browser."
		UI.set_text(cloud_summary, summary)
	if not is_instance_valid(cloud_box):
		return
	for c in cloud_box.get_children():
		cloud_box.remove_child(c)
		c.queue_free()
	if not cloud.available():
		return
	if cloud.account() != "":
		cloud_box.add_child(UI.place(UI.label("Signed in as " + cloud.who(), 10, UI.TEXT), 0, 0, 330, 14))
		cloud_box.add_child(UI.place(UI.wrap_label(_cloud_note() + " Sign in with the same email on any browser to play this save.", 330, 8, UI.DIM), 0, 18, 330, 30))
		cloud_box.add_child(UI.place(UI.button("Sign out", _sign_out, 9), 0, 54, 100, 20))
		cloud_box.add_child(UI.place(UI.button("Change username", func(): open_username(false), 9), 106, 54, 120, 20))
		return
	cloud_box.add_child(UI.place(UI.wrap_label("Sign in to keep your save in the cloud and play it in any browser.", 330, 8, UI.DIM), 0, 0, 330, 14))
	cloud_box.add_child(UI.place(UI.primary(UI.button("Sign in with Google", cloud.sign_in_google, 9)), 0, 18, 160, 22))
	cloud_email_edit = LineEdit.new()
	cloud_email_edit.placeholder_text = "you@example.com"
	cloud_email_edit.add_theme_font_size_override("font_size", 9)
	cloud_box.add_child(UI.place(cloud_email_edit, 0, 48, 210, 20))
	cloud_box.add_child(UI.place(UI.button("Email me a link", func(): cloud.request_email(cloud_email_edit.text), 9), 214, 48, 116, 20))
	UI.rule(cloud_box, 0, 104, 330)
	var code: String = cloud.code()
	cloud_box.add_child(UI.place(UI.label("OR USE A SYNC CODE, NO ACCOUNT", 7, UI.ACCENT), 0, 112, 330, 10))
	if code != "":
		var shown := LineEdit.new()
		shown.text = code
		shown.editable = false
		shown.add_theme_font_size_override("font_size", 10)
		cloud_box.add_child(UI.place(shown, 0, 128, 130, 20))
		cloud_box.add_child(UI.place(UI.button("Copy", func(): DisplayServer.clipboard_set(code), 9), 136, 128, 54, 20))
		cloud_box.add_child(UI.place(UI.button("Unlink", cloud.unlink, 9), 196, 128, 64, 20))
		cloud_box.add_child(UI.place(UI.wrap_label(_cloud_note() + " Enter this code on another browser to play the same save there.", 330, 8, UI.DIM), 0, 152, 330, 30))
	else:
		if Game.has_save():
			cloud_box.add_child(UI.place(UI.button("Create sync code", cloud.create, 9), 0, 128, 130, 20))
		cloud_code_edit = LineEdit.new()
		cloud_code_edit.placeholder_text = "Enter code: XXXX-XXXX-XXXX"
		cloud_code_edit.max_length = 14
		cloud_code_edit.add_theme_font_size_override("font_size", 9)
		cloud_box.add_child(UI.place(cloud_code_edit, 0, 154, 210, 20))
		var link_text := "Replace this save?" if confirm_link else "Link"
		cloud_box.add_child(UI.place(UI.button(link_text, _link_pressed, 9), 214, 154, 116 if confirm_link else 54, 20))
		if confirm_link and cloud.message == "":
			cloud.say("Linking loads the cloud save. This browser's current progress will be replaced.", "code")
	if cloud.message != "":
		var y := 74 if cloud.message_for == "account" else 182
		cloud_box.add_child(UI.place(UI.wrap_label(cloud.message, 330, 8, UI.GOOD if cloud.message_good else UI.WARN), 0, y, 330, 26))


func _sign_out() -> void:
	cloud.sign_out()


func _link_pressed() -> void:
	var text := cloud_code_edit.text
	if Game.has_save() and not confirm_link:
		confirm_link = true
		_refresh_cloud_box()
		cloud_code_edit.text = text
		return
	confirm_link = false
	cloud.link(text)


## Both this browser and the cloud copy gained progress; the player picks which to keep.
func _show_conflict(cloud_text: String) -> void:
	if is_instance_valid(conflict_layer):
		conflict_layer.queue_free()
	close_settings()
	conflict_layer = CanvasLayer.new()
	conflict_layer.layer = 30
	add_child(conflict_layer)
	var box := Control.new()
	box.theme = theme
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	conflict_layer.add_child(UI.place(box, 0, 0, 640, 360))
	box.add_child(UI.place(UI.rect(Color(0.01, 0.025, 0.04, 0.88)), 0, 0, 640, 360))
	box.add_child(UI.place(UI.panel(), 146, 92, 348, 176))
	box.add_child(UI.place(UI.label("TWO SAVES", 14, UI.TEXT), 162, 104, 300, 20))
	UI.rule(box, 162, 130, 316, UI.ACCENT)
	box.add_child(UI.place(UI.wrap_label("Your cloud save and this browser's save are different. Keep one; the other is replaced.", 316, 8, UI.DIM), 162, 138, 316, 34))
	box.add_child(UI.place(UI.label("Cloud: " + Game.save_summary(cloud_text), 9, UI.TEXT), 162, 178, 316, 14))
	box.add_child(UI.place(UI.label("This browser: " + Game.save_summary(Game.save_text()), 9, UI.TEXT), 162, 194, 316, 14))
	var choose := func(choice: String):
		conflict_layer.queue_free()
		cloud.resolve(choice, cloud_text)
	box.add_child(UI.place(UI.primary(UI.button("Use cloud save", choose.bind("cloud"), 9)), 162, 230, 140, 24))
	box.add_child(UI.place(UI.button("Keep this browser's", choose.bind("local"), 9), 338, 230, 140, 24))


## Signed-in players need a public username for the leaderboard. Until they have one (`required`),
## the only way past this is signing out.
func open_username(required: bool) -> void:
	if is_instance_valid(name_layer):
		name_layer.queue_free()
	name_required = required
	name_layer = CanvasLayer.new()
	name_layer.layer = 31
	add_child(name_layer)
	var box := Control.new()
	box.theme = theme
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	name_layer.add_child(UI.place(box, 0, 0, 640, 360))
	box.add_child(UI.place(UI.rect(Color(0.01, 0.025, 0.04, 0.88)), 0, 0, 640, 360))
	box.add_child(UI.place(UI.panel(), 156, 92, 328, 176))
	box.add_child(UI.place(UI.label("CHOOSE A USERNAME" if required else "CHANGE USERNAME", 14, UI.TEXT), 172, 104, 296, 20))
	UI.rule(box, 172, 130, 296, UI.ACCENT)
	box.add_child(UI.place(UI.wrap_label("Your username is shown on the leaderboard instead of your email. Use 3 to 16 letters, numbers or underscores.", 296, 8, UI.DIM), 172, 138, 296, 30))
	var edit := LineEdit.new()
	edit.text = cloud.username
	edit.placeholder_text = "Username"
	edit.max_length = 16
	edit.add_theme_font_size_override("font_size", 10)
	box.add_child(UI.place(edit, 172, 174, 296, 22))
	var note := UI.wrap_label("", 296, 8, UI.WARN)
	box.add_child(UI.place(note, 172, 200, 296, 20))
	var submit := func(_text := ""):
		UI.set_text(note, "Saving...")
		cloud.set_username(edit.text, func(result: String):
			if result == "ok" or result == "signed-out":
				close_username()
			elif is_instance_valid(note):
				UI.set_text(note, String({"taken": "Someone already has that username.", "invalid": "Use 3 to 16 letters, numbers or underscores.",
					"blocked": "That username isn't allowed. Pick another."}.get(result, "Couldn't reach the server. Try again in a moment."))))
	edit.text_submitted.connect(submit)
	box.add_child(UI.place(UI.primary(UI.button("Save", submit, 9)), 348, 232, 120, 22))
	if required:
		box.add_child(UI.place(UI.button("Sign out", func():
			close_username()
			cloud.sign_out(), 9), 172, 232, 100, 22))
	else:
		box.add_child(UI.place(UI.button("Cancel", close_username, 9), 172, 232, 100, 22))
	edit.grab_focus()


func close_username() -> void:
	if is_instance_valid(name_layer):
		name_layer.queue_free()
	name_layer = null


func board_open() -> bool:
	return is_instance_valid(board_layer)


## The top players by score (web/score.mjs works it out from each signed-in player's cloud save).
func open_leaderboard() -> void:
	if board_open() or not cloud.available():
		return
	board_layer = CanvasLayer.new()
	board_layer.layer = 22
	add_child(board_layer)
	var root := Control.new()
	root.theme = theme
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	board_layer.add_child(UI.place(root, 0, 0, 640, 360))
	root.add_child(UI.place(UI.rect(Color(0.01, 0.025, 0.04, 0.82)), 0, 0, 640, 360))
	root.add_child(UI.place(UI.panel(), 116, 16, 408, 328))
	root.add_child(UI.place(UI.label("LEADERBOARD", 14, UI.TEXT), 132, 28, 300, 20))
	UI.rule(root, 132, 54, 376, UI.ACCENT)
	board_box = Control.new()
	root.add_child(UI.place(board_box, 132, 60, 376, 244))
	board_box.add_child(UI.place(UI.label("Loading...", 9, UI.DIM), 0, 4, 376, 14))
	root.add_child(UI.place(UI.button("Back", close_leaderboard, 9), 426, 312, 82, 22))
	cloud.leaderboard(_show_board)


func close_leaderboard() -> void:
	if board_open():
		board_layer.queue_free()
	board_layer = null
	board_box = null


func _board_row(parent: Control, y: float, row: Dictionary, col: Color) -> void:
	parent.add_child(UI.place(UI.label("%d" % int(row.get("rank", 0)), 9, col), 0, y, 28, 14))
	parent.add_child(UI.place(UI.label(String(row.get("name", "")), 9, col), 32, y, 140, 14))
	var x := 172
	for key in ["creatures", "stages", "score"]:
		var cell := UI.label("%d" % int(row.get(key, 0)), 9, col)
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		parent.add_child(UI.place(cell, x, y, 60 if key != "score" else 52, 14))
		x += 60 + 4


func _show_board(data: Dictionary) -> void:
	if not is_instance_valid(board_box):
		return
	for c in board_box.get_children():
		board_box.remove_child(c)
		c.queue_free()
	if data.is_empty():
		board_box.add_child(UI.place(UI.label("Can't reach the leaderboard right now. Try again in a moment.", 9, UI.WARN), 0, 4, 376, 14))
		return
	var top: Array = data.get("top", [])
	var me = data.get("me")
	_board_row(board_box, 0, {"rank": 0, "name": "PLAYER", "stages": 0, "score": 0}, UI.ACCENT)
	# The header reuses the row layout; swap its numbers for column names.
	var header := board_box.get_children()
	UI.set_text(header[0], "#")
	UI.set_text(header[2], "CREATURES")
	UI.set_text(header[3], "STAGES")
	UI.set_text(header[4], "SCORE")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	board_box.add_child(UI.place(scroll, 0, 18, 376, 144))
	var rows := Control.new()
	rows.custom_minimum_size = Vector2(356, 16 * top.size())
	scroll.add_child(rows)
	var mine: String = String(me.get("name", "")) if me is Dictionary else ""
	for i in top.size():
		_board_row(rows, i * 16, top[i], UI.ACCENT if String(top[i].get("name", "")) == mine else UI.TEXT)
	if top.is_empty():
		rows.add_child(UI.place(UI.label("No one is on the leaderboard yet.", 9, UI.DIM), 32, 0, 330, 14))
	var y := 174
	UI.rule(board_box, 0, y, 376)
	if me is Dictionary:
		if int(me.get("rank", 0)) > top.size():
			_board_row(board_box, y + 4, me, UI.ACCENT)
			y += 16
		board_box.add_child(UI.place(UI.label("Your score: %d from stages + %d from creatures" % [int(me.get("stagePoints", 0)), int(me.get("squadPoints", 0))], 8, UI.ACCENT), 0, y + 4, 376, 12))
	elif cloud.account() == "":
		board_box.add_child(UI.place(UI.label("Sign in to put your name on the leaderboard.", 8, UI.DIM), 0, y + 4, 376, 12))
	board_box.add_child(UI.place(UI.wrap_label("Stages: deeper stages are worth more, and so are regions taken on later, when their waves are harder. Up to half again for reactor health left. Creatures: each species you own, worth more the rarer it is and the higher its level.", 376, 7, UI.FAINT), 0, y + 18, 376, 32))


## Loads the defense sound in the background so a stage never waits for it: the squad screen and
## the daily panel ask shortly after they open, and a stage picks the player up when it is ready.
func warm_defense_sound() -> void:
	if sfx_state == SFX_IDLE:
		var silent := DisplayServer.get_name() == "headless" or ResourceLoader.load_threaded_request(DEFENSE_SFX) != OK
		sfx_state = SFX_NONE if silent else SFX_LOADING


func warm_defense_sound_soon() -> void:
	get_tree().create_timer(0.3).timeout.connect(warm_defense_sound)


func defense_sound_loading() -> bool:
	return sfx_state == SFX_IDLE or sfx_state == SFX_LOADING


## A new sound player for a defense, or null while it is loading (or when there is no sound).
func defense_sound() -> Node:
	warm_defense_sound()
	if sfx_state == SFX_LOADING and ResourceLoader.load_threaded_get_status(DEFENSE_SFX) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		sfx_script = ResourceLoader.load_threaded_get(DEFENSE_SFX)
		sfx_state = SFX_READY if sfx_script != null else SFX_NONE
	return sfx_script.new() if sfx_state == SFX_READY else null


func daily_open() -> bool:
	return is_instance_valid(daily_layer)


## Today's shared defense: what it is, your best, the day's board, and the button that starts it.
func open_daily() -> void:
	if daily_open() or navigating or not Game.has_save():
		return
	warm_defense_sound_soon()
	var key := Game.daily_key()
	var spec := Game.daily_spec(key)
	var stage := Game.stage_by_id(String(spec["stage"]))
	var col := Game.stage_color(stage)
	daily_layer = CanvasLayer.new()
	daily_layer.layer = 22
	add_child(daily_layer)
	var root := Control.new()
	root.theme = theme
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	daily_layer.add_child(UI.place(root, 0, 0, 640, 360))
	root.add_child(UI.place(UI.rect(Color(0.01, 0.025, 0.04, 0.82)), 0, 0, 640, 360))
	root.add_child(UI.place(UI.panel(), 116, 16, 408, 328))
	root.add_child(UI.place(UI.label("DAILY DEFENSE", 14, UI.TEXT), 132, 28, 200, 20))
	var date := UI.label(key + " UTC", 8, UI.DIM)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(UI.place(date, 388, 34, 120, 12))
	UI.rule(root, 132, 54, 376, UI.ACCENT)
	root.add_child(UI.place(UI.label("%s  /  %s" % [stage["name"], Game.stage_place(stage)], 10, col.lightened(0.25)), 132, 60, 376, 14))
	var wcfg := Game.wave_config(stage, int(spec["tier"]))
	var brief := "%d waves, region step %d of 8. Free to retry. Your campaign stays unchanged.\nDeploy up to %d creatures before wave 1. The first two counter the local element." % [int(wcfg["count"]), int(spec["tier"]) + 1, int(Game.econ["daily"]["opening"])]
	root.add_child(UI.place(UI.wrap_label(brief, 376, 8, UI.DIM), 132, 75, 376, 27))
	var names := []
	for m in spec["bench"]:
		names.append("%s%s" % [UI.salvage_icon(String(m["type"])), m["name"]])
	root.add_child(UI.place(UI.label("SQUAD  /  LEVEL %d" % int(spec["level"]), 7, UI.ACCENT), 132, 104, 376, 10))
	var squad := UI.rich("   ".join(names), 8, UI.TEXT)
	squad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(UI.place(squad, 132, 115, 376, 24))
	var conds := []
	for id in spec["pressures"]:
		var p := Game.mutator(String(id))
		conds.append("{%s} %s: %s" % [String(p.get("icon", "wave")), p["name"], p["desc"]])
	root.add_child(UI.place(UI.label("PRESSURE", 7, UI.ACCENT), 132, 142, 376, 10))
	var pressure_text := UI.rich("   ".join(conds), 8, UI.WARN)
	pressure_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(UI.place(pressure_text, 132, 153, 376, 24))
	UI.rule(root, 132, 180, 376)
	var best := Game.daily_best(key)
	var mine := "Your best today: %d" % best if best > 0 else "You haven't played today's defense yet."
	root.add_child(UI.place(UI.label(mine, 9, UI.ACCENT if best > 0 else UI.DIM), 132, 186, 376, 14))
	daily_box = Control.new()
	root.add_child(UI.place(daily_box, 132, 204, 376, 100))
	var note := "Scored on waves held, reactor health, unspent Charge and pace."
	if cloud.available():
		daily_box.add_child(UI.place(UI.label("Loading today's board...", 8, UI.DIM), 0, 0, 376, 12))
		cloud.daily_board(key, _show_daily_board)
	else:
		daily_box.add_child(UI.place(UI.wrap_label(note + " Play in a browser and sign in to compare scores with other players.", 376, 8, UI.DIM), 0, 0, 376, 30))
	root.add_child(UI.place(UI.button("Back", close_daily, 9), 132, 312, 82, 22))
	var play := UI.primary(UI.button("PLAY TODAY'S DEFENSE" if best == 0 else "PLAY AGAIN", func():
		close_daily()
		goto("stage", {"stage": stage, "daily": spec}), 9), UI.WARN)
	play.focus_mode = Control.FOCUS_ALL
	root.add_child(UI.place(play, 348, 312, 160, 22))
	play.grab_focus()


func _show_daily_board(data: Dictionary) -> void:
	if not is_instance_valid(daily_box):
		return
	for c in daily_box.get_children():
		daily_box.remove_child(c)
		c.queue_free()
	if data.is_empty():
		daily_box.add_child(UI.place(UI.label("Can't reach today's board right now. Your best is still kept on this device.", 8, UI.WARN), 0, 0, 376, 12))
		return
	var top: Array = data.get("top", [])
	var me = data.get("me")
	var mine: String = String(me.get("name", "")) if me is Dictionary else ""
	if top.is_empty():
		daily_box.add_child(UI.place(UI.label("No scores yet today. Be the first.", 8, UI.DIM), 0, 0, 376, 12))
	# Two columns of five keep the day's top ten on one panel.
	for i in mini(top.size(), 10):
		var row: Dictionary = top[i]
		var x := 0 if i < 5 else 192
		var y := (i % 5) * 14
		var c := UI.ACCENT if String(row.get("name", "")) == mine else UI.TEXT
		daily_box.add_child(UI.place(UI.label("%d" % int(row.get("rank", 0)), 8, c), x, y, 16, 12))
		daily_box.add_child(UI.place(UI.label(String(row.get("name", "")), 8, c), x + 18, y, 110, 12))
		var score := UI.label("%d" % int(row.get("score", 0)), 8, c)
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		daily_box.add_child(UI.place(score, x + 128, y, 48, 12))
	var foot := "Sign in and pick a username to post your score."
	if me is Dictionary:
		foot = "You are #%d today with %d." % [int(me.get("rank", 0)), int(me.get("score", 0))]
	elif cloud.account() != "":
		foot = "Finish a run to post your score."
	daily_box.add_child(UI.place(UI.label(foot, 8, UI.DIM), 0, 76, 376, 12))


func close_daily() -> void:
	if daily_open():
		daily_layer.queue_free()
	daily_layer = null
	daily_box = null


## After a daily run: back to the command center with the day's board open.
func return_to_daily() -> void:
	if await goto("hub"):
		open_daily()


func close_settings() -> void:
	if not settings_open():
		return
	settings_layer.queue_free()
	settings_panel = null
	sharing_check = null
	cloud_summary = null
	close_cloud()
	if is_instance_valid(current) and current.get("paused") != null:
		current.set("paused", settings_was_paused)


func _input(event: InputEvent) -> void:
	if navigating:
		if event.is_action_pressed("ui_cancel"):
			cancel_navigation()
		# GUI input still reaches the transition's Cancel button.
		if event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(name_layer) and event.is_action_pressed("ui_cancel"):
		if not name_required:
			close_username()
		get_viewport().set_input_as_handled()
	elif board_open() and event.is_action_pressed("ui_cancel"):
		close_leaderboard()
		get_viewport().set_input_as_handled()
	elif daily_open() and event.is_action_pressed("ui_cancel"):
		close_daily()
		get_viewport().set_input_as_handled()
	elif cloud_open() and event.is_action_pressed("ui_cancel"):
		close_cloud()
		get_viewport().set_input_as_handled()
	elif settings_open() and event.is_action_pressed("ui_cancel"):
		close_settings()
		get_viewport().set_input_as_handled()
