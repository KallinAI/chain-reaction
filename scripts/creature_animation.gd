extends RefCounted
## Authored animation cels. Eight columns are an attack; four rows are the four forms.
## Shipped creatures bypass the old deforming image rig entirely.

const Evolution = preload("res://scripts/evolution.gd")
const Visuals = preload("res://scripts/visuals.gd")
const PROTOTYPES := ["Na", "Mg", "Cu", "Si", "Nt", "F", "Ne", "Pu"]
const ROSTER := ["Li", "Na", "K", "Cs", "Ca", "Mg", "Sr", "Ba", "Fe", "Cu", "Ti", "Au", "B", "Si", "Ge", "Sb", "Gr", "Nt", "Fu", "Dm", "Cl", "F", "Br", "I", "Ne", "Ar", "Kr", "Xe", "Th", "U", "Pu", "Po"]


static func available(cd: Dictionary) -> bool:
	return not (cd.get("animation", {}) as Dictionary).is_empty()


static func frame(windup: float, strike: float, channel: bool, active: float, t: float) -> int:
	if windup > 0:
		return 1 if windup < 0.45 else 2
	if channel:
		return [2, 3, 4, 3][int(t * 10) % 4]
	if strike >= 0.0:
		if strike < 0.16:
			return 3
		if strike < 0.4:
			return 4
		if strike < 0.64:
			return 5
		if strike < 0.85:
			return 6
		return 7
	if active > 0:
		return [1, 2, 3, 4, 5, 6, 7][int((0.9 - active) * 9) % 7]
	return 0


static func region(cd: Dictionary, level: int, cel: int) -> Rect2:
	var a: Dictionary = cd["animation"]
	var tex := Visuals.texture(String(a["atlas"]))
	if tex == null:
		return Rect2()
	var cell := tex.get_size() / Vector2(8, maxi(1, (cd.get("evolutions", []) as Array).size()))
	return Rect2(Vector2(clampi(cel, 0, 7), Evolution.tier(cd, level)) * cell, cell).grow(-1)


static func scale_for(cd: Dictionary, level: int, size: float) -> float:
	var look := Evolution.appearance(cd, level)
	return size * float(look.get("size", 1.0)) * float(cd["animation"].get("scale", 1.0))


static func anchor(cd: Dictionary, level: int) -> Vector2:
	var anchors: Array = cd["animation"].get("anchors", [0.8, 0.8, 0.8, 0.8])
	return Vector2(0.5, float(anchors[Evolution.tier(cd, level)]))


static func point(cd: Dictionary, level: int, aim: Vector2, size: float, uv: Vector2) -> Vector2:
	var local := (uv - anchor(cd, level)) * 28.0
	local.x *= 1 if aim.x >= 0 else -1
	var ground := 2.0 if bool(cd["animation"].get("airborne", false)) else 6.0
	return local * scale_for(cd, level, size) + Vector2(0, ground * size)


static func emitter(cd: Dictionary, level: int, aim: Vector2, size := 1.35, cel := 3) -> Vector2:
	if not available(cd):
		return Vector2.ZERO
	var emitters: Array = cd["animation"]["emitters"]
	var uv: Array = emitters[clampi(cel, 0, 7)]
	var offsets: Array = cd["animation"].get("emitter_offsets", [])
	var offset: Array = offsets[Evolution.tier(cd, level)] if not offsets.is_empty() else [0, 0]
	return point(cd, level, aim, size, Vector2(uv[0] + offset[0], uv[1] + offset[1]))


static func draw(c: CanvasItem, pos: Vector2, cd: Dictionary, level: int, size: float, aim: Vector2, cel: int, alpha: float) -> bool:
	var a: Dictionary = cd["animation"]
	var tex := Visuals.texture(String(a["atlas"]))
	if tex == null:
		return false
	var zoom := scale_for(cd, level, size)
	var pivot := anchor(cd, level)
	var ground := 2.0 if bool(a.get("airborne", false)) else 6.0
	# The pivot and camera stay fixed. Limbs and jaws move in the drawn cels.
	c.draw_set_transform(pos + Vector2(0, ground * size), 0, Vector2(zoom * (1 if aim.x >= 0 else -1), zoom))
	c.draw_texture_rect_region(tex, Rect2(-pivot * 28.0, Vector2.ONE * 28), region(cd, level, cel), Color(1, 1, 1, alpha))
	c.draw_set_transform(Vector2.ZERO)
	return true
