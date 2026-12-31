class_name HoloUI
extends RefCounted
## High-performance native 3D stereoscopic holographic UI builder (zero SubViewport FBO overhead on Pico 4).
## Cached static font, zero material duplication, idempotent text setter, and recursive collider sleep.

static var _cached_font: Font = null

static func get_font() -> Font:
	if _cached_font == null:
		_cached_font = load("res://assets/fonts/NotoSansSC-Bold.ttf") as Font
	return _cached_font

static func set_label_text(lbl: Label3D, new_text: String) -> void:
	if is_instance_valid(lbl) and lbl.text != new_text:
		lbl.text = new_text

static func make_panel_frame(parent: Node3D, size: Vector2, pos: Vector3, accent: Color = Color(0.22, 0.86, 1.0), bg_alpha: float = 0.88) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	var bg := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, size.y, 0.012)
	bg.mesh = bm
	bg.material_override = MaterialFactory.mat_unshaded(Color(0.035, 0.058, 0.095, bg_alpha), true, 0)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bg)

	var border_mat := MaterialFactory.mat_neon(accent, 2.0, 2)
	var t := clampf(minf(size.x, size.y) * 0.018, 0.003, 0.016)
	_add_bar(root, Vector3(size.x + t, t, 0.016), Vector3(0, size.y * 0.5, 0.002), border_mat)
	_add_bar(root, Vector3(size.x + t, t, 0.016), Vector3(0, -size.y * 0.5, 0.002), border_mat)
	_add_bar(root, Vector3(t, size.y, 0.016), Vector3(-size.x * 0.5, 0, 0.002), border_mat)
	_add_bar(root, Vector3(t, size.y, 0.016), Vector3(size.x * 0.5, 0, 0.002), border_mat)
	return root

static func make_label(
	parent: Node3D,
	text: String,
	pos: Vector3,
	font_size: int = 36,
	color: Color = Color.WHITE,
	max_width_world: float = 0.0,
	h_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER,
	px_size: float = 0.0025
) -> Label3D:
	var lbl := Label3D.new()
	var f := get_font()
	if f:
		lbl.font = f
	lbl.text = text
	var hi_font_size := font_size * 2
	var hi_px_size := px_size * 0.5
	lbl.font_size = hi_font_size
	lbl.outline_size = maxi(8, int(hi_font_size * 0.20))
	lbl.outline_modulate = Color(0.01, 0.02, 0.04, 0.98)
	lbl.pixel_size = hi_px_size
	lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	lbl.modulate = color
	lbl.position = pos
	lbl.render_priority = 12
	lbl.horizontal_alignment = h_align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if max_width_world > 0.0:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.width = max_width_world / hi_px_size
	parent.add_child(lbl)
	return lbl

static func make_button(
	parent: Node3D,
	size: Vector2,
	pos: Vector3,
	label_text: String,
	callback: Callable,
	accent: Color = Color(0.20, 0.85, 1.0),
	font_size: int = 28,
	px_size: float = 0.0024
) -> Area3D:
	var area := Area3D.new()
	area.name = "HoloButton"
	area.position = pos
	area.collision_layer = (1 << 5) # Layer 6: VRUI
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	parent.add_child(area)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, maxf(0.028, minf(size.x, size.y) * 0.5))
	col.shape = box
	area.add_child(col)

	var vis_pivot := Node3D.new()
	vis_pivot.name = "VisualPivot"
	area.add_child(vis_pivot)

	var bg := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, size.y, 0.012)
	bg.mesh = bm

	var normal_mat := MaterialFactory.mat_unshaded(Color(accent.r * 0.20, accent.g * 0.25, accent.b * 0.34, 0.92), true, 3)
	var hover_mat := MaterialFactory.mat_unshaded(Color(accent.r * 0.50, accent.g * 0.58, accent.b * 0.70, 0.98), true, 4)

	bg.material_override = normal_mat
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vis_pivot.add_child(bg)

	var trim_mat := MaterialFactory.mat_neon(accent, 2.1, 5)
	var bar_h := clampf(size.y * 0.07, 0.002, 0.008)
	_add_bar(vis_pivot, Vector3(size.x, bar_h, 0.015), Vector3(0, size.y * 0.5 - bar_h * 0.5, 0.002), trim_mat)
	_add_bar(vis_pivot, Vector3(size.x, bar_h, 0.015), Vector3(0, -size.y * 0.5 + bar_h * 0.5, 0.002), trim_mat)

	var lbl := make_label(vis_pivot, label_text, Vector3(0, 0, 0.014), font_size, Color(0.97, 0.99, 1.0), size.x * 0.92, HORIZONTAL_ALIGNMENT_CENTER, px_size)

	area.set_meta("is_holo_button", true)
	area.set_meta("callback", callback)
	area.set_meta("bg_mesh", bg)
	area.set_meta("normal_mat", normal_mat)
	area.set_meta("hover_mat", hover_mat)
	area.set_meta("vis_pivot", vis_pivot)
	area.set_meta("label", lbl)
	return area

static func set_button_hovered(btn: Area3D, hovered: bool) -> void:
	if not is_instance_valid(btn) or not btn.has_meta("bg_mesh"):
		return
	var bg: MeshInstance3D = btn.get_meta("bg_mesh")
	var pivot: Node3D = btn.get_meta("vis_pivot")
	bg.material_override = btn.get_meta("hover_mat") if hovered else btn.get_meta("normal_mat")
	pivot.position.z = 0.014 if hovered else 0.0
	pivot.scale = Vector3(1.04, 1.04, 1.0) if hovered else Vector3.ONE

static func set_button_text(btn: Area3D, new_text: String) -> void:
	if is_instance_valid(btn) and btn.has_meta("label"):
		set_label_text(btn.get_meta("label") as Label3D, new_text)

static func activate_button(btn: Area3D) -> void:
	if not is_instance_valid(btn) or not btn.has_meta("callback"):
		return
	AudioManager.play_2d("ui_click", 0.0, 1.0)
	var cb: Callable = btn.get_meta("callback")
	if cb.is_valid():
		cb.call()

static func set_panel_interactive(node: Node, interactive: bool) -> void:
	if not is_instance_valid(node):
		return
	if node is Area3D and node.has_meta("is_holo_button"):
		(node as Area3D).monitorable = interactive
	for ch in node.get_children():
		set_panel_interactive(ch, interactive)

static func _add_bar(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = MaterialFactory.shared_unit_box()
	m.scale = size
	m.position = pos
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m
