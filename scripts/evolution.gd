extends RefCounted
## Squad progression and form selection.

const LEVELS := [1, 25, 50, 75]


static func xp_to_next(econ: Dictionary, level: int) -> float:
	return float(econ["xp_base"]) * pow(float(econ.get("xp_growth", 1.2)), level - 1)


## How far a level has grown: 0 at Lv 1. economy.json "level_curve" below 1 gives diminishing returns
## (1.0 is linear). Damage, range and deploy cost all scale with this.
static func level_growth(econ: Dictionary, level: int) -> float:
	return pow(maxf(0.0, float(level - 1)), float(econ.get("level_curve", 1.0)))


static func damage_multiplier(econ: Dictionary, level: int) -> float:
	return 1.0 + float(econ["level_damage"]) * level_growth(econ, level)


## Adds XP and returns how many levels were gained.
static func add_xp(econ: Dictionary, m: Dictionary, amount: float) -> int:
	var gained := 0
	var cap := int(econ["level_cap"])
	m["xp"] = float(m["xp"]) + amount
	while int(m["level"]) < cap and float(m["xp"]) >= xp_to_next(econ, int(m["level"])):
		m["xp"] = float(m["xp"]) - xp_to_next(econ, int(m["level"]))
		m["level"] = int(m["level"]) + 1
		gained += 1
	return gained


static func forms(cd: Dictionary) -> Array:
	var authored: Array = cd.get("evolutions", [])
	return authored if not authored.is_empty() else [{"level": 1, "name": cd.get("name", ""), "look": {}}]


static func tier(cd: Dictionary, level: int) -> int:
	var authored: Array = cd.get("evolutions", [])
	for i in range(authored.size() - 1, 0, -1):
		if level >= int(authored[i]["level"]):
			return i
	return 0


static func form(cd: Dictionary, level: int) -> Dictionary:
	return forms(cd)[tier(cd, level)]


static func appearance(cd: Dictionary, level: int) -> Dictionary:
	var look: Dictionary = cd.get("look", {}).duplicate()
	look.merge(form(cd, level).get("look", {}), true)
	return look


static func form_name(cd: Dictionary, level: int) -> String:
	return String(form(cd, level)["name"])


static func next_level(cd: Dictionary, level: int) -> int:
	var authored: Array = cd.get("evolutions", [])
	var next := tier(cd, level) + 1
	return int(authored[next]["level"]) if next < authored.size() else 0


static func progress_text(cd: Dictionary, level: int) -> String:
	var count := forms(cd).size()
	if count == 1:
		return "%s / Single form" % form_name(cd, level)
	var next := next_level(cd, level)
	return "%s / Form %d of %d%s" % [form_name(cd, level), tier(cd, level) + 1, count,
		" / Evolves at Lv %d" % next if next > 0 else " / Final form"]
