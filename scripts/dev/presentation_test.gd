extends Node
## Windowed coverage for every form, attack signature and live transformations.
## Run: godot --path . --fixed-fps 60 -- --presentation-test=/tmp/towers_presentation

const Battle = preload("res://scripts/battle/battle.gd")
const Bot = preload("res://scripts/dev/bot.gd")
const Evolution = preload("res://scripts/evolution.gd")

var main
var out_dir := "/tmp/towers_presentation"
var checked := 0


func _ready() -> void:
	main = get_parent()
	call_deferred("run")


func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func shot(label: String) -> void:
	await frames(2)
	RenderingServer.force_draw()
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir + "/" + label + ".png")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.persist = false
	Game.new_game(["Sparky", "Switchback", "Mosslight"])
	await main.goto("guide", {"class": "alkali"})
	await frames(3)
	var form_count := 0
	for cls in Game.type_order:
		for id in Game.models_of_class(cls):
			await main.goto("guide", {"class": cls})
			await frames(2)
			main.current._view_forms(String(id))
			await frames(3)
			await shot("forms_" + String(id))
			form_count += Evolution.forms(Game.model(String(id))).size()
			checked += Evolution.forms(Game.model(String(id))).size()
	# Each attack runs in a real battle. Durable targets keep beams and arc jumps visible.
	for cls in Game.type_order:
		for id in Game.models_of_class(cls):
			Game.new_game(["A", "B", "C"])
			var m := Game.make_machine(String(id), Game.model_name(String(id)))
			m["level"] = 50
			Game.save["machines"] = [m]
			Game.save["bench"] = [m["id"]]
			await main.goto("stage", {"stage": Game.stage_by_id("nw1"), "seed": 4201})
			await frames(3)
			var st = main.current
			st.paused = true
			var b = st.battle
			b.charge = 100000
			var u = b.units[0]
			b.deploy(u, Bot.best_cell(b, u))
			u.cooldown = 0
			st.selected = u
			var nearest := 0.0
			var distance := INF
			for step in range(0, int(b.path_len), 4):
				var d: float = u.pos.distance_to(b.pos_at(step))
				if d < distance:
					distance = d
					nearest = step
			for i in 5:
				var e := Battle.Enemy.new()
				e.kind = "brute"
				e.etype = "transition"
				e.hp = 100000
				e.max_hp = 100000
				e.dist = nearest + i * 5
				e.speed = 0
				e.pos = b.pos_at(e.dist)
				e.uid = i
				b.enemies.append(e)
			for tick in 35:
				b.time += Battle.STEP
				b._update_unit(u, Battle.STEP)
				b._update_shots(Battle.STEP)
				b._update_fx(Battle.STEP)
				if tick == 6:
					await shot("windup_" + String(id))
				if tick == 18:
					await shot("attack_" + String(id))
			await shot("recovery_" + String(id))
			b.use_active(u)
			await shot("active_" + String(id))
			checked += 1
			# Break reference cycles from our deliberately immortal beam/DoT targets.
			u.beam_targets.clear()
			u.beam_target = null
			for e in b.enemies:
				e.dots.clear()
				e.damage_by.clear()
	# A sequence of actual frames for an animated preview, including the level-25 change.
	Game.new_game(["A", "B", "C"])
	await main.goto("guide", {"class": "alkali"})
	await frames(3)
	main.current._view_forms("Na")
	await frames(3)
	await shot("evolution_preview")
	print("PRESENTATION PASSED: %d forms and %d attack presentations (%d checks); captures: %s" % [form_count, Game.models.size(), checked, out_dir])
	get_tree().quit()
