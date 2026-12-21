extends RefCounted
## Shared atlas access. Assets stay intact; regions are selected by the renderer.

const Perf = preload("res://scripts/performance.gd")
const ROOT := "res://assets/art/"
const ORDER := ["alkali", "alkaline", "transition", "metalloid", "carbon", "halogen", "noble", "radioactive"]
static var textures: Dictionary = {}


static func texture(file: String) -> Texture2D:
	if not textures.has(file):
		var path := ROOT + file
		var started := Time.get_ticks_usec()
		textures[file] = load(path) if ResourceLoader.exists(path) else null
		if Perf.enabled and Time.get_ticks_usec() - started > 4000:
			Perf.elapsed("texture.first_use", started, {"file": file})
	return textures[file]


static func slot(tid: String) -> int:
	return 4 if tid == "" else maxi(0, ORDER.find(tid))


static func atlas_rect(tex: Texture2D, index: int) -> Rect2:
	var cell := tex.get_size() / Vector2(4, 2)
	return Rect2(Vector2(index % 4, floori(index / 4.0)) * cell, cell)


static func sprite(c: CanvasItem, file: String, index: int, rect: Rect2, tint := Color.WHITE) -> bool:
	var tex := texture(file)
	if tex == null:
		return false
	c.draw_texture_rect_region(tex, rect, atlas_rect(tex, index).grow(-1.0), tint)
	return true


static func biome(c: CanvasItem, rect: Rect2, tid: String, tint := Color.WHITE) -> bool:
	return sprite(c, "biomes-v3.png", slot(tid), rect, tint)
