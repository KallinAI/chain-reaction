extends Node
## Autoload "Game": static data tables (from res://data/*.json), the persistent save,
## and campaign rules that live outside a single stage (XP, salvage, discoveries, results).

const VERSION := "1.0.0"
const GAME_ID := "chain-reaction"
const Perf = preload("res://scripts/performance.gd")
const Schema = preload("res://scripts/creature_schema.gd")
const Evolution = preload("res://scripts/evolution.gd")
const CREATURE_DIR := "res://data/creatures"
const SAVE_PATH := "user://chain-reaction.json"
const SAVE_VERSION := 3
const RARITY_ORDER = Schema.RARITIES
const RARITY_COLORS := {"common": Color("#b9c7c3"), "uncommon": Color("#77d9c6"), "rare": Color("#ffd166"), "legendary": Color("#ff9866"), "epic": Color("#ff8fd0")}

## After each save is written; the browser build uploads it to the cloud copy (scripts/cloud.gd).
signal saved

var types: Dictionary = {}
var type_order: Array = []
var strong_mult := 1.5
var weak_mult := 0.5
## Creatures by id, loaded from data/creatures/*.json with every default filled in.
## (`models` is the same dictionary, kept as the save's term for a creature's design.)
var creatures: Dictionary = {}
var models: Dictionary = {}
## Periodic-table species by atomic number and by playable model ID.
var elements: Dictionary = {}
var elements_by_model: Dictionary = {}
## Problems found while loading creature files; the unit tests fail if this isn't empty.
var creature_errors: Array = []
## The fixed starting trio (tests and dev modes); real new games roll theirs (roll_starters).
var starters: Array = []
var starter_rules: Dictionary = {}
var class_defaults: Dictionary = {}
var enemies: Dictionary = {}
var affixes: Dictionary = {}
## What a region's own enemies and each boss do beyond walking (enemies.json "natives", "bosses").
var natives: Dictionary = {}
var native_traits: Dictionary = {}
var boss_mechs: Dictionary = {}
var waves: Dictionary = {}
var cards: Array = []
var upgrades: Dictionary = {}
var reactions: Dictionary = {}
var mutators: Dictionary = {}
var _reaction_by_pair := {}
var regions: Array = []
var stages: Array = []
var econ: Dictionary = {}
var name_pool: Array = []
var data_hash := ""

var save: Dictionary = {}
## Dev runs (autotest / demo / playtest) turn this off so they never touch the real save
## and write their run logs to user://runs_dev instead of user://runs.
var persist := true
var save_path := SAVE_PATH
var rng := RandomNumberGenerator.new()
var _dev_run_counter := 0


func _ready() -> void:
	rng.randomize()
	# Dev modes must never migrate or overwrite the real save, so decide before loading it.
	for a in OS.get_cmdline_user_args():
		if a in ["--autotest", "--demo"] or a.begins_with("--playtest") or a.begins_with("--screen=") or a.begins_with("--replay=") or a.begins_with("--presentation-test"):
			persist = false
	var started := Time.get_ticks_usec()
	Perf.mark("boot.data")
	_load_data()
	Perf.elapsed("boot.data_ready", started)
	started = Time.get_ticks_usec()
	load_game()
	Perf.elapsed("boot.save_ready", started)


# --- Data -------------------------------------------------------------------

func _read_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file: " + path)
		return {}
	var text := f.get_as_text()
	data_hash = str(hash(data_hash + text))
	var data = JSON.parse_string(text)
	if data == null:
		push_error("Bad JSON in " + path)
		return {}
	return data


func _load_data() -> void:
	data_hash = ""
	var t: Dictionary = _read_json("res://data/types.json")
	types = t["types"]
	type_order = t["order"]
	strong_mult = float(t["strong_mult"])
	weak_mult = float(t["weak_mult"])
	var mach: Dictionary = _read_json("res://data/machines.json")
	starters = mach["starters"]
	starter_rules = mach.get("random_starters", {})
	class_defaults = mach.get("class_defaults", {})
	_load_creatures()
	_load_elements()
	for e in creature_errors:
		push_warning("Creature data: " + e)
	var en: Dictionary = _read_json("res://data/enemies.json")
	enemies = en["kinds"]
	affixes = en["affixes"]
	natives = en.get("natives", {})
	native_traits = natives.get("traits", {})
	boss_mechs = en.get("bosses", {})
	waves = _read_json("res://data/waves.json")
	var c: Dictionary = _read_json("res://data/cards.json")
	cards = c["cards"]
	upgrades = _read_json("res://data/upgrades.json")
	reactions = _read_json("res://data/reactions.json")
	mutators = _read_json("res://data/mutators.json")
	_reaction_by_pair.clear()
	for r in reactions["reactions"]:
		_reaction_by_pair[_pair_key(String(r["pair"][0]), String(r["pair"][1]))] = r
	var s: Dictionary = _read_json("res://data/stages.json")
	regions = s["regions"]
	stages = s["stages"]
	econ = _read_json("res://data/economy.json")
	var n: Dictionary = _read_json("res://data/names.json")
	name_pool = n["names"]


func type_color(id: String) -> Color:
	return Color(String(types[id]["color"]))


func type_name(id: String) -> String:
	return String(types[id]["name"])


## Damage multiplier when a creature of type `attacker` hits an enemy of type `defender`.
func type_mult(attacker: String, defender: String) -> float:
	var t: Dictionary = types.get(attacker, {})
	if defender in t.get("strong", []):
		return strong_mult
	if defender in t.get("weak", []):
		return weak_mult
	return 1.0


## Types that deal bonus damage to `type_id` enemies.
func counters_of(type_id: String) -> Array:
	var out := []
	for t in type_order:
		if type_id in types[t]["strong"]:
			out.append(t)
	return out


## Types that deal reduced damage to `type_id` enemies.
func resisted_by(type_id: String) -> Array:
	var out := []
	for t in type_order:
		if type_id in types[t]["weak"]:
			out.append(t)
	return out


func is_playable_type(type_id: String) -> bool:
	return not models_of_class(type_id).is_empty()


func _load_creatures() -> void:
	creatures = {}
	creature_errors = []
	var dir := DirAccess.open(CREATURE_DIR)
	if dir == null:
		creature_errors.append("%s: folder missing" % CREATURE_DIR)
		return
	var files := Array(dir.get_files()).filter(func(f): return f.ends_with(".json") and not f.begins_with("_"))
	files.sort()
	for f in files:
		var path: String = CREATURE_DIR + "/" + String(f)
		var text := FileAccess.get_file_as_string(path)
		data_hash = str(hash(data_hash + text))
		var json := JSON.new()
		if json.parse(text) != OK:
			creature_errors.append("%s: line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
			continue
		if typeof(json.data) != TYPE_DICTIONARY:
			creature_errors.append("%s: must be a JSON object" % path)
			continue
		var errs := Schema.validate(json.data, path)
		creature_errors.append_array(errs)
		if errs.is_empty():
			creatures[json.data["id"]] = Schema.with_defaults(json.data)
	models = creatures


func _load_elements() -> void:
	elements.clear()
	elements_by_model.clear()
	var entries = _read_json("res://data/elements.json")
	if not entries is Array or entries.size() != 118:
		creature_errors.append("elements.json: expected 118 elements in atomic-number order")
		return
	var symbols := {}
	for number in range(1, 119):
		if not entries[number - 1] is Dictionary:
			creature_errors.append("elements.json: expected an element object at atomic number %d" % number)
			continue
		var entry: Dictionary = entries[number - 1]
		var symbol := String(entry.get("symbol", ""))
		var cls := String(entry.get("class", ""))
		var rarity := String(entry.get("rarity", ""))
		if entry.get("number") != number or symbol.is_empty() or symbols.has(symbol) \
				or not types.has(cls) or not RARITY_ORDER.has(rarity) \
				or String(entry.get("name", "")).is_empty() or String(entry.get("role", "")).is_empty():
			creature_errors.append("elements.json: invalid element at atomic number %d" % number)
			continue
		elements[number] = entry
		symbols[symbol] = true
		var builds: Array = entry.get("models", [])
		for j in builds.size():
			var id := String(builds[j])
			var cd := model(id)
			if cd.is_empty() or elements_by_model.has(id) or cd["class"] != cls or (j == 0 and cd["rarity"] != rarity):
				creature_errors.append("elements.json: invalid model %s for %s" % [id, symbol])
				continue
			elements_by_model[id] = entry
	for id in models:
		if not elements_by_model.has(id):
			creature_errors.append("elements.json: model %s has no element" % id)


func region(id: String) -> Dictionary:
	for r in regions:
		if r["id"] == id:
			return r
	return {}


func region_index(id: String) -> int:
	for i in regions.size():
		if regions[i]["id"] == id:
			return i
	return 0


func stage_by_id(id: String) -> Dictionary:
	for s in stages:
		if s["id"] == id:
			return s
	return {}


## The wave set a stage uses. Region stages take theirs from the region's tier (economy.json
## "tier_waves"); the finale names its own. Pass `tier` to pin it (replays, balance runs).
func wave_key(stage: Dictionary, tier: int = -1) -> String:
	if String(stage.get("region", "")) == "":
		return String(stage["waves"])
	var keys: Array = econ["tier_waves"]
	var t := tier if tier >= 0 else region_tier(String(stage["region"]))
	return String(keys[clampi(t, 0, keys.size() - 1)])


func wave_config(stage: Dictionary, tier: int = -1) -> Dictionary:
	var base: Dictionary = waves[wave_key(stage, tier)]
	if stage.get("boss") != "titan":
		return base
	var patrol := base.duplicate()
	var first := (tier if tier >= 0 else region_tier(String(stage["region"]))) == 0 and not stage.has("requires")
	patrol["count"] = base["opening_count"] if first else base["patrol_count"]
	return patrol


## Enemy health for the Nth region started (economy.json "tier_hp"). The wave sets only change every
## few regions; this gives every region its own step.
func tier_hp(tier: int) -> float:
	var steps: Array = econ.get("tier_hp", [])
	return float(steps[clampi(tier, 0, steps.size() - 1)]) if not steps.is_empty() else 1.0


## The first wave whose natives carry their region's trait, by the wave set's ring.
func native_from(ring: int) -> int:
	return int((natives.get("from", {}) as Dictionary).get(str(ring), 1))



## The ring (1-3) of the wave set a stage uses now; it sets how many conditions roll and the opening
## Charge. 0 for the finale.
func stage_ring(stage: Dictionary, tier: int = -1) -> int:
	return int(wave_config(stage, tier).get("ring", 1))


## The element type of a stage's region ("" for the finale, which mixes every type).
func stage_type(stage: Dictionary) -> String:
	if String(stage.get("region", "")) == "":
		return ""
	return String(region(String(stage["region"])).get("type", ""))


func stage_color(stage: Dictionary) -> Color:
	var t := stage_type(stage)
	return type_color(t) if t != "" else Color("#ffd166")


func stage_place(stage: Dictionary) -> String:
	if String(stage.get("region", "")) == "":
		return "Crash Site"
	return String(region(String(stage["region"])).get("name", ""))


# --- Campaign: one region at a time -------------------------------------------
# You pick a direction, clear that region's 6 stages in order, then pick the next. A region joins
# save["route"] when one of its stages is first cleared; its tier (how many regions came before it)
# picks its wave set. Cleared stages can always be replayed.

func region_stages(rid: String) -> Array:
	return stages.filter(func(s): return String(s.get("region", "")) == rid)


func region_cleared(rid: String) -> int:
	var cleared: Dictionary = save.get("cleared", {})
	return region_stages(rid).filter(func(s): return cleared.has(s["id"])).size()


func region_complete(rid: String) -> bool:
	return save.get("cleared", {}).has(rid + "3b")


func regions_completed() -> int:
	return regions.filter(func(r): return region_complete(String(r["id"]))).size()


## The region you're partway through, or "" when you're free to pick a direction.
func current_region() -> String:
	for rid in save.get("route", []):
		if not region_complete(String(rid)):
			return String(rid)
	return ""


## How many regions were finished before this one was started (a region not started yet would be
## started now). 0 is the first region.
func region_tier(rid: String) -> int:
	var route: Array = save.get("route", [])
	var i := route.find(rid)
	return i if i >= 0 else regions_completed()


## The next uncleared stage in the active region, otherwise a new direction the squad counters.
## Once every region is secured, point to the beacon (or its replay after the campaign ends).
func recommended_stage() -> Dictionary:
	var cur := current_region()
	if cur != "":
		for st in region_stages(cur):
			if not save.get("cleared", {}).has(st["id"]) and stage_unlocked(st):
				return st
	if regions_completed() >= regions.size():
		return stage_by_id("beacon")
	var best := {}
	var best_score := -INF
	for r in regions:
		if region_complete(String(r["id"])):
			continue
		var score := 0.0
		for m in bench_machines():
			score += type_mult(String(m["type"]), String(r["type"]))
		# A direction begun before the route existed resumes at its next stage, not its cleared opener.
		var first: Array = region_stages(String(r["id"])).filter(func(s): return not save.get("cleared", {}).has(s["id"]) and stage_unlocked(s))
		if not first.is_empty() and score > best_score:
			best_score = score
			best = first[0]
	return best


## Each region is a chain of 6 stages ("requires" the previous one). While a region is in progress,
## the others stay locked; the finale needs every region.
func stage_unlocked(stage: Dictionary) -> bool:
	var cleared: Dictionary = save.get("cleared", {})
	if cleared.has(stage["id"]):
		return true
	if stage.get("finale", false):
		return regions_completed() >= regions.size()
	var req := String(stage.get("requires", ""))
	if req != "" and not cleared.has(req):
		return false
	var cur := current_region()
	return cur == "" or cur == String(stage["region"])


func defense_contact(stage: Dictionary) -> String:
	if stage.get("mastery", false):
		return "LOOKOUT  /  Two paths. Keep both covered until the Behemoth falls."
	if stage.get("boss_stage", false):
		return "LOOKOUT  /  The Warden is guarding a core. Keep it away from the reactor."
	return ""


func unlock_hint(stage: Dictionary) -> String:
	if stage.get("finale", false):
		return "Secure all 8 regions to power the beacon (%d/8)." % regions_completed()
	var req := String(stage.get("requires", ""))
	if req != "" and not save.get("cleared", {}).has(req):
		return "Clear %s first." % stage_by_id(req).get("name", req)
	var cur := current_region()
	if cur != "" and cur != String(stage.get("region", "")):
		return "Finish %s first (%d/%d stages)." % [region(cur)["name"], region_cleared(cur), region_stages(cur).size()]
	return ""


func has_mastery(type_id: String) -> bool:
	return (save.get("mastery", {}) as Dictionary).has(type_id)


# --- Reactions and conditions -------------------------------------------------

static func _pair_key(a: String, b: String) -> String:
	return a + "+" + b if a < b else b + "+" + a


func reaction_for(a: String, b: String) -> Dictionary:
	return _reaction_by_pair.get(_pair_key(a, b), {})


## Reactions a squad with these classes can trigger.
func reactions_for(classes: Array) -> Array:
	var out := []
	for r in reactions["reactions"]:
		if classes.has(r["pair"][0]) and classes.has(r["pair"][1]):
			out.append(r)
	return out


func mutator(id: String) -> Dictionary:
	for m in mutators["mutators"]:
		if m["id"] == id:
			return m
	for m in pressures():
		if m["id"] == id:
			return m
	return {}


## Conditions a player can add to a defense for more XP and salvage (mutators.json "pressures").
func pressures() -> Array:
	return mutators.get("pressures", [])


func pressure_bonus(ids: Array) -> float:
	var total := 0.0
	for id in ids:
		total += float(mutator(String(id)).get("bonus", 0.0))
	return total


## Pressures open once the squad has won a defense, so a new game's first launch stays simple.
func pressures_open() -> bool:
	return not (save.get("cleared", {}) as Dictionary).is_empty()


## The most pressures a stage has been won under.
func pressure_best(stage_id: String) -> int:
	return int((save.get("pressure", {}) as Dictionary).get(stage_id, 0))


## The conditions for one run of a stage, decided by the run's seed (and the wave set's ring).
func roll_mutators(stage: Dictionary, seed_value: int, tier: int = -1) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 31 + hash(String(stage["id"]))
	var range_n: Array = mutators["per_ring"].get(str(stage_ring(stage, tier)), [0, 1])
	var n := r.randi_range(int(range_n[0]), int(range_n[1]))
	var pool: Array = (mutators["mutators"] as Array).duplicate()
	var out := []
	for i in n:
		if pool.is_empty():
			break
		var idx := r.randi() % pool.size()
		out.append(String(pool[idx]["id"]))
		pool.remove_at(idx)
	return out


func cores() -> int:
	return (save.get("cores", {}) as Dictionary).size()


func has_core(type_id: String) -> bool:
	return (save.get("cores", {}) as Dictionary).has(type_id)


# --- Creatures ("models": the unique creatures inside each class) -----------

func model(id: String) -> Dictionary:
	return models.get(id, {})


func element_for_model(id: String) -> Dictionary:
	return elements_by_model.get(id, {})


func element_symbol(id: String) -> String:
	return String(element_for_model(id).get("symbol", id))


func model_name(id: String) -> String:
	return String(models.get(id, {}).get("name", id))


func form_name(id: String, level: int) -> String:
	return Evolution.form_name(model(id), level)


## A class's creatures, commonest first, then by id (a stable order for the field guide).
func models_of_class(cls: String) -> Array:
	var out := []
	for id in models:
		if models[id]["class"] == cls:
			out.append(id)
	out.sort_custom(func(a, b):
		var ra := RARITY_ORDER.find(models[a]["rarity"])
		var rb := RARITY_ORDER.find(models[b]["rarity"])
		return ra < rb if ra != rb else String(a) < String(b))
	return out


## Primary builds of every species in a class (the first build of each element), common first.
func guide_species(cls: String) -> Array:
	return models_of_class(cls).filter(func(id): return String(element_for_model(id).get("models", [id])[0]) == id)


func guide_met_count(ids: Array) -> int:
	var count := 0
	for id in ids:
		var builds: Array = element_for_model(id).get("models", [id])
		if builds.any(func(build): return has_met(build)):
			count += 1
	return count


## Level-1 stat text with icon tokens for a creature, e.g. "{dmg}26  {rate}0.6/s  {range}70".
func creature_summary(cd: Dictionary) -> String:
	var st: Dictionary = cd["stats"]
	var atk: Dictionary = cd["attack"]
	var parts := []
	if String(atk["delivery"]) == "beam":
		var top := float(atk["ramp_max"])
		parts.append("{dmg}%d/s%s" % [int(st["damage"]), (" to x%s" % str(snappedf(top, 0.1)).trim_suffix(".0")) if top > 1.0 else ""])
	else:
		var n := int(atk["targets"])
		parts.append("{dmg}%d%s" % [int(st["damage"]), (" x%d" % n) if n > 1 else ""])
		parts.append("{rate}%.1f/s" % float(st["rate"]))
	parts.append("{range}%d" % int(st["range"]))
	return "  ".join(parts)


## How a creature attacks, in a few words: delivery, then effects and passives ("bolt, splash, burst on kill").
func creature_traits(cd: Dictionary) -> String:
	var out := [String(cd["attack"]["delivery"])]
	for e in cd["attack"]["effects"]:
		var n := String(e["type"]).replace("_", " ")
		if not out.has(n):
			out.append(n)
	for p in cd.get("passives", []):
		out.append(String(p["type"]))
	return ", ".join(out)


func default_model(cls: String) -> String:
	var preferred := String(class_defaults.get(cls, ""))
	if models.has(preferred):
		return preferred
	var ids := models_of_class(cls)
	return ids[0] if not ids.is_empty() else ""


func rarity_color(r: String) -> Color:
	return RARITY_COLORS.get(r, Color.WHITE)


# --- Save -------------------------------------------------------------------

func has_save() -> bool:
	return not save.is_empty() and not (save.get("machines", []) as Array).is_empty()


func load_game() -> void:
	save = {}
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or data.get("game") != GAME_ID:
		push_warning("Unrecognized save file.")
		return
	save = data
	_normalize()


## JSON stores every number as a float; put the ints back.
func _normalize() -> void:
	for key in ["version", "next_id", "total_stages", "run_counter"]:
		save[key] = int(save.get(key, 0))
	for m in save.get("machines", []):
		for key in ["id", "level", "kills", "stages_cleared", "mvps", "deployments"]:
			m[key] = int(m.get(key, 0))
		if int(save.get("version", 1)) >= 2 and not models.has(String(m.get("model", ""))) and default_model(String(m["type"])) != "":
			m["model"] = default_model(String(m["type"]))
		if models.has(String(m.get("model", ""))):
			m["element"] = element_symbol(String(m["model"]))
		m["xp"] = float(m.get("xp", 0.0))
		m["damage"] = float(m.get("damage", 0.0))
		# Banked XP past this level's need (e.g. after an XP curve change) becomes levels.
		add_xp(m, 0.0)
	var bench := []
	for id in save.get("bench", []):
		bench.append(int(id))
	save["bench"] = bench
	var pts: Dictionary = save.get("points", {})
	for t in type_order:
		pts[t] = int(pts.get(t, 0))
	save["points"] = pts
	if not save.has("cleared"):
		save["cleared"] = {}
	if not save.has("cores"):
		save["cores"] = {}
	if not save.has("mastery"):
		save["mastery"] = {}
	if not save.has("log"):
		save["log"] = []
	save["route"] = save.get("route", [])
	# Best reactor health left after each won stage, in percent; the leaderboard score rewards it.
	var best: Dictionary = save.get("best", {})
	for id in best:
		best[id] = int(best[id])
	save["best"] = best
	# Removed creature files must not leave an unusable reveal blocking the map.
	save["finds"] = (save.get("finds", []) as Array).filter(func(f): return models.has(String(f.get("model", ""))))
	for find in save["finds"]:
		save["met"][String(find["model"])] = true
	for m in save.get("machines", []):
		var mid := String(m.get("model", ""))
		if models.has(mid):
			save["met"][mid] = true


func save_game() -> void:
	if persist and _write_save():
		saved.emit()


func _write_save() -> bool:
	if not persist:
		return false
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_error("Could not write save: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(save, "\t"))
	return true


func save_text() -> String:
	return JSON.stringify(save)


## Replaces this save with one from the cloud. Not a new save, so it isn't uploaded back.
func adopt_save(text: String) -> bool:
	var data = _parse_quietly(text)
	if typeof(data) != TYPE_DICTIONARY or data.get("game") != GAME_ID or not data.get("machines") is Array or data.machines.is_empty():
		return false
	save = data
	_normalize()
	_write_save()
	return true


## Cloud text can be anything, so a bad parse is a normal result, not an engine error.
func _parse_quietly(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


func save_summary(text: String) -> String:
	var data = _parse_quietly(text)
	if typeof(data) != TYPE_DICTIONARY:
		return "no progress"
	return "%d stages cleared, %d creatures" % [(data.get("cleared", {}) as Dictionary).size(), (data.get("machines", []) as Array).size()]


## Random companions for a new game, by machines.json "random_starters": `count` creatures of the
## configured pool and rarities, each of a different class if `distinct_classes`, with at most `max_support`
## support (aura) creatures and at most `max_late_bloomers` of the `late_bloomers` (creatures that
## can't carry an early stage). Without rules, the fixed "starters" list.
func roll_starters() -> Array:
	if starter_rules.is_empty():
		return starters.duplicate()
	var rarities: Array = starter_rules.get("rarities", ["common"])
	var eligible: Array = starter_rules.get("pool", models.keys())
	var pool := eligible.filter(func(id): return models.has(id) and rarities.has(String(models[id]["rarity"])))
	var count := int(starter_rules.get("count", 3))
	for attempt in 50:
		for i in range(pool.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = pool[i]
			pool[i] = pool[j]
			pool[j] = tmp
		var picks := []
		var classes := []
		var support := 0
		var late := 0
		var bloomers: Array = starter_rules.get("late_bloomers", [])
		for id in pool:
			var cd: Dictionary = models[id]
			var is_support := (cd["passives"] as Array).any(func(p): return String(p.get("type", "")) == "aura")
			var is_late := bloomers.has(String(id))
			if bool(starter_rules.get("distinct_classes", true)) and classes.has(cd["class"]):
				continue
			if is_support and support >= int(starter_rules.get("max_support", 1)):
				continue
			if is_late and late >= int(starter_rules.get("max_late_bloomers", 99)):
				continue
			if count > 1 and picks.size() == count - 1 and reactions_for(classes + [cd["class"]]).is_empty():
				continue
			picks.append(String(id))
			classes.append(cd["class"])
			support += 1 if is_support else 0
			late += 1 if is_late else 0
			if picks.size() == count:
				return picks
	return starters.duplicate()


## `picks`: the starting creatures (from roll_starters); empty uses the fixed "starters" list.
func new_game(starter_names: Array, picks: Array = []) -> void:
	var trio: Array = picks if not picks.is_empty() else starters
	var pts := {}
	for t in type_order:
		pts[t] = 0
	save = {
		"version": SAVE_VERSION,
		"game": GAME_ID,
		"next_id": 1,
		"machines": [],
		"bench": [],
		"cleared": {},
		"total_stages": 0,
		"run_counter": 0,
		"points": pts,
		"cores": {},
		"mastery": {},
		"route": [],
		"met": {},
		"best": {},
		"finds": [],
		"log": [],
	}
	for i in trio.size():
		var m := make_machine(String(trio[i]), String(starter_names[i]))
		save["machines"].append(m)
		save["bench"].append(m["id"])
		save["met"][String(trio[i])] = true
	var companions := String(starter_names[0])
	if starter_names.size() > 1:
		companions = "%s and %s" % [", ".join(starter_names.slice(0, -1)), starter_names[-1]]
	add_log("The relay at the center of the valley has gone dark. %s have joined the watch. We need one core from each region to light the Beacon again." % companions)
	save_game()


func add_log(text: String) -> void:
	var log_lines: Array = save.get("log", [])
	log_lines.append(text)
	save["log"] = log_lines


# --- Owned creatures (stored as "machines" in the save) ------------------------

func make_machine(model_id: String, mname: String) -> Dictionary:
	var md: Dictionary = models[model_id]
	var m := {
		"id": int(save["next_id"]),
		"name": mname,
		"type": String(md["class"]),
		"model": model_id,
		"element": element_symbol(model_id),
		"level": 1,
		"xp": 0.0,
		"kills": 0,
		"damage": 0.0,
		"stages_cleared": 0,
		"mvps": 0,
		"deployments": 0,
	}
	save["next_id"] = int(save["next_id"]) + 1
	return m


func machine_by_id(id: int) -> Dictionary:
	for m in save.get("machines", []):
		if int(m["id"]) == id:
			return m
	return {}


func bench_machines() -> Array:
	var out := []
	for id in save.get("bench", []):
		var m := machine_by_id(int(id))
		if not m.is_empty():
			out.append(m)
	return out


func owned_count(model_id: String) -> int:
	var n := 0
	for m in save.get("machines", []):
		if m.get("model", "") == model_id:
			n += 1
	return n


func random_names(count: int) -> Array:
	var used := {}
	for m in save.get("machines", []):
		used[m["name"]] = true
	var pool := name_pool.filter(func(n): return not used.has(n))
	pool.shuffle()
	var out := []
	for i in count:
		out.append(pool[i] if i < pool.size() else "Unit-%d" % rng.randi_range(100, 999))
	return out


func xp_to_next(level: int) -> float:
	return Evolution.xp_to_next(econ, level)


## How many creatures a squad brings into a stage (economy.json "bench_size").
func bench_size() -> int:
	return int(econ.get("bench_size", 6))


func xp_fraction(m: Dictionary) -> float:
	return 1.0 if int(m.level) >= int(econ.level_cap) else float(m.xp) / xp_to_next(int(m.level))


func xp_progress(m: Dictionary) -> String:
	if int(m.level) >= int(econ.level_cap):
		return "MAX"
	return "%d/%d XP" % [floori(float(m.xp)), ceili(xp_to_next(int(m.level)))]


func level_growth(level: int) -> float:
	return Evolution.level_growth(econ, level)


func add_xp(m: Dictionary, amount: float) -> int:
	return Evolution.add_xp(econ, m, amount)


# --- Salvage ----------------------------------------------------------------

## Salvage of one element. Banked from cleared waves; it attracts extra recruits.
func points(type_id: String) -> int:
	return int((save.get("points", {}) as Dictionary).get(type_id, 0))


const PREFS_PATH := "user://prefs.cfg"
var _defense_sound := -1


## Sound in defenses. A device preference.
func defense_sound() -> bool:
	if _defense_sound < 0:
		_defense_sound = 1
		var cf := ConfigFile.new()
		if persist and cf.load(PREFS_PATH) == OK:
			_defense_sound = 1 if bool(cf.get_value("defense", "sound", true)) else 0
	return _defense_sound == 1


func set_defense_sound(on: bool) -> void:
	_defense_sound = 1 if on else 0
	if persist:
		var cf := ConfigFile.new()
		cf.load(PREFS_PATH)
		cf.set_value("defense", "sound", on)
		cf.save(PREFS_PATH)


## A win attracts one new companion from the local habitat or the roaming pool.
## The guide can spend regional salvage for another encounter with the same odds.
func candidates(rid: String) -> Array:
	var available := []
	var local := String(region(rid).get("type", ""))
	if local == "":
		return available
	var clears := region_cleared(rid)
	var pending: Array = save.finds.map(func(f): return f.model)
	for id in models:
		var cd: Dictionary = models[id]
		if cd["class"] != local and not is_roaming(cd.rarity):
			continue
		if clears >= rarity_gate(cd.rarity) and owned_count(id) == 0 and not pending.has(id):
			available.append(id)
	return available


func meet_creature(rid: String, stage_id := "") -> Dictionary:
	var pools := {}
	for id in candidates(rid):
		var rarity: String = models[id].rarity
		if not pools.has(rarity):
			pools[rarity] = []
		pools[rarity].append(id)
	if pools.is_empty():
		return {}
	var weights := PackedFloat32Array()
	for rarity in pools:
		weights.append(econ.recruitment.weights[rarity])
	var pool: Array = pools[pools.keys()[rng.rand_weighted(weights)]]
	var pick: String = pool[rng.randi_range(0, pool.size() - 1)]
	var find := {"model": pick, "region": rid, "stage": stage_id, "new": not has_met(pick)}
	save.met[pick] = true
	save.finds.append(find)
	return find


func recruit_cost() -> int:
	return int(econ.recruitment.salvage)


func recruit(rid: String) -> bool:
	var cls := String(region(rid).get("type", ""))
	if cls.is_empty() or points(cls) < recruit_cost() or not pending_find().is_empty():
		return false
	if meet_creature(rid).is_empty():
		return false
	save.points[cls] = points(cls) - recruit_cost()
	save_game()
	return true


func _stage_order(stage: Dictionary) -> int:
	return int(stage.get("ring", 0)) * 2 + (1 if String(stage["id"]).ends_with("b") else 0)


## Regional species for the local guide counts. Roaming creatures count in the full guide.
func region_residents(rid: String) -> Array:
	return guide_species(String(region(rid).get("type", ""))).filter(func(id): return not is_roaming(String(model(id)["rarity"])))


func is_roaming(rarity: String) -> bool:
	return rarity == "rare" or rarity == "legendary"


func rarity_gate(rarity: String) -> int:
	return int(econ.recruitment.open_after.get(rarity, 99))


## Region associated with the build's class, also used if an old find has no region.
func homes_of(model_id: String) -> Array:
	var cls := String(model(model_id).get("class", ""))
	return regions.filter(func(r): return String(r["type"]) == cls).map(func(r): return String(r["id"]))


func has_met(model_id: String) -> bool:
	return (save.get("met", {}) as Dictionary).has(model_id)


## The next saved reveal: {"model", "region", "stage", "new"}; legacy finds may have no stage.
func pending_find() -> Dictionary:
	var finds: Array = save.get("finds", [])
	return finds[0] if not finds.is_empty() else {}


## Keeps the pending find under a name, at level 1. It joins the squad if there's room.
func befriend(mname: String) -> Dictionary:
	var find := pending_find()
	if find.is_empty():
		return {}
	var model_id := String(find["model"])
	var m := make_machine(model_id, mname)
	save["machines"].append(m)
	if (save["bench"] as Array).size() < bench_size():
		save["bench"].append(m["id"])
	save["finds"].pop_front()
	add_log("Met %s, a %s, in %s. %s" % [mname, model_name(model_id), region(String(find["region"])).get("name", ""), String(models[model_id]["desc"])])
	save_game()
	return m


func let_go() -> void:
	if not pending_find().is_empty():
		save["finds"].pop_front()
	save_game()


# --- Runs and logs ----------------------------------------------------------

func runs_dir() -> String:
	return "user://runs" if persist else "user://runs_dev"


func next_run_id() -> String:
	if not persist:
		# Unique across dev processes so logs from different test runs never share an id.
		_dev_run_counter += 1
		return "D-%s%02d" % [Time.get_time_string_from_system().replace(":", ""), _dev_run_counter]
	save["run_counter"] = int(save.get("run_counter", 0)) + 1
	save_game()
	return "R-%04d" % int(save["run_counter"])


# --- Stage results ----------------------------------------------------------

## Applies a finished battle's summary to the save and returns what the results screen shows.
func apply_results(sum: Dictionary) -> Dictionary:
	var stage: Dictionary = sum["stage"]
	var victory: bool = sum["victory"]
	var rows: Array = sum["rows"]
	var leftover := int(sum["leftover"])
	var share := float(leftover) * float(econ["leftover_xp_per_charge"]) / maxf(1.0, rows.size())

	var mvp_idx := -1
	var best := 0.0
	for i in rows.size():
		if rows[i]["deployed"] and float(rows[i]["damage"]) > best:
			best = float(rows[i]["damage"])
			mvp_idx = i

	# A shorter patrol still needs to prepare the squad for the full Warden fight.
	var training := 1.0
	if victory and stage.get("boss") == "titan":
		training = float(waves[wave_key(stage)]["count"]) / float(wave_config(stage)["count"])
	var out_rows := []
	for i in rows.size():
		var r: Dictionary = rows[i]
		var m: Dictionary = r["m"]
		var before := int(m["level"])
		var xp := (float(r["xp"]) + share) * training
		var gained := add_xp(m, xp)
		m["kills"] = int(m["kills"]) + int(r["kills"])
		m["damage"] = float(m["damage"]) + float(r["damage"])
		if r["deployed"]:
			m["deployments"] = int(m["deployments"]) + 1
			if victory:
				m["stages_cleared"] = int(m["stages_cleared"]) + 1
		if i == mvp_idx:
			m["mvps"] = int(m["mvps"]) + 1
		out_rows.append({
			"m": m,
			"level_before": before,
			"levels_gained": gained,
			"xp": xp,
			"damage": float(r["damage"]),
			"kills": int(r["kills"]),
			"deployed": r["deployed"],
			"mvp": i == mvp_idx,
		})

	var earned: Dictionary = sum["points"]
	var pts: Dictionary = save["points"]
	for t in earned:
		pts[t] = int(pts.get(t, 0)) + int(earned[t])

	save["total_stages"] = int(save["total_stages"]) + 1
	var first_clear := false
	if victory and not save["cleared"].has(stage["id"]):
		first_clear = true
		save["cleared"][stage["id"]] = true
		add_log("%s cleared. Defenses won: %d/%d." % [stage.name, save.cleared.size(), stages.size()])
		var rid := String(stage.get("region", ""))
		if rid != "" and not (save.get("route", []) as Array).has(rid):
			save["route"] = save.get("route", []) + [rid]
		if rid != "" and region_complete(rid):
			add_log("%s is secured (%d/8). Choose the next direction." % [region(rid)["name"], regions_completed()])
	if victory:
		var health := clampi(roundi(100.0 * float(sum["core_hp"]) / maxf(1.0, float(sum["core_max"]))), 0, 100)
		save["best"][stage["id"]] = maxi(int(save["best"].get(stage["id"], 0)), health)
	var core := ""
	if victory and stage.get("boss_stage", false) and not has_core(stage_type(stage)):
		core = stage_type(stage)
		save["cores"][core] = true
	var ending: bool = victory and stage.get("finale", false) and first_clear
	var mastery := ""
	if victory and stage.get("mastery", false) and not has_mastery(stage_type(stage)):
		mastery = stage_type(stage)
		save["mastery"][mastery] = true
	var discovery := {}
	if victory:
		var home := String(stage.get("region", ""))
		if home.is_empty():
			var choices := regions.filter(func(r): return not candidates(r.id).is_empty())
			if not choices.is_empty():
				home = choices[rng.randi_range(0, choices.size() - 1)].id
		discovery = meet_creature(home, stage.id)
	var used: Array = sum.get("pressures", [])
	if victory and not used.is_empty():
		if not save.has("pressure"):
			save["pressure"] = {}
		save["pressure"][stage["id"]] = maxi(pressure_best(String(stage["id"])), used.size())

	save_game()
	return {
		"run_id": sum.get("run_id", ""),
		"stage": stage,
		"victory": victory,
		"rows": out_rows,
		"leftover": leftover,
		"leftover_share": share,
		"points": earned,
		"cards": sum.get("cards", []),
		"first_clear": first_clear,
		"core": core,
		"mastery": mastery,
		"ending": ending,
		"discovery": discovery,
		"reactions": sum.get("reactions", {}),
		"mutators": sum.get("mutators", []),
		"pressures": used,
		"core_hp": sum["core_hp"],
		"core_max": sum["core_max"],
		"waves_cleared": sum["waves_cleared"],
		"waves_total": sum["waves_total"],
	}


# --- Daily defense ----------------------------------------------------------
# One stage a day with the same seed, squad and conditions for everyone (economy.json "daily"). It
# costs nothing and changes nothing in the campaign: only the day's best score is kept.

func daily_key(unix: int = -1) -> String:
	var d := Time.get_date_dict_from_unix_time(unix if unix >= 0 else int(Time.get_unix_time_from_system()))
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


func daily_spec(key: String) -> Dictionary:
	var cfg: Dictionary = econ["daily"]
	var r := RandomNumberGenerator.new()
	r.seed = hash("daily:" + key)
	var pool := stages.filter(func(s): return String(s.get("region", "")) != "" and not s.get("boss_stage", false))
	var stage: Dictionary = pool[r.randi() % pool.size()]
	var tiers: Array = cfg["tiers"]
	var tier := r.randi_range(int(tiers[0]), int(tiers[1]))
	var level := int(cfg["level_base"]) + int(cfg["level_per_tier"]) * tier
	var ids := models.keys()
	ids.sort()
	var counters := counters_of(stage_type(stage))
	var per_class := {}
	var bench := []
	while bench.size() < int(cfg["squad"]) and not ids.is_empty():
		# Each native type has two counters. Issue one of each before filling the other slots.
		var eligible := ids
		if bench.size() < counters.size():
			var counter: String = counters[bench.size()]
			eligible = ids.filter(func(id): return models[id]["class"] == counter)
		var id := String(eligible[r.randi() % eligible.size()])
		ids.erase(id)
		var cls := String(models[id]["class"])
		if int(per_class.get(cls, 0)) >= int(cfg["per_class"]):
			continue
		per_class[cls] = int(per_class.get(cls, 0)) + 1
		bench.append({"id": -1 - bench.size(), "name": model_name(id), "type": cls, "model": id, "element": element_symbol(id),
			"level": level, "xp": 0.0, "kills": 0, "damage": 0.0, "stages_cleared": 0, "mvps": 0, "deployments": 0})
	var choices: Array = pressures().map(func(p): return String(p["id"]))
	var picked := []
	var count: Array = cfg["pressures"]
	for i in r.randi_range(int(count[0]), int(count[1])):
		if not choices.is_empty():
			picked.append(choices.pop_at(r.randi() % choices.size()))
	return {"key": key, "stage": String(stage["id"]), "tier": tier, "seed": (r.randi() % 2000000000) + 1, "level": level,
		"bench": bench, "pressures": picked}


## Skill only: waves held, reactor health, Charge left unspent and pace. Nothing carries in from the save.
func daily_score(sum: Dictionary) -> int:
	var s: Dictionary = econ["daily"]["score"]
	var score := int(sum["waves_cleared"]) * int(s["wave"])
	if sum["victory"]:
		score += int(s["win"])
		score += roundi(float(s["core"]) * float(sum["core_hp"]) / maxf(1.0, float(sum["core_max"])))
		score += mini(int(sum["leftover"]), int(s["charge_cap"]))
		var par := float(s["par_per_wave"]) * float(sum["waves_total"])
		score += roundi(float(s["pace"]) * clampf(1.0 - float(sum.get("seconds", par)) / par, 0.0, 1.0))
	return score


func daily_best(key: String) -> int:
	var d: Dictionary = save.get("daily", {})
	return int(d.get("best", 0)) if String(d.get("key", "")) == key else 0


## Records a finished daily run and returns what the results screen shows. Creatures gain nothing.
func apply_daily(sum: Dictionary, key: String) -> Dictionary:
	var score := daily_score(sum)
	var before := daily_best(key)
	var d: Dictionary = save.get("daily", {})
	var tries := int(d.get("tries", 0)) + 1 if String(d.get("key", "")) == key else 1
	var days := int(d.get("days", 0)) + (0 if String(d.get("key", "")) == key else 1)
	save["daily"] = {"key": key, "best": maxi(before, score), "tries": tries, "days": days}
	save_game()
	var mvp_idx := -1
	var top := 0.0
	var rows: Array = sum["rows"]
	for i in rows.size():
		if rows[i]["deployed"] and float(rows[i]["damage"]) > top:
			top = float(rows[i]["damage"])
			mvp_idx = i
	var out_rows := []
	for i in rows.size():
		var r: Dictionary = rows[i]
		out_rows.append({"m": r["m"], "level_before": int(r["m"]["level"]), "levels_gained": 0, "xp": 0.0, "damage": float(r["damage"]),
			"kills": int(r["kills"]), "deployed": r["deployed"], "mvp": i == mvp_idx})
	return {
		"run_id": sum.get("run_id", ""), "stage": sum["stage"], "victory": sum["victory"], "rows": out_rows,
		"leftover": int(sum["leftover"]), "leftover_share": 0.0, "points": {}, "cards": sum.get("cards", []),
		"first_clear": false, "core": "", "mastery": "", "ending": false, "discovery": {},
		"reactions": sum.get("reactions", {}), "mutators": sum.get("mutators", []), "pressures": sum.get("pressures", []),
		"core_hp": sum["core_hp"], "core_max": sum["core_max"], "waves_cleared": sum["waves_cleared"],
		"waves_total": sum["waves_total"], "refund": 0, "refund_kind": "cells",
		"daily": {"key": key, "score": score, "best": maxi(before, score), "improved": score > before, "tries": tries},
	}
