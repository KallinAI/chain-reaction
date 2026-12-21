extends RefCounted
## One stage's simulation: paths, placement grid, enemies, creatures, Charge, waves, upgrades,
## field draft and salvage. Pure logic, no rendering: map_view.gd draws it and stage_screen.gd drives it.
##
## Determinism: every random roll comes from `rng`, seeded per run, and the stage screen advances
## the sim in fixed STEP ticks. Player actions go through act(), which logs them with their tick,
## so a run log can be replayed exactly (scripts/dev/replay.gd).
##
## Text sent through `toast` may contain icon tokens like {bolt} (see UI.rich).
##
## Creatures are data (data/creatures/*.json, format in scripts/creature_schema.gd). Each unit keeps
## its creature def in `cd`; _rebuild() folds upgrades, cards and conditions into the effective
## attack (`atk`), `passives` and `active` that the attack code below reads.

signal toast(text: String, color: Color)
signal ended(victory: bool)
signal wave_started(number: int)
signal offer_changed()
signal reactor_hit(lane: int, damage: int)
## A moment worth a sound (scripts/battle/defense_sfx.gd). Nothing in the simulation depends on it.
signal cue(name: String)

const WaveGen = preload("res://scripts/battle/wave_gen.gd")
const Schema = preload("res://scripts/creature_schema.gd")
const Evolution = preload("res://scripts/evolution.gd")
const CreatureFX = preload("res://scripts/creature_fx.gd")
const DrawnAnimation = preload("res://scripts/creature_animation.gd")

const STEP := 1.0 / 60.0
const TILE := 20.0
const MAP_SIZE := Vector2(480, 340)
const GRID_SIZE := Vector2i(24, 16) # Leave the bottom strip free for map telemetry.
const FOOTPRINT := Vector2i(2, 2)
const GOOD := Color("#7bd88f")
const BAD := Color("#ff6b6b")
const WARN := Color("#ffd166")
const INFO := Color("#5ec8ff")
const DIM := Color("#8a93a5")
const ARMOR_PER_POINT := 0.1
const ARMOR_MAX := 0.7
const TARGET_MODES := ["first", "last", "strong", "weak"]
const REGEN_DELAY := 1.0
const SUPPORT_SHARE := 0.25
const MAX_FALLOUT_PER_TICK := 40
const MAX_HAZARDS := 40
const BOND_EVERY := 6


class Enemy:
	var uid := 0
	var kind := ""
	var etype := ""
	var max_hp := 1.0
	var hp := 1.0
	var shield := 0.0
	var max_shield := 0.0
	var speed := 30.0
	var armor := 0.0
	var regen := 0.0
	var split := 0
	var charge := 0
	var xp := 0.0
	var points := 0.0
	var leak := 1
	var radius := 5.0
	var dist := 0.0
	var dir := 1.0
	var pos := Vector2.ZERO
	var alive := true
	var wave := 0
	var affixes: Array = []
	var elite := false
	var boss := false
	var damage_by := {}
	var dots := {}
	var slow := 0.0
	var slow_time := 0.0
	var stun_time := 0.0
	var last_hit := -10.0
	var brittle := 0.0
	var brittle_time := 0.0
	var tracer := {}
	var field_time := 0.0
	var field_src = null
	var lane := 0
	var residue := {}
	var react_cd := 0.0
	var flash := 0.0
	var tag_cd := 0.0
	var flight_time := 0.0
	## Native trait (enemies.json "natives"): its id and numbers. "" for none.
	var trait_id := ""
	var trait_def := {}
	var bonded := false
	var flared := false
	## Boss mechanic (enemies.json "bosses") and where it is in its cycle.
	var mech := {}
	var mech_cd := 0.0
	var mech_windup := -1.0
	var mech_step := 0
	var mech_target = null
	var charge_time := 0.0

	func sweep_phase(at: float) -> float:
		return clampf((fmod(at, 2.6) - 0.9) / 1.5, 0.0, 1.0)

	# The hover gives up exactly the distance the dive recovers. Use the
	# integral for both movement and lob predictions, even across a phase change.
	func flight_progress(at: float) -> float:
		return at - 0.20 * (1.0 - cos(TAU * sweep_phase(at)))

	func flight_after(seconds: float) -> float:
		return flight_time + (0.0 if stun_time > 0.0 else (1.0 - slow) * seconds)

	func distance_at(at: float) -> float:
		return dist + speed * (flight_progress(at) - flight_progress(flight_time))

	func flight_lift(at: float) -> float:
		return 9.5 + 4.0 * sin(TAU * sweep_phase(at)) + 1.2 * sin(at * 11.0)


class Unit:
	var m: Dictionary = {}
	var uid := 0
	var cls := ""
	var model_id := ""
	## The creature's data (defaults filled), and what _rebuild() derives from it for this stage.
	var cd: Dictionary = {}
	var atk: Dictionary = {}
	var passives: Array = []
	var active: Dictionary = {}
	var extra_effects: Array = []
	var extra_passives: Array = []
	var buff: Dictionary = {}
	var level := 1
	var start_level := 1
	var live_xp := 0.0
	var cell := Vector2i(-1, -1)
	var pos := Vector2.ZERO
	var deployed := false
	var cooldown := 0.0
	var active_cd := 0.0
	var active_time := 0.0
	var tiers := [0, 0]
	var mods := {}
	var target_mode := "first"
	var beam_target: Enemy = null
	var beam_targets: Array = []
	var ramp := 1.0
	var shot_count := 0
	var beam_tick := 0.0
	var buff_dmg := 0.0
	var buff_range := 0.0
	var buff_crit := 0.0
	var buff_rate := 0.0
	var supporters: Array = []
	var damage := 0.0
	var support := 0.0
	var kills := 0
	var xp := 0.0
	var flash := 0.0
	var level_flash := 0.0
	var aim := Vector2.UP
	var windup_left := -1.0
	var attack_left := 0.0
	var active_pose := 0.0
	var evolution_flash := 0.0
	var visual_scale := 1.35
	var channel_windup := -1.0
	## What enemies have done to it: dazed creatures can't attack, jammed ones lose their active and
	## aura, and fallout chills the attack rate.
	var daze_time := 0.0
	var daze_guard := 0.0
	var jammed := false
	var chill := 0.0


class Shot:
	var origin := Vector2.ZERO
	var kind := ""
	var pos := Vector2.ZERO
	var target: Enemy = null
	var target_pos := Vector2.ZERO
	var dir := Vector2.RIGHT
	var speed := 150.0
	var src: Unit = null
	var damage := 0.0
	var shot_no := 0
	var traveled := 0.0
	var max_dist := 0.0
	var pierce := 1
	var hits: Array = []
	var alive := true


class Puddle:
	var kind := "acid" # acid, burn, fire, rad
	var pos := Vector2.ZERO
	var radius := 12.0
	var dps := 0.0
	var time := 0.0
	var max_time := 1.0
	var src: Unit = null


## Fallout left on the ground by an Irradiating native. It slows creatures, not enemies.
class Hazard:
	var pos := Vector2.ZERO
	var radius := 30.0
	var time := 0.0
	var max_time := 1.0
	var slow := 0.0


class Fx:
	var kind := ""
	var pos := Vector2.ZERO
	var points := PackedVector2Array()
	var radius := 0.0
	var color := Color.WHITE
	var time := 0.0
	var max_time := 0.3
	var text := ""
	var size := 7
	var style := ""
	var tier := 0
	var active := false


var stage: Dictionary = {}
var region_type := ""
## The region's tier: how many regions were finished before it. Picks the wave set.
var tier := 0
var mutator_ids: Array = []
## Conditions the player opted into on the squad screen (mutators.json "pressures").
var pressure_ids: Array = []
## The region's native trait, the wave it starts on, and whether this is the save's first region
## (no traits or boss mechanics there: its squad is still three creatures).
var native_trait := {}
var native_from := 1
var gentle := false
## A run that takes nothing from the save (the daily defense): no mastery bonus.
var plain := false
var rules := {}
var enemy_mod := {"hp_mult": 1.0, "speed_mult": 1.0, "count_mult": 1.0, "armor_add": 0.0, "regen": 0.0}
var reaction_counts := {}
var lanes: Array = []
var _in_reaction := false
var wave_cfg: Dictionary = {}
var waves: Array = []
var hp_mult := 1.0
var hp_growth := 0.12
var econ: Dictionary = {}
var upgrades: Dictionary = {}
var run_id := ""
var run_seed := 0
var tick := 0
var time := 0.0

var path := PackedVector2Array()
var path_cum: Array[float] = []
var path_len := 0.0
var placement_cells: Array[Vector2i] = []
var blocked_cells := {}
var occupied_cells := {}

var units: Array[Unit] = []
var enemies: Array[Enemy] = []
var shots: Array[Shot] = []
var puddles: Array[Puddle] = []
var hazards: Array[Hazard] = []
var fx: Array[Fx] = []

var charge := 0
var core_hp := 20
var core_max := 20
var wave_idx := 0
var pending: Array = []
var wave_stats := {}
var waves_cleared := 0
var deploys := 0
var over := false
var victory := false
## Economy factor: harder stages and wave sets scale every Charge amount, income and costs alike,
## so spend-vs-bank decisions feel the same at any difficulty.
var econ_f := 1.0

# Field draft: offered only between waves (when the field is clear); calling a wave closes it.
var mods := {}
var cards_bought: Array = []
var offer: Array = []
var offer_wave := 0
var offer_pending := false
## Card ids offered so far this stage; drafts avoid repeating them while fresh cards remain.
var seen_cards := {}
var rerolls := 0
var deploy_discount := 0.0
## Effects added by drafted cards, per class (or "all").
var card_effects := {}

# Salvage: kills are credited to their wave and banked when that wave is cleared.
var points := {}
var wave_points := {}

# Per-wave ledgers for the run log.
var ledger_in := {}
var ledger_out := {}
## Charge earned over the whole stage, by source.
var earned := {}
var wave_damage := {}

var logger: Callable
var rng := RandomNumberGenerator.new()
var fx_rng := RandomNumberGenerator.new()
var _enemy_uid := 0
var _attack_kills := 0
var _burst_queue: Array = []
var _jam_points := PackedVector2Array()
var _bonded: Array[Enemy] = []


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	# Supporters can point to each other. A beam target can also hold the
	# attacker in its residue. These links outlive a battle even without a UI.
	for unit in units:
		unit.supporters.clear()
		unit.beam_targets.clear()
		unit.beam_target = null


# --- Setup ------------------------------------------------------------------

## `tier_override` < 0 uses the region's saved wave set; replays pass its logged tier.
## A plain run uses the daily opening and health limit, with only the issued pressures.
## This is also recorded for replay, independent of the player's campaign masteries.
func setup(stage_def: Dictionary, bench: Array, seed_value: int = 0, tier_override: int = -1, opts: Dictionary = {}) -> void:
	run_seed = seed_value if seed_value != 0 else (randi() % 2000000000) + 1
	rng.seed = run_seed
	fx_rng.seed = run_seed * 7919 + 13
	stage = stage_def
	econ = Game.econ
	upgrades = Game.upgrades
	region_type = Game.stage_type(stage)
	tier = tier_override if tier_override >= 0 else (Game.region_tier(String(stage["region"])) if String(stage.get("region", "")) != "" else 0)
	plain = bool(opts.get("plain", false))
	# The daily panel advertises its one condition. Campaign rolls can double it or add a second penalty.
	mutator_ids = [] if plain else Game.roll_mutators(stage, run_seed, tier)
	pressure_ids = (opts.get("pressures", []) as Array).filter(func(id): return not Game.mutator(String(id)).is_empty())
	_apply_conditions(mutator_ids + pressure_ids)
	var bonus := Game.pressure_bonus(pressure_ids)
	if bonus > 0.0:
		rules["xp_mult"] = float(rules.get("xp_mult", 1.0)) * (1.0 + bonus)
		if not mods.has("all"):
			mods["all"] = {}
		_merge_mods(mods["all"], {"points_mult": bonus})
	for t in Game.type_order:
		if Game.has_mastery(t) and not plain:
			if not mods.has(t):
				mods[t] = {}
			_merge_mods(mods[t], {"damage": float(econ.get("mastery_damage", 0.1))})
	wave_cfg = Game.wave_config(stage, tier).duplicate(true)
	if stage.has("boss"):
		wave_cfg["boss"] = stage["boss"]
	wave_cfg["budget_mult"] = float(enemy_mod["count_mult"])
	wave_cfg["elite_affixes_add"] = int(rules.get("elite_affixes_add", 0))
	hp_growth = float(wave_cfg.get("hp_growth", econ.get("wave_hp_growth", 0.12)))
	var in_region := String(stage.get("region", "")) != ""
	var stage_hp := float(stage.get("hp_mult", 1.0))
	if plain:
		stage_hp = minf(stage_hp, float(econ["daily"]["max_stage_hp"]))
	hp_mult = stage_hp * float(wave_cfg.get("hp_scale", 1.0)) * float(enemy_mod["hp_mult"]) \
		* (Game.tier_hp(tier) if in_region else 1.0)
	econ_f = clampf(1.0 + float(econ.get("bounty_scaling", 0.0)) * (hp_mult - 1.0), 1.0, 3.0)
	core_max = maxi(1, roundi(int(econ["core_hp"]) * float(rules.get("core_mult", 1.0))))
	core_hp = core_max
	gentle = in_region and tier == 0
	native_trait = Game.native_traits.get(region_type, {})
	native_from = 1 << 30 if gentle else Game.native_from(Game.stage_ring(stage, tier))

	var lane_defs: Array = [stage["path"]] + stage.get("extra_paths", [])
	for lp in lane_defs:
		var pts := PackedVector2Array()
		for p in lp:
			pts.append(cell_center(p))
		var cum: Array[float] = [0.0]
		var total := 0.0
		for i in range(1, pts.size()):
			total += pts[i - 1].distance_to(pts[i])
			cum.append(total)
		lanes.append({"pts": pts, "cum": cum, "len": total})
	path = lanes[0]["pts"]
	path_cum = lanes[0]["cum"]
	path_len = lanes[0]["len"]
	var share := float(econ["region_type_share"]) if region_type != "" else 0.0
	share = float(rules.get("region_share", share)) if region_type != "" else 0.0
	waves = WaveGen.generate(wave_cfg, rng, region_type if region_type != "" else String(Game.type_order[0]), share, lanes.size())
	_build_placement_grid()

	for m in bench:
		var u := Unit.new()
		u.m = m
		u.uid = units.size()
		u.model_id = String(m.get("model", ""))
		if not Game.models.has(u.model_id):
			u.model_id = Game.default_model(String(m["type"]))
		u.cd = Game.model(u.model_id)
		u.cls = String(u.cd["class"])
		u.target_mode = String(u.cd["attack"]["targeting"])
		u.level = int(m["level"])
		u.start_level = u.level
		u.live_xp = float(m["xp"])
		units.append(u)
	for u in units:
		_rebuild(u)

	for t in Game.type_order:
		points[t] = 0.0
	# Opening Charge: enough to deploy 1 creature with ring-1 waves, 2 with ring 2, 3 with ring 3 and the
	# finale, and at least one per lane.
	var opening := clampi(maxi(Game.stage_ring(stage, tier), lanes.size()), 1, 3) if not stage.get("finale", false) else 3
	if plain:
		opening = int(econ["daily"]["opening"])
	var base_max := 0.0
	for u in units:
		base_max = maxf(base_max, float(econ["deploy_base"]) + float(econ["deploy_per_level"]) * Game.level_growth(u.level))
	var start := 0.0
	for k in mini(opening, units.size()):
		start += base_max * (1.0 + float(econ["deploy_step"]) * k)
	charge = roundi((start + float(econ.get("start_charge_bonus", 0))) * econ_f)


## Writes the run's opening log line. Call once after setup (and after `logger` is set).
func log_start(id: String) -> void:
	run_id = id
	var bench := []
	for u in units:
		bench.append({"id": int(u.m["id"]), "name": u.m["name"], "type": u.cls, "model": u.model_id, "level": u.level, "xp": float(u.m["xp"])})
	var wave_list := []
	for w in waves:
		wave_list.append(WaveGen.describe(w))
	_log("start", {
		"run": id, "stage": stage["id"], "seed": run_seed, "version": Game.VERSION, "data_hash": Game.data_hash,
		"bench": bench, "charge": charge, "core": core_hp, "waves": wave_list,
		"tier": tier, "waveset": Game.wave_key(stage, tier), "mutators": mutator_ids, "pressures": pressure_ids, "plain": plain,
	})


func _apply_conditions(ids: Array) -> void:
	for id in ids:
		var m := Game.mutator(String(id))
		var m_mods: Dictionary = m.get("mods", {})
		for scope in m_mods:
			if not mods.has(scope):
				mods[scope] = {}
			_merge_mods(mods[scope], m_mods[scope])
		var em: Dictionary = m.get("enemy", {})
		for k in em:
			if String(k).ends_with("_mult"):
				enemy_mod[k] = float(enemy_mod.get(k, 1.0)) * float(em[k])
			else:
				enemy_mod[k] = float(enemy_mod.get(k, 0.0)) + float(em[k])
		var rl: Dictionary = m.get("rules", {})
		for k in rl:
			if String(k).ends_with("_mult"):
				rules[k] = float(rules.get(k, 1.0)) * float(rl[k])
			elif String(k).ends_with("_add"):
				rules[k] = int(rules.get(k, 0)) + int(rl[k])
			else:
				rules[k] = rl[k]


func cell_center(p) -> Vector2:
	return Vector2(float(p[0]) * TILE + TILE / 2.0, float(p[1]) * TILE + TILE / 2.0)


## Paths and the beacon block terrain; all other terrain can hold a creature.
## Every creature occupies 2x2 cells, independent of its animated artwork or evolution.
func _build_placement_grid() -> void:
	for y in GRID_SIZE.y:
		for x in GRID_SIZE.x:
			var cell := Vector2i(x, y)
			var center := cell_center([x, y])
			var blocked := center.distance_to(path[path.size() - 1]) < 28.0
			for lane in lanes:
				var pts: PackedVector2Array = lane["pts"]
				for i in range(1, pts.size()):
					if Geometry2D.get_closest_point_to_segment(center, pts[i - 1], pts[i]).distance_to(center) < 15.0:
						blocked = true
			if blocked:
				blocked_cells[cell] = true
	for y in GRID_SIZE.y - FOOTPRINT.y + 1:
		for x in GRID_SIZE.x - FOOTPRINT.x + 1:
			var cell := Vector2i(x, y)
			if placement_error(cell) == "":
				placement_cells.append(cell)


func placement_position(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(FOOTPRINT) / 2.0) * TILE


func placement_cell_at(pos: Vector2) -> Vector2i:
	return Vector2i(roundi(pos.x / TILE), roundi(pos.y / TILE)) - FOOTPRINT / 2


## `moving` is a creature being relocated: its own footprint doesn't block it.
func placement_error(cell: Vector2i, moving: Unit = null) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x + FOOTPRINT.x > GRID_SIZE.x or cell.y + FOOTPRINT.y > GRID_SIZE.y:
		return "Keep the creature inside the map."
	for y in FOOTPRINT.y:
		for x in FOOTPRINT.x:
			var tile := cell + Vector2i(x, y)
			if blocked_cells.has(tile):
				return "Keep paths and the beacon clear."
			if occupied_cells.has(tile) and occupied_cells[tile] != moving:
				return "Leave room for the other creatures."
	return ""


func unit_at(pos: Vector2):
	var cell := Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))
	return occupied_cells.get(cell)


func pos_at(d: float, lane: int = 0) -> Vector2:
	var pts: PackedVector2Array = lanes[lane]["pts"] if not lanes.is_empty() else path
	var cum: Array = lanes[lane]["cum"] if not lanes.is_empty() else path_cum
	if d <= 0.0:
		return pts[0]
	if d >= cum[cum.size() - 1]:
		return pts[pts.size() - 1]
	for i in range(1, pts.size()):
		if d <= cum[i]:
			var seg: float = cum[i] - cum[i - 1]
			var t: float = (d - cum[i - 1]) / seg if seg > 0.0 else 0.0
			return pts[i - 1].lerp(pts[i], t)
	return pts[pts.size() - 1]


# Aim, hover inspection and area effects share the flier's visible center.
# Keep distance along the assigned lane for leak timing and target priority.
func _flight_position(e: Enemy, distance: float, at: float) -> Vector2:
	var left := lane_len(e.lane) - distance
	var reach := clampf(minf(distance, left), 0.0, 30.0)
	var chord := pos_at(distance - reach, e.lane).lerp(pos_at(distance + reach, e.lane), 0.5)
	var ground := pos_at(distance, e.lane).lerp(chord, 0.75)
	return ground + Vector2.UP * e.flight_lift(at) * smoothstep(0.0, 44.0, left)


func lane_len(lane: int) -> float:
	return float(lanes[lane]["len"])


# Lanes differ in length, so "first" means nearest the reactor, not furthest walked.
func to_core(e: Enemy) -> float:
	return lane_len(e.lane) - e.dist


# --- Logging ----------------------------------------------------------------

func _log(ev: String, data: Dictionary = {}) -> void:
	if logger.is_valid():
		logger.call(tick, time, wave_idx, ev, data)


## UI-only context (speed, pause, selection). Logged for reading runs; ignored by replay.
func log_ui(ev: String, data: Dictionary = {}) -> void:
	_log("ui_" + ev, data)


## Every player action goes through here so it is logged with its tick and can be replayed.
func act(action: String, args: Dictionary = {}) -> bool:
	var rec := {"action": action}
	rec.merge(args)
	if args.has("unit"):
		rec["name"] = units[int(args["unit"])].m["name"]
	if action == "retreat":
		rec["ok"] = true
		_log("action", rec)
		finish(false)
		return true
	var ok := false
	match action:
		"deploy":
			var cell = args.get("cell", [])
			if cell is Array and cell.size() == 2:
				ok = deploy(units[int(args["unit"])], Vector2i(int(cell[0]), int(cell[1])))
		"upgrade":
			var u := units[int(args["unit"])]
			var info := upgrade_info(u, int(args["path"]))
			rec["upgrade"] = info.get("next_name", "")
			ok = buy_upgrade(u, int(args["path"]))
		"active":
			ok = use_active(units[int(args["unit"])])
		"wave":
			ok = call_wave()
		"card":
			var card_id: String = offer[int(args["index"])]["id"] if int(args["index"]) < offer.size() else ""
			rec["card"] = card_id
			ok = buy_card(int(args["index"]))
		"reroll":
			ok = reroll()
		"target":
			ok = set_target_mode(units[int(args["unit"])], String(args["mode"]))
		"move":
			var cell = args.get("cell", [])
			if cell is Array and cell.size() == 2:
				ok = move(units[int(args["unit"])], Vector2i(int(cell[0]), int(cell[1])))
		_:
			push_warning("Unknown action " + action)
	rec["ok"] = ok
	rec["charge"] = charge
	_log("action", rec)
	return ok


# --- Mods (drafted cards per class/"all", conditions, plus each unit's own upgrades) ---

func _mod(u: Unit, key: String) -> float:
	return float(u.mods.get(key, 0.0)) \
		+ float((mods.get(u.cls, {}) as Dictionary).get(key, 0.0)) \
		+ float((mods.get("all", {}) as Dictionary).get(key, 0.0))


func _mod_all(key: String) -> float:
	return float((mods.get("all", {}) as Dictionary).get(key, 0.0))


## Adds mods into a bucket. They stack additively, except super_mult, which keeps the best value.
static func _merge_mods(bucket: Dictionary, add: Dictionary) -> void:
	for k in add:
		var v := float(add[k])
		if String(k) == "super_mult":
			bucket[k] = maxf(float(bucket.get(k, 0.0)), v)
		else:
			bucket[k] = float(bucket.get(k, 0.0)) + v


func _apply_card(card: Dictionary) -> void:
	var scope := String(card["scope"])
	if not mods.has(scope):
		mods[scope] = {}
	var rest := {}
	for k in card["mods"]:
		var v := float(card["mods"][k])
		match String(k):
			"core_hp_add":
				core_max += int(v)
				core_hp += int(v)
			"deploy_discount":
				deploy_discount = maxf(deploy_discount, v)
			_:
				rest[k] = v
	_merge_mods(mods[scope], rest)
	if not (card.get("add_effects", []) as Array).is_empty():
		if not card_effects.has(scope):
			card_effects[scope] = []
		(card_effects[scope] as Array).append_array(card["add_effects"])
	for u in units:
		_rebuild(u)


## Whether a card would change anything for this squad. Cards that tune an effect or delivery
## ("splash.radius", "attack.jumps") only show up when a benched creature has that effect.
func _card_applies(card: Dictionary) -> bool:
	var scope := String(card["scope"])
	var squad: Array = []
	for u in units:
		if scope == "all" or u.cls == scope:
			squad.append(u)
	if squad.is_empty():
		return false
	for k in card["mods"]:
		var key := String(k)
		if not key.contains("."):
			continue
		var any := false
		for u in squad:
			if _can_tune(u, key):
				any = true
				break
		if not any:
			return false
	return true


## Card mods that change Charge, upgrade prices or the core rather than any one creature.
const RUN_CARD_MODS := ["core_hp_add", "kill_charge_add", "interest_cap_add", "deploy_discount", "oc_discount", "elite_charge_add"]


## The squad creatures a card would strengthen: its element (or everyone) with something for the
## card to change. Empty for cards that only touch the run's economy or core.
func card_units(card: Dictionary) -> Array:
	var scope := String(card["scope"])
	var has_effects := not (card.get("add_effects", []) as Array).is_empty()
	var out := []
	for u in units:
		if scope != "all" and u.cls != scope:
			continue
		var helps := has_effects
		for k in card["mods"]:
			var key := String(k)
			if not RUN_CARD_MODS.has(key) and (not key.contains(".") or _can_tune(u, key)):
				helps = true
		if helps:
			out.append(u)
	return out


## Whether a dotted modifier has something to change on this creature, now or after one of its upgrades.
func _can_tune(u: Unit, key: String) -> bool:
	var parts := key.split(".")
	var head := parts[0]
	var param := parts[1]
	if head == "attack":
		return (u.cd["attack"] as Dictionary).has(param)
	if head == "active":
		return true
	var pool: Array = (u.cd["attack"]["effects"] as Array) + (u.cd["active"]["effects"] as Array) + (u.cd["passives"] as Array)
	for path in u.cd["upgrades"]:
		for tier in path["tiers"]:
			pool += (tier.get("add_effects", []) as Array) + (tier.get("add_passives", []) as Array)
	for e in pool:
		if String(e.get("type", "")) == head:
			return true
	return false


# --- Creature stats -----------------------------------------------------------

func type_mult_for(u: Unit, etype: String) -> float:
	var m := Game.type_mult(u.cls, etype)
	if m > 1.0:
		m = maxf(m, _mod_all("super_mult"))
	return m


# --- Creatures: effective attack -----------------------------------------------

## Rebuilds a creature's effective attack, passives and active from its data plus everything bought
## this stage (upgrade tiers, drafted cards, conditions, mastery). Call after any of those change.
func _rebuild(u: Unit) -> void:
	var a: Dictionary = u.cd["attack"].duplicate(true)
	var ps: Array = (u.cd["passives"] as Array).duplicate(true)
	var act: Dictionary = u.cd["active"].duplicate(true)
	var extra: Array = u.extra_effects + (card_effects.get(u.cls, []) as Array) + (card_effects.get("all", []) as Array)
	for e in extra:
		(a["effects"] as Array).append(Schema.effect_defaults(e))
	for p in u.extra_passives:
		ps.append(p.duplicate(true))
	var dotted := {}
	for bucket in [u.mods, mods.get(u.cls, {}), mods.get("all", {})]:
		for k in bucket:
			if String(k).contains("."):
				dotted[k] = float(dotted.get(k, 0.0)) + float(bucket[k])
	for k in dotted:
		var parts := String(k).split(".")
		var head := parts[0]
		var param := parts[1]
		var v: float = dotted[k]
		if head == "attack":
			if a.has(param):
				a[param] = _add_param(a[param], v)
		elif head == "active":
			if act.has(param):
				act[param] = _add_param(act[param], v)
		else:
			for e in (a["effects"] as Array) + (act["effects"] as Array):
				if e["type"] == head and e.has(param):
					e[param] = _add_param(e[param], v)
			for p in ps:
				if p["type"] == head and p.has(param):
					p[param] = _add_param(p[param], v)
	u.atk = a
	u.passives = ps
	u.active = act


static func _add_param(cur, v: float):
	if cur is bool:
		return cur or v > 0.0
	return float(cur) + v


func _passive(u: Unit, t: String) -> Dictionary:
	for p in u.passives:
		if p["type"] == t:
			return p
	return {}


func has_aura(u: Unit) -> bool:
	return not _passive(u, "aura").is_empty()


func _effect(u: Unit, t: String) -> Dictionary:
	for e in u.atk["effects"]:
		if e["type"] == t:
			return e
	return {}


# --- Creatures: stats ----------------------------------------------------------

func _level_mult(u: Unit) -> float:
	return Evolution.damage_multiplier(econ, u.level)


## Everything that scales a creature's damage numbers (level, upgrades, cards, aura, active).
## Effect damage (DoT, fields, fallout) is written at level 1 and scales by this too.
func dmg_mult(u: Unit) -> float:
	var m := _level_mult(u) * (1.0 + _mod(u, "damage")) * (1.0 + u.buff_dmg)
	if u.active_time > 0.0:
		m *= 1.0 + float(u.buff.get("damage", 0.0))
	return m


func stat_damage(u: Unit) -> float:
	return float(u.cd["stats"]["damage"]) * dmg_mult(u)


func stat_range(u: Unit) -> float:
	var r := float(u.cd["stats"]["range"]) * (1.0 + float(econ["level_range"]) * Game.level_growth(u.level)) \
		* (1.0 + _mod(u, "range")) * (1.0 + u.buff_range)
	if u.active_time > 0.0:
		r *= 1.0 + float(u.buff.get("range", 0.0))
	return r


func stat_rate(u: Unit) -> float:
	var r := float(u.cd["stats"]["rate"]) * (1.0 + _mod(u, "rate")) * (1.0 + u.buff_rate) * (1.0 - u.chill)
	if u.active_time > 0.0:
		r *= 1.0 + float(u.buff.get("rate", 0.0))
	return maxf(0.05, r)


func stat_interval(u: Unit) -> float:
	return 1.0 / stat_rate(u)


func stat_speed(u: Unit) -> float:
	return float(u.atk.get("speed", 180.0)) * (1.0 + _mod(u, "speed"))


func stat_targets(u: Unit) -> int:
	var n := int(u.atk["targets"]) + roundi(_mod(u, "targets"))
	if u.active_time > 0.0:
		n += int(u.buff.get("targets", 0))
	return maxi(1, n)


func stat_jumps(u: Unit) -> int:
	var n := int(u.atk.get("jumps", 0))
	if u.active_time > 0.0:
		n += int(u.buff.get("jumps", 0))
	return n


func crit_chance(u: Unit) -> float:
	return float(econ["crit_chance"]) + float(u.cd["stats"]["crit"]) + _mod(u, "crit") + u.buff_crit


func crit_mult(u: Unit) -> float:
	return float(u.cd["stats"]["crit_mult"]) + _mod(u, "crit_mult")


func armor_pierce(u: Unit) -> bool:
	return bool(u.cd["stats"]["armor_pierce"]) or _mod(u, "armor_pierce") > 0.0


## One line of stats with icon tokens, e.g. "{dmg}22 {rate}0.7/s {range}72".
func stat_lines(u: Unit) -> String:
	var pre := ""
	if has_aura(u):
		var v := _aura_values(u)
		var best := maxf(maxf(float(v["dmg"]), float(v["rate"])), maxf(float(v["range"]), float(v["crit"])))
		pre = "{aura}%d%%  " % roundi(best * 100)
	var rng_s := "{range}%d" % roundi(stat_range(u))
	if String(u.atk["delivery"]) == "beam":
		var dps := stat_damage(u)
		var top := float(u.atk["ramp_max"])
		var beams := stat_targets(u)
		return pre + "{dmg}%.0f%s/s%s  %s" % [dps, ("-%.0f" % (dps * top)) if top > 1.0 else "", " x%d" % beams if beams > 1 else "", rng_s]
	var extra := ""
	if stat_targets(u) > 1:
		extra = " x%d" % stat_targets(u)
	return pre + "{dmg}%.0f%s  {rate}%.1f/s  %s" % [stat_damage(u), extra, stat_rate(u), rng_s]


# --- Economy ----------------------------------------------------------------

func _earn(amount: int, source: String) -> void:
	if amount <= 0:
		return
	charge += amount
	ledger_in[source] = int(ledger_in.get(source, 0)) + amount
	earned[source] = int(earned.get(source, 0)) + amount


func _spend(amount: int, sink: String) -> void:
	charge -= amount
	ledger_out[sink] = int(ledger_out.get(sink, 0)) + amount


func deploy_cost(u: Unit) -> int:
	var base := float(econ["deploy_base"]) + float(econ["deploy_per_level"]) * Game.level_growth(u.level)
	return roundi(base * (1.0 + float(econ["deploy_step"]) * deploys) * (1.0 - deploy_discount) * econ_f)


func can_deploy_at(cell: Vector2i) -> bool:
	return placement_error(cell) == ""


func deploy(u: Unit, cell: Vector2i) -> bool:
	if over or u.deployed:
		return false
	var reason := placement_error(cell)
	if reason != "":
		toast.emit(reason, BAD)
		return false
	var cost := deploy_cost(u)
	if charge < cost:
		toast.emit("Need {bolt}%d to deploy %s." % [cost, u.m["name"]], BAD)
		return false
	_spend(cost, "deploy")
	deploys += 1
	deploy_discount = 0.0
	u.deployed = true
	u.cell = cell
	u.pos = placement_position(cell)
	u.cooldown = 0.3
	for y in FOOTPRINT.y:
		for x in FOOTPRINT.x:
			occupied_cells[cell + Vector2i(x, y)] = u
	_fx_ring(u.pos, 22.0, Game.type_color(u.cls), 0.4)
	cue.emit("deploy")
	return true


## Charge to relocate a deployed creature: a share of its own deploy price, however many are out.
func move_cost(u: Unit) -> int:
	var base := float(econ["deploy_base"]) + float(econ["deploy_per_level"]) * Game.level_growth(u.level)
	return roundi(base * float(econ.get("move_cost", 0.35)) * econ_f)


## Relocates a deployed creature. It keeps its upgrades and needs a moment to settle before attacking.
func move(u: Unit, cell: Vector2i) -> bool:
	if over or not u.deployed or cell == u.cell:
		return false
	var reason := placement_error(cell, u)
	if reason != "":
		toast.emit(reason, BAD)
		return false
	var cost := move_cost(u)
	if charge < cost:
		toast.emit("Need {bolt}%d to move %s." % [cost, u.m["name"]], BAD)
		return false
	_spend(cost, "move")
	for tile in occupied_cells.keys():
		if occupied_cells[tile] == u:
			occupied_cells.erase(tile)
	_fx_ring(u.pos, 16.0, DIM, 0.3)
	u.cell = cell
	u.pos = placement_position(cell)
	for y in FOOTPRINT.y:
		for x in FOOTPRINT.x:
			occupied_cells[cell + Vector2i(x, y)] = u
	u.cooldown = maxf(u.cooldown, float(econ.get("move_settle", 1.5)))
	u.windup_left = -1.0
	u.channel_windup = -1.0
	u.beam_targets.clear()
	u.beam_target = null
	_fx_ring(u.pos, 22.0, Game.type_color(u.cls), 0.4)
	cue.emit("move")
	return true


# --- Upgrade paths (each creature has its own) ---------------------------------

func upgrade_paths(u: Unit) -> Array:
	return u.cd["upgrades"]


func upgrade_tiers(u: Unit) -> int:
	return int(u.tiers[0]) + int(u.tiers[1])


## Everything the UI needs about one upgrade path of a creature.
func upgrade_info(u: Unit, p: int) -> Dictionary:
	var paths := upgrade_paths(u)
	if p < 0 or p >= paths.size():
		return {}
	var tiers: Array = paths[p]["tiers"]
	var cur := int(u.tiers[p])
	var other := int(u.tiers[1 - p])
	var cap := int(upgrades["max_main"]) if other <= int(upgrades["max_side"]) else int(upgrades["max_side"])
	var info := {"name": paths[p]["name"], "tier": cur, "max": tiers.size(), "cap": cap, "cost": -1, "can": false, "reason": ""}
	if cur >= tiers.size():
		info["reason"] = "maxed"
		return info
	info["next_name"] = tiers[cur]["name"]
	info["next_desc"] = tiers[cur]["desc"]
	if cur >= cap:
		info["reason"] = "locked"
		return info
	# A path can set its own tier costs ("costs" in the creature file); otherwise upgrades.json.
	var costs: Array = paths[p].get("costs", upgrades["costs"])
	info["cost"] = roundi(float(costs[mini(cur, costs.size() - 1)]) * (1.0 - _mod_all("oc_discount")) * econ_f)
	info["can"] = u.deployed and charge >= int(info["cost"]) and not over
	if not u.deployed:
		info["reason"] = "deploy first"
	elif charge < int(info["cost"]):
		info["reason"] = "charge"
	return info


func buy_upgrade(u: Unit, p: int) -> bool:
	var info := upgrade_info(u, p)
	if info.is_empty() or not info["can"]:
		if info.get("reason", "") == "charge":
			toast.emit("Need {bolt}%d for %s." % [int(info["cost"]), info.get("next_name", "")], BAD)
		elif info.get("reason", "") == "locked":
			toast.emit("%s can only take one path past tier %d." % [u.m["name"], int(upgrades["max_side"])], DIM)
		return false
	_spend(int(info["cost"]), "upgrade")
	var tier: Dictionary = upgrade_paths(u)[p]["tiers"][int(u.tiers[p])]
	var tm: Dictionary = tier.get("mods", {})
	for k in tm:
		u.mods[k] = float(u.mods.get(k, 0.0)) + float(tm[k])
	for e in tier.get("add_effects", []):
		u.extra_effects.append(e)
	for ps in tier.get("add_passives", []):
		u.extra_passives.append(Schema._fill(ps, Schema.PASSIVES.get(String(ps["type"]), {})))
	u.tiers[p] = int(u.tiers[p]) + 1
	_rebuild(u)
	_fx_ring(u.pos, 18.0, WARN, 0.35)
	if int(u.tiers[p]) == 4:
		_fx_text(u.pos + Vector2(0, -16), String(tier["name"]).to_upper(), WARN, 9)
	cue.emit("capstone" if int(u.tiers[p]) == 4 else "upgrade")
	return true


func set_target_mode(u: Unit, mode: String) -> bool:
	if not TARGET_MODES.has(mode):
		return false
	u.target_mode = mode
	u.beam_targets.clear()
	u.beam_target = null
	return true


# --- Actives (each creature has its own) ---------------------------------------

func active_cost(u: Unit) -> int:
	return roundi(float(u.active["cost"]) * econ_f)


func _in_range(u: Unit) -> Array:
	var r := stat_range(u)
	var out := []
	for e in enemies:
		if e.alive and u.pos.distance_to(e.pos) <= r + e.radius:
			out.append(e)
	return out


func use_active(u: Unit) -> bool:
	if not u.deployed or over:
		return false
	var a: Dictionary = u.active
	if u.daze_time > 0.0 or u.jammed:
		toast.emit("%s is %s and can't use %s." % [u.m["name"], "dazed" if u.daze_time > 0.0 else "jammed", a["name"]], BAD)
		return false
	if u.active_cd > 0.0:
		toast.emit("%s is still cooling down." % a["name"], DIM)
		return false
	if charge < active_cost(u):
		toast.emit("Need {bolt}%d for %s." % [active_cost(u), a["name"]], BAD)
		return false
	var center := u.pos
	var area := stat_range(u)
	var targets: Array = []
	var in_range := _in_range(u)
	match String(a["target"]):
		"cluster":
			area = float(a["radius"])
			var best: Enemy = null
			var best_n := 0
			for e in in_range:
				var n := _enemies_near(e.pos, area).size()
				if n > best_n:
					best_n = n
					best = e
			if best != null:
				center = best.pos
				targets = _enemies_near(center, area)
		"all_in_range":
			targets = in_range
		"strongest", "first":
			var best: Enemy = null
			var best_score := -INF
			for e in in_range:
				var score: float = (e.hp + e.shield) if a["target"] == "strongest" else -to_core(e)
				if score > best_score:
					best_score = score
					best = e
			if best != null:
				targets = [best]
				center = best.pos
	if String(a["target"]) != "self" and targets.is_empty():
		toast.emit("No targets in range.", DIM)
		return false
	var col := Game.type_color(u.cls)
	_begin_attack()
	for eff in a["effects"]:
		match String(eff["type"]):
			"damage":
				for t in targets:
					deal(u, t, stat_damage(u) * float(eff["mult"]), false, true, armor_pierce(u))
			"buff":
				u.buff = eff.duplicate()
				u.active_time = float(a["duration"])
			"shards":
				var n := int(eff["count"])
				for i in n:
					_spawn_shard(u, Vector2.from_angle(i * TAU / n), stat_damage(u) * float(eff["mult"]), int(eff["pierce"]))
			"field":
				var radius := float(eff["radius"]) if float(eff["radius"]) > 0.0 else stat_range(u)
				_add_field(String(eff["kind"]), u, center, radius, float(eff["dps"]) * dmg_mult(u), float(eff["time"]))
			"splash", "nova", "cluster":
				var radius := float(eff.get("radius", 0.0))
				if radius <= 0.0:
					radius = area
				for t in _enemies_near(center, radius):
					deal(u, t, stat_damage(u) * float(eff.get("mult", 1.0)), false, true, armor_pierce(u))
			_:
				if Schema.PER_TARGET.has(eff["type"]):
					for t in targets:
						if t.alive:
							_apply_effect(u, t, eff)
	_end_attack(center)
	if String(a["target"]) == "self":
		_fx_ring(u.pos, 26.0, col, 0.5)
	else:
		_fx_blast(center, area, col)
	_spend(active_cost(u), "active")
	u.active_cd = float(a["cooldown"])
	u.flash = 0.3
	u.active_pose = 0.9
	u.attack_left = 0.55
	_signature(u, center, minf(area, 65.0), true)
	cue.emit("active")
	return true


# --- Field draft ------------------------------------------------------------

func _bench_classes() -> Array:
	var out := []
	for u in units:
		if not out.has(u.cls):
			out.append(u.cls)
	return out


## The draft opens after every Nth cleared wave (economy.json "draft_every").
func draft_every() -> int:
	return maxi(1, int(econ.get("draft_every", 1)))


## The wave whose clearing opens the next draft, or 0 if no draft is left this stage.
func next_draft_wave() -> int:
	var n := draft_every()
	var w := (waves_cleared / n + 1) * n
	return w if w < waves.size() else 0


func _make_offer() -> void:
	var usable := Game.cards.filter(func(c): return _card_applies(c) and not cards_bought.has(c["id"]))
	# Cards you haven't seen this stage come first; repeats only once those run out.
	var fresh := usable.filter(func(c): return not seen_cards.has(c["id"]))
	var pool := fresh if fresh.size() >= int(econ["draft_size"]) else usable
	var weights: Dictionary = econ["card_weights"]
	var total := 0.0
	for r in weights:
		total += float(weights[r])
	offer = []
	var tries := 0
	while offer.size() < int(econ["draft_size"]) and tries < 60:
		tries += 1
		var roll := rng.randf() * total
		var rarity := ""
		for r in weights:
			roll -= float(weights[r])
			if roll <= 0.0:
				rarity = r
				break
		var candidates := pool.filter(func(c): return c["rarity"] == rarity and not offer.has(c))
		if candidates.is_empty():
			continue
		offer.append(candidates[rng.randi() % candidates.size()])
	for c in offer:
		seen_cards[c["id"]] = true
	offer_wave = waves_cleared
	_log("draft_offer", {"cards": offer.map(func(c): return c["id"])})
	offer_changed.emit()
	cue.emit("draft")


func card_cost(card: Dictionary) -> int:
	var step := float(econ.get("card_cost_step", 0.0)) * cards_bought.size()
	return roundi(float(econ["card_cost"][card["rarity"]]) * (1.0 + step) * econ_f)


func reroll_cost() -> int:
	return roundi((int(econ["reroll_base"]) + int(econ["reroll_step"]) * rerolls) * econ_f)


func buy_card(index: int) -> bool:
	if over or index < 0 or index >= offer.size():
		return false
	var card: Dictionary = offer[index]
	var cost := card_cost(card)
	if charge < cost:
		toast.emit("Need {bolt}%d for %s." % [cost, card["name"]], BAD)
		return false
	_spend(cost, "cards")
	_apply_card(card)
	cards_bought.append(card["id"])
	offer.remove_at(index)
	var scope := String(card["scope"])
	toast.emit("Drafted %s: %s" % [card["name"], card["desc"]], Game.type_color(scope) if scope != "all" else Game.rarity_color(String(card["rarity"])))
	offer_changed.emit()
	cue.emit("card")
	return true


func reroll() -> bool:
	if over or offer.is_empty():
		return false
	var cost := reroll_cost()
	if charge < cost:
		toast.emit("Need {bolt}%d to reroll." % cost, BAD)
		return false
	_spend(cost, "reroll")
	rerolls += 1
	_make_offer()
	return true


func _close_offer(reason: String) -> void:
	if not offer.is_empty():
		_log("draft_closed", {"reason": reason, "cards": offer.map(func(c): return c["id"])})
		offer = []
		toast.emit("Draft closed: the next wave started.", DIM)
		offer_changed.emit()
	offer_pending = false


# --- Waves ------------------------------------------------------------------

func total_waves() -> int:
	return waves.size()


func field_clear() -> bool:
	return enemies.is_empty() and pending.is_empty()


func can_call_wave() -> bool:
	if over or wave_idx >= waves.size():
		return false
	for p in pending:
		if int(p["wave"]) == wave_idx:
			return false
	return true


func early_bonus() -> int:
	if wave_idx == 0 or field_clear():
		return 0
	return roundi((int(econ["early_bonus_base"]) + int(econ["early_bonus_per_wave"]) * wave_idx) * econ_f)


func next_wave_desc() -> String:
	if wave_idx >= waves.size():
		return ""
	return WaveGen.describe(waves[wave_idx])


func next_wave_tag() -> String:
	if wave_idx >= waves.size():
		return ""
	var w: Dictionary = waves[wave_idx]
	return "BOSS" if w["boss"] else ("ELITE" if w["elite"] else "")


func call_wave() -> bool:
	if not can_call_wave():
		return false
	_close_offer("wave_called")
	var bonus := early_bonus()
	if bonus > 0:
		_earn(bonus, "early")
		toast.emit("Called early: +{bolt}%d" % bonus, INFO)
	wave_idx += 1
	var wave: Dictionary = waves[wave_idx - 1]
	var t := time + 0.2
	var total := 0
	for g in wave["groups"]:
		for i in int(g["count"]):
			pending.append({"at": t, "kind": g["kind"], "wave": wave_idx, "etype": g["types"][i],
				"affixes": g["affixes"], "elite": g["elite"], "boss": g["boss"], "lane": int(g.get("lane", 0))})
			t += float(g["interval"])
			total += 1
		t += float(g.get("gap", wave_cfg["group_gap"]))
	wave_stats[wave_idx] = {"total": total, "resolved": 0, "leaked": 0, "killed": 0, "done": false}
	if wave["boss"]:
		var boss_kind := String(wave_cfg.get("boss", "titan"))
		toast.emit("{skull} BOSS WAVE: the %s is coming." % String(Game.enemies[boss_kind]["name"]), BAD)
	elif wave["elite"]:
		toast.emit("{crown} Elite wave: kill elites for {bolt} and a free draft pick.", WARN)
	_log("wave_start", {"number": wave_idx, "desc": WaveGen.describe(wave), "early_bonus": bonus})
	wave_started.emit(wave_idx)
	cue.emit("wave_boss" if wave["boss"] else ("wave_elite" if wave["elite"] else "wave"))
	return true


func _spawn(p: Dictionary) -> void:
	var kind := String(p["kind"])
	var d: Dictionary = Game.enemies[kind]
	var e := Enemy.new()
	_enemy_uid += 1
	e.uid = _enemy_uid
	e.kind = kind
	e.wave = int(p["wave"])
	e.etype = String(p["etype"])
	e.elite = bool(p["elite"])
	e.boss = bool(p["boss"])
	e.affixes = (p["affixes"] as Array).duplicate()
	var growth := hp_growth * (0.5 if e.boss else 1.0)
	var hp := float(d["hp"]) * (1.0 + growth * (e.wave - 1)) * hp_mult
	e.lane = mini(int(p.get("lane", 0)), lanes.size() - 1)
	e.speed = float(d["speed"]) * rng.randf_range(0.95, 1.05) * float(enemy_mod["speed_mult"])
	e.armor = float(d["armor"]) + float(enemy_mod["armor_add"])
	e.regen = float(enemy_mod["regen"])
	e.charge = roundi(float(d["charge"]) * econ_f)
	e.xp = float(d["xp"])
	e.points = float(d["points"])
	e.leak = int(d["leak"])
	e.radius = float(d["radius"])
	if e.elite:
		hp *= float(econ["elite_hp_mult"])
		e.radius += 2.0
		e.xp *= float(econ["elite_xp_mult"])
		e.points *= float(econ["elite_points_mult"])
	var shield_frac := 0.0
	for a in e.affixes:
		var ad: Dictionary = Game.affixes[a]
		e.speed *= float(ad.get("speed_mult", 1.0))
		hp *= float(ad.get("hp_mult", 1.0))
		e.armor += float(ad.get("armor_add", 0.0))
		e.regen += float(ad.get("regen", 0.0))
		e.split += int(ad.get("split", 0))
		shield_frac += float(ad.get("shield", 0.0))
	e.max_hp = hp
	e.hp = hp
	e.max_shield = hp * shield_frac
	e.shield = e.max_shield
	e.pos = _flight_position(e, 0.0, 0.0) if kind == "shardwing" else pos_at(0.0, e.lane)
	if e.boss:
		if not gentle:
			e.mech = Game.boss_mechs.get(kind, {})
			e.mech_cd = float(e.mech.get("every", 0.0)) * 0.5
	elif e.wave >= native_from and (region_type == "" or e.etype == region_type):
		e.trait_def = Game.native_traits.get(e.etype, {})
		e.trait_id = String(e.trait_def.get("id", ""))
	enemies.append(e)
	if e.boss:
		if not e.mech.is_empty():
			toast.emit("{skull} %s: %s" % [String(e.mech["name"]), String(e.mech["desc"])], BAD)
		cue.emit("boss_enter")


func _spawn_split(parent: Enemy) -> void:
	var s: Dictionary = wave_stats.get(parent.wave, {})
	for i in parent.split:
		var e := Enemy.new()
		_enemy_uid += 1
		e.uid = _enemy_uid
		e.kind = "crawler"
		e.wave = parent.wave
		e.etype = parent.etype
		e.max_hp = maxf(8.0, parent.max_hp * 0.25)
		e.hp = e.max_hp
		e.speed = float(Game.enemies["crawler"]["speed"]) * rng.randf_range(1.0, 1.15)
		e.charge = 1
		e.xp = 1.0
		e.points = 0.5
		e.leak = 1
		e.radius = 4.0
		e.lane = parent.lane
		e.trait_id = parent.trait_id
		e.trait_def = parent.trait_def
		e.dist = maxf(0.0, parent.dist - 4.0 * i)
		e.pos = pos_at(e.dist, e.lane)
		enemies.append(e)
		if not s.is_empty():
			s["total"] = int(s["total"]) + 1


# --- Simulation -------------------------------------------------------------

func update(dt: float) -> void:
	if over:
		return
	tick += 1
	time += dt
	var i := 0
	while i < pending.size():
		if float(pending[i]["at"]) <= time:
			_spawn(pending[i])
			pending.remove_at(i)
		else:
			i += 1
	_update_puddles(dt)
	_update_enemies(dt)
	_update_threats(dt)
	_update_auras()
	for u in units:
		if u.deployed:
			_update_unit(u, dt)
		u.level_flash = maxf(0.0, u.level_flash - dt)
	_update_shots(dt)
	_process_queues()
	_update_fx(dt)
	_prune()
	_check_waves()
	if offer_pending and field_clear() and not over:
		offer_pending = false
		_make_offer()
	_check_end()


func _prune() -> void:
	var live_enemies: Array[Enemy] = []
	for e in enemies:
		if e.alive:
			live_enemies.append(e)
	enemies = live_enemies
	var live_shots: Array[Shot] = []
	for s in shots:
		if s.alive:
			live_shots.append(s)
	shots = live_shots


func _update_enemies(dt: float) -> void:
	_jam_points.clear()
	_bonded.clear()
	for e in enemies:
		if not e.alive:
			continue
		if not e.dots.is_empty():
			for key in e.dots.keys():
				var dot: Dictionary = e.dots[key]
				var step := minf(dt, float(dot["time"]))
				dot["time"] = float(dot["time"]) - dt
				deal(dot["src"], e, float(dot["dps"]) * int(dot["stacks"]) * step, true)
				if float(dot["time"]) <= 0.0:
					e.dots.erase(key)
				if not e.alive:
					break
			if not e.alive:
				continue
		# Regeneration pauses for a moment after each hit, so steady damage beats it.
		if e.regen > 0.0 and time - e.last_hit >= REGEN_DELAY:
			e.hp = minf(e.max_hp, e.hp + e.regen * e.max_hp * dt)
		e.flash = maxf(0.0, e.flash - dt)
		e.tag_cd = maxf(0.0, e.tag_cd - dt)
		e.slow_time = maxf(0.0, e.slow_time - dt)
		if e.slow_time <= 0.0:
			e.slow = 0.0
		e.stun_time = maxf(0.0, e.stun_time - dt)
		e.brittle_time = maxf(0.0, e.brittle_time - dt)
		if not e.tracer.is_empty():
			e.tracer["left"] = float(e.tracer["left"]) - dt
			if float(e.tracer["left"]) <= 0.0:
				e.tracer.clear()
		e.field_time = maxf(0.0, e.field_time - dt)
		e.react_cd = maxf(0.0, e.react_cd - dt)
		if not e.residue.is_empty():
			for k in e.residue.keys():
				e.residue[k]["time"] = float(e.residue[k]["time"]) - dt
				if float(e.residue[k]["time"]) <= 0.0:
					e.residue.erase(k)
		if e.trait_id != "":
			match e.trait_id:
				"flaring":
					if not e.flared and e.hp < e.max_hp * float(e.trait_def["threshold"]):
						e.flared = true
						e.speed *= 1.0 + float(e.trait_def["speed"])
						_fx_ring(e.pos, e.radius + 6.0, Color("#fff3c4"), 0.35)
				"jamming":
					_jam_points.append(e.pos)
				"bonded":
					_bonded.append(e)
		if not e.mech.is_empty():
			_update_boss(e, dt)
			if not e.alive:
				continue
		if e.kind == "shardwing":
			var next := e.flight_after(dt)
			e.dist = e.distance_at(next)
			e.flight_time = next
			e.pos = _flight_position(e, e.dist, next)
		else:
			var spd := 0.0 if e.stun_time > 0.0 else e.speed * (1.0 - e.slow)
			if e.boss:
				spd = maxf(spd, e.speed * 0.4)
				if e.charge_time > 0.0:
					e.charge_time -= dt
					spd = e.speed * float(e.mech["speed"])
				elif e.mech_windup >= 0.0 and String(e.mech["id"]) == "stomp":
					spd = 0.0
			e.dist += spd * dt
			e.pos = pos_at(e.dist, e.lane)
		if e.dist >= lane_len(e.lane):
			_leak(e)
	if tick % BOND_EVERY == 0:
		_update_bonds()


## Bonded natives shelter each other. The pairing is rechecked a few times a second.
func _update_bonds() -> void:
	for e in _bonded:
		e.bonded = false
	for i in _bonded.size():
		var a := _bonded[i]
		var reach := float(a.trait_def["radius"])
		for j in range(i + 1, _bonded.size()):
			var b := _bonded[j]
			if a.pos.distance_squared_to(b.pos) <= reach * reach:
				a.bonded = true
				b.bonded = true


# --- Boss mechanics (enemies.json "bosses") -----------------------------------

func _update_boss(e: Enemy, dt: float) -> void:
	var m := e.mech
	match String(m["id"]):
		"stomp":
			if e.mech_windup >= 0.0:
				e.mech_windup -= dt
				if e.mech_windup <= 0.0:
					e.mech_windup = -1.0
					e.mech_cd = float(m["every"])
					var hit := _daze_near(e.pos, float(m["radius"]), float(m["daze"]), true)
					_fx_blast(e.pos, float(m["radius"]), Color("#ffd9a0"))
					if hit > 0:
						_fx_text(e.pos + Vector2(0, -22), "STOMP", BAD, 10)
					_log("boss_move", {"kind": e.kind, "move": "stomp", "dazed": hit})
					cue.emit("stomp")
				return
			e.mech_cd -= dt
			# It only rears up with someone in reach, so the tell always means something.
			if e.mech_cd <= 0.0 and e.stun_time <= 0.0 and _unit_within(e.pos, float(m["radius"])):
				e.mech_windup = float(m["windup"])
				_fx_ring(e.pos, float(m["radius"]), BAD, float(m["windup"]))
				cue.emit("boss_windup")
		"siege":
			if e.mech_windup >= 0.0:
				e.mech_windup -= dt
				if e.mech_windup <= 0.0:
					e.mech_windup = -1.0
					e.mech_cd = float(m["every"])
					var u: Unit = e.mech_target
					e.mech_target = null
					if u != null and u.deployed and _daze(u, float(m["daze"]), true):
						_fx_arc(PackedVector2Array([e.pos, u.pos]), BAD)
						_fx_blast(u.pos, 18.0, BAD)
						_fx_text(u.pos + Vector2(0, -18), "KNOCKED OUT", BAD, 9)
						_log("boss_move", {"kind": e.kind, "move": "siege", "unit": u.uid})
						cue.emit("stomp")
				return
			e.mech_cd -= dt
			if e.mech_cd <= 0.0:
				var best: Unit = null
				var most := 0.0
				for u in units:
					var dealt := float(e.damage_by.get(u.uid, 0.0))
					if u.deployed and dealt > most:
						most = dealt
						best = u
				if best == null:
					e.mech_cd = 1.0
					return
				e.mech_target = best
				e.mech_windup = float(m["windup"])
				_fx_ring(best.pos, 20.0, BAD, float(m["windup"]))
				_fx_arc(PackedVector2Array([e.pos, best.pos]), Color(BAD, 0.6))
				cue.emit("boss_windup")
		"rally", "charge":
			var marks: Array = m["at"]
			var crossed := false
			while e.mech_step < marks.size() and e.hp <= e.max_hp * float(marks[e.mech_step]):
				e.mech_step += 1
				crossed = true
				if String(m["id"]) == "rally":
					_rally(e)
			if crossed and String(m["id"]) == "charge":
				e.charge_time = float(m["time"])
				e.slow = 0.0
				e.slow_time = 0.0
				e.stun_time = 0.0
				e.brittle_time = 0.0
				e.dots.clear()
				e.tracer.clear()
				_fx_ring(e.pos, e.radius + 10.0, BAD, 0.5)
				_fx_text(e.pos + Vector2(0, -22), "CHARGE", BAD, 10)
				toast.emit("{skull} The %s shakes everything off and charges!" % String(Game.enemies[e.kind]["name"]), BAD)
				_log("boss_move", {"kind": e.kind, "move": "charge", "step": e.mech_step})
				cue.emit("boss_windup")


## The Warden calls natives in from the lane's entrance. They belong to its wave.
func _rally(e: Enemy) -> void:
	var w := e.wave
	var budget := float(wave_cfg["budget_base"]) * pow(float(wave_cfg["budget_growth"]), w - 1) * float(wave_cfg.get("budget_mult", 1.0))
	var n := clampi(roundi(budget * float(e.mech["pack"])), 3, int(e.mech.get("max", 10)))
	var t := time + 0.4
	for i in n:
		var kind := "skitter" if i % 3 == 2 else "crawler"
		pending.append({"at": t, "kind": kind, "wave": w, "etype": e.etype, "affixes": [], "elite": false, "boss": false, "lane": e.lane})
		t += float(Game.enemies[kind]["interval"]) * 0.6
	var s: Dictionary = wave_stats.get(w, {})
	if not s.is_empty():
		s["total"] = int(s["total"]) + n
	_fx_text(e.pos + Vector2(0, -22), "RALLY", BAD, 10)
	toast.emit("{skull} The %s calls %d natives into the lane!" % [String(Game.enemies[e.kind]["name"]), n], BAD)
	_log("boss_move", {"kind": e.kind, "move": "rally", "count": n})
	cue.emit("boss_windup")


# --- What enemies do to creatures ---------------------------------------------

func _unit_within(pos: Vector2, radius: float) -> bool:
	for u in units:
		if u.deployed and u.pos.distance_squared_to(pos) <= radius * radius:
			return true
	return false


## A dazed creature can't attack or use its active. After one daze it shrugs off the next for a
## moment, so a swarm of Volatile natives can't lock it down; bosses force theirs through.
func _daze(u: Unit, seconds: float, force := false) -> bool:
	if not u.deployed or (not force and u.daze_guard > 0.0):
		return false
	u.daze_time = maxf(u.daze_time, seconds)
	u.daze_guard = u.daze_time + float(Game.natives.get("daze_guard", 2.5))
	u.windup_left = -1.0
	u.channel_windup = -1.0
	u.beam_targets.clear()
	u.beam_target = null
	return true


func _daze_near(pos: Vector2, radius: float, seconds: float, force := false) -> int:
	var n := 0
	for u in units:
		if u.deployed and u.pos.distance_squared_to(pos) <= radius * radius and _daze(u, seconds, force):
			n += 1
	if n > 0:
		cue.emit("daze")
	return n


## Jamming natives and fallout, applied to every deployed creature each tick.
func _update_threats(dt: float) -> void:
	if not hazards.is_empty():
		var live: Array[Hazard] = []
		for h in hazards:
			h.time -= dt
			if h.time > 0.0:
				live.append(h)
		hazards = live
	var jam_reach := float(Game.native_traits["metalloid"]["radius"]) if not _jam_points.is_empty() else 0.0
	for u in units:
		if not u.deployed:
			continue
		u.jammed = false
		for p in _jam_points:
			if u.pos.distance_squared_to(p) <= jam_reach * jam_reach:
				u.jammed = true
				break
		u.chill = 0.0
		for h in hazards:
			if h.slow > u.chill and u.pos.distance_squared_to(h.pos) <= h.radius * h.radius:
				u.chill = h.slow


## Slows, stuns and knockback don't take on Inert natives or a charging boss.
func _immune(e: Enemy) -> bool:
	return e.trait_id == "inert" or e.charge_time > 0.0


func _slow(e: Enemy, amount: float, seconds: float) -> void:
	if _immune(e):
		return
	e.slow = maxf(e.slow, amount)
	e.slow_time = maxf(e.slow_time, seconds)


func _update_puddles(dt: float) -> void:
	var live: Array[Puddle] = []
	for p in puddles:
		p.time -= dt
		for e in enemies:
			if e.alive and e.pos.distance_to(p.pos) <= p.radius + e.radius:
				e.field_time = 0.3
				e.field_src = p.src
				deal(p.src, e, p.dps * dt, true)
		if p.time > 0.0:
			live.append(p)
	puddles = live


func _add_field(kind: String, u: Unit, pos: Vector2, radius: float, dps: float, duration: float) -> void:
	var p := Puddle.new()
	p.kind = kind
	p.pos = pos
	p.radius = radius
	p.dps = dps
	p.time = duration
	p.max_time = duration
	p.src = u
	puddles.append(p)


func _leak(e: Enemy) -> void:
	e.alive = false
	var before := core_hp
	core_hp = maxi(0, core_hp - _leak_damage(e))
	if core_hp < before:
		reactor_hit.emit(e.lane, before - core_hp)
	if e.boss:
		toast.emit("{skull} The %s reached the reactor!" % String(Game.enemies[e.kind]["name"]), BAD)
	cue.emit("leak")
	_log("leak", {"kind": e.kind, "etype": e.etype, "elite": e.elite, "boss": e.boss, "hp_left": roundi(e.hp), "core": core_hp})
	_resolve(e, true)


## Reactor damage when `e` gets through. A boss deals its share of the health it has left, so
## nearly killing one costs little and an untouched one costs its full leak.
func _leak_damage(e: Enemy) -> int:
	if not e.boss:
		return e.leak
	return clampi(ceili(e.leak * e.hp / e.max_hp), 1, e.leak)


func _resolve(e: Enemy, leaked: bool) -> void:
	var s: Dictionary = wave_stats.get(e.wave, {})
	if s.is_empty():
		return
	s["resolved"] = int(s["resolved"]) + 1
	if leaked:
		s["leaked"] = int(s["leaked"]) + 1
	else:
		s["killed"] = int(s["killed"]) + 1


func _check_waves() -> void:
	for w in wave_stats.keys():
		var s: Dictionary = wave_stats[w]
		if s["done"] or int(s["resolved"]) < int(s["total"]):
			continue
		s["done"] = true
		waves_cleared += 1
		var parts := []
		if int(s["leaked"]) == 0:
			var bonus := roundi((int(econ["clean_bonus_base"]) + int(econ["clean_bonus_per_wave"]) * int(w)) * float(rules.get("clean_mult", 1.0)) * econ_f)
			_earn(bonus, "clean")
			parts.append("clean +{bolt}%d" % bonus)
		var income := 0
		for u in units:
			var inc := _passive(u, "income") if u.deployed else {}
			if not inc.is_empty():
				income += roundi(float(inc["charge"]) * econ_f)
		if income > 0:
			_earn(income, "income")
			parts.append("income +{bolt}%d" % income)
		var cap := roundi((int(econ["interest_cap"]) + int(_mod_all("interest_cap_add"))) * econ_f)
		var interest := mini(int(floor(charge * float(econ["interest_rate"]))), cap)
		if interest > 0:
			_earn(interest, "interest")
			parts.append("interest +{bolt}%d" % interest)
		var msg := "Wave %d cleared" % int(w)
		if not parts.is_empty():
			msg += ": " + ", ".join(parts)
		if int(w) < waves.size():
			if int(w) % draft_every() == 0:
				msg += ".  {gem} Draft open"
			else:
				msg += ".  {gem} Next draft after wave %d" % ((int(w) / draft_every() + 1) * draft_every()) if (int(w) / draft_every() + 1) * draft_every() < waves.size() else ""
		toast.emit(msg, GOOD if int(s["leaked"]) == 0 else WARN)
		cue.emit("wave_clear")

		# Bank this wave's salvage.
		var wp: Dictionary = wave_points.get(w, {})
		var gained := {}
		for t in Game.type_order:
			var v := float(wp.get(t, 0.0))
			if v > 0.0:
				points[t] = float(points[t]) + v
				gained[t] = snappedf(v, 0.1)

		var dmg := {}
		for uid in wave_damage:
			dmg[String(units[int(uid)].m["name"])] = roundi(float(wave_damage[uid]))
		_log("wave_end", {
			"number": int(w), "spawned": int(s["total"]), "killed": int(s["killed"]), "leaked": int(s["leaked"]),
			"charge_in": ledger_in.duplicate(), "charge_out": ledger_out.duplicate(), "charge": charge,
			"core": core_hp, "damage": dmg, "salvage": gained,
		})
		ledger_in.clear()
		ledger_out.clear()
		wave_damage.clear()
		if int(w) < waves.size() and not over and int(w) % draft_every() == 0:
			offer_pending = true


static func _salvage_token(t: String) -> String:
	return "{salvage:#%s}" % Game.type_color(t).to_html(false)


func _check_end() -> void:
	if over:
		return
	if core_hp <= 0:
		finish(false)
	elif wave_idx >= waves.size() and pending.is_empty() and enemies.is_empty():
		finish(true)


func finish(won: bool) -> void:
	if over:
		return
	over = true
	victory = won
	offer = []
	cue.emit("victory" if won else "defeat")
	var unit_rows := []
	for u in units:
		unit_rows.append({"name": u.m["name"], "model": u.model_id, "deployed": u.deployed, "level_start": u.start_level,
			"level_live": u.level, "damage": roundi(u.damage), "support": roundi(u.support), "kills": u.kills,
			"xp": snappedf(u.xp, 0.1), "upgrades": u.tiers.duplicate(), "target": u.target_mode})
	_log("end", {"victory": won, "core": core_hp, "core_max": core_max, "waves_cleared": waves_cleared,
		"leftover": charge, "units": unit_rows, "salvage": _points_int(), "cards": cards_bought, "reactions": reaction_counts})
	ended.emit(won)


func _points_int() -> Dictionary:
	var out := {}
	for t in points:
		if roundi(float(points[t])) > 0:
			out[t] = roundi(float(points[t]))
	return out


# --- Creatures: attacking -------------------------------------------------------

## Auras: each creature takes the best bonus of every aura it stands in.
func _update_auras() -> void:
	for u in units:
		u.buff_dmg = 0.0
		u.buff_range = 0.0
		u.buff_crit = 0.0
		u.buff_rate = 0.0
		u.supporters.clear()
	for m in units:
		if not m.deployed or m.jammed or not has_aura(m):
			continue
		var v := _aura_values(m)
		for u in units:
			if u == m or not u.deployed or u.pos.distance_to(m.pos) > float(v["radius"]):
				continue
			u.buff_dmg = maxf(u.buff_dmg, float(v["dmg"]))
			u.buff_range = maxf(u.buff_range, float(v["range"]))
			u.buff_crit = maxf(u.buff_crit, float(v["crit"]))
			u.buff_rate = maxf(u.buff_rate, float(v["rate"]))
			u.supporters.append(m)


## Aura strength grows with level (economy.json "level_aura", on the same curve as damage) as well as
## with upgrades and cards.
func _aura_values(m: Unit) -> Dictionary:
	var p := _passive(m, "aura")
	var strength := float(p["strength"]) * (1.0 + float(econ.get("level_aura", 0.0)) * Game.level_growth(m.level))
	var radius := float(p["radius"])
	if m.active_time > 0.0:
		strength *= 1.0 + float(m.buff.get("aura", 0.0))
		if bool(m.buff.get("aura_global", false)):
			radius = 9999.0
	return {"radius": radius, "dmg": float(p["damage"]) * strength, "range": float(p["range"]) * strength,
		"crit": float(p["crit"]) * strength, "rate": float(p["rate"]) * strength}


func aura_radius(m: Unit) -> float:
	return float(_aura_values(m)["radius"]) if has_aura(m) else 0.0


func _update_unit(u: Unit, dt: float) -> void:
	u.cooldown = maxf(0.0, u.cooldown - dt)
	u.active_cd = maxf(0.0, u.active_cd - dt)
	u.active_time = maxf(0.0, u.active_time - dt)
	u.flash = maxf(0.0, u.flash - dt)
	u.attack_left = maxf(0.0, u.attack_left - dt)
	u.active_pose = maxf(0.0, u.active_pose - dt)
	u.evolution_flash = maxf(0.0, u.evolution_flash - dt)
	u.daze_guard = maxf(0.0, u.daze_guard - dt)
	if u.daze_time > 0.0:
		u.daze_time -= dt
		return
	if String(u.atk["delivery"]) == "beam" and DrawnAnimation.available(u.cd):
		var target := pick_target(u)
		if target == null:
			u.channel_windup = -1.0
			u.windup_left = -1.0
		elif u.beam_targets.is_empty():
			if u.channel_windup < 0:
				u.channel_windup = windup_duration(u)
			u.channel_windup -= dt
			u.windup_left = u.channel_windup
			u.aim = (target.pos - u.pos).normalized()
			if u.channel_windup > 0:
				return
			u.windup_left = -1.0
	if String(u.atk["delivery"]) != "beam":
		if u.cooldown > 0.0:
			return
		if u.windup_left < 0.0:
			var target := pick_target(u)
			if target == null:
				return
			u.aim = (target.pos - u.pos).normalized()
			u.windup_left = windup_duration(u)
			return
		u.windup_left -= dt
		if u.windup_left > 0.0:
			return
		u.windup_left = -1.0
	match String(u.atk["delivery"]):
		"bolt", "lob":
			_fire_projectiles(u)
		"chain":
			_fire_chain(u)
		"beam":
			_update_beam(u, dt)
		"pulse":
			_fire_pulse(u)
		"line":
			_fire_lines(u)


func pick_target(u: Unit, exclude: Array = []) -> Enemy:
	var r := stat_range(u)
	var best: Enemy = null
	var best_score := -INF
	for e in enemies:
		if not e.alive or u.pos.distance_to(e.pos) > r + e.radius or exclude.has(e):
			continue
		var score := 0.0
		match u.target_mode:
			"last":
				score = to_core(e)
			"strong":
				score = e.hp + e.shield
			"weak":
				score = -(e.hp + e.shield)
			_:
				score = -to_core(e)
		if score > best_score:
			best_score = score
			best = e
	return best


func _more_targets(u: Unit, first: Enemy) -> Array:
	var out := [first]
	while out.size() < stat_targets(u):
		var more := pick_target(u, out)
		if more == null:
			break
		out.append(more)
	return out


## Whether an effect fires on this attack ("every" Nth attack, "chance").
func _gate(e: Dictionary, shot_no: int) -> bool:
	var every := int(e["every"])
	if every > 0 and shot_no % every != 0:
		return false
	if float(e["chance"]) < 1.0 and rng.randf() >= float(e["chance"]):
		return false
	return true


## One enemy hit by an attack: damage (with bonuses), then the attack's per-target effects.
func _hit(u: Unit, e: Enemy, dmg: float, shot_no: int, primary: bool, carry: bool = true) -> void:
	if not e.alive:
		return
	var d := dmg * _bonus_mult(u, e)
	if d > 0.0:
		deal(u, e, d, false, true, armor_pierce(u))
	if not carry or not e.alive:
		return
	for eff in u.atk["effects"]:
		if Schema.PER_TARGET.has(eff["type"]) and (primary or not bool(eff["primary_only"])) and _gate(eff, shot_no):
			_apply_effect(u, e, eff)
			if not e.alive:
				return


func _bonus_mult(u: Unit, e: Enemy) -> float:
	var m := 1.0
	for eff in u.atk["effects"]:
		if eff["type"] == "bonus" and _bonus_applies(String(eff["vs"]), e):
			m *= float(eff["mult"])
	return m


func _bonus_applies(vs: String, e: Enemy) -> bool:
	match vs:
		"elite":
			return e.elite
		"boss":
			return e.boss
		"armored":
			return e.armor > 0.0
		"shielded":
			return e.shield > 0.0
		"slowed":
			return e.slow_time > 0.0
		"stunned":
			return e.stun_time > 0.0
		"marked":
			return e.brittle_time > 0.0 or not e.tracer.is_empty()
		"burning":
			return not e.dots.is_empty() or e.field_time > 0.0
		"full_hp":
			return e.hp >= e.max_hp - 0.01
	return false


func _apply_effect(u: Unit, e: Enemy, eff: Dictionary) -> void:
	match String(eff["type"]):
		"dot":
			apply_dot(u, e, float(eff["dps"]) * dmg_mult(u), float(eff["time"]), int(eff["stacks"]))
		"slow":
			_slow(e, float(eff["amount"]), float(eff["time"]))
		"stun":
			_stun(e, float(eff["time"]))
		"shred":
			e.armor = maxf(0.0, e.armor - float(eff["armor"]))
		"mark":
			_mark(e, float(eff["amount"]), float(eff["time"]))
			var n := int(eff["spread"])
			if n > 0:
				var near := _enemies_near(e.pos, 45.0).filter(func(o): return o != e)
				near.sort_custom(func(a, b): return a.pos.distance_to(e.pos) < b.pos.distance_to(e.pos))
				for o in near.slice(0, n):
					_mark(o, float(eff["amount"]), float(eff["time"]))
		"tracer":
			var strength := float(eff["amount"])
			var duration := float(eff["time"])
			var current := float(e.tracer.get("amount", 0.0))
			if strength > current or (strength == current and duration >= float(e.tracer.get("duration", 0.0))):
				e.tracer = {"amount": strength, "left": duration, "duration": duration, "owner": u.uid}
		"knockback":
			if not e.boss and not _immune(e):
				e.dist = maxf(0.0, e.dist - float(eff["distance"]) * (0.5 if e.elite else 1.0))
				e.pos = _flight_position(e, e.dist, e.flight_time) if e.kind == "shardwing" else pos_at(e.dist, e.lane)
		"execute":
			if not e.boss and e.hp > 0.0 and e.hp <= e.max_hp * float(eff["threshold"]):
				_fx_text(e.pos + Vector2(0, -12), "FINISHED", Game.type_color(u.cls), 8)
				e.damage_by[u.uid] = float(e.damage_by.get(u.uid, 0.0)) + e.hp
				u.damage += e.hp
				e.hp = 0.0
				_kill(e, u)


## Splash around an impact point: other enemies take a fraction of the hit (and its effects).
func _splash(u: Unit, pos: Vector2, exclude: Enemy, dmg: float, shot_no: int) -> void:
	for eff in u.atk["effects"]:
		if eff["type"] != "splash" or bool(eff["full_ramp_only"]) or not _gate(eff, shot_no):
			continue
		var radius := float(eff["radius"])
		for e in _enemies_near(pos, radius):
			if e != exclude:
				_hit(u, e, dmg * float(eff["mult"]), shot_no, false, bool(eff["carry_effects"]))
		if float(eff["mult"]) > 0.0:
			_fx_blast(pos, radius, Game.type_color(u.cls))
		else:
			_fx_ring(pos, radius, Game.type_color(u.cls), 0.3)


## Once-per-attack effects at the impact point: fields, cluster bomblets, novas.
func _after_attack(u: Unit, pos: Vector2, dmg: float, shot_no: int) -> void:
	for eff in u.atk["effects"]:
		match String(eff["type"]):
			"field":
				if _gate(eff, shot_no):
					_add_field(String(eff["kind"]), u, pos, float(eff["radius"]), float(eff["dps"]) * dmg_mult(u), float(eff["time"]))
			"cluster":
				if _gate(eff, shot_no):
					var n := int(eff["count"])
					for k in n:
						var p := pos + Vector2.from_angle(k * TAU / n + 0.4) * 16.0
						for e in _enemies_near(p, float(eff["radius"])):
							deal(u, e, dmg * float(eff["mult"]), false, true, armor_pierce(u))
						_fx_blast(p, float(eff["radius"]), Game.type_color(u.cls).lightened(0.2))
			"nova":
				if _gate(eff, shot_no):
					var radius := float(eff["radius"]) if float(eff["radius"]) > 0.0 else stat_range(u)
					for e in _enemies_near(u.pos, radius):
						deal(u, e, stat_damage(u) * float(eff["mult"]), false, true, armor_pierce(u))
						_fx_arc(PackedVector2Array([u.pos, e.pos]), Color.WHITE)
					_fx_ring(u.pos, radius, Game.type_color(u.cls), 0.3)


func _lead(e: Enemy, from: Vector2, speed: float) -> Vector2:
	var t := from.distance_to(e.pos) / maxf(1.0, speed)
	if e.kind == "shardwing":
		var next := e.flight_after(t)
		return _flight_position(e, e.distance_at(next), next)
	var spd := 0.0 if e.stun_time > 0.0 else e.speed * (1.0 - e.slow)
	return pos_at(e.dist + spd * t, e.lane)


func _fire_projectiles(u: Unit) -> void:
	if u.cooldown > 0.0:
		return
	var t := pick_target(u)
	if t == null:
		return
	u.aim = (t.pos - u.pos).normalized()
	u.shot_count += 1
	var lob := String(u.atk["delivery"]) == "lob"
	for target in _more_targets(u, t):
		var s := Shot.new()
		s.kind = "lob" if lob else "bolt"
		s.pos = attack_origin(u)
		s.origin = s.pos
		s.target = target
		s.src = u
		s.damage = stat_damage(u)
		s.speed = stat_speed(u)
		s.shot_no = u.shot_count
		s.target_pos = _lead(target, s.pos, s.speed) if lob else target.pos
		shots.append(s)
	u.cooldown = stat_interval(u)
	u.aim = (t.pos - u.pos).normalized()
	u.flash = 0.1
	_release_pose(u)


func _land(s: Shot) -> void:
	var u := s.src
	var primary: Enemy = null
	if s.kind == "bolt":
		if s.target != null and s.target.alive:
			primary = s.target
	else:
		var bd := 12.0
		for e in enemies:
			if e.alive and e.pos.distance_to(s.pos) <= bd + e.radius:
				bd = e.pos.distance_to(s.pos) - e.radius
				primary = e
	_begin_attack()
	if primary != null:
		_hit(u, primary, s.damage, s.shot_no, true)
	_splash(u, s.pos, primary, s.damage, s.shot_no)
	_after_attack(u, s.pos, s.damage, s.shot_no)
	_end_attack(s.pos)
	_signature(u, s.pos, 9.0)
	if primary != null:
		_type_tag(u, primary)


func _fire_chain(u: Unit) -> void:
	if u.cooldown > 0.0:
		return
	var first := pick_target(u)
	if first == null:
		return
	u.aim = (first.pos - u.pos).normalized()
	u.shot_count += 1
	var col := Game.type_color(u.cls)
	var hit: Array = []
	var jump_range := float(u.atk["jump_range"])
	var shred_reach := float(u.atk["jump_range_on_shred"])
	_begin_attack()
	for start in _more_targets(u, first):
		if hit.has(start):
			continue
		var dmg := stat_damage(u)
		var pts := PackedVector2Array([attack_origin(u), start.pos])
		var cur: Vector2 = start.pos
		hit.append(start)
		var armor_before: float = start.armor
		_hit(u, start, dmg, u.shot_count, true)
		var stripped: bool = start.armor < armor_before
		_splash(u, start.pos, start, dmg, u.shot_count)
		for j in stat_jumps(u):
			dmg *= float(u.atk["falloff"])
			var nxt: Enemy = null
			var nd := jump_range + (shred_reach if stripped else 0.0)
			for e in enemies:
				if not e.alive or hit.has(e):
					continue
				var d := cur.distance_to(e.pos)
				if d <= nd:
					nd = d
					nxt = e
			if nxt == null:
				break
			hit.append(nxt)
			pts.append(nxt.pos)
			cur = nxt.pos
			armor_before = nxt.armor
			_hit(u, nxt, dmg, u.shot_count, false)
			stripped = nxt.armor < armor_before
		_fx_arc(pts, col, CreatureFX.style(u.cd), Evolution.tier(u.cd, u.level))
	_after_attack(u, first.pos, stat_damage(u), u.shot_count)
	_end_attack(first.pos)
	_type_tag(u, first)
	u.cooldown = stat_interval(u)
	u.aim = (first.pos - u.pos).normalized()
	u.flash = 0.1
	_release_pose(u)


func _fire_pulse(u: Unit) -> void:
	if u.cooldown > 0.0:
		return
	var targets := _in_range(u)
	if targets.is_empty():
		return
	u.shot_count += 1
	var dmg := stat_damage(u)
	var stunning := false
	for eff in u.atk["effects"]:
		if eff["type"] == "stun" and int(eff["every"]) > 0 and u.shot_count % int(eff["every"]) == 0:
			stunning = true
	_begin_attack()
	for e in targets:
		_hit(u, e, dmg, u.shot_count, true)
	_after_attack(u, u.pos, dmg, u.shot_count)
	_end_attack(u.pos)
	var f := Fx.new()
	f.kind = "signature"
	f.style = CreatureFX.style(u.cd)
	f.tier = Evolution.tier(u.cd, u.level)
	f.pos = attack_origin(u)
	f.radius = stat_range(u)
	f.color = CreatureFX.color(u.cd)
	f.max_time = 0.4
	fx.append(f)
	u.cooldown = stat_interval(u)
	u.flash = 0.2
	_release_pose(u)


func _fire_lines(u: Unit) -> void:
	if u.cooldown > 0.0:
		return
	var t := pick_target(u)
	if t == null:
		return
	u.shot_count += 1
	var n := stat_targets(u)
	var spread := deg_to_rad(float(u.atk["spread"]))
	var base := (t.pos - u.pos).normalized()
	u.aim = base
	for i in n:
		_spawn_shard(u, base.rotated((i - (n - 1) / 2.0) * spread), stat_damage(u), int(u.atk["pierce"]), Vector2.INF, u.shot_count)
	u.cooldown = stat_interval(u)
	u.aim = base
	u.flash = 0.1
	_release_pose(u)


func _spawn_shard(u: Unit, dir: Vector2, damage: float, pierce: int, origin: Vector2 = Vector2.INF, shot_no: int = 0) -> void:
	var s := Shot.new()
	s.kind = "shard"
	s.pos = attack_origin(u) if origin == Vector2.INF else origin
	s.origin = s.pos
	s.dir = dir.normalized()
	s.speed = float(u.atk.get("speed", 280.0)) * (1.0 + _mod(u, "speed"))
	s.src = u
	s.damage = damage
	s.max_dist = stat_range(u) * float(u.atk.get("reach", 1.25))
	s.pierce = maxi(1, pierce)
	s.shot_no = shot_no
	shots.append(s)


func _update_beam(u: Unit, dt: float) -> void:
	var r := stat_range(u)
	var kept: Array = []
	for t in u.beam_targets:
		if t != null and t.alive and u.pos.distance_to(t.pos) <= r + t.radius:
			kept.append(t)
	while kept.size() < stat_targets(u):
		var nt := pick_target(u, kept)
		if nt == null:
			break
		kept.append(nt)
	u.beam_targets = kept
	var primary: Enemy = kept[0] if not kept.is_empty() else null
	if primary != u.beam_target:
		u.ramp = maxf(1.0, u.ramp * 0.5) if float(u.atk["keep_ramp"]) > 0.0 else 1.0
	u.beam_target = primary
	if primary == null:
		return
	var ramp_max := float(u.atk["ramp_max"])
	if u.active_time > 0.0 and bool(u.buff.get("ramp_full", false)):
		u.ramp = ramp_max
	else:
		u.ramp = minf(ramp_max, u.ramp + float(u.atk["ramp_rate"]) * (1.0 + _mod(u, "rate")) * dt)
	u.aim = (primary.pos - u.pos).normalized()
	var dps := stat_damage(u) * u.ramp
	for t in kept:
		deal(u, t, dps * dt * _bonus_mult(u, t), false, false, armor_pierce(u))
	# Per-target effects pulse twice a second while the beam holds.
	u.beam_tick += dt
	if u.beam_tick >= 0.5:
		u.beam_tick = 0.0
		u.shot_count += 1
		for t in kept:
			if not t.alive:
				continue
			for eff in u.atk["effects"]:
				if Schema.PER_TARGET.has(eff["type"]) and (t == primary or not bool(eff["primary_only"])) and _gate(eff, u.shot_count):
					_apply_effect(u, t, eff)
		if primary.alive:
			_after_attack(u, primary.pos, stat_damage(u), u.shot_count)
	if not primary.alive:
		return
	for eff in u.atk["effects"]:
		if eff["type"] == "splash":
			if bool(eff["full_ramp_only"]) and u.ramp < ramp_max - 0.01:
				continue
			for e in _enemies_near(primary.pos, float(eff["radius"])):
				if not kept.has(e):
					deal(u, e, dps * float(eff["mult"]) * dt)
		elif eff["type"] == "lance":
			var far := u.pos + u.aim * r
			for e in enemies:
				if e.alive and not kept.has(e) and Geometry2D.get_closest_point_to_segment(e.pos, u.pos, far).distance_to(e.pos) <= e.radius + 3.0:
					deal(u, e, dps * float(eff["mult"]) * dt)


func _update_shots(dt: float) -> void:
	for s in shots:
		if not s.alive:
			continue
		if s.kind == "shard":
			var step := s.speed * dt
			s.pos += s.dir * step
			s.traveled += step
			for e in enemies:
				if e.alive and not s.hits.has(e) and e.pos.distance_to(s.pos) <= e.radius + 3.0:
					s.hits.append(e)
					var first := s.hits.size() == 1
					_begin_attack()
					_hit(s.src, e, s.damage, s.shot_no, first)
					_splash(s.src, e.pos, e, s.damage, s.shot_no)
					if first:
						_after_attack(s.src, e.pos, s.damage, s.shot_no)
						_type_tag(s.src, e)
						_signature(s.src, e.pos, 7.0)
					_end_attack(e.pos)
					if s.hits.size() >= s.pierce:
						s.alive = false
						break
			if s.traveled >= s.max_dist or s.pos.x < -20 or s.pos.y < -20 or s.pos.x > MAP_SIZE.x + 20 or s.pos.y > MAP_SIZE.y + 20:
				s.alive = false
			continue
		if s.kind == "bolt" and s.target != null and s.target.alive:
			s.target_pos = s.target.pos
		var to := s.target_pos - s.pos
		var step := s.speed * dt
		if to.length() <= step + 2.0:
			s.pos = s.target_pos
			s.alive = false
			_land(s)
		else:
			s.pos += to.normalized() * step


func apply_dot(u: Unit, e: Enemy, dps: float, duration: float, max_stacks: int = 1) -> void:
	var d: Dictionary = e.dots.get(u.uid, {})
	if d.is_empty():
		e.dots[u.uid] = {"dps": dps, "time": duration, "src": u, "stacks": 1}
		return
	d["dps"] = maxf(float(d["dps"]), dps)
	d["time"] = maxf(float(d["time"]), duration)
	d["stacks"] = mini(max_stacks, int(d["stacks"]) + 1) if max_stacks > 1 else 1


## Damage from `u` to `e`. DoT ignores armor and can't crit. Returns damage actually dealt.
func deal(u: Unit, e: Enemy, amount: float, is_dot: bool = false, can_crit: bool = false, pierce: bool = false) -> float:
	if not e.alive or amount <= 0.0:
		return 0.0
	var d := amount * type_mult_for(u, e.etype)
	var mark := e.brittle if e.brittle_time > 0.0 else 0.0
	d *= 1.0 + maxf(mark, float(e.tracer.get("amount", 0.0)))
	var crit := false
	if can_crit and rng.randf() < crit_chance(u):
		d *= crit_mult(u)
		crit = true
	if not is_dot and not pierce and e.armor > 0.0:
		d *= 1.0 - minf(ARMOR_MAX, e.armor * ARMOR_PER_POINT)
	if not is_dot and e.trait_id != "":
		match e.trait_id:
			"bonded":
				if e.bonded:
					d *= 1.0 - float(e.trait_def["reduce"])
			"shrouded":
				var reach := float(e.trait_def["range"])
				if u.pos.distance_squared_to(e.pos) > reach * reach:
					d *= 1.0 - float(e.trait_def["reduce"])
			"tempered":
				d = minf(d, e.max_hp * float(e.trait_def["cap"]))
	var absorbed := 0.0
	if e.shield > 0.0:
		absorbed = minf(e.shield, d)
		e.shield -= absorbed
		d -= absorbed
	d = minf(d, e.hp)
	e.hp -= d
	var dealt := d + absorbed
	e.damage_by[u.uid] = float(e.damage_by.get(u.uid, 0.0)) + dealt
	u.damage += dealt
	wave_damage[u.uid] = float(wave_damage.get(u.uid, 0.0)) + dealt
	# Aura support credit: the creatures boosting `u` share in its XP.
	for s in u.supporters:
		e.damage_by[s.uid] = float(e.damage_by.get(s.uid, 0.0)) + dealt * SUPPORT_SHARE
		s.support += dealt * SUPPORT_SHARE
	e.flash = 0.06
	if not is_dot:
		e.last_hit = time
	if crit:
		_fx_text(e.pos + Vector2(0, -10), "%d!" % roundi(dealt), WARN, 9)
	if e.hp <= 0.0001:
		_kill(e, u)
	elif not is_dot and not _in_reaction:
		if not e.tracer.is_empty() and int(e.tracer["owner"]) != u.uid:
			e.tracer["left"] = e.tracer["duration"]
		_react(u, e)
	return dealt


func _stun(e: Enemy, seconds: float) -> void:
	if _immune(e):
		return
	e.stun_time = maxf(e.stun_time, seconds * (0.4 if e.boss else 1.0))


func _mark(e: Enemy, amount: float, seconds: float) -> void:
	e.brittle = maxf(e.brittle, amount)
	e.brittle_time = maxf(e.brittle_time, seconds)


# --- Elemental reactions ------------------------------------------------------
# A direct hit leaves its class's residue on the enemy for a few seconds. A hit from a class that
# reacts with a residue already there triggers the reaction (see data/reactions.json).

func _react(u: Unit, e: Enemy) -> void:
	var rdat: Dictionary = Game.reactions
	if e.react_cd <= 0.0:
		for cls in e.residue.keys():
			if cls == u.cls:
				continue
			var r := Game.reaction_for(String(cls), u.cls)
			if r.is_empty():
				continue
			var owner: Unit = e.residue[cls]["src"]
			e.residue.erase(cls)
			e.react_cd = float(rdat["cooldown"])
			_trigger_reaction(r, u, owner, e)
			return
	e.residue[u.cls] = {"time": float(rdat["residue_time"]), "src": u}


func _trigger_reaction(r: Dictionary, u: Unit, owner: Unit, e: Enemy) -> void:
	_in_reaction = true
	var base := (stat_damage(u) + stat_damage(owner)) * 0.5 * float(rules.get("reaction_mult", 1.0)) * (1.0 + _mod_all("reaction_dmg"))
	var pos := e.pos
	var col := Game.type_color(owner.cls).lerp(Game.type_color(u.cls), 0.5).lightened(0.25)
	var radius := float(r.get("radius", 30.0))
	var mult := float(r.get("mult", 1.0))
	match String(r["effect"]):
		"blast":
			for o in _enemies_near(pos, radius):
				_react_hit(u, owner, o, base * mult)
			_fx_blast(pos, radius, col)
		"corrode":
			e.armor = 0.0
			_mark(e, float(r["brittle"]), float(r["time"]))
			_fx_ring(pos, 14.0, col, 0.5)
		"stun":
			_stun(e, float(r["stun"]))
			_react_hit(u, owner, e, base * mult)
			_fx_ring(pos, 16.0, Color.WHITE, 0.5)
		"arc":
			var near := _enemies_near(pos, 70.0).filter(func(o): return o != e)
			near.sort_custom(func(a, b): return a.pos.distance_to(pos) < b.pos.distance_to(pos))
			var pts := PackedVector2Array([pos])
			for o in near.slice(0, int(r["jumps"])):
				pts.append(o.pos)
				_react_hit(u, owner, o, base * mult)
			_fx_arc(pts, col)
		"mark_area":
			for o in _enemies_near(pos, radius):
				_mark(o, float(r["brittle"]), float(r["time"]))
			_fx_ring(pos, radius, col, 0.5)
		"vitrify":
			for o in _enemies_near(pos, radius):
				_slow(o, float(r["slow"]), float(r["time"]))
				_mark(o, float(r["brittle"]), float(r["time"]))
			_fx_blast(pos, radius, col)
		"slow_area":
			for o in _enemies_near(pos, radius):
				_slow(o, float(r["slow"]), float(r["time"]))
			_fx_blast(pos, radius, Color.WHITE)
		"shards":
			var n := int(r["shards"])
			for i in n:
				_spawn_shard(u, Vector2.from_angle(i * TAU / n + 0.3), base * mult, 3, pos)
		"field":
			var src: Unit = owner if owner.cls == "radioactive" else u
			_add_field("rad", src, pos, radius, base * mult * 0.3, float(r["time"]))
			_fx_ring(pos, radius, col, 0.5)
		"etch":
			e.armor = maxf(0.0, e.armor - float(r["shred"]))
			_react_hit(u, owner, e, base * mult)
			_fx_ring(pos, 14.0, col, 0.4)
	var id := String(r["id"])
	reaction_counts[id] = int(reaction_counts.get(id, 0)) + 1
	_earn(int(Game.reactions.get("charge", 0)), "reactions")
	_fx_text(pos + Vector2(0, -16), String(r["name"]).to_upper() + "!", col, 10)
	_log("reaction", {"id": id, "by": u.m["name"], "with": owner.m["name"]})
	cue.emit("reaction_" + String(r["effect"]))
	_in_reaction = false


func _enemies_near(pos: Vector2, radius: float) -> Array:
	return enemies.filter(func(o): return o.alive and o.pos.distance_to(pos) <= radius + o.radius)


## Reaction damage counts for the trigger; the creature whose residue it used shares the XP.
func _react_hit(u: Unit, owner: Unit, o: Enemy, dmg: float) -> void:
	if not o.alive:
		return
	o.damage_by[owner.uid] = float(o.damage_by.get(owner.uid, 0.0)) + dmg * float(Game.reactions.get("owner_share", 0.5))
	deal(u, o, dmg, false, true)


func _kill(e: Enemy, by: Unit) -> void:
	e.alive = false
	e.hp = 0.0
	_attack_kills += 1
	_earn(e.charge + int(_mod(by, "kill_charge_add")), "kills")
	by.kills += 1
	# XP is split by share of damage dealt to this enemy (plus aura support credit).
	var total := 0.0
	for k in e.damage_by:
		total += float(e.damage_by[k])
	if total > 0.0:
		var xp_mult := float(rules.get("xp_mult", 1.0))
		for k in e.damage_by:
			_gain_xp(units[int(k)], e.xp * xp_mult * float(e.damage_by[k]) / total)
	# Salvage of the enemy's element, banked when its wave is cleared.
	if not wave_points.has(e.wave):
		wave_points[e.wave] = {}
	var wp: Dictionary = wave_points[e.wave]
	wp[e.etype] = float(wp.get(e.etype, 0.0)) + e.points * (1.0 + _mod_all("points_mult"))
	if e.elite:
		var elite_charge := roundi((int(econ["elite_charge"]) + int(rules.get("elite_charge_add", 0)) + _mod_all("elite_charge_add")) * econ_f)
		_earn(elite_charge, "elite")
		toast.emit("{crown} Elite destroyed: +{bolt}%d" % elite_charge, WARN)
		_fx_text(e.pos + Vector2(0, -14), "ELITE DOWN", WARN, 10)
		_log("elite_kill", {"kind": e.kind, "affixes": e.affixes, "by": by.m["name"]})
		offer_changed.emit()
		cue.emit("elite_kill")
	if e.boss:
		toast.emit("{skull} The %s falls!" % String(Game.enemies[e.kind]["name"]), GOOD)
		_fx_blast(e.pos, 50.0, Color.WHITE)
		_log("boss_kill", {"kind": e.kind, "by": by.m["name"]})
		cue.emit("boss_kill")
	else:
		cue.emit("kill")
	match e.trait_id:
		"volatile":
			_fx_blast(e.pos, float(e.trait_def["radius"]), Game.type_color(e.etype).lightened(0.3))
			_daze_near(e.pos, float(e.trait_def["radius"]), float(e.trait_def["daze"]) * (1.5 if e.elite else 1.0))
		"irradiating":
			var h := Hazard.new()
			h.pos = e.pos
			h.radius = float(e.trait_def["radius"])
			h.time = float(e.trait_def["time"])
			h.max_time = h.time
			h.slow = float(e.trait_def["slow"])
			hazards.append(h)
			if hazards.size() > MAX_HAZARDS:
				hazards.pop_front()
	# The killer's on-kill effects.
	for eff in by.atk["effects"]:
		match String(eff["type"]):
			"burst_on_kill":
				var uses_ramp := bool(eff["scale_with_ramp"])
				if (not uses_ramp or by.beam_target == e) and _gate(eff, by.shot_count):
					var power := by.ramp if uses_ramp else 1.0
					_burst_queue.append({"src": by, "pos": e.pos, "dmg": stat_damage(by) * float(eff["mult"]) * power, "radius": float(eff["radius"]), "dot": false, "field_dps": 0.0})
			"charge_on_kill":
				if _gate(eff, by.shot_count):
					_earn(roundi(float(eff["amount"]) * econ_f), "kills")
			"contagion":
				_spread_dots(e, by, float(eff["range"]))
	# Dying inside a field whose owner has fallout makes it burst.
	if e.field_time > 0.0 and e.field_src != null:
		var src: Unit = e.field_src
		var fo := _effect(src, "fallout")
		if not fo.is_empty():
			_burst_queue.append({"src": src, "pos": e.pos, "dmg": float(fo["damage"]) * dmg_mult(src), "radius": float(fo["radius"]), "dot": true, "field_dps": float(fo["field_dps"]) * dmg_mult(src)})
	if e.split > 0:
		_spawn_split(e)
	_fx_ring(e.pos, e.radius + 6.0, Game.type_color(e.etype), 0.25)
	_fx_text(e.pos, "+%d" % e.charge, INFO)
	_resolve(e, false)


## On-kill bursts and fallout are queued and processed once per tick, so chain reactions
## don't recurse without limit.
func _process_queues() -> void:
	var n := 0
	while not _burst_queue.is_empty() and n < MAX_FALLOUT_PER_TICK:
		var b: Dictionary = _burst_queue.pop_front()
		var u: Unit = b["src"]
		var pos: Vector2 = b["pos"]
		n += 1
		_begin_attack()
		for e in _enemies_near(pos, float(b["radius"])):
			deal(u, e, float(b["dmg"]), bool(b["dot"]))
		_end_attack(pos)
		if float(b["field_dps"]) > 0.0:
			_add_field("rad", u, pos, 14.0, float(b["field_dps"]), 2.0)
		_fx_blast(pos, float(b["radius"]), Game.type_color(u.cls).lightened(0.3))


## Contagion: when an enemy carrying this creature's damage-over-time dies, it jumps to a neighbor.
func _spread_dots(dead: Enemy, by: Unit, reach: float) -> void:
	var dot: Dictionary = dead.dots.get(by.uid, {})
	if dot.is_empty():
		return
	var best: Enemy = null
	var bd := reach
	for e in enemies:
		if e.alive and e != dead:
			var d := e.pos.distance_to(dead.pos)
			if d < bd:
				bd = d
				best = e
	if best != null:
		apply_dot(by, best, float(dot["dps"]), maxf(1.5, float(dot["time"])), int(dot["stacks"]))
		_fx_arc(PackedVector2Array([dead.pos, best.pos]), Game.type_color(by.cls))


func _gain_xp(u: Unit, amount: float) -> void:
	u.xp += amount
	u.live_xp += amount
	var cap := int(econ["level_cap"])
	while u.level < cap and u.live_xp >= Game.xp_to_next(u.level):
		u.live_xp -= Game.xp_to_next(u.level)
		u.level += 1
		if Evolution.tier(u.cd, u.level) > Evolution.tier(u.cd, u.level - 1):
			u.evolution_flash = 2.4
			var form_name := Evolution.form_name(u.cd, u.level)
			toast.emit("{up} %s evolved into %s!" % [u.m["name"], form_name], CreatureFX.color(u.cd))
			if u.deployed:
				_signature(u, u.pos, 42.0, true, 1.6)
				_fx_text(u.pos + Vector2(0, -25), "EVOLVED!", Color.WHITE, 11)
			_log("evolution", {"unit": u.uid, "level": u.level, "form": form_name})
			cue.emit("evolve")
		u.level_flash = 1.5
		toast.emit("{up} %s reached level %d!" % [u.m["name"], u.level], WARN)
		if u.deployed:
			_fx_text(u.pos + Vector2(0, -18), "LEVEL UP", WARN, 10)
			_fx_ring(u.pos, 20.0, WARN, 0.6)
		_log("level_up", {"unit": u.uid, "name": u.m["name"], "level": u.level})
		cue.emit("level_up")


func _begin_attack() -> void:
	_attack_kills = 0


func _end_attack(pos: Vector2) -> void:
	if _attack_kills >= int(econ["multi_kill_min"]):
		var label := {3: "TRIPLE!", 4: "QUAD!"}.get(_attack_kills, "MULTI x%d!" % _attack_kills) as String
		_fx_text(pos + Vector2(0, -20), label, Color("#ff8fd0"), 11)
		_log("multi_kill", {"count": _attack_kills})
	_attack_kills = 0


## Small floating "x1.5" / "x0.5" tag so type matchups are visible in play.
func _type_tag(u: Unit, e: Enemy) -> void:
	if e.tag_cd > 0.0:
		return
	var mult := type_mult_for(u, e.etype)
	if mult > 1.0:
		_fx_text(e.pos + Vector2(0, -8), "x%s" % _fmt_mult(mult), WARN)
	elif mult < 1.0:
		_fx_text(e.pos + Vector2(0, -8), "x%s" % _fmt_mult(mult), DIM)
	else:
		return
	e.tag_cd = 0.8


func _fmt_mult(m: float) -> String:
	return ("%.1f" % m).trim_suffix(".0")


# --- Effects (visual only; use fx_rng so visuals never shift the simulation RNG) ----

func _update_fx(dt: float) -> void:
	var live: Array[Fx] = []
	for f in fx:
		f.time += dt
		if f.time < f.max_time:
			live.append(f)
	fx = live


func _fx_ring(pos: Vector2, radius: float, color: Color, life := 0.3) -> void:
	var f := Fx.new()
	f.kind = "ring"
	f.pos = pos
	f.radius = radius
	f.color = color
	f.max_time = life
	fx.append(f)


func _fx_blast(pos: Vector2, radius: float, color: Color) -> void:
	var f := Fx.new()
	f.kind = "blast"
	f.pos = pos
	f.radius = radius
	f.color = color
	f.max_time = 0.35
	fx.append(f)


func _fx_arc(pts: PackedVector2Array, color: Color, style := "", tier := 0) -> void:
	var jag := PackedVector2Array()
	for i in pts.size():
		if i > 0:
			var a := pts[i - 1]
			var b := pts[i]
			var n := (b - a).orthogonal().normalized()
			for k in [0.33, 0.66]:
				jag.append(a.lerp(b, k) + n * fx_rng.randf_range(-4.0, 4.0))
		jag.append(pts[i])
	var f := Fx.new()
	f.kind = "arc"
	f.style = style
	f.tier = tier
	f.points = jag
	f.color = color
	f.max_time = 0.18
	fx.append(f)


func _fx_text(pos: Vector2, text: String, color: Color, size: int = 7) -> void:
	var f := Fx.new()
	f.kind = "text"
	f.pos = pos
	f.text = text
	f.color = color
	f.size = size
	f.max_time = 0.7 if size <= 7 else 1.1
	fx.append(f)


# --- Summary ----------------------------------------------------------------

func summary() -> Dictionary:
	var rows := []
	for u in units:
		rows.append({"m": u.m, "deployed": u.deployed, "damage": u.damage, "support": u.support, "kills": u.kills, "xp": u.xp})
	return {
		"run_id": run_id,
		"stage": stage,
		"victory": victory,
		"leftover": charge,
		"rows": rows,
		"points": _points_int(),
		"cards": cards_bought,
		"reactions": reaction_counts,
		"mutators": mutator_ids,
		"pressures": pressure_ids,
		"seconds": time,
		"core_hp": core_hp,
		"core_max": core_max,
		"waves_cleared": waves_cleared,
		"waves_total": waves.size(),
	}


## Timing is shared by renderer and simulation; it never changes random rolls.
func windup_duration(u: Unit) -> float:
	return minf(float(u.cd["look"].get("windup", 0.16)), stat_interval(u) * 0.4)


func _release_pose(u: Unit) -> void:
	u.attack_left = 0.55
	u.cooldown = maxf(0.0, stat_interval(u) - windup_duration(u))
	_signature(u, attack_origin(u), 5.0)


func _signature(u: Unit, pos: Vector2, radius: float, active := false, life := 0.4) -> void:
	var f := Fx.new()
	f.kind = "signature"
	f.pos = pos
	f.style = CreatureFX.style(u.cd)
	f.tier = Evolution.tier(u.cd, u.level)
	f.color = CreatureFX.color(u.cd)
	f.radius = radius
	f.active = active
	f.max_time = life
	fx.append(f)


## Gameplay and visuals share the same release cel's mouth, paw, tail or lure position.
func attack_origin(u: Unit, cel := 3) -> Vector2:
	return u.pos + DrawnAnimation.emitter(u.cd, u.level, u.aim, u.visual_scale, cel)
