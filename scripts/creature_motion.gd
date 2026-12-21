extends RefCounted
## A deforming sprite mesh: head, body, wing edges, feet and tails move independently.
## All combat inputs come from the simulation clock, including pause and speed changes.

const Visuals = preload("res://scripts/visuals.gd")


static func pose(look: Dictionary, aim: Vector2, t: float, windup: float, strike: float, channel: bool, active: float, portrait := false) -> Dictionary:
	var motion := String(look.get("motion", "pounce"))
	var phase := float(look.get("sprite", 0)) * 1.71
	var attack := 0.0
	if strike >= 0.0:
		attack = sin(minf(1.0, strike * 2.2) * PI) if strike < 0.45 else sin((1.0 - strike) / 0.55 * PI) * 0.16
	var w := windup
	var cast := 0.45 if channel else 0.0
	var p := {"offset": Vector2(0, sin(t * 2.7 + phase) * 0.25), "scale": Vector2.ONE,
		"angle": 0.0, "bend": 0.15, "flap": 0.0, "gait": 0.18, "time": t, "phase": phase}
	var reach := float(look.get("attack_reach", 5.0))
	match motion:
		"pounce":
			p.scale = Vector2(1.0 + w * 0.16 - attack * 0.08, 1.0 - w * 0.22 + attack * 0.14)
			p.offset += -aim * w * 2.0 + aim * attack * reach + Vector2(0, w * 2.5 - attack * 3)
			p.gait = 0.2 + attack * 3.5
			p.bend = 0.25 + w + attack
		"spit":
			p.scale = Vector2(1.0 + w * 0.19 - attack * 0.12, 1.0 - w * 0.1 + attack * 0.06)
			p.offset += -aim * w * 2 + aim * attack * reach
			p.angle = aim.x * (w * 0.09 - attack * 0.13)
			p.bend = 0.25 + w * 1.6 + attack * 0.8
		"stomp":
			p.scale = Vector2(1.0 - w * 0.06 + attack * 0.14, 1.0 + w * 0.13 - attack * 0.18)
			p.offset += -aim * w * 2 + aim * attack * reach + Vector2(0, -w * 3 + attack * 2)
			p.angle = aim.x * (w * 0.09 - attack * 0.12)
			p.gait = 0.15 + w * 2 + attack * 2
		"flutter":
			p.flap = sin(t * 11.0 + phase) * (1.1 + w * 1.5 + attack * 3.2 + cast)
			var hover := 0.0 if portrait else -1.5
			p.offset += aim * attack * reach + Vector2(0, hover - w * 3 + sin(t * 5 + phase) * 0.9)
			p.angle = aim.x * attack * 0.12
			p.bend = 0.4 + cast
		"coil":
			p.bend = 0.8 + w * 2.8 + attack * 2.6 + cast * 2
			p.scale = Vector2(1.0 - w * 0.11 + attack * 0.1, 1.0 + w * 0.08)
			p.offset += -aim * w * 2 + aim * attack * reach
			p.angle = sin(t * 3 + phase) * 0.025 + aim.x * (w - attack) * 0.08
		"weave":
			p.flap = w * 0.8 + attack * 1.8
			p.gait = 0.6 + w * 1.2 + attack * 2.5
			p.offset += Vector2(0, -w * 2) + aim * attack * reach
			p.bend = 0.4 + w + attack
		"bell":
			p.scale = Vector2(1.0 + w * 0.18 - attack * 0.16, 1.0 - w * 0.19 + attack * 0.16)
			p.offset += Vector2(0, sin(t * 3.2 + phase) * 1.2 - w * 2.0) + aim * attack * reach
			p.bend = 0.7 + w + cast * 1.5
			p.gait = 0.8 + attack * 2
	if channel:
		p.bend += sin(t * 9.0) * 0.6
		p.offset += aim * (0.6 + sin(t * 7.0) * 0.4)
	if active > 0:
		p.flap += sin(active * 10) * 1.8
		p.offset += Vector2(0, -sin(minf(active, 1.0) * PI) * 2.0)
	return p


static func vertex(uv: Vector2, p: Dictionary) -> Vector2:
	var v := Vector2((uv.x - 0.5) * 28.0, (uv.y - 0.5) * 28.0 - 4.0)
	var side := (uv.x - 0.5) * 2.0
	var head := pow(1.0 - uv.y, 1.4)
	var feet := smoothstep(0.48, 0.9, uv.y)
	var wave := sin(float(p.time) * 5.5 + uv.y * 5.0 + float(p.phase))
	v.x += wave * float(p.bend) * (0.25 + head)
	v.x -= side * absf(side) * head * float(p.flap)
	v.y += sin(float(p.time) * 9.0 + side * 4.0 + float(p.phase)) * feet * absf(side) * float(p.gait)
	v.y += absf(side) * float(p.flap) * 0.3
	return v


static func region(tex: Texture2D, look: Dictionary) -> Rect2:
	var cols := int(look.get("atlas_columns", 4))
	var rows := int(look.get("atlas_rows", 2))
	var cell := tex.get_size() / Vector2(cols, rows)
	var index := int(look.get("sprite", 0))
	return Rect2(Vector2(index % cols, index / cols) * cell, cell).grow(-1)


static func draw_sprite(c: CanvasItem, look: Dictionary, p: Dictionary, tint: Color) -> void:
	var tex := Visuals.texture(String(look.get("atlas", "")))
	if tex == null:
		return
	var source := region(tex, look)
	# Mesh UVs sample only this creature's cell. Neighboring evolution forms never bleed in.
	for y in 5:
		for x in 5:
			var points := PackedVector2Array()
			var uvs := PackedVector2Array()
			for corner in [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]:
				var uv: Vector2 = corner / 5.0
				points.append(vertex(uv, p))
				uvs.append((source.position + uv * source.size) / tex.get_size())
			c.draw_polygon(points, PackedColorArray([tint]), uvs, tex)
