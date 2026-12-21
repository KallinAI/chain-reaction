extends Node
## Browser cloud saves. Signing in (Google or an emailed link) or a sync code links browsers to one
## save; web/assets/cloud-save.mjs does the uploading, and this node passes it each save and acts on
## what it finds in the cloud.

signal changed
## This browser's save and the cloud's differ; main asks the player which to keep.
signal conflict(cloud_text: String)
## Signed in without a username yet; main asks for one before the game goes on.
signal needs_username

var main
## The page's VanillaKCloudSave object (web/game-shell.html), or null off the web.
var bridge
## True until the startup check finishes, so the title screen doesn't continue a save about to be replaced.
var checking := false
## Feedback for the cloud save panel, shown beside the sign-in ("account") or sync code ("code") controls.
var message := ""
var message_for := "code"
var message_good := false
## The signed-in player's public leaderboard name, once the server has told us.
var username := ""
var _username_done: Callable
var _board_done: Callable
var _daily_done: Callable
var _callbacks := {}


func _ready() -> void:
	if OS.has_feature("web") and Game.persist:
		bridge = JavaScriptBridge.get_interface("VanillaKCloudSave")
	if not available():
		return
	bridge.onConflict(_callback("conflict", func(args): conflict.emit(String(args[0]))))
	# A sign-in page in another window stored a session: sync with that account now.
	bridge.onSignedIn(_callback("signed_in", func(_args):
		say("")
		_start()))
	Game.saved.connect(func(): bridge.push(Game.save_text(), 3000))
	if String(bridge.code) != "":
		_start()


func available() -> bool:
	return bridge != null and bool(bridge.available)


func account() -> String:
	return String(bridge.account) if available() else ""


## Who is signed in, for "Signed in as ...": the username with the email, or just the email.
func who() -> String:
	return "%s (%s)" % [username, account()] if username != "" else account()


## The sync code, formatted; "" when signed in or not linked.
func code() -> String:
	var c := String(bridge.code) if available() else ""
	return "%s-%s-%s" % [c.substr(0, 4), c.substr(4, 4), c.substr(8, 4)] if c.length() == 12 else ""


func status() -> String:
	return String(bridge.status) if available() else "off"


func say(text: String, where := "code", good := false) -> void:
	message = text
	message_for = where
	message_good = good
	changed.emit()


func sign_in_google() -> void:
	say("Finish signing in with Google in the window that opened.", "account", true)
	bridge.signInGoogle()


func request_email(email: String) -> void:
	say("Sending...", "account", true)
	bridge.requestEmail(email.strip_edges(), _callback("email", _on_email))


func _on_email(args: Array) -> void:
	match String(args[0]):
		"sent":
			say("Check your inbox for a sign-in link. Opening it signs this game in.", "account", true)
		"invalid":
			say("That email address doesn't look right.", "account")
		"busy":
			say("Wait a minute before asking for another link.", "account")
		_:
			say("Couldn't send the email. Try again in a moment.", "account")


func sign_out() -> void:
	username = ""
	bridge.signOut()
	say("")


func _fetch_profile() -> void:
	bridge.profile(_callback("profile", _on_profile))


func _on_profile(args: Array) -> void:
	match String(args[0]):
		"ok":
			username = String(args[1])
			if username == "":
				needs_username.emit()
		"signed-out":
			username = ""
	changed.emit()


## `done` gets "ok", "taken", "invalid", "blocked", "signed-out" or "offline".
func set_username(text: String, done: Callable) -> void:
	_username_done = done
	bridge.setUsername(text.strip_edges(), _callback("username", _on_username))


func _on_username(args: Array) -> void:
	if String(args[0]) == "ok":
		username = String(args[1])
	changed.emit()
	_username_done.call(String(args[0]))


## `done` gets the leaderboard ({"top": [...], "me": {...} or null}), or {} when it can't be reached.
func leaderboard(done: Callable) -> void:
	_board_done = done
	bridge.leaderboard(_callback("board", _on_board))


func _on_board(args: Array) -> void:
	var data = Game._parse_quietly(String(args[1])) if String(args[0]) == "ok" else null
	_board_done.call(data if typeof(data) == TYPE_DICTIONARY else {})


## `done` gets the day's board ({"day", "top": [...], "me": {...} or null}), or {} when it can't be reached.
func daily_board(day: String, done: Callable) -> void:
	_daily_done = done
	if not available():
		done.call({})
		return
	bridge.dailyBoard(day, _callback("daily", _on_daily))


func _on_daily(args: Array) -> void:
	var data = Game._parse_quietly(String(args[1])) if String(args[0]) == "ok" else null
	if _daily_done.is_valid():
		_daily_done.call(data if typeof(data) == TYPE_DICTIONARY else {})


## Posts a finished daily run for a signed-in player. Guests and offline players keep their local best.
func submit_daily(daily: Dictionary, results: Dictionary) -> void:
	if not available() or account() == "":
		return
	var run := {"day": String(daily["key"]), "score": int(daily["score"]), "waves": int(results["waves_cleared"]), "victory": bool(results["victory"]),
		"version": Game.VERSION, "data_hash": Game.data_hash}
	bridge.submitDaily(JSON.stringify(run), _callback("daily_submit", func(_args): pass))


func create() -> void:
	say("Creating a code...")
	bridge.create(Game.save_text(), _callback("create", func(args):
		say("" if String(args[0]) == "ok" else "Couldn't reach the cloud. Try again in a moment.")))


func link(text: String) -> void:
	say("Linking...")
	bridge.link(text, _callback("link", _on_link))


func _on_link(args: Array) -> void:
	match String(args[0]):
		"ok":
			say("")
			_adopt(String(args[1]))
		"invalid":
			say("A sync code is 12 letters and numbers, like ABCD-EFGH-JKMN.")
		"unknown":
			say("No save uses that code. Check it and try again.")
		_:
			say("Couldn't reach the cloud. Try again in a moment.")


func unlink() -> void:
	bridge.unlink()
	say("")


## The player's choice after a conflict: "cloud" or "local".
func resolve(choice: String, cloud_text: String) -> void:
	bridge.resolve(choice, Game.save_text())
	if choice == "cloud":
		_adopt(cloud_text)
	changed.emit()


func _start() -> void:
	checking = true
	changed.emit()
	bridge.start(_callback("start", _on_start))


func _on_start(args: Array) -> void:
	checking = false
	match String(args[0]):
		"cloud":
			_adopt(String(args[1]))
		"local":
			bridge.push(Game.save_text(), 0)
		"conflict":
			conflict.emit(String(args[1]))
		# Just signed in to an account that has a save.
		"fresh":
			if Game.has_save():
				conflict.emit(String(args[1]))
			else:
				resolve("cloud", String(args[1]))
		# Just signed in to a new account: this browser's save becomes its first.
		"fresh-empty":
			if Game.has_save():
				bridge.push(Game.save_text(), 0)
	if account() != "" and String(args[0]) not in ["signed-out", "offline"]:
		_fetch_profile()
	changed.emit()


func _adopt(text: String) -> void:
	if Game.adopt_save(text) and main != null:
		main.goto("title")


## JavaScript only calls back into Godot through callbacks Godot keeps referenced.
func _callback(key: String, fn: Callable) -> JavaScriptObject:
	_callbacks[key] = JavaScriptBridge.create_callback(fn)
	return _callbacks[key]
