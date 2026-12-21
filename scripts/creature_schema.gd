extends RefCounted
## The creature data format: every building block, its parameters and defaults, plus validation.
## The authoring guide (docs/CREATURES.md) documents exactly these tables.
## Creature files live in data/creatures/<id>.json; files starting with "_" are ignored.

const CLASSES := ["alkali", "alkaline", "transition", "metalloid", "carbon", "halogen", "noble", "radioactive"]
const RARITIES := ["common", "uncommon", "rare", "legendary"]
const Evolution = preload("res://scripts/evolution.gd")
const TARGETING := ["first", "last", "strong", "weak"]

## Base stats. Numbers here are level-1 values.
const STATS := {
	"damage": 10.0,       # per hit; per second for beams
	"rate": 1.0,          # attacks per second (beams ignore it)
	"range": 70.0,        # pixels (a map tile is 20)
	"crit": 0.0,          # extra crit chance on top of the 5% base
	"crit_mult": 2.0,     # crit damage multiplier
	"armor_pierce": false,
}

## How the attack reaches enemies, with that delivery's own parameters.
const DELIVERIES := {
	"bolt": {"speed": 180.0},                                       # homing projectile
	"lob": {"speed": 150.0},                                        # lands where the target is heading; can miss
	"chain": {"jumps": 3, "jump_range": 46.0, "jump_range_on_shred": 0.0, "falloff": 0.75},     # instant arc that jumps between enemies
	"beam": {"ramp_rate": 0.0, "ramp_max": 1.0, "keep_ramp": 0},    # continuous; damage is per second
	"pulse": {},                                                    # hits everything in range at once
	"line": {"speed": 280.0, "pierce": 1, "spread": 10.0, "reach": 1.25},  # straight shard that passes through enemies
}
const ATTACK_COMMON := {"targets": 1, "targeting": "first"}

## Effects an attack can carry. Every effect also accepts EFFECT_COMMON.
const EFFECTS := {
	"splash": {"radius": 24.0, "mult": 0.6, "carry_effects": true, "full_ramp_only": false},
	"dot": {"dps": 4.0, "time": 3.0, "stacks": 1, "kind": "acid"},
	"slow": {"amount": 0.3, "time": 1.5},
	"stun": {"time": 0.5},
	"shred": {"armor": 1.0},
	"mark": {"amount": 0.15, "time": 3.0, "spread": 0},
	"tracer": {"amount": 0.15, "time": 2.0},
	"knockback": {"distance": 20.0},
	"execute": {"threshold": 0.1},
	"bonus": {"vs": "elite", "mult": 1.5},
	"field": {"dps": 5.0, "time": 3.0, "radius": 20.0, "kind": "rad"},
	"fallout": {"damage": 10.0, "radius": 26.0, "field_dps": 0.0},
	"burst_on_kill": {"mult": 0.5, "radius": 24.0, "scale_with_ramp": false},
	"charge_on_kill": {"amount": 1},
	"contagion": {"range": 40.0},
	"cluster": {"count": 4, "mult": 0.5, "radius": 18.0},
	"nova": {"mult": 0.7, "radius": 0.0},
	"lance": {"mult": 0.5},
}
const EFFECT_COMMON := {"every": 0, "chance": 1.0, "primary_only": false}
## Effects applied to each enemy an attack hits (the rest act once per attack or on kills).
const PER_TARGET := ["dot", "slow", "stun", "shred", "mark", "tracer", "knockback", "execute"]
const BONUS_VS := ["elite", "boss", "armored", "shielded", "slowed", "stunned", "marked", "burning", "full_hp"]
const KINDS := ["acid", "burn", "rad", "fire"]

## Active abilities: who they hit, plus a list of effects.
const ACTIVE := {"name": "", "desc": "", "cost": 12, "cooldown": 18.0, "target": "self", "radius": 40.0, "duration": 6.0}
const ACTIVE_TARGETS := ["self", "cluster", "all_in_range", "strongest", "first"]
const ACTIVE_ONLY_EFFECTS := {
	"damage": {"mult": 2.0},
	"buff": {"damage": 0.0, "rate": 0.0, "range": 0.0, "jumps": 0, "targets": 0, "ramp_full": false, "aura": 0.0, "aura_global": false},
	"shards": {"count": 8, "mult": 1.0, "pierce": 3},
}

## Passive traits.
const PASSIVES := {
	"aura": {"radius": 60.0, "damage": 0.0, "range": 0.0, "rate": 0.0, "crit": 0.0, "strength": 1.0},
	"income": {"charge": 3},
}

## Procedural appearance plus optional painted atlas artwork.
const LOOK := {"body": "orb", "size": 1.0, "eyes": 2, "legs": 0, "spikes": 0, "tail": false, "horns": 0,
	"pattern": "none", "hue": 0.0, "glow": false, "atlas": "", "sprite": 0, "atlas_columns": 4, "atlas_rows": 2,
	"motion": "pounce", "attack_style": "spark", "attack_color": "", "windup": 0.16, "attack_reach": 5.0, "foot_y": 0.8, "faces_right": false}
const MOTIONS := ["pounce", "spit", "stomp", "flutter", "coil", "weave", "bell"]
const BODIES := ["orb", "blob", "beetle", "crawler", "serpent", "crystal", "jelly", "bird"]
const PATTERNS := ["none", "spots", "stripes", "rings"]

## Upgrade / card modifier keys. Percent keys: 0.25 = +25%. Everything else adds in the
## parameter's own units ("splash.radius": 8 = +8 px, "slow.amount": 0.1 = +10% slow).
const PERCENT_MODS := ["damage", "rate", "range", "speed"]
const FLAT_STAT_MODS := ["crit", "crit_mult", "targets", "armor_pierce"]
const ACTIVE_MODS := ["cost", "cooldown", "radius", "duration"]

const UPGRADE_PATHS := 2
const UPGRADE_TIERS := 4


## Fills in every default so the engine can read any parameter directly.
static func with_defaults(c: Dictionary) -> Dictionary:
	var out := c.duplicate(true)
	out["stats"] = _fill(out.get("stats", {}), STATS)
	var atk: Dictionary = out.get("attack", {})
	var delivery := String(atk.get("delivery", "bolt"))
	atk = _fill(_fill(atk, ATTACK_COMMON), DELIVERIES.get(delivery, {}))
	atk["delivery"] = delivery
	atk["effects"] = (atk.get("effects", []) as Array).map(func(e): return effect_defaults(e))
	out["attack"] = atk
	var act: Dictionary = _fill(out.get("active", {}), ACTIVE)
	act["effects"] = (act.get("effects", []) as Array).map(func(e): return effect_defaults(e))
	out["active"] = act
	out["passives"] = (out.get("passives", []) as Array).map(func(p): return _fill(p, PASSIVES.get(String(p.get("type", "")), {})))
	out["look"] = _fill(out.get("look", {}), LOOK)
	out["upgrades"] = out.get("upgrades", [])
	return out


static func effect_defaults(e: Dictionary) -> Dictionary:
	var t := String(e.get("type", ""))
	var base: Dictionary = EFFECTS.get(t, ACTIVE_ONLY_EFFECTS.get(t, {}))
	return _fill(_fill(e, base), EFFECT_COMMON)


static func _fill(d: Dictionary, defaults: Dictionary) -> Dictionary:
	var out := d.duplicate(true)
	for k in defaults:
		if not out.has(k):
			out[k] = defaults[k]
	return out


# --- Validation -----------------------------------------------------------------

## Returns human-readable problems ("file: path: message"). Empty means the creature is valid.
static func validate(c: Dictionary, file: String) -> Array:
	var errs := []
	var err := func(path: String, msg: String): errs.append("%s: %s: %s" % [file, path, msg])
	for k in ["id", "class", "name", "rarity", "desc", "stats", "attack", "active", "upgrades"]:
		if not c.has(k):
			err.call(k, "missing (required)")
	if not errs.is_empty():
		return errs
	_known(c, ["id", "class", "name", "rarity", "desc", "placeholder", "look", "stats", "attack", "active", "passives", "upgrades", "evolutions", "animation"], "", err)
	if file.get_file().get_basename() != String(c["id"]):
		err.call("id", "'%s' must match the file name" % c["id"])
	if not CLASSES.has(c["class"]):
		err.call("class", "'%s' is not one of %s" % [c["class"], ", ".join(CLASSES)])
	if not RARITIES.has(c["rarity"]):
		err.call("rarity", "'%s' is not one of %s" % [c["rarity"], ", ".join(RARITIES)])
	_check_params(c["stats"], STATS, "stats", err)
	if _num(c["stats"], "rate", 1.0) <= 0.0:
		err.call("stats.rate", "must be above 0")
	if _num(c["stats"], "range", 1.0) <= 0.0:
		err.call("stats.range", "must be above 0")

	var atk: Dictionary = c["attack"]
	var delivery := String(atk.get("delivery", ""))
	if not DELIVERIES.has(delivery):
		err.call("attack.delivery", "'%s' is not one of %s" % [delivery, ", ".join(DELIVERIES.keys())])
	else:
		var allowed := ATTACK_COMMON.duplicate()
		allowed.merge(DELIVERIES[delivery])
		allowed["delivery"] = ""
		allowed["effects"] = []
		_check_params(atk, allowed, "attack", err)
		if atk.has("targeting") and not TARGETING.has(atk["targeting"]):
			err.call("attack.targeting", "'%s' is not one of %s" % [atk["targeting"], ", ".join(TARGETING)])
	for i in (atk.get("effects", []) as Array).size():
		_check_effect(atk["effects"][i], "attack.effects[%d]" % i, false, err)

	var act: Dictionary = c["active"]
	var act_allowed := ACTIVE.duplicate()
	act_allowed["effects"] = []
	_check_params(act, act_allowed, "active", err)
	if not ACTIVE_TARGETS.has(act.get("target", "self")):
		err.call("active.target", "'%s' is not one of %s" % [act.get("target"), ", ".join(ACTIVE_TARGETS)])
	if (act.get("effects", []) as Array).is_empty():
		err.call("active.effects", "needs at least one effect")
	for i in (act.get("effects", []) as Array).size():
		_check_effect(act["effects"][i], "active.effects[%d]" % i, true, err)

	for i in (c.get("passives", []) as Array).size():
		_check_passive(c["passives"][i], "passives[%d]" % i, err)
	if c.has("look"):
		_check_look(c["look"], "look", err)
	var fixed_form: bool = c["rarity"] in ["rare", "legendary"]
	var form_count := Evolution.LEVELS.size() if c.has("evolutions") else 1
	if c.has("animation"):
		_check_animation(c["animation"], form_count, err)
	if c.has("evolutions"):
		if fixed_form:
			err.call("evolutions", "rare and legendary creatures use a single base form")
		if not c["evolutions"] is Array or c["evolutions"].size() != form_count:
			err.call("evolutions", "needs four forms at levels 1, 25, 50 and 75")
		else:
			for i in form_count:
				var f = c["evolutions"][i]
				var where := "evolutions[%d]" % i
				if not f is Dictionary:
					err.call(where, "must be a form object")
					continue
				_known(f, ["level", "name", "look"], where, err)
				if f.get("level", 0) != Evolution.LEVELS[i]:
					err.call(where + ".level", "must be %d" % Evolution.LEVELS[i])
				if not f.get("name", "") is String or String(f.get("name", "")).is_empty():
					err.call(where + ".name", "needs a form name")
				if not f.get("look", {}) is Dictionary:
					err.call(where + ".look", "must be an appearance object")
				else:
					var merged: Dictionary = c.get("look", {}).duplicate()
					merged.merge(f.get("look", {}), true)
					_check_look(merged, where + ".look", err)

	var paths: Array = c["upgrades"]
	if c["rarity"] == "legendary":
		if not paths.is_empty():
			err.call("upgrades", "legendary creatures have a fixed kit and no upgrade paths")
	elif paths.size() != UPGRADE_PATHS:
		err.call("upgrades", "needs exactly %d paths (has %d)" % [UPGRADE_PATHS, paths.size()])
	for p in paths.size():
		var path: Dictionary = paths[p]
		_known(path, ["name", "costs", "tiers"], "upgrades[%d]" % p, err)
		if path.has("costs"):
			var costs = path["costs"]
			if not (costs is Array) or (costs as Array).size() != UPGRADE_TIERS or not (costs as Array).all(func(x): return (x is float or x is int) and float(x) > 0.0):
				err.call("upgrades[%d].costs" % p, "must be %d positive numbers, one per tier" % UPGRADE_TIERS)
		var tiers: Array = path.get("tiers", [])
		if tiers.size() != UPGRADE_TIERS:
			err.call("upgrades[%d].tiers" % p, "needs exactly %d tiers (has %d)" % [UPGRADE_TIERS, tiers.size()])
		for t in tiers.size():
			var where := "upgrades[%d].tiers[%d]" % [p, t]
			var tier: Dictionary = tiers[t]
			_known(tier, ["name", "desc", "mods", "add_effects", "add_passives"], where, err)
			for k in ["name", "desc"]:
				if not tier.has(k):
					err.call(where + "." + k, "missing")
			check_mods(tier.get("mods", {}), where + ".mods", err)
			for i in (tier.get("add_effects", []) as Array).size():
				_check_effect(tier["add_effects"][i], "%s.add_effects[%d]" % [where, i], false, err)
			for i in (tier.get("add_passives", []) as Array).size():
				_check_passive(tier["add_passives"][i], "%s.add_passives[%d]" % [where, i], err)
	return errs


## Validates an upgrade/card "mods" block. Also used for cards and conditions.
static func check_mods(mods: Dictionary, where: String, err: Callable) -> void:
	for k in mods:
		var key := String(k)
		if not (mods[k] is float or mods[k] is int):
			err.call(where + "." + key, "must be a number")
			continue
		if PERCENT_MODS.has(key) or FLAT_STAT_MODS.has(key):
			continue
		var parts := key.split(".")
		if parts.size() != 2:
			err.call(where + "." + key, "unknown modifier (see docs/CREATURES.md, Modifiers)")
			continue
		var head := parts[0]
		var param := parts[1]
		var ok := false
		if head == "attack":
			ok = param in ["targets"] or DELIVERIES.values().any(func(d): return d.has(param))
		elif head == "active":
			ok = ACTIVE_MODS.has(param)
		elif EFFECTS.has(head):
			ok = EFFECTS[head].has(param) or EFFECT_COMMON.has(param)
		elif PASSIVES.has(head):
			ok = PASSIVES[head].has(param)
		if not ok:
			err.call(where + "." + key, "unknown modifier (see docs/CREATURES.md, Modifiers)")


static func _check_effect(e, where: String, active: bool, err: Callable) -> void:
	if not e is Dictionary or not e.has("type"):
		err.call(where, "needs a \"type\"")
		return
	var t := String(e["type"])
	var base: Dictionary = EFFECTS.get(t, {})
	if base.is_empty() and active:
		base = ACTIVE_ONLY_EFFECTS.get(t, {})
	if base.is_empty() and not EFFECTS.has(t):
		var names: Array = EFFECTS.keys() + (ACTIVE_ONLY_EFFECTS.keys() if active else [])
		err.call(where + ".type", "'%s' is not one of %s" % [t, ", ".join(names)])
		return
	var allowed := base.duplicate()
	allowed.merge(EFFECT_COMMON)
	allowed["type"] = ""
	_check_params(e, allowed, where, err)
	if t == "bonus" and e.has("vs") and not BONUS_VS.has(e["vs"]):
		err.call(where + ".vs", "'%s' is not one of %s" % [e["vs"], ", ".join(BONUS_VS)])
	if e.has("kind") and not KINDS.has(e["kind"]):
		err.call(where + ".kind", "'%s' is not one of %s" % [e["kind"], ", ".join(KINDS)])
	for frac in ["chance", "amount", "threshold"]:
		if e.has(frac) and t != "charge_on_kill" and (float(e[frac]) < 0.0 or float(e[frac]) > 1.0):
			err.call(where + "." + frac, "must be between 0 and 1")


static func _check_animation(a, form_count: int, err: Callable) -> void:
	if not a is Dictionary:
		err.call("animation", "must be an animation object")
		return
	_known(a, ["atlas", "scale", "anchors", "emitters", "emitter_offsets", "airborne", "action"], "animation", err)
	_check_params(a, {"atlas": "", "scale": 1.0, "anchors": [], "emitters": [], "emitter_offsets": [], "airborne": false, "action": ""}, "animation", err)
	if not a.get("atlas", "") is String or String(a.get("atlas", "")).is_empty():
		err.call("animation.atlas", "needs an eight-column attack sheet with one row per form")
	var anchors = a.get("anchors", [])
	if not anchors is Array or anchors.size() != form_count:
		err.call("animation.anchors", "needs one foot pivot per form")
	else:
		for i in form_count:
			if not (anchors[i] is int or anchors[i] is float) or float(anchors[i]) < 0 or float(anchors[i]) > 1:
				err.call("animation.anchors[%d]" % i, "must be a number from 0 to 1")
	var emitters = a.get("emitters", [])
	if not emitters is Array or emitters.size() != 8:
		err.call("animation.emitters", "needs an attack origin for each of the eight cels")
	else:
		for i in 8:
			var uv = emitters[i]
			if not uv is Array or uv.size() != 2:
				err.call("animation.emitters[%d]" % i, "must be an [x, y] pair")
				continue
			for j in 2:
				if not (uv[j] is int or uv[j] is float) or float(uv[j]) < 0 or float(uv[j]) > 1:
					err.call("animation.emitters[%d][%d]" % [i, j], "must be a number from 0 to 1")
	if a.has("emitter_offsets"):
		var offsets = a["emitter_offsets"]
		if not offsets is Array or offsets.size() != form_count:
			err.call("animation.emitter_offsets", "needs one [x, y] registration offset for each form")
		else:
			for i in form_count:
				if not offsets[i] is Array or offsets[i].size() != 2:
					err.call("animation.emitter_offsets[%d]" % i, "must be an [x, y] pair")
					continue
				for j in 2:
					if not (offsets[i][j] is int or offsets[i][j] is float) or absf(float(offsets[i][j])) > 1:
						err.call("animation.emitter_offsets[%d][%d]" % [i, j], "must be a number from -1 to 1")


static func _check_look(look: Dictionary, where: String, err: Callable) -> void:
	_check_params(look, LOOK, where, err)
	var cols = look.get("atlas_columns", 4)
	var rows = look.get("atlas_rows", 2)
	var valid_grid := true
	for k in ["atlas_columns", "atlas_rows"]:
		var n = look.get(k, LOOK[k])
		if not (n is int or n is float) or float(n) < 1 or float(n) > 16 or float(n) != floorf(float(n)):
			err.call(where + "." + k, "must be a whole grid size from 1 to 16")
			valid_grid = false
	var sprite = look.get("sprite", 0)
	if valid_grid and (sprite is int or sprite is float) and (float(sprite) < 0 or float(sprite) >= float(cols) * float(rows) or float(sprite) != floorf(float(sprite))):
		err.call(where + ".sprite", "must be a whole index within the atlas grid")
	if look.has("body") and not BODIES.has(look["body"]):
		err.call(where + ".body", "must be one of %s" % ", ".join(BODIES))
	if look.has("pattern") and not PATTERNS.has(look["pattern"]):
		err.call(where + ".pattern", "must be one of %s" % ", ".join(PATTERNS))
	if look.has("motion") and not MOTIONS.has(look["motion"]):
		err.call(where + ".motion", "must be one of %s" % ", ".join(MOTIONS))
	if look.has("attack_color") and look["attack_color"] is String and look["attack_color"] != "" and not Color.html_is_valid(look["attack_color"]):
		err.call(where + ".attack_color", "must be a hex color")
	if look.get("windup", 0.16) is float or look.get("windup", 0.16) is int:
		if float(look.get("windup", 0.16)) < 0.04 or float(look.get("windup", 0.16)) > 0.5:
			err.call(where + ".windup", "must be between 0.04 and 0.5 seconds")


static func _check_passive(p, where: String, err: Callable) -> void:
	if not p is Dictionary or not PASSIVES.has(String(p.get("type", ""))):
		err.call(where + ".type", "must be one of %s" % ", ".join(PASSIVES.keys()))
		return
	var allowed: Dictionary = PASSIVES[p["type"]].duplicate()
	allowed["type"] = ""
	_check_params(p, allowed, where, err)


## Unknown keys and wrong value types against a defaults table.
static func _check_params(d: Dictionary, defaults: Dictionary, where: String, err: Callable) -> void:
	for k in d:
		if not defaults.has(k):
			err.call("%s.%s" % [where, k], "unknown parameter (allowed: %s)" % ", ".join(defaults.keys()))
			continue
		var want = defaults[k]
		var got = d[k]
		if want is bool and not got is bool:
			err.call("%s.%s" % [where, k], "must be true or false")
		elif (want is float or want is int) and not (got is float or got is int):
			err.call("%s.%s" % [where, k], "must be a number")
		elif want is String and not got is String:
			err.call("%s.%s" % [where, k], "must be text")


static func _known(d: Dictionary, keys: Array, where: String, err: Callable) -> void:
	for k in d:
		if not keys.has(k):
			err.call((where + "." if where != "" else "") + String(k), "unknown key (allowed: %s)" % ", ".join(keys))


static func _num(d: Dictionary, k: String, fallback: float) -> float:
	var v = d.get(k, fallback)
	return float(v) if (v is float or v is int) else fallback
