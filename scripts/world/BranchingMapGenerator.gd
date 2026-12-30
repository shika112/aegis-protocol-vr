class_name BranchingMapGenerator
extends RefCounted
## Slay-the-Spire style Planar Directed Acyclic Graph (DAG) Tactical Sector Map Generator.
## Generates 9 floors x up to 4 columns with non-crossing branching paths across:
## COMBAT, ELITE, SHOP, CAMPFIRE, EVENT, and final BOSS (TITAN-09 or VALKYRIE-X).

const NODE_META := {
	"COMBAT": {"tag": "⚔ 交战", "short": "⚔", "color": Color(0.32, 0.86, 1.0)},
	"ELITE": {"tag": "💀 精英", "short": "💀", "color": Color(0.86, 0.36, 1.0)},
	"SHOP": {"tag": "🛒 商店", "short": "🛒", "color": Color(1.0, 0.78, 0.20)},
	"CAMPFIRE": {"tag": "🔥 篝火", "short": "🔥", "color": Color(0.24, 0.98, 0.58)},
	"EVENT": {"tag": "❓ 事件", "short": "❓", "color": Color(0.45, 0.72, 1.0)},
	"BOSS": {"tag": "👑 首领", "short": "👑", "color": Color(1.0, 0.34, 0.20)}
}

const TERRAINS := ["cryo_lab", "split_bridge", "two_tier_hangar", "killhouse_maze", "centrifuge_ring"]

static func generate_campaign_map(seed_val: int = 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val if seed_val != 0 else int(Time.get_ticks_usec())

	var floors: Array = []
	var total_floors := GameData.TOTAL_ROOMS_PER_RUN # 9 floors (indices 0..8)

	# 1. Create nodes per floor
	for f in range(total_floors):
		var floor_nodes: Array = []
		if f == total_floors - 1:
			# Final Boss Floor (single apex node)
			var boss_kind := "titan_mech" if rng.randf() < 0.5 else "valkyrie_gunship"
			floor_nodes.append({
				"id": "F%d_C1" % f,
				"floor": f,
				"col": 1.5,
				"type": "BOSS",
				"sector": 3,
				"terrain": "boss_arena",
				"boss_kind": boss_kind,
				"next": []
			})
		else:
			var cols := [0, 1, 2] if (f % 2 == 0) else [0, 1, 2, 3]
			var types := _pick_floor_node_types(rng, f, cols.size())
			for i in range(cols.size()):
				var c_val := float(cols[i]) if cols.size() == 4 else (float(cols[i]) * 1.35 + 0.15)
				var sector := 1 if f <= 2 else (2 if f <= 5 else 3)
				var terrain: String = str(TERRAINS[(f + i + rng.randi_range(0, 4)) % TERRAINS.size()])
				floor_nodes.append({
					"id": "F%d_C%d" % [f, i],
					"floor": f,
					"col": c_val,
					"type": types[i],
					"sector": sector,
					"terrain": terrain,
					"next": []
				})
		floors.append(floor_nodes)

	# 2. Wire planar non-crossing forward edges so every node has >=1 outgoing and >=1 incoming edge!
	for f in range(total_floors - 1):
		var cur_list: Array = floors[f]
		var nxt_list: Array = floors[f + 1]
		var n_cur := cur_list.size()
		var n_nxt := nxt_list.size()

		if n_nxt == 1:
			for node in cur_list:
				(node["next"] as Array).append(str(nxt_list[0]["id"]))
			continue

		var max_target_reached := 0
		for i in range(n_cur):
			var node: Dictionary = cur_list[i]
			var min_j := max_target_reached
			var ideal_j := clampi(int(round(float(i) * float(n_nxt - 1) / maxf(1.0, float(n_cur - 1)))), min_j, n_nxt - 1)
			var max_j := mini(n_nxt - 1, ideal_j + 1)
			if i == n_cur - 1:
				max_j = n_nxt - 1

			(node["next"] as Array).append(str(nxt_list[min_j]["id"]))
			max_target_reached = min_j

			# Add branching choice edge (planar non-crossing!)
			if max_j > min_j and (i == n_cur - 1 or rng.randf() < 0.72):
				var branch_j := mini(n_nxt - 1, min_j + 1)
				var bid := str(nxt_list[branch_j]["id"])
				if not (node["next"] as Array).has(bid):
					(node["next"] as Array).append(bid)
				max_target_reached = branch_j
				# Ensure rightmost node covers any remaining unlinked top-right nodes
				if i == n_cur - 1 and branch_j < n_nxt - 1:
					for rem_j in range(branch_j + 1, n_nxt):
						(node["next"] as Array).append(str(nxt_list[rem_j]["id"]))

	return floors

static func _pick_floor_node_types(rng: RandomNumberGenerator, floor_idx: int, count: int) -> Array[String]:
	var out: Array[String] = []
	match floor_idx:
		0:
			# Floor 1: All Combat warm-up entry routes
			for _i in range(count):
				out.append("COMBAT")
		1:
			# Floor 2: Combat & Random Event
			var pool: Array[String] = ["COMBAT", "EVENT", "COMBAT", "EVENT"]
			pool.shuffle()
			for i in range(count): out.append(pool[i])
		2:
			# Floor 3: Early Shop / Event / Combat
			var pool: Array[String] = ["SHOP", "EVENT", "COMBAT", "COMBAT"]
			pool.shuffle()
			for i in range(count): out.append(pool[i])
		3:
			# Floor 4: Sector 1 Climax — High-reward ELITE vs Safe CAMPFIRE / COMBAT
			var pool: Array[String] = ["ELITE", "CAMPFIRE", "ELITE", "COMBAT"]
			pool.shuffle()
			for i in range(count): out.append(pool[i])
		4:
			# Floor 5: Sector 2 Entry — Event / Combat / Campfire
			var pool: Array[String] = ["COMBAT", "EVENT", "CAMPFIRE", "COMBAT"]
			pool.shuffle()
			for i in range(count): out.append(pool[i])
		5:
			# Floor 6: Mid-run Hub — Guaranteed Shop + Elite + Event
			var pool: Array[String] = ["SHOP", "ELITE", "EVENT", "COMBAT"]
			pool.shuffle()
			for i in range(count): out.append(pool[i])
		6:
			# Floor 7: Late-game Gauntlet — Elite / Combat / Event
			var pool: Array[String] = ["ELITE", "COMBAT", "EVENT", "ELITE"]
			pool.shuffle()
			for i in range(count): out.append(pool[i])
		7:
			# Floor 8: Pre-Boss Preparation — Shop & Campfire choices!
			var pool: Array[String] = ["CAMPFIRE", "SHOP", "CAMPFIRE", "SHOP"]
			for i in range(count): out.append(pool[i])
		_:
			for _i in range(count): out.append("COMBAT")
	return out

static func find_node(map_graph: Array, node_id: String) -> Dictionary:
	for floor_arr in map_graph:
		for n in floor_arr:
			if str(n["id"]) == node_id:
				return n
	return {}

static func get_available_next_node_ids(map_graph: Array, current_node_id: String) -> Array[String]:
	var res: Array[String] = []
	if map_graph.is_empty():
		return res
	if current_node_id.is_empty():
		# Start of run: all Floor 0 nodes are selectable!
		for n in map_graph[0]:
			res.append(str(n["id"]))
		return res
	var cur := find_node(map_graph, current_node_id)
	if cur.is_empty():
		return res
	for nid in cur["next"]:
		res.append(str(nid))
	return res
