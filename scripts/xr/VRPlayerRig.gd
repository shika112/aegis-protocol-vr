class_name VRPlayerRig
extends CharacterBody3D
## Pico 4 OpenXR 6DoF Player Rig with seamless Desktop FPS Simulator fallback.
## Tuned specifically for PICO 4 (OpenXR 1.0, 2180x2180 @ 1.45x native render scale, zero foveation blur, 90Hz/72Hz).

signal player_died
signal menu_toggled(is_open: bool)

var is_xr_active: bool = false
var xr_interface: XRInterface

var xr_origin: XROrigin3D
var xr_camera: XRCamera3D
var left_controller: XRController3D
var right_controller: XRController3D

var left_glove: Node3D
var right_glove: Node3D

# Body-stabilized belt & chest rig
var tactical_belt: Node3D
var _belt_yaw: float = 0.0
var ammo_pouch_marker: Node3D
var sidearm_holster_marker: Node3D
var chest_sling_marker: Node3D
var grenade_slot_marker: Node3D
var grenade_count_label: Label3D

# Weapons & Held Items
var primary_weapon: VRWeapon
var sidearm_weapon: VRWeapon
var active_weapon: VRWeapon
var using_sidearm: bool = false

var held_magazine: Node3D = null
var held_grenade: TacticalGrenade = null
var _offhand_grabbing_foregrip: bool = false
var _offhand_racking_bolt: bool = false
var _rack_start_pos: Vector3 = Vector3.ZERO

# Hand velocity tracking for grenade throwing
var _left_prev_pos: Vector3 = Vector3.ZERO
var _right_prev_pos: Vector3 = Vector3.ZERO
var _left_vel: Vector3 = Vector3.ZERO
var _right_vel: Vector3 = Vector3.ZERO

# Wrist Biometric Watch & Floating Settings Menu
var wrist_hud_root: Node3D
var wrist_hp_bar: MeshInstance3D
var wrist_armor_bar: MeshInstance3D
var wrist_hp_label: Label3D
var wrist_info_label: Label3D
var floating_menu_root: Node3D
var _menu_buttons := {}

# Dual-capable UI Laser Pointer (always visible in Hub / Menus so players immediately see & aim with their hands!)
var ui_laser_beam: MeshInstance3D
var ui_laser_mat: StandardMaterial3D
var ui_laser_cursor: MeshInstance3D
var _hovered_button: Area3D = null

# Teleportation parabolic arc
var teleport_arc_nodes: Array[MeshInstance3D] = []
var teleport_target_ring: MeshInstance3D
var _teleport_aiming: bool = false
var _teleport_valid: bool = false
var _teleport_dest: Vector3 = Vector3.ZERO

# Comfort Vignette & Peripheral Hit Flash
var vignette_quad: MeshInstance3D
var vignette_mat: ShaderMaterial
var _damage_flash: float = 0.0
var _shield_flash: float = 0.0
var _current_vignette: float = 0.0

# Physical Head/Upper-Torso Dodge Hitbox
var head_hitbox: Area3D
var body_col_shape: CollisionShape3D

# Input edge states
var _snap_turn_cooldown: float = 0.0
var _dom_ax_prev: bool = false
var _dom_by_prev: bool = false
var _dom_stick_click_prev: bool = false
var _off_grip_prev: bool = false
var _off_trig_prev: bool = false
var _off_ax_prev: bool = false
var _off_by_prev: bool = false
var _menu_btn_prev: bool = false
var _dom_trig_click_prev: bool = false

# Desktop FPS simulator state
var _desktop_yaw: float = 0.0
var _desktop_pitch: float = 0.0
var _desktop_ads: bool = false
var desktop_crosshair_dot: MeshInstance3D

func _ready() -> void:
	collision_layer = (1 << 1) # Layer 2: PlayerBody
	collision_mask = (1 << 0)  # Layer 1: World
	floor_max_angle = deg_to_rad(46.0)

	_build_rig_hierarchy()
	_initialize_xr_or_desktop()
	_build_weapons()
	_build_wrist_hud()
	_build_floating_settings_menu()
	_build_teleport_visuals()

	GameData.settings_changed.connect(_on_settings_changed)
	GameData.stats_changed.connect(_update_wrist_hud)
	GameData.perks_changed.connect(_update_wrist_hud)
	GameData.weapon_unlocked_or_upgraded.connect(_on_weapons_upgraded)
	_on_settings_changed()
	_update_wrist_hud()

func _build_rig_hierarchy() -> void:
	body_col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.65
	body_col_shape.shape = cap
	body_col_shape.position = Vector3(0, 0.825, 0)
	add_child(body_col_shape)

	xr_origin = XROrigin3D.new()
	xr_origin.name = "XROrigin3D"
	add_child(xr_origin)

	xr_camera = XRCamera3D.new()
	xr_camera.name = "XRCamera3D"
	xr_camera.near = 0.03
	xr_camera.far = 140.0
	xr_camera.position = Vector3(0, 1.68, 0)
	xr_origin.add_child(xr_camera)

	# Comfort Vignette & Hit Flash Quad attached to camera
	vignette_quad = MeshInstance3D.new()
	var vq := QuadMesh.new()
	vq.size = Vector2(2.6, 2.6)
	vignette_quad.mesh = vq
	vignette_quad.position = Vector3(0, 0, -0.35)
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = load("res://shaders/comfort_vignette.gdshader") as Shader
	vignette_quad.material_override = vignette_mat
	vignette_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	xr_camera.add_child(vignette_quad)

	# Physical Head & Upper Chest Hitbox
	head_hitbox = Area3D.new()
	head_hitbox.name = "PlayerHeadHitbox"
	head_hitbox.collision_layer = (1 << 7) # Layer 8: PlayerHead
	head_hitbox.collision_mask = 0
	head_hitbox.set_meta("player_rig", self)
	var hcol := CollisionShape3D.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = 0.19
	hcap.height = 0.56
	hcol.shape = hcap
	hcol.position = Vector3(0, -0.14, 0)
	head_hitbox.add_child(hcol)
	xr_camera.add_child(head_hitbox)

	# Left & Right Pico 4 XR Controllers
	# IMPORTANT: In Godot 4.6 OpenXRInterface, "aim_pose" is registered on XRPositionalTracker as &"aim" (and "grip_pose" as &"grip")!
	# Using &"aim" ensures -Z points straight out the front of the Pico 4 controller for natural pointing and gun aiming.
	left_controller = XRController3D.new()
	left_controller.name = "LeftHandController"
	left_controller.tracker = &"left_hand"
	left_controller.pose = &"aim"
	left_controller.position = Vector3(-0.24, 1.36, -0.38)
	xr_origin.add_child(left_controller)

	right_controller = XRController3D.new()
	right_controller.name = "RightHandController"
	right_controller.tracker = &"right_hand"
	right_controller.pose = &"aim"
	right_controller.position = Vector3(0.24, 1.36, -0.38)
	xr_origin.add_child(right_controller)

	left_glove = _build_tactical_glove(true)
	left_controller.add_child(left_glove)
	right_glove = _build_tactical_glove(false)
	right_controller.add_child(right_glove)

	# Body-stabilized Tactical Belt & Chest Rig
	tactical_belt = Node3D.new()
	tactical_belt.name = "TacticalBelt"
	xr_origin.add_child(tactical_belt)

	ammo_pouch_marker = _build_belt_pouch_visual(Color(1.0, 0.65, 0.18), "弹匣袋 MAGS")
	tactical_belt.add_child(ammo_pouch_marker)

	sidearm_holster_marker = _build_belt_pouch_visual(Color(0.25, 0.88, 1.0), "配枪 SIDEARM")
	tactical_belt.add_child(sidearm_holster_marker)

	chest_sling_marker = Node3D.new()
	chest_sling_marker.position = Vector3(0.08, 0.22, -0.18)
	tactical_belt.add_child(chest_sling_marker)

	grenade_slot_marker = _build_belt_pouch_visual(Color(0.25, 0.96, 0.55), "")
	grenade_slot_marker.position = Vector3(-0.14, 0.26, -0.19)
	tactical_belt.add_child(grenade_slot_marker)
	var g_vis := WeaponMeshBuilder.build_grenade_mesh()
	(g_vis["root"] as Node3D).scale = Vector3(0.85, 0.85, 0.85)
	grenade_slot_marker.add_child(g_vis["root"])
	grenade_count_label = HoloUI.make_label(grenade_slot_marker, "手雷 x2", Vector3(0, 0.068, 0), 20, Color(0.35, 1.0, 0.65), 0.0, HORIZONTAL_ALIGNMENT_CENTER, 0.0008)
	grenade_count_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED

	# High-Visibility UI Laser Pointer & Aiming Reticle Ring
	ui_laser_beam = MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.0045, 0.0045, 1.0)
	ui_laser_beam.mesh = lb
	ui_laser_mat = MaterialFactory.mat_unshaded(Color(0.22, 0.92, 1.0, 0.78), true).duplicate() as StandardMaterial3D
	ui_laser_mat.render_priority = 15
	ui_laser_beam.material_override = ui_laser_mat
	ui_laser_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ui_laser_beam.visible = false
	add_child(ui_laser_beam)

	ui_laser_cursor = MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.018
	cs.height = 0.036
	ui_laser_cursor.mesh = cs
	var cur_mat := MaterialFactory.mat_unshaded(Color(1.0, 0.88, 0.25, 0.98), true).duplicate() as StandardMaterial3D
	cur_mat.render_priority = 16
	ui_laser_cursor.material_override = cur_mat
	ui_laser_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ui_laser_cursor.visible = false
	add_child(ui_laser_cursor)

func _build_tactical_glove(is_left: bool) -> Node3D:
	# High-contrast, detailed Aegis Exo-Glove + Pico 4 Halo Ring so hands are crystal clear in VR!
	var root := Node3D.new()
	var accent := Color(0.18, 0.92, 1.0) if is_left else Color(1.0, 0.65, 0.16)
	var mat_titanium := MaterialFactory.mat_lab_wall(Color(0.76, 0.82, 0.90), Vector3(1, 1, 1))
	var mat_dark := MaterialFactory.mat_dark_armor(Color(0.14, 0.17, 0.22))
	var mat_glow := MaterialFactory.mat_neon(accent, 2.4)

	# Armored dorsal hand plate & palm
	WeaponMeshBuilder._add_box(root, Vector3(0.082, 0.032, 0.105), Vector3(0, -0.006, 0.035), mat_dark)
	WeaponMeshBuilder._add_box(root, Vector3(0.074, 0.012, 0.088), Vector3(0, 0.012, 0.038), mat_titanium)
	# Glowing dorsal energy spine & knuckle bar
	WeaponMeshBuilder._add_box(root, Vector3(0.018, 0.006, 0.068), Vector3(0, 0.019, 0.042), mat_glow)
	WeaponMeshBuilder._add_box(root, Vector3(0.068, 0.006, 0.010), Vector3(0, 0.019, -0.004), mat_glow)

	# Articulated fingers + thumb
	for f_i in range(4):
		var fx := -0.027 + float(f_i) * 0.018
		WeaponMeshBuilder._add_box(root, Vector3(0.014, 0.016, 0.048), Vector3(fx, -0.006, -0.036), mat_titanium)
	var thumb_x := 0.046 if is_left else -0.046
	var thumb := WeaponMeshBuilder._add_box(root, Vector3(0.018, 0.018, 0.048), Vector3(thumb_x, -0.004, 0.012), mat_titanium)
	thumb.rotation_degrees.y = -28.0 if is_left else 28.0

	# Forearm armored cuff
	WeaponMeshBuilder._add_box(root, Vector3(0.088, 0.052, 0.075), Vector3(0, -0.004, 0.118), mat_dark)
	WeaponMeshBuilder._add_box(root, Vector3(0.092, 0.056, 0.012), Vector3(0, -0.004, 0.084), mat_titanium)

	# Pico 4 style subtle glowing controller tracking halo arc
	var halo := WeaponMeshBuilder._make_holo_ring(0.058, Color(accent.r, accent.g, accent.b, 0.55))
	halo.position = Vector3(0, 0.015, 0.015)
	halo.rotation_degrees.x = 35.0
	root.add_child(halo)
	return root

func _build_belt_pouch_visual(col: Color, title: String) -> Node3D:
	var node := Node3D.new()
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.042
	tm.outer_radius = 0.052
	tm.rings = 16
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = MaterialFactory.mat_unshaded(Color(col.r, col.g, col.b, 0.55), true)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ring)

	if not title.is_empty():
		var lbl := HoloUI.make_label(node, title, Vector3(0, 0.052, 0), 18, col, 0.0, HORIZONTAL_ALIGNMENT_CENTER, 0.0008)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return node

func _initialize_xr_or_desktop() -> void:
	xr_interface = XRServer.find_interface("OpenXR")
	if xr_interface != null:
		# Apply native 2160p render target multiplier BEFORE/DURING session setup!
		_apply_xr_render_quality()
		if not xr_interface.is_initialized():
			xr_interface.initialize()
		if xr_interface.is_initialized():
			is_xr_active = true
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			get_viewport().use_xr = true
			_apply_xr_render_quality()

			# Negotiate 90Hz / 72Hz on Pico 4 using Godot 4.6's get_available_display_refresh_rates()
			var rates: Array = []
			if xr_interface.has_method("get_available_display_refresh_rates"):
				rates = xr_interface.call("get_available_display_refresh_rates")
			elif xr_interface.has_method("get_supported_display_refresh_rates"):
				rates = xr_interface.call("get_supported_display_refresh_rates")
			if not rates.is_empty():
				var target_rate := 90.0 if rates.has(90.0) else (72.0 if rates.has(72.0) else float(rates[rates.size() - 1]))
				if target_rate > 0.0 and xr_interface.has_method("set_display_refresh_rate"):
					xr_interface.call("set_display_refresh_rate", target_rate)
					Engine.physics_ticks_per_second = int(round(target_rate))

	if not is_xr_active:
		# Desktop FPS / Automated Verification Simulator Setup
		xr_camera.current = true
		xr_camera.fov = 74.0
		xr_camera.position = Vector3(0, 1.68, 0)
		desktop_crosshair_dot = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.0025
		sm.height = 0.005
		desktop_crosshair_dot.mesh = sm
		desktop_crosshair_dot.position = Vector3(0, 0, -0.5)
		desktop_crosshair_dot.material_override = MaterialFactory.mat_unshaded(Color(0.28, 0.96, 1.0, 0.75), true)
		xr_camera.add_child(desktop_crosshair_dot)

func _apply_xr_render_quality() -> void:
	if xr_interface == null:
		return
	var r_scale := clampf(float(GameData.settings.get("render_scale", 1.45)), 1.0, 1.75)
	xr_interface.render_target_size_multiplier = r_scale
	# Disable peripheral fixed foveation pixelation so Pico 4 Pancake lenses stay sharp edge-to-edge
	if "foveation_level" in xr_interface:
		xr_interface.set("foveation_level", 0)
	if "foveation_dynamic" in xr_interface:
		xr_interface.set("foveation_dynamic", false)

func get_render_scale_label() -> String:
	var rs := float(GameData.settings.get("render_scale", 1.45))
	if rs >= 1.55:
		return "极致超采 1.60x (2406p)"
	elif rs >= 1.40:
		return "原生超清 1.45x (2180p)"
	elif rs >= 1.20:
		return "高清锐利 1.25x (1880p)"
	else:
		return "标准省电 1.00x (1504p)"

func cycle_render_scale() -> void:
	var rs := float(GameData.settings.get("render_scale", 1.45))
	var nxt := 1.60 if (rs >= 1.40 and rs < 1.55) else (1.00 if rs >= 1.55 else (1.25 if rs < 1.15 else 1.45))
	GameData.update_setting("render_scale", nxt)
	_apply_xr_render_quality()

func get_dominant_controller() -> XRController3D:
	return left_controller if str(GameData.settings.get("dominant_hand", "right")) == "left" else right_controller

func get_offhand_controller() -> XRController3D:
	return right_controller if str(GameData.settings.get("dominant_hand", "right")) == "left" else left_controller

func _build_weapons() -> void:
	primary_weapon = VRWeapon.new()
	primary_weapon.name = "PrimaryWeapon"
	add_child(primary_weapon)
	primary_weapon.setup_weapon(GameData.selected_primary_id)
	primary_weapon.haptic_requested.connect(_on_weapon_haptic)

	sidearm_weapon = VRWeapon.new()
	sidearm_weapon.name = "SidearmWeapon"
	add_child(sidearm_weapon)
	sidearm_weapon.setup_weapon("pistol")
	sidearm_weapon.haptic_requested.connect(_on_weapon_haptic)

	equip_slot(false)

func switch_primary_weapon_model(new_id: String) -> void:
	if not GameData.WEAPONS.has(new_id):
		return
	GameData.selected_primary_id = new_id
	GameData.save_game()
	primary_weapon.setup_weapon(new_id)
	equip_slot(false)
	AudioManager.play_2d("bolt_rack", 0.0, 1.0)

func equip_slot(use_sidearm_slot: bool) -> void:
	using_sidearm = use_sidearm_slot
	_offhand_grabbing_foregrip = false
	if using_sidearm:
		active_weapon = sidearm_weapon
		sidearm_weapon.set_holstered(false)
		primary_weapon.set_holstered(true)
	else:
		active_weapon = primary_weapon
		primary_weapon.set_holstered(false)
		sidearm_weapon.set_holstered(true)
	trigger_haptic(false, 0.45, 0.04)

func reload_all_weapons_full() -> void:
	primary_weapon.refresh_stats_from_upgrades()
	sidearm_weapon.refresh_stats_from_upgrades()

func _on_weapons_upgraded() -> void:
	reload_all_weapons_full()

func _on_weapon_haptic(is_offhand: bool, amplitude: float, duration: float) -> void:
	trigger_haptic(is_offhand, amplitude, duration)

func trigger_haptic(is_offhand: bool, amplitude: float, duration: float) -> void:
	if not is_xr_active:
		return
	var ctrl := get_offhand_controller() if is_offhand else get_dominant_controller()
	if ctrl:
		ctrl.trigger_haptic_pulse("haptic", 160.0, clampf(amplitude, 0.05, 1.0), duration, 0.0)

# === WRIST BIOMETRIC HUD & FLOATING SETTINGS MENU ===

func _build_wrist_hud() -> void:
	wrist_hud_root = Node3D.new()
	wrist_hud_root.name = "WristBiometricHUD"
	add_child(wrist_hud_root)

	var panel := HoloUI.make_panel_frame(wrist_hud_root, Vector2(0.175, 0.118), Vector3.ZERO, Color(0.22, 0.88, 1.0), 0.92)
	wrist_hp_label = HoloUI.make_label(panel, "HP 100 | 护甲 60", Vector3(0, 0.038, 0.012), 22, Color(0.95, 0.99, 1.0), 0.16, HORIZONTAL_ALIGNMENT_CENTER, 0.00056)

	var bar_bg_mat := MaterialFactory.mat_unshaded(Color(0.10, 0.14, 0.20)).duplicate() as StandardMaterial3D
	bar_bg_mat.render_priority = 4
	var hp_fill_mat := MaterialFactory.mat_neon(Color(0.22, 0.96, 0.52), 1.8).duplicate() as StandardMaterial3D
	hp_fill_mat.render_priority = 6
	var ar_fill_mat := MaterialFactory.mat_neon(Color(0.22, 0.85, 1.0), 1.8).duplicate() as StandardMaterial3D
	ar_fill_mat.render_priority = 6

	HoloUI._add_bar(panel, Vector3(0.145, 0.010, 0.004), Vector3(0, 0.019, 0.009), bar_bg_mat)
	wrist_hp_bar = HoloUI._add_bar(panel, Vector3(0.145, 0.010, 0.006), Vector3(0, 0.019, 0.011), hp_fill_mat)

	HoloUI._add_bar(panel, Vector3(0.145, 0.008, 0.004), Vector3(0, 0.004, 0.009), bar_bg_mat)
	wrist_armor_bar = HoloUI._add_bar(panel, Vector3(0.145, 0.008, 0.006), Vector3(0, 0.004, 0.011), ar_fill_mat)

	wrist_info_label = HoloUI.make_label(panel, "神盾核心: 100", Vector3(0, -0.014, 0.012), 19, Color(1.0, 0.78, 0.25), 0.16, HORIZONTAL_ALIGNMENT_CENTER, 0.00054)
	HoloUI.make_button(panel, Vector2(0.145, 0.025), Vector3(0, -0.039, 0.010), "战术设置 [MENU]", Callable(self, "toggle_floating_menu"), Color(0.25, 0.88, 1.0), 20, 0.00054)

func _update_wrist_hud() -> void:
	if not is_instance_valid(wrist_hp_label):
		return
	wrist_hp_label.text = "生命 %d/%d | 护甲 %d" % [int(ceil(GameData.hp)), int(GameData.max_hp), int(ceil(GameData.armor))]
	var hp_ratio := clampf(GameData.hp / maxf(1.0, GameData.max_hp), 0.001, 1.0)
	var ar_ratio := clampf(GameData.armor / maxf(1.0, GameData.max_armor), 0.001, 1.0)
	wrist_hp_bar.scale.x = hp_ratio
	wrist_hp_bar.position.x = -0.145 * (1.0 - hp_ratio) * 0.5
	wrist_armor_bar.scale.x = ar_ratio
	wrist_armor_bar.position.x = -0.145 * (1.0 - ar_ratio) * 0.5

	if GameData.in_run:
		wrist_info_label.text = "区域 %d/%d | 芯片:%d | 核心:%d" % [GameData.current_room_index, GameData.TOTAL_ROOMS_PER_RUN, GameData.active_perks.size(), GameData.aegis_cores]
	else:
		wrist_info_label.text = "基地整备 | 核心: %d" % GameData.aegis_cores

	if is_instance_valid(grenade_count_label):
		grenade_count_label.text = "手雷 x%d" % GameData.grenades
		grenade_slot_marker.visible = GameData.grenades > 0

func _build_floating_settings_menu() -> void:
	floating_menu_root = Node3D.new()
	floating_menu_root.name = "FloatingTacticalMenu"
	floating_menu_root.visible = false
	add_child(floating_menu_root)

	var frame := HoloUI.make_panel_frame(floating_menu_root, Vector2(1.26, 0.98), Vector3.ZERO, Color(0.22, 0.88, 1.0), 0.94)
	HoloUI.make_label(frame, "AEGIS TACTICAL & VR DISPLAY SETTINGS | 神盾战术与超清画质终端", Vector3(0, 0.41, 0.016), 24, Color(0.35, 0.94, 1.0), 1.18, HORIZONTAL_ALIGNMENT_CENTER, 0.0014)

	_menu_buttons["resolution"] = HoloUI.make_button(frame, Vector2(1.12, 0.088), Vector3(0.0, 0.29, 0.014), "", Callable(self, "cycle_render_scale"), Color(0.22, 0.98, 0.68), 22, 0.0014)

	_menu_buttons["reload"] = HoloUI.make_button(frame, Vector2(0.54, 0.085), Vector3(-0.29, 0.17, 0.014), "", Callable(self, "_cycle_reload_mode"), Color(1.0, 0.65, 0.2), 21, 0.00135)
	_menu_buttons["hand"] = HoloUI.make_button(frame, Vector2(0.54, 0.085), Vector3(0.29, 0.17, 0.014), "", Callable(self, "_cycle_dominant_hand"), Color(0.25, 0.85, 1.0), 21, 0.00135)

	_menu_buttons["move"] = HoloUI.make_button(frame, Vector2(0.54, 0.085), Vector3(-0.29, 0.05, 0.014), "", Callable(self, "_cycle_move_mode"), Color(0.25, 0.92, 0.62), 21, 0.00135)
	_menu_buttons["turn"] = HoloUI.make_button(frame, Vector2(0.54, 0.085), Vector3(0.29, 0.05, 0.014), "", Callable(self, "_cycle_turn_mode"), Color(0.25, 0.92, 0.62), 21, 0.00135)

	_menu_buttons["vignette"] = HoloUI.make_button(frame, Vector2(0.54, 0.085), Vector3(-0.29, -0.07, 0.014), "", Callable(self, "_toggle_vignette"), Color(0.65, 0.62, 1.0), 21, 0.00135)
	_menu_buttons["laser"] = HoloUI.make_button(frame, Vector2(0.54, 0.085), Vector3(0.29, -0.07, 0.014), "", Callable(self, "_toggle_laser"), Color(0.32, 0.95, 0.78), 21, 0.00135)

	_menu_buttons["calibrate"] = HoloUI.make_button(frame, Vector2(0.54, 0.085), Vector3(-0.29, -0.19, 0.014), "坐姿/站姿校准 [1.70m]", Callable(self, "calibrate_seated_standing_height"), Color(1.0, 0.78, 0.28), 21, 0.00135)
	_menu_buttons["difficulty"] = HoloUI.make_button(frame, Vector2(0.54, 0.085), Vector3(0.29, -0.19, 0.014), "", Callable(self, "_cycle_difficulty"), Color(1.0, 0.42, 0.36), 21, 0.00135)

	HoloUI.make_button(frame, Vector2(0.54, 0.088), Vector3(-0.29, -0.34, 0.014), "返回基地大厅 [RETURN HUB]", Callable(self, "_request_return_hub"), Color(1.0, 0.45, 0.25), 22, 0.00135)
	HoloUI.make_button(frame, Vector2(0.54, 0.088), Vector3(0.29, -0.34, 0.014), "关闭菜单继续 [RESUME]", Callable(self, "toggle_floating_menu"), Color(0.22, 0.92, 0.55), 22, 0.00135)

func toggle_floating_menu() -> void:
	floating_menu_root.visible = not floating_menu_root.visible
	if floating_menu_root.visible:
		var cam_pos := xr_camera.global_position
		var fwd := -xr_camera.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() < 0.01:
			fwd = Vector3.FORWARD
		fwd = fwd.normalized()
		var menu_pos := cam_pos + fwd * 1.35 + Vector3(0, -0.06, 0)
		floating_menu_root.look_at_from_position(menu_pos, cam_pos, Vector3.UP)
		floating_menu_root.rotate_object_local(Vector3.UP, PI)
		_refresh_menu_labels()
		if not is_xr_active:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if not is_xr_active and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	menu_toggled.emit(floating_menu_root.visible)

func _refresh_menu_labels() -> void:
	if _menu_buttons.is_empty():
		return
	HoloUI.set_button_text(_menu_buttons["resolution"], "VR 渲染分辨率: " + get_render_scale_label() + " [点击切换]")
	var r_mode := str(GameData.settings.get("reload_mode", "realistic"))
	HoloUI.set_button_text(_menu_buttons["reload"], "换弹: " + ("拟真抓匣上膛" if r_mode == "realistic" else "一键战术快换"))
	var d_hand := str(GameData.settings.get("dominant_hand", "right"))
	HoloUI.set_button_text(_menu_buttons["hand"], "持枪主手: " + ("右手 RIGHT" if d_hand == "right" else "左手 LEFT"))
	var m_mode := str(GameData.settings.get("move_mode", "smooth_head"))
	var m_txt := "平滑(头显定向)" if m_mode == "smooth_head" else ("平滑(副手定向)" if m_mode == "smooth_hand" else "抛物线瞬移 TELEPORT")
	HoloUI.set_button_text(_menu_buttons["move"], "移动: " + m_txt)
	var t_mode := str(GameData.settings.get("turn_mode", "snap_45"))
	var t_txt := "分段 45°" if t_mode == "snap_45" else ("分段 30°" if t_mode == "snap_30" else "平滑转向 SMOOTH")
	HoloUI.set_button_text(_menu_buttons["turn"], "转向: " + t_txt)
	HoloUI.set_button_text(_menu_buttons["vignette"], "防晕动态黑边: " + ("开启 ON" if bool(GameData.settings.get("comfort_vignette", true)) else "关闭 OFF"))
	HoloUI.set_button_text(_menu_buttons["laser"], "护木战术激光: " + ("开启 ON" if bool(GameData.settings.get("laser_sight", true)) else "关闭 OFF"))
	HoloUI.set_button_text(_menu_buttons["difficulty"], "难度: " + GameData.get_difficulty_name())

func _cycle_reload_mode() -> void:
	var nxt := "quick" if str(GameData.settings.get("reload_mode", "realistic")) == "realistic" else "realistic"
	GameData.update_setting("reload_mode", nxt)

func _cycle_dominant_hand() -> void:
	var nxt := "left" if str(GameData.settings.get("dominant_hand", "right")) == "right" else "right"
	GameData.update_setting("dominant_hand", nxt)

func _cycle_move_mode() -> void:
	var cur := str(GameData.settings.get("move_mode", "smooth_head"))
	var nxt := "smooth_hand" if cur == "smooth_head" else ("teleport" if cur == "smooth_hand" else "smooth_head")
	GameData.update_setting("move_mode", nxt)

func _cycle_turn_mode() -> void:
	var cur := str(GameData.settings.get("turn_mode", "snap_45"))
	var nxt := "snap_30" if cur == "snap_45" else ("smooth" if cur == "snap_30" else "snap_45")
	GameData.update_setting("turn_mode", nxt)

func _toggle_vignette() -> void:
	GameData.update_setting("comfort_vignette", not bool(GameData.settings.get("comfort_vignette", true)))

func _toggle_laser() -> void:
	GameData.update_setting("laser_sight", not bool(GameData.settings.get("laser_sight", true)))

func _cycle_difficulty() -> void:
	var d := (int(GameData.settings.get("difficulty", 1)) % 3) + 1
	GameData.update_setting("difficulty", d)

func calibrate_seated_standing_height() -> void:
	var raw_cam_y := xr_camera.position.y
	var desired := 1.70
	var offset := clampf(desired - raw_cam_y, -0.45, 0.65)
	GameData.update_setting("player_height_offset", offset)

func _request_return_hub() -> void:
	floating_menu_root.visible = false
	var main := get_tree().current_scene
	if main and main.has_method("return_to_hub"):
		main.call("return_to_hub")

func _on_settings_changed() -> void:
	xr_origin.position.y = float(GameData.settings.get("player_height_offset", 0.0))
	var right_dom := str(GameData.settings.get("dominant_hand", "right")) == "right"
	ammo_pouch_marker.position = Vector3(-0.21 if right_dom else 0.21, 0.0, -0.09)
	sidearm_holster_marker.position = Vector3(0.22 if right_dom else -0.22, -0.02, -0.06)
	grenade_slot_marker.position = Vector3(-0.13 if right_dom else 0.13, 0.28, -0.18)
	_apply_xr_render_quality()
	_refresh_menu_labels()

func _build_teleport_visuals() -> void:
	var seg_mesh := SphereMesh.new()
	seg_mesh.radius = 0.022
	seg_mesh.height = 0.044
	var seg_mat := MaterialFactory.mat_neon(Color(0.22, 0.92, 1.0), 2.2)
	for i in range(18):
		var m := MeshInstance3D.new()
		m.mesh = seg_mesh
		m.material_override = seg_mat
		m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		teleport_arc_nodes.append(m)

	teleport_target_ring = WeaponMeshBuilder._make_holo_ring(0.36, Color(0.22, 0.96, 0.72, 0.88))
	teleport_target_ring.rotation_degrees.x = 90.0
	teleport_target_ring.visible = false
	add_child(teleport_target_ring)

# === MAIN FRAME & PHYSICS LOOP ===

func _physics_process(delta: float) -> void:
	if _snap_turn_cooldown > 0.0:
		_snap_turn_cooldown = maxf(0.0, _snap_turn_cooldown - delta)

	# Fallback comfortable resting hand poses if a controller is asleep before first button press
	if is_xr_active:
		if not left_controller.get_has_tracking_data():
			left_controller.global_transform = xr_camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.22, -0.26, -0.40))
		if not right_controller.get_has_tracking_data():
			right_controller.global_transform = xr_camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.22, -0.26, -0.40))

	# Track controller velocities in world space
	_left_vel = _left_vel.lerp((left_controller.global_position - _left_prev_pos) / maxf(0.001, delta), 0.45)
	_right_vel = _right_vel.lerp((right_controller.global_position - _right_prev_pos) / maxf(0.001, delta), 0.45)
	_left_prev_pos = left_controller.global_position
	_right_prev_pos = right_controller.global_position

	_update_tactical_belt(delta)
	_update_wrist_hud_pose()

	if is_xr_active:
		_process_xr_locomotion_and_actions(delta)
	else:
		_process_desktop_simulator(delta)

	_update_weapon_transforms(delta)
	_update_vignette_and_flashes(delta)

func _update_tactical_belt(delta: float) -> void:
	var cam_local := xr_camera.position
	tactical_belt.position = Vector3(cam_local.x, maxf(0.52, cam_local.y - 0.56), cam_local.z)

	var cam_fwd := -xr_camera.transform.basis.z
	var pitch_deg := rad_to_deg(asin(clampf(cam_fwd.y, -1.0, 1.0)))
	if pitch_deg > -36.0:
		var flat_fwd := Vector3(cam_fwd.x, 0.0, cam_fwd.z)
		if flat_fwd.length_squared() > 0.01:
			var target_yaw := atan2(-flat_fwd.x, -flat_fwd.z)
			_belt_yaw = lerp_angle(_belt_yaw, target_yaw, delta * 10.0)
	tactical_belt.rotation = Vector3(0.0, _belt_yaw, 0.0)

	body_col_shape.position.x = cam_local.x
	body_col_shape.position.z = cam_local.z
	var cap := body_col_shape.shape as CapsuleShape3D
	var h := clampf(cam_local.y + float(GameData.settings.get("player_height_offset", 0.0)), 1.05, 2.05)
	cap.height = h
	body_col_shape.position.y = h * 0.5

func _update_wrist_hud_pose() -> void:
	var off_ctrl := get_offhand_controller()
	var right_dom := str(GameData.settings.get("dominant_hand", "right")) == "right"
	var side_x := 0.055 if right_dom else -0.055
	wrist_hud_root.global_transform = off_ctrl.global_transform
	wrist_hud_root.translate_object_local(Vector3(side_x, 0.046, 0.10))
	wrist_hud_root.rotate_object_local(Vector3.RIGHT, deg_to_rad(-58.0))
	# Always visible on forearm so player never loses sight of biometric HUD!
	wrist_hud_root.visible = true

func _process_xr_locomotion_and_actions(delta: float) -> void:
	var dom := get_dominant_controller()
	var off := get_offhand_controller()

	var move_stick := off.get_vector2("primary")
	var turn_stick := dom.get_vector2("primary")
	var dom_trig := maxf(dom.get_float("trigger"), 1.0 if (dom.is_button_pressed("trigger_click") or dom.is_button_pressed("select_button")) else 0.0)
	var dom_grip := dom.get_float("grip") > 0.60 or dom.is_button_pressed("grip_click")
	var off_trig_val := maxf(off.get_float("trigger"), 1.0 if (off.is_button_pressed("trigger_click") or off.is_button_pressed("select_button")) else 0.0)
	var off_trig := off_trig_val > 0.55
	var off_grip := off.get_float("grip") > 0.55 or off.is_button_pressed("grip_click")

	var dom_ax := dom.is_button_pressed("ax_button")
	var dom_by := dom.is_button_pressed("by_button")
	var dom_stick_click := dom.is_button_pressed("primary_click")
	var off_ax := off.is_button_pressed("ax_button")
	var off_by := off.is_button_pressed("by_button")
	var menu_btn := left_controller.is_button_pressed("menu_button") or right_controller.is_button_pressed("menu_button")

	# 1. Menu toggle (Menu button or Off-hand Y/B button)
	if (menu_btn and not _menu_btn_prev) or (off_by and not _off_by_prev):
		toggle_floating_menu()
	_menu_btn_prev = menu_btn
	_off_by_prev = off_by

	# 2. Turning
	var turning_active := false
	var turn_mode := str(GameData.settings.get("turn_mode", "snap_45"))
	if turn_mode == "smooth":
		if absf(turn_stick.x) > 0.18:
			_rotate_rig_around_head(-turn_stick.x * deg_to_rad(115.0) * delta)
			turning_active = true
	else:
		var step_deg := 30.0 if turn_mode == "snap_30" else 45.0
		if absf(turn_stick.x) > 0.65 and _snap_turn_cooldown <= 0.0:
			_rotate_rig_around_head(-signf(turn_stick.x) * deg_to_rad(step_deg))
			_snap_turn_cooldown = 0.28
			turning_active = true
		elif absf(turn_stick.x) < 0.30:
			_snap_turn_cooldown = 0.0

	# 3. Movement
	var m_mode := str(GameData.settings.get("move_mode", "smooth_head"))
	var move_speed := 4.15 * (1.30 if GameData.stim_buff_timer > 0.0 else 1.0)
	var moving_horiz := false

	if m_mode == "teleport":
		velocity.x = 0.0
		velocity.z = 0.0
		if move_stick.y > 0.58:
			_teleport_aiming = true
			_update_teleport_parabola(off.global_position, -off.global_transform.basis.z.normalized())
		else:
			if _teleport_aiming and _teleport_valid:
				_execute_teleport(_teleport_dest)
			_teleport_aiming = false
			_hide_teleport_visuals()
	else:
		_hide_teleport_visuals()
		var basis_node: Node3D = off if m_mode == "smooth_hand" else xr_camera
		var fwd := -basis_node.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
		var right := basis_node.global_transform.basis.x
		right.y = 0.0
		right = right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT

		if move_stick.length() > 0.14:
			var wish := (fwd * move_stick.y + right * move_stick.x) * move_speed
			velocity.x = wish.x
			velocity.z = wish.z
			moving_horiz = true
		else:
			velocity.x = move_toward(velocity.x, 0.0, 26.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 26.0 * delta)

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.2
	move_and_slide()

	var want_vig := (moving_horiz or turning_active) and bool(GameData.settings.get("comfort_vignette", true))
	_current_vignette = move_toward(_current_vignette, 0.62 if want_vig else 0.0, delta * 5.0)

	# 4. Dual-Hand UI Laser Interaction (Trigger OR A/X button clicks hovered 3D UI button!)
	var dom_click_edge := (dom_trig >= 0.55 and not _dom_trig_click_prev) or (dom_ax and not _dom_ax_prev)
	var off_click_edge := (off_trig and not _off_trig_prev) or (off_ax and not _off_ax_prev)
	_dom_trig_click_prev = (dom_trig >= 0.55)
	_off_ax_prev = off_ax

	var ui_hit := _update_dual_ui_laser_pointer(
		dom.global_position, -dom.global_transform.basis.z.normalized(), dom_click_edge,
		off.global_position, -off.global_transform.basis.z.normalized(), off_click_edge
	)

	# 5. Weapon Switching
	var near_sidearm := dom.global_position.distance_to(sidearm_holster_marker.global_position) < 0.22
	if (dom_stick_click and not _dom_stick_click_prev) or (dom_grip and near_sidearm and not _dom_stick_click_prev):
		equip_slot(not using_sidearm)
	_dom_stick_click_prev = dom_stick_click or (dom_grip and near_sidearm)

	# 6. Dominant Hand Weapon Controls
	if not ui_hit:
		active_weapon.update_trigger_input(dom_trig, delta)
		if dom_ax and not _dom_ax_prev:
			active_weapon.eject_magazine()
	else:
		active_weapon.update_trigger_input(0.0, delta)
	_dom_ax_prev = dom_ax

	if dom_by and not _dom_by_prev:
		if not active_weapon.rack_bolt_or_slide_release():
			if str(GameData.settings.get("reload_mode", "realistic")) == "quick":
				active_weapon.start_quick_reload()
	_dom_by_prev = dom_by

	if str(GameData.settings.get("reload_mode", "realistic")) == "quick":
		if active_weapon.ammo_in_mag < active_weapon.max_mag and dom.global_position.distance_to(ammo_pouch_marker.global_position) < 0.26:
			active_weapon.start_quick_reload()

	# 7. Off-Hand Multi-Interaction
	_process_offhand_interactions(off, off_grip, off_trig and not ui_hit)
	_off_grip_prev = off_grip
	_off_trig_prev = off_trig

func _process_offhand_interactions(off: XRController3D, off_grip: bool, off_trig: bool) -> void:
	var off_pos := off.global_position
	var off_vel := _left_vel if off == left_controller else _right_vel

	if is_instance_valid(held_magazine):
		held_magazine.global_transform = off.global_transform
		if active_weapon.try_insert_physical_magazine(off_pos):
			held_magazine.queue_free()
			held_magazine = null
			return
		if not off_grip:
			held_magazine.queue_free()
			held_magazine = null
		return

	if is_instance_valid(held_grenade):
		held_grenade.global_transform = off.global_transform
		if off_trig and not _off_trig_prev:
			held_grenade.arm_pin()
			trigger_haptic(true, 0.55, 0.05)
		if not off_grip:
			held_grenade.release_throw(off_vel)
			trigger_haptic(true, 0.45, 0.04)
			held_grenade = null
		return

	if _offhand_racking_bolt:
		if not off_grip:
			_offhand_racking_bolt = false
		else:
			var pull_vec := off_pos - _rack_start_pos
			var gun_back := active_weapon.global_transform.basis.z.normalized()
			if pull_vec.dot(gun_back) > 0.035:
				active_weapon.rack_bolt_or_slide_release()
				_offhand_racking_bolt = false
		return

	var fg_dist := off_pos.distance_to(active_weapon.get_foregrip_world_pos())
	active_weapon.show_foregrip_hint(fg_dist < 0.22 and not _offhand_grabbing_foregrip)

	if _offhand_grabbing_foregrip:
		if not off_grip or fg_dist > 0.42:
			_offhand_grabbing_foregrip = false
		return

	if off_grip and not _off_grip_prev:
		if (active_weapon.bolt_locked_open or not active_weapon.chambered) and active_weapon.mag_inserted:
			if off_pos.distance_to(active_weapon.get_slide_world_pos()) < 0.18:
				_offhand_racking_bolt = true
				_rack_start_pos = off_pos
				trigger_haptic(true, 0.35, 0.03)
				return

		if off_pos.distance_to(ammo_pouch_marker.global_position) < 0.23:
			held_magazine = WeaponMeshBuilder.build_loose_magazine_node(active_weapon.weapon_id)
			get_tree().current_scene.add_child(held_magazine)
			held_magazine.global_transform = off.global_transform
			AudioManager.play_3d("mag_out", off_pos, -4.0, 0.06)
			trigger_haptic(true, 0.48, 0.04)
			return

		if GameData.grenades > 0 and off_pos.distance_to(grenade_slot_marker.global_position) < 0.22:
			GameData.grenades -= 1
			GameData.stats_changed.emit()
			held_grenade = TacticalGrenade.new()
			held_grenade.is_held = true
			get_tree().current_scene.add_child(held_grenade)
			held_grenade.global_transform = off.global_transform
			AudioManager.play_3d("mag_out", off_pos, -3.0, 0.05)
			trigger_haptic(true, 0.55, 0.05)
			return

		if fg_dist < 0.23:
			_offhand_grabbing_foregrip = true
			trigger_haptic(true, 0.42, 0.04)
			return

func _update_weapon_transforms(delta: float) -> void:
	var dom := get_dominant_controller()
	var off := get_offhand_controller()

	if is_xr_active:
		active_weapon.is_two_handed = _offhand_grabbing_foregrip
		active_weapon.global_position = dom.global_position
		if _offhand_grabbing_foregrip:
			var aim_dir := (off.global_position - dom.global_position).normalized()
			if aim_dir.length_squared() > 0.01:
				var dom_up := dom.global_transform.basis.y.normalized()
				if absf(aim_dir.dot(dom_up)) > 0.95:
					dom_up = Vector3.UP
				active_weapon.look_at(dom.global_position + aim_dir, dom_up)
		else:
			active_weapon.global_transform.basis = dom.global_transform.basis
	else:
		active_weapon.is_two_handed = _desktop_ads
		var optic_y := -0.062 if active_weapon.weapon_id == "pistol" else (-0.079 if active_weapon.weapon_id == "shotgun" else -0.075)
		var target_local := Vector3(0.0, optic_y, -0.24) if _desktop_ads else Vector3(0.17, -0.15, -0.35)
		var dom_target := xr_camera.global_transform * Transform3D(Basis.IDENTITY, target_local)
		right_controller.global_transform = right_controller.global_transform.interpolate_with(dom_target, minf(1.0, delta * 24.0))
		left_controller.global_transform = xr_camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.22, -0.22, -0.38))
		active_weapon.global_transform = right_controller.global_transform

	var holstered_wpn := primary_weapon if using_sidearm else sidearm_weapon
	var marker := chest_sling_marker if using_sidearm else sidearm_holster_marker
	holstered_wpn.is_two_handed = false
	holstered_wpn.global_transform = marker.global_transform
	holstered_wpn.scale = Vector3(0.75, 0.75, 0.75)
	active_weapon.scale = Vector3.ONE

func _should_always_show_ui_laser() -> bool:
	if not GameData.in_run or floating_menu_root.visible:
		return true
	var main := get_tree().current_scene
	if main:
		if is_instance_valid(main.get("perk_pedestal")) or is_instance_valid(main.get("debrief_panel")):
			return true
		if bool(main.get("_gate_unlocked")):
			return true
	return false

func _update_dual_ui_laser_pointer(
	dom_origin: Vector3, dom_dir: Vector3, dom_click: bool,
	off_origin: Vector3, off_dir: Vector3, off_click: bool
) -> bool:
	var space := get_world_3d().direct_space_state
	var q_dom := PhysicsRayQueryParameters3D.create(dom_origin, dom_origin + dom_dir * 9.0)
	q_dom.collision_mask = (1 << 5) # Layer 6: VRUI
	q_dom.collide_with_areas = true
	q_dom.collide_with_bodies = false
	var hit := space.intersect_ray(q_dom)
	var ray_origin := dom_origin
	var ray_dir := dom_dir
	var click_just_pressed := dom_click
	var is_off := false

	if hit.is_empty() and is_xr_active:
		var q_off := PhysicsRayQueryParameters3D.create(off_origin, off_origin + off_dir * 9.0)
		q_off.collision_mask = (1 << 5)
		q_off.collide_with_areas = true
		q_off.collide_with_bodies = false
		var hit_off := space.intersect_ray(q_off)
		if not hit_off.is_empty():
			hit = hit_off
			ray_origin = off_origin
			ray_dir = off_dir
			click_just_pressed = off_click
			is_off = true

	if hit.is_empty():
		if is_instance_valid(_hovered_button):
			HoloUI.set_button_hovered(_hovered_button, false)
			_hovered_button = null

		# Always show guiding laser beam in Hub / Menu / Reward screen so VR players immediately see pointer!
		if is_xr_active and _should_always_show_ui_laser():
			var guide_len := 4.5
			var end_pt := dom_origin + dom_dir * guide_len
			var qw := PhysicsRayQueryParameters3D.create(dom_origin, end_pt)
			qw.collision_mask = (1 << 0)
			var wh := space.intersect_ray(qw)
			if not wh.is_empty():
				end_pt = wh["position"]
				guide_len = dom_origin.distance_to(end_pt)
			ui_laser_mat.albedo_color = Color(0.22, 0.88, 1.0, 0.45)
			ui_laser_beam.visible = guide_len > 0.05
			ui_laser_cursor.visible = true
			ui_laser_cursor.scale = Vector3(0.65, 0.65, 0.65)
			ui_laser_cursor.global_position = end_pt
			if ui_laser_beam.visible:
				var mid := (dom_origin + end_pt) * 0.5
				var up_ref := Vector3.UP if absf(dom_dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
				ui_laser_beam.look_at_from_position(mid, end_pt, up_ref)
				ui_laser_beam.scale = Vector3(0.75, 0.75, guide_len)
		else:
			ui_laser_beam.visible = false
			ui_laser_cursor.visible = false
		return false

	var col_area := hit["collider"] as Area3D
	var hit_pos: Vector3 = hit["position"]
	var dist := ray_origin.distance_to(hit_pos)

	if col_area != _hovered_button:
		if is_instance_valid(_hovered_button):
			HoloUI.set_button_hovered(_hovered_button, false)
		_hovered_button = col_area
		if is_instance_valid(_hovered_button):
			HoloUI.set_button_hovered(_hovered_button, true)
			trigger_haptic(is_off, 0.22, 0.025)

	ui_laser_mat.albedo_color = Color(0.25, 1.0, 0.68, 0.92)
	ui_laser_beam.visible = is_xr_active and dist > 0.04
	ui_laser_cursor.visible = true
	ui_laser_cursor.scale = Vector3.ONE
	ui_laser_cursor.global_position = hit_pos + (hit["normal"] as Vector3) * 0.012
	if ui_laser_beam.visible:
		var mid := (ray_origin + hit_pos) * 0.5
		var up_ref := Vector3.UP if absf(ray_dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		ui_laser_beam.look_at_from_position(mid, hit_pos, up_ref)
		ui_laser_beam.scale = Vector3(1.15, 1.15, dist)

	if click_just_pressed and is_instance_valid(_hovered_button):
		HoloUI.activate_button(_hovered_button)
		trigger_haptic(is_off, 0.52, 0.04)

	return true

# === PARABOLIC TELEPORT & HEAD-CENTRIC ROTATION ===

func _rotate_rig_around_head(angle_rad: float) -> void:
	var head_before := xr_camera.global_position
	xr_origin.rotate_y(angle_rad)
	var head_after := xr_camera.global_position
	global_position += (head_before - head_after)

func _update_teleport_parabola(start_pos: Vector3, dir: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var p := start_pos
	var v := dir * 8.8
	var dt := 0.045
	_teleport_valid = false

	for i in range(teleport_arc_nodes.size()):
		var next_p := p + v * dt + Vector3(0, -9.8 * 0.5 * dt * dt, 0)
		v.y -= 9.8 * dt
		teleport_arc_nodes[i].global_position = p
		teleport_arc_nodes[i].visible = true

		var q := PhysicsRayQueryParameters3D.create(p, next_p)
		q.collision_mask = (1 << 0)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var n: Vector3 = hit["normal"]
			if n.y > 0.65:
				_teleport_valid = true
				_teleport_dest = hit["position"]
				teleport_target_ring.global_position = _teleport_dest + Vector3(0, 0.03, 0)
				teleport_target_ring.visible = true
			for j in range(i + 1, teleport_arc_nodes.size()):
				teleport_arc_nodes[j].visible = false
			break
		p = next_p

	if not _teleport_valid:
		teleport_target_ring.visible = false

func _execute_teleport(dest: Vector3) -> void:
	var cam_offset := xr_camera.global_position - global_position
	cam_offset.y = 0.0
	global_position = dest - cam_offset
	_current_vignette = 0.85
	AudioManager.play_2d("ui_click", -3.0, 0.85)
	trigger_haptic(true, 0.4, 0.04)

func _hide_teleport_visuals() -> void:
	for m in teleport_arc_nodes:
		m.visible = false
	teleport_target_ring.visible = false

func teleport_player_to(world_pos: Vector3, facing_yaw_rad: float = 0.0) -> void:
	velocity = Vector3.ZERO
	if is_xr_active:
		var cam_fwd := -xr_camera.global_transform.basis.z
		var cur_yaw := atan2(-cam_fwd.x, -cam_fwd.z)
		xr_origin.rotate_y(facing_yaw_rad - cur_yaw)
		var cam_off := xr_camera.global_position - global_position
		cam_off.y = 0.0
		global_position = world_pos - cam_off
	else:
		global_position = world_pos
		_desktop_yaw = facing_yaw_rad
		_desktop_pitch = 0.0
		xr_camera.rotation = Vector3(_desktop_pitch, _desktop_yaw, 0.0)

# === DAMAGE, EMP REACTIVE ARMOR & VIGNETTE ===

func receive_enemy_damage(raw_dmg: float, _hit_origin: Vector3 = Vector3.ZERO) -> void:
	if GameData.hp <= 0.0:
		return
	var had_armor := GameData.armor > 1.0
	var res := GameData.apply_player_damage(raw_dmg)
	AudioManager.play_2d("player_hit", 0.5, 1.0)
	trigger_haptic(false, 0.85, 0.12)
	trigger_haptic(true, 0.85, 0.12)

	if had_armor and GameData.armor > 0.0:
		_shield_flash = 0.85
	else:
		_damage_flash = 1.0

	if bool(res.get("emp_triggered", false)):
		_trigger_emp_reactive_pulse()

	if bool(res.get("died", false)):
		player_died.emit()

func _trigger_emp_reactive_pulse() -> void:
	var center := xr_camera.global_position + Vector3(0, -0.5, 0)
	AudioManager.play_3d("emp_blast", center, 2.0, 0.02)
	VFXPool.spawn_shockwave(center, 7.2, Color(0.22, 0.82, 1.0), 0.45)
	GameData.combat_message.emit("电磁反应脉冲激活 EMP PULSE!", Color(0.3, 0.88, 1.0))

	for proj in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(proj) and (proj as Node3D).global_position.distance_to(center) <= 7.5:
			proj.queue_free()

	var stacks := GameData.get_perk_stacks("emp_reactive")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and (enemy as Node3D).global_position.distance_to(center) <= 7.2:
			if enemy.has_method("apply_emp_stun"):
				enemy.call("apply_emp_stun", 2.4 + 0.6 * stacks, 55.0 * stacks)

func _update_vignette_and_flashes(delta: float) -> void:
	_damage_flash = move_toward(_damage_flash, 0.0, delta * 2.4)
	_shield_flash = move_toward(_shield_flash, 0.0, delta * 2.8)
	if vignette_mat:
		vignette_mat.set_shader_parameter("vignette_strength", _current_vignette)
		vignette_mat.set_shader_parameter("damage_flash", _damage_flash)
		vignette_mat.set_shader_parameter("shield_flash", _shield_flash)

# === DESKTOP FPS SIMULATOR ===

func _unhandled_input(event: InputEvent) -> void:
	if is_xr_active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		_desktop_yaw -= mm.relative.x * 0.0024
		_desktop_pitch = clampf(_desktop_pitch - mm.relative.y * 0.0024, deg_to_rad(-82.0), deg_to_rad(82.0))
		xr_camera.rotation = Vector3(_desktop_pitch, _desktop_yaw, 0.0)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not floating_menu_root.visible and DisplayServer.get_name() != "headless":
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var ke := event as InputEventKey
		match ke.keycode:
			KEY_TAB, KEY_ESCAPE:
				toggle_floating_menu()
			KEY_1:
				equip_slot(false)
			KEY_2:
				equip_slot(true)
			KEY_R:
				active_weapon.start_quick_reload()
			KEY_G:
				_desktop_throw_grenade()

func _desktop_throw_grenade() -> void:
	if GameData.grenades <= 0:
		return
	GameData.grenades -= 1
	GameData.stats_changed.emit()
	var g := TacticalGrenade.new()
	get_tree().current_scene.add_child(g)
	g.global_position = xr_camera.global_position + (-xr_camera.global_transform.basis.z) * 0.45
	g.release_throw((-xr_camera.global_transform.basis.z) * 9.5)

func _process_desktop_simulator(delta: float) -> void:
	var in_vec := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): in_vec.y += 1.0
	if Input.is_physical_key_pressed(KEY_S): in_vec.y -= 1.0
	if Input.is_physical_key_pressed(KEY_D): in_vec.x += 1.0
	if Input.is_physical_key_pressed(KEY_A): in_vec.x -= 1.0
	in_vec = in_vec.normalized()

	var crouch := Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C)
	xr_camera.position.y = lerpf(xr_camera.position.y, 1.12 if crouch else 1.68, delta * 12.0)

	var fwd := -xr_camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	var right := xr_camera.global_transform.basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.01 else Vector3.RIGHT

	var spd := 4.35 * (1.30 if GameData.stim_buff_timer > 0.0 else 1.0)
	if in_vec.length_squared() > 0.01:
		velocity.x = (fwd * in_vec.y + right * in_vec.x).x * spd
		velocity.z = (fwd * in_vec.y + right * in_vec.x).z * spd
	else:
		velocity.x = move_toward(velocity.x, 0.0, 28.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 28.0 * delta)

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.2
	move_and_slide()

	_desktop_ads = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if is_instance_valid(desktop_crosshair_dot):
		desktop_crosshair_dot.visible = not _desktop_ads

	var lmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var click_edge := lmb and not _dom_trig_click_prev
	_dom_trig_click_prev = lmb

	var cam_pos := xr_camera.global_position
	var cam_dir := -xr_camera.global_transform.basis.z.normalized()
	var ui_hit := _update_dual_ui_laser_pointer(cam_pos, cam_dir, click_edge, cam_pos, cam_dir, false)
	if not ui_hit and not floating_menu_root.visible:
		active_weapon.update_trigger_input(1.0 if lmb else 0.0, delta)
	else:
		active_weapon.update_trigger_input(0.0, delta)
