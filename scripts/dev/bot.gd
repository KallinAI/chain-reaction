extends RefCounted
## A simple greedy player for headless balance runs and --demo. Every move goes through
## battle.act() so bot runs are logged and replayable like human ones.
## Deliberately plain (no early calls, no targeting changes, fixed upgrade order) so a human should beat it.

const RARITY_RANK := {"common": 1, "rare": 2, "epic": 3}


static func step(b) -> void:
	if b.over:
		return
	# Deploy the reserve creature with the most damage here (type matchup x rough DPS), on open ground
	# covering the most path. Support creatures wait until 2 are out.
	var deployed_n := 0
	for u in b.units:
		if u.deployed:
			deployed_n += 1
	var next = null
	var best_score := -1.0
	for u in b.units:
		if not u.deployed:
			var m := Game.type_mult(u.cls, b.region_type) if b.region_type != "" else 1.0
			var score: float = m * _dps(b, u)
			if b.has_aura(u) and deployed_n < 2:
				score -= 1000.0
			if score > best_score:
				best_score = score
				next = u
	if next != null and b.charge >= b.deploy_cost(next):
		var cell := best_cell(b, next)
		if cell.x >= 0:
			b.act("deploy", {"unit": next.uid, "cell": [cell.x, cell.y]})
	var all_out: bool = next == null
	var reserve: int = 0 if next == null else b.deploy_cost(next)

	# Draft: take the best card it can afford without delaying the next deploy.
	if not b.offer.is_empty():
		var pick := -1
		var pick_rank := 0
		for i in b.offer.size():
			var c: Dictionary = b.offer[i]
			if b.charge >= b.card_cost(c) + reserve and int(RARITY_RANK[c["rarity"]]) > pick_rank:
				pick_rank = int(RARITY_RANK[c["rarity"]])
				pick = i
		if pick >= 0:
			b.act("card", {"index": pick})

	# Actives when there is Charge to spare beyond the next deployment.
	for u in b.units:
		if u.deployed and u.active_cd <= 0.0 and b.charge >= b.active_cost(u) + reserve:
			if active_has_targets(b, u):
				b.act("active", {"unit": u.uid})
	# Upgrades: each creature pushes one path to tier 4 (path = uid % 2), then the other to tier 2.
	# Cheapest affordable upgrade first, keeping Charge for the next deploy.
	var best_u = null
	var best_p := -1
	var best_cost := 1 << 30
	for u in b.units:
		if not u.deployed:
			continue
		var main_p: int = u.uid % 2
		for p in [main_p, 1 - main_p]:
			var info: Dictionary = b.upgrade_info(u, p)
			if info.get("reason", "") in ["maxed", "locked"] or int(info.get("cost", -1)) < 0:
				continue
			if p != main_p and int(u.tiers[main_p]) < 4:
				continue
			if int(info["cost"]) < best_cost:
				best_cost = int(info["cost"])
				best_u = u
				best_p = p
			break
	if best_u != null and b.charge >= best_cost + reserve + 10:
		b.act("upgrade", {"unit": best_u.uid, "path": best_p})
	if b.field_clear() and b.can_call_wave():
		b.act("wave")


## Rough damage per second, for choosing who to deploy first (ignores DoTs, fields and auras).
static func _dps(b, u) -> float:
	var n := float(maxi(1, b.stat_targets(u)))
	match String(u.atk["delivery"]):
		"pulse":
			n = 3.0
		"chain":
			n += float(b.stat_jumps(u)) * 0.5
	return b.stat_damage(u) * b.stat_rate(u) * n


## Reactions need the same enemy to pass through both fields. Count shared path
## samples once, even where several partners overlap.
static func best_cell(b, u) -> Vector2i:
	var radius_squared: float = b.stat_range(u) * b.stat_range(u)
	var partners: Array = []
	for other in b.units:
		if other.deployed and not Game.reaction_for(u.cls, other.cls).is_empty():
			partners.append([other.pos, pow(b.stat_range(other), 2)])
	var samples: Array[Vector2] = []
	var shared := PackedByteArray()
	for lane in b.lanes.size():
		var d := 0.0
		while d < b.lane_len(lane):
			var sample: Vector2 = b.pos_at(d, lane)
			samples.append(sample)
			var overlap := 0
			for partner in partners:
				if sample.distance_squared_to(partner[0]) <= partner[1]:
					overlap = 1
					break
			shared.append(overlap)
			d += 4.0
	var best := Vector2i(-1, -1)
	var best_score := -1
	for cell in b.placement_cells:
		if not b.can_deploy_at(cell):
			continue
		var score := 0
		var pos: Vector2 = b.placement_position(cell)
		for i in samples.size():
			if samples[i].distance_squared_to(pos) <= radius_squared:
				score += 2 + shared[i]
		if score > best_score:
			best_score = score
			best = cell
	return best


static func active_has_targets(b, u, group_size := 2) -> bool:
	var n := 0
	var r: float = b.stat_range(u)
	for e in b.enemies:
		if e.alive and u.pos.distance_to(e.pos) <= r:
			n += 1
			if e.boss or n >= group_size:
				return true
	return false
