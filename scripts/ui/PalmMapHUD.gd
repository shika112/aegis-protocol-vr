class_name PalmMapHUD
extends Node3D
## 3D Stereoscopic Slay-the-Spire Branching Sector Map Projector.
## Used both as:
## 1) Left-hand (off-hand) Palm-Up Holographic Map (compact 0.30m x 0.38m hovering above open palm!)
## 2) Room-Exit Holographic Command Table (scaled up 4.2x in front of the unlocked room exit!)

signal map_node_selected(node_id: String)

var is_palm_instance: bool = true
var _panel_root: Node3D
var _graph_layer: Node3D
var _header_label: Label3D
var _relics_label: Label3D
var _selectable_rings: Array[Node3D] = []
var _pulse_time: float = 0.0

const PANEL_W := 0.32
const PANEL_H := 0.42

func setup_map_view(palm_mode: bool = true) -> void:
	is_palm_instance = palm_mode
	_panel_root = HoloUI.make_panel_frame(self, Vector2(PANEL_W, PANEL_H), Vector3.ZERO, Color(0.22, 0.90, 1.0), 0.93)

	var title_txt := "神盾战术星图 (激光点击闪烁节点跃迁)" if palm_mode else "区域已肃清 — 请在战术星图选择下一跃迁节点"
	_header_label = HoloUI.make_label(_panel_root, title_txt, Vector3(0, 0.184, 0.012), 18, Color(0.35, 0.95, 1.0), PANEL_W * 0.94, HORIZONTAL_ALIGNMENT_CENTER, 0.00055)

	_graph_layer = Node3D.new()
	_graph_layer.name = "GraphLayer"
	_panel_root.add_child(_graph_layer)

	# Bottom Relic Inventory & Credits Dock
	HoloUI._add_bar(_panel_root, Vector3(PANEL_W * 0.92, 0.002, 0.014), Vector3(0, -0.132, 0.006), MaterialFactory.mat_neon(Color(0.22, 0.85, 1.0), 1.6, 3))
	_relics_label = HoloUI.make_label(_panel_root, "", Vector3(0, -0.168, 0.012), 16, Color(0.92, 0.96, 1.0), PANEL_W * 0.92, HORIZONTAL_ALIGNMENT_CENTER, 0.00048)

	rebuild_graph_visuals()

func _process(delta: float) -> void:
	if not visible or _selectable_rings.is_empty():
		return
	_pulse_time += delta * 6.2
	var s := 1.0 + 0.15 * sin(_pulse_time)
	for r in _selectable_rings:
		if is_instance_valid(r):
			r.scale = Vector3(s, s, 1.0)

func rebuild_graph_visuals() -> void:
	if not is_instance_valid(_graph_layer):
		return
	_selectable_rings.clear()
	for ch in _graph_layer.get_children():
		ch.queue_free()

	# Update bottom credits & equipped relics summary
	var relic_names: Array[String] = []
	for rid in GameData.active_perks.keys():
		if RelicCatalog.RELICS.has(rid):
			relic_names.append(str(RelicCatalog.RELICS[rid]["name"]))
	var relic_summary := "暂无藏品" if relic_names.is_empty() else " · ".join(relic_names.slice(0, 6))
	if relic_names.size() > 6:
		relic_summary += " 等%d件" % relic_names.size()
	HoloUI.set_label_text(_relics_label, "信用点: ₵%d | 藏品(%d): %s" % [GameData.run_credits, relic_names.size(), relic_summary])

	var graph := GameData.map_graph
	if graph.is_empty():
		HoloUI.make_label(_graph_layer, "基地整备状态\n开始突入行动后激活分支星图", Vector3(0, 0.02, 0.012), 20, Color(0.75, 0.88, 1.0), PANEL_W * 0.85, HORIZONTAL_ALIGNMENT_CENTER, 0.0006)
		return

	var available_ids := BranchingMapGenerator.get_available_next_node_ids(graph, GameData.current_map_node_id)
	var can_navigate := not GameData.is_room_combat_active

	var pos_by_id := {}
	var total_f := graph.size()
	var y_bottom := -0.106
	var y_top := 0.148
	var x_left := -0.112
	var x_right := 0.112

	for f in range(total_f):
		var fy := lerpf(y_bottom, y_top, float(f) / maxf(1.0, float(total_f - 1)))
		for node in graph[f]:
			var fx := lerpf(x_left, x_right, clampf(float(node["col"]) / 3.0, 0.0, 1.0))
			pos_by_id[str(node["id"])] = Vector3(fx, fy, 0.010)

	# 1. Draw DAG connecting lines
	for f in range(total_f - 1):
		for node in graph[f]:
			var nid := str(node["id"])
			var p1: Vector3 = pos_by_id[nid]
			var from_visited := GameData.visited_map_node_ids.has(nid)
			var is_cur := (nid == GameData.current_map_node_id)
			for nxt_id_var in node["next"]:
				var nxt_id := str(nxt_id_var)
				if not pos_by_id.has(nxt_id):
					continue
				var p2: Vector3 = pos_by_id[nxt_id]
				var to_visited := GameData.visited_map_node_ids.has(nxt_id)
				var is_active_branch := is_cur and available_ids.has(nxt_id)
				var line_col := Color(0.22, 0.96, 0.65, 0.95) if (from_visited and to_visited) else (
					Color(1.0, 0.85, 0.25, 0.95) if is_active_branch else Color(0.32, 0.52, 0.72, 0.45)
				)
				_draw_2d_segment(_graph_layer, p1, p2, 0.0028 if is_active_branch else 0.0018, line_col)

	# 2. Draw Map Nodes (Selectable Next Nodes become interactive HoloButtons!)
	for f in range(total_f):
		for node in graph[f]:
			var nid := str(node["id"])
			var ntype := str(node["type"])
			var p: Vector3 = pos_by_id[nid]
			var meta: Dictionary = BranchingMapGenerator.NODE_META.get(ntype, BranchingMapGenerator.NODE_META["COMBAT"])
			var base_col: Color = meta["color"]
			var is_visited := GameData.visited_map_node_ids.has(nid)
			var is_current := (nid == GameData.current_map_node_id)
			var is_selectable := can_navigate and available_ids.has(nid)

			var btn_sz := Vector2(0.068, 0.024) if ntype != "BOSS" else Vector2(0.095, 0.028)
			var label_str := str(meta["tag"])

			if is_selectable:
				var btn := HoloUI.make_button(
					_graph_layer, btn_sz, p + Vector3(0, 0, 0.004),
					label_str, Callable(self, "_on_node_clicked").bind(nid),
					base_col, 19, 0.00048
				)
				btn.monitorable = visible
				var pulse_ring := HoloUI.make_panel_frame(_graph_layer, btn_sz + Vector2(0.008, 0.006), p + Vector3(0, 0, 0.006), Color(1.0, 0.90, 0.28), 0.0)
				_selectable_rings.append(pulse_ring)
			else:
				var dim_col := Color(0.20, 0.85, 0.55) if is_current else (Color(0.28, 0.42, 0.55) if is_visited else base_col * 0.62)
				var badge := HoloUI.make_panel_frame(_graph_layer, btn_sz, p, dim_col, 0.82 if is_current else 0.55)
				var prefix := "●" if is_current else ("✓" if is_visited else "")
				HoloUI.make_label(badge, prefix + label_str, Vector3(0, 0, 0.008), 17, Color.WHITE if is_current else dim_col.lightened(0.25), btn_sz.x * 0.95, HORIZONTAL_ALIGNMENT_CENTER, 0.00045)

func _on_node_clicked(node_id: String) -> void:
	if GameData.is_room_combat_active:
		return
	AudioManager.play_2d("ui_upgrade", 0.0, 1.1)
	map_node_selected.emit(node_id)

static func _draw_2d_segment(parent: Node3D, p1: Vector3, p2: Vector3, thickness: float, col: Color) -> void:
	var diff := p2 - p1
	var length := diff.length()
	if length < 0.002:
		return
	var m := MeshInstance3D.new()
	m.mesh = MaterialFactory.shared_unit_box()
	m.scale = Vector3(thickness, length, 0.002)
	m.position = (p1 + p2) * 0.5
	m.rotation.z = -atan2(diff.x, diff.y)
	m.material_override = MaterialFactory.mat_unshaded(col, true, 2)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
