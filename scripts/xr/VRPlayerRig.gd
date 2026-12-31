class_name VRPlayerRig
extends CharacterBody3D
## Pico 4 OpenXR 6DoF Player Rig (v2.0) with seamless Desktop FPS Simulator fallback.
## Features:
## - Standing vs. Seated Play Mode + One-Button Tactical Stand/Crouch Toggle & Raised Seated Belt
## - Off-Hand Palm-Up 3D Stereoscopic Slay-the-Spire Branching Map Projector (Schmitt-trigger hysteresis)
## - Upper-Chest Quickdraw Pistol Holster (1.35s auto-reload) & Dual-Channel Live-Parabola Grenade Throw
## - Zero-Snap Two-Hand Foregrip, Directional Hit Arc, Low-HP Heartbeat, and Zero-GC Pico 4 Optimizations

signal player_died
signal menu_toggled(is_open: bool)
signal map_node_chosen(node_id: String)

var is_xr_active: bool = false
var xr_interface: XRInterface

var xr_origin: XROrigin3D
var xr_camera: XRCamera3D
var left_controller: XRController3D
var right_controller: XRController3D

var left_glove: Node3D
var right_glove: Node3D

# Body-stabilized belt & upper-chest tactical rig
var tactical_belt: Node3D
var _belt_yaw: float = 0.0
var ammo_pouch_marker: Node3D
var sidearm_holster_marker: Node3D
var chest_sling_marker: Node3D
var grenade_slot_marker: Node3D
var grenade_count_label: Label3D

# Seated / Virtual Crouch state
var _virtual_crouched: bool = false
var _crouch_height_offset: float = 0.0
var _crouch_charge_accum: float = 0.0
var _seated_stick_crouch_prev: bool = false
var _off_stick_click_prev: bool = false

# Off-Hand Palm-Up 3D Branching Map HUD
var palm_map_hud: PalmMapHUD
var _palm_map_open: bool = false
var _palm_map_pinned: bool = false
var _palm_open_hold: float = 0.0
var _palm_close_hold: float = 0.0
var _palm_click_guard: float = 0.0

# Weapons & Held Items
var primary_weapon: VRWeapon
var sidearm_weapon: VRWeapon
var active_weapon: VRWeapon
var using_sidearm: bool = false
var _primary_kill_symbiotic_accum: int = 0

var held_magazine: Node3D = null
var held_grenade: TacticalGrenade = null
var _grenade_drawn_via_button: bool = false
var _offhand_grabbing_foregrip: bool = false
var _foregrip_blend: float = 0.0
var _foregrip_initial_rot_offset: Basis = Basis.IDENTITY
var _offhand_racking_bolt: bool = false
var _rack_start_pos: Vector3 = Vector3.ZERO
var _near_holster_prev: bool = false

# 6-Frame Peak Velocity Ring Buffer for Reliable VR Grenade Throwing
var _left_prev_pos: Vector3 = Vector3.ZERO
var _right_prev_pos: Vector3 = Vector3.ZERO
var _left_vel: Vector3 = Vector3.ZERO
var _right_vel: Vector3 = Vector3.ZERO
var _off_vel_ring: Array[Vector3] = []
const VEL_RING_SIZE := 6

# Live Grenade Parabolic Trajectory Preview + Blast Ring
var grenade_arc_nodes: Array[MeshInstance3D] = []
var grenade_blast_ring: MeshInstance3D

# Wrist Biometric Watch & Floating Settings Menu
var wrist_hud_root: Node3D
var wrist_hp_bar: MeshInstance3D
var wrist_armor_bar: MeshInstance3D
var wrist_hp_label: Label3D
var wrist_info_label: Label3D
var wrist_stance_btn: Area3D
var floating_menu_root: Node3D
var _menu_buttons := {}

# Dual-capable UI Laser Pointer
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

# Comfort Vignette, Directional Damage Arc & Low-HP Heartbeat
var vignette_quad: MeshInstance3D
var vignette_mat: ShaderMaterial
var _damage_flash: float = 0.0
var _shield_flash: float = 0.0
var _current_vignette: float = 0.0
var _hit_dir_uv: Vector2 = Vector2(0.0, -1.0)
var _hit_dir_strength: float = 0.0
var _low_hp_pulse: float = 0.0
var _heartbeat_accum: float = 0.0

# Active Relic Runtime Helpers (Kinetic Feeder, Tesla Shoulder Coil, Holo Decoy, Overlord)
var _move_dist_accum: float = 0.0
var _tesla_coil_timer: float = 1.5
var _overlord_ammo_accum: float = 0.0
var _active_decoys: Array[Dictionary] = []

# Physical Head/Upper-Torso Dodge Hitbox
var head_hitbox: Area3D
var body_col_shape: CollisionShape3D

# Pre-allocated physics ray queries (Zero GC on Pico 4!)
var _ui_dom_query := PhysicsRayQueryParameters3D.new()
var _ui_off_query := PhysicsRayQueryParameters3D.new()
var _ui_world_query := PhysicsRayQueryParameters3D.new()
var _parabola_query := PhysicsRayQueryParameters3D.new()

# Input edge states
var _snap_turn_cooldown: float = 0.0
var _dom_grip_prev: bool = false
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

	_init_ray_queries()
	_build_rig_hierarchy()
	_initialize_xr_or_desktop()
	_build_weapons()
	_build_wrist_hud()
	_build_palm_map_hud()
	_build_floating_settings_menu()
	_build_teleport_and_grenade_visuals()

	GameData.settings_changed.connect(_on_settings_changed)
	GameData.stats_changed.connect(_update_wrist_hud)
	GameData.perks_changed.connect(_on_perks_changed)
	GameData.map_updated.connect(_on_map_updated)
	GameData.weapon_unlocked_or_upgraded.connect(_on_weapons_upgraded)
	_on_settings_changed()
	_update_wrist_hud()

func _init_ray_queries() -> void:
	_ui_dom_query.collision_mask = (1 << 5)
	_ui_dom_query.collide_with_areas = true
	_ui_dom_query.collide_with_bodies = false
	_ui_off_query.collision_mask = (1 << 5)
	_ui_off_query.collide_with_areas = true
	_ui_off_query.collide_with_bodies = false
	_ui_world_query.collision_mask = (1 << 0)
	_ui_world_query.collide_with_bodies = true
	_ui_world_query.collide_with_areas = false
	_parabola_query.collision_mask = (1 << 0)
	_parabola_query.collide_with_bodies = true
	_parabola_query.collide_with_areas = false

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

	# Comfort Vignette & Directional Hit Quad (hidden when inactive to eliminate stereo alpha overdraw!)
	vignette_quad = MeshInstance3D.new()
	var vq := QuadMesh.new()
	vq.size = Vector2(2.6, 2.6)
	vignette_quad.mesh = vq
	vignette_quad.position = Vector3(0, 0, -0.35)
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = load("res://shaders/comfort_vignette.gdshader") as Shader
	vignette_quad.material_override = vignette_mat
	vignette_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vignette_quad.visible = false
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

	# Left & Right Pico 4 XR Controllers (strictly &"aim" pose for Godot 4.6 OpenXR 1.0 compatibility!)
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

	# Body-stabilized Tactical Belt & Upper-Chest Rig
	tactical_belt = Node3D.new()
	tactical_belt.name = "TacticalBelt"
	xr_origin.add_child(tactical_belt)

	ammo_pouch_marker = _build_belt_pouch_visual(Color(1.0, 0.65, 0.18), "弹匣袋 MAGS")
	tactical_belt.add_child(ammo_pouch_marker)

	# Upper-Chest Quickdraw Sidearm Holster (visible in downward glance, clear of chair armrests!)
	sidearm_holster_marker = _build_belt_pouch_visual(Color(0.25, 0.88, 1.0), "快拔配枪 PISTOL")
	tactical_belt.add_child(sidearm_holster_marker)

	chest_sling_marker = Node3D.new()
	chest_sling_marker.position = Vector3(0.02, 0.18, -0.17)
	tactical_belt.add_child(chest_sling_marker)

	grenade_slot_marker = _build_belt_pouch_visual(Color(0.25, 0.96, 0.55), "")
	tactical_belt.add_child(grenade_slot_marker)
	var g_vis := WeaponMeshBuilder.build_grenade_mesh()
	(g_vis["root"] as Node3D).scale = Vector3(0.85, 0.85, 0.85)
	grenade_slot_marker.add_child(g_vis["root"])
	grenade_count_label = HoloUI.make_label(grenade_slot_marker, "手雷 [X/抓]", Vector3(0, 0.068, 0), 19, Color(0.35, 1.0, 0.65), 0.0, HORIZONTAL_ALIGNMENT_CENTER, 0.00075)
	grenade_count_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED

	# High-Visibility UI Laser Pointer & Aiming Reticle Ring
	ui_laser_beam = MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.0045, 0.0045, 1.0)
	ui_laser_beam.mesh = lb
	ui_laser_mat = MaterialFactory.mat_unshaded(Color(0.22, 0.92, 1.0, 0.78), true, 15).duplicate() as StandardMaterial3D
	ui_laser_beam.material_override = ui_laser_mat
	ui_laser_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ui_laser_beam.visible = false
	add_child(ui_laser_beam)

	ui_laser_cursor = MeshInstance3D.new()
	ui_laser_cursor.mesh = MaterialFactory.make_low_sphere(0.018, 8, 4)
	ui_laser_cursor.material_override = MaterialFactory.mat_unshaded(Color(1.0, 0.88, 0.25, 0.98), true, 16)
	ui_laser_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ui_laser_cursor.visible = false
	add_child(ui_laser_cursor)

func _build_tactical_glove(is_left: bool) -> Node3D:
	var root := Node3D.new()
	var accent := Color(0.18, 0.92, 1.0) if is_left else Color(1.0, 0.65, 0.16)
	var mat_titanium := MaterialFactory.mat_lab_wall(Color(0.76, 0.82, 0.90), Vector3(1, 1, 1))
	var mat_dark := MaterialFactory.mat_dark_armor(Color(0.14, 0.17, 0.22))
	var mat_glow := MaterialFactory.mat_neon(accent, 2.4)

	WeaponMeshBuilder._add_box(root, Vector3(0.082, 0.032, 0.105), Vector3(0, -0.006, 0.035), mat_dark)
	WeaponMeshBuilder._add_box(root, Vector3(0.074, 0.012, 0.088), Vector3(0, 0.012, 0.038), mat_titanium)
	WeaponMeshBuilder._add_box(root, Vector3(0.018, 0.006, 0.068), Vector3(0, 0.019, 0.042), mat_glow)
	WeaponMeshBuilder._add_box(root, Vector3(0.068, 0.006, 0.010), Vector3(0, 0.019, -0.004), mat_glow)

	for f_i in range(4):
		var fx := -0.027 + float(f_i) * 0.018
		WeaponMeshBuilder._add_box(root, Vector3(0.014, 0.016, 0.048), Vector3(fx, -0.006, -0.036), mat_titanium)
	var thumb_x := 0.046 if is_left else -0.046
	var thumb := WeaponMeshBuilder._add_box(root, Vector3(0.018, 0.018, 0.048), Vector3(thumb_x, -0.004, 0.012), mat_titanium)
	thumb.rotation_degrees.y = -28.0 if is_left else 28.0

	WeaponMeshBuilder._add_box(root, Vector3(0.088, 0.052, 0.075), Vector3(0, -0.004, 0.118), mat_dark)
	WeaponMeshBuilder._add_box(root, Vector3(0.092, 0.056, 0.012), Vector3(0, -0.004, 0.084), mat_titanium)

	var halo := WeaponMeshBuilder._make_holo_ring(0.058, Color(accent.r, accent.g, accent.b, 0.55))
	halo.position = Vector3(0, 0.015, 0.015)
	halo.rotation_degrees.x = 35.0
	root.add_child(halo)
	return root

func _build_belt_pouch_visual(col: Color, title: String) -> Node3D:
	var node := Node3D.new()
	var ring := WeaponMeshBuilder._make_holo_ring(0.052, Color(col.r, col.g, col.b, 0.55))
	node.add_child(ring)
	if not title.is_empty():
		var lbl := HoloUI.make_label(node, title, Vector3(0, 0.054, 0), 18, col, 0.0, HORIZONTAL_ALIGNMENT_CENTER, 0.00078)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return node

func _initialize_xr_or_desktop() -> void:
	xr_interface = XRServer.find_interface("OpenXR")
	if xr_interface != null:
		_apply_xr_render_quality()
		if not xr_interface.is_initialized():
			xr_interface.initialize()
		if xr_interface.is_initialized():
			is_xr_active = true
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			get_viewport().use_xr = true
			_apply_xr_render_quality()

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
		xr_camera.current = true
		xr_camera.fov = 74.0
		xr_camera.position = Vector3(0, 1.68, 0)
		desktop_crosshair_dot = MeshInstance3D.new()
		desktop_crosshair_dot.mesh = MaterialFactory.make_low_sphere(0.0025, 6, 3)
		desktop_crosshair_dot.position = Vector3(0, 0, -0.5)
		desktop_crosshair_dot.material_override = MaterialFactory.mat_unshaded(Color(0.28, 0.96, 1.0, 0.75), true)
		xr_camera.add_child(desktop_crosshair_dot)

# v2.1 quality tiers: scale / foveation / dynamic / MSAA (Viewport.MSAA enum)
const QUALITY_TIERS := [
	{"name": "performance", "scale": 1.00, "fov": 3, "dyn": true, "msaa": 1},
	{"name": "balanced", "scale": 1.25, "fov": 2, "dyn": true, "msaa": 1},
	{"name": "high", "scale": 1.45, "fov": 2, "dyn": true, "msaa": 2},
	{"name": "ultra", "scale": 1.60, "fov": 1, "dyn": true, "msaa": 2},
]
func _quality_tier() -> Dictionary:
	var rs := float(GameData.settings.get("render_scale", 1.25))
	var best: Dictionary = QUALITY_TIERS[1]
	var best_d := 999.0
	for t in QUALITY_TIERS:
		var d := absf(float(t["scale"]) - rs)
		if d < best_d:
			best_d = d
			best = t
	return best
func _apply_xr_render_quality() -> void:
	if xr_interface == null:
		return
	var tier := _quality_tier()
	var r_scale := clampf(float(GameData.settings.get("render_scale", 1.25)), 1.0, 1.75)
	xr_interface.render_target_size_multiplier = r_scale
	if "foveation_level" in xr_interface:
		xr_interface.set("foveation_level", int(tier["fov"]))
	if "foveation_dynamic" in xr_interface:
		xr_interface.set("foveation_dynamic", bool(tier["dyn"]))
	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = int(tier["msaa"]) as Viewport.MSAA

func get_render_scale_label() -> String:
	var rs := float(GameData.settings.get("render_scale", 1.25))
	if rs >= 1.55:
		return "极致超采 1.60x (2406p)"
	elif rs >= 1.40:
		return "原生超清 1.45x (2180p)"
	elif rs >= 1.20:
		return "高清锐利 1.25x (1880p)"
	else:
		return "标准省电 1.00x (1504p)"

func cycle_render_scale() -> void:
	var rs := float(GameData.settings.get("render_scale", 1.25))
	var nxt := 1.60 if (rs >= 1.40 and rs < 1.55) else (1.00 if rs >= 1.55 else (1.25 if rs < 1.15 else 1.45))
	GameData.update_setting("render_scale", nxt)
	_apply_xr_render_quality()

func is_seated_mode() -> bool:
	return str(GameData.settings.get("stance_mode", "standing")) == "seated"

func get_stance_label() -> String:
	if is_seated_mode():
		return "坐姿游玩 SEATED (右摇杆下推/左摇杆按下: 一键蹲姿)"
	return "站立游玩 STANDING (1:1 真实空间下蹲)"

func toggle_stance_mode() -> void:
	var next_mode := "seated" if not is_seated_mode() else "standing"
	_virtual_crouched = false
	_crouch_height_offset = 0.0
	if next_mode == "seated":
		var raw_cam_y := xr_camera.position.y
		var auto_off := clampf(1.70 - raw_cam_y, 0.0, 0.68)
		if auto_off < 0.12 and not is_xr_active:
			auto_off = 0.0
		GameData.settings["player_height_offset"] = auto_off
	else:
		GameData.settings["player_height_offset"] = 0.0
	GameData.update_setting("stance_mode", next_mode)

func toggle_virtual_crouch() -> void:
	if not is_seated_mode():
		return
	_virtual_crouched = not _virtual_crouched
	AudioManager.play_2d("ui_click", -3.5, 0.85 if _virtual_crouched else 1.15)
	trigger_haptic(false, 0.32, 0.03)
	_update_wrist_hud()

func is_tactically_crouched() -> bool:
	if is_seated_mode():
		return _virtual_crouched
	var eff_head_y := xr_camera.position.y + float(GameData.settings.get("player_height_offset", 0.0))
	return eff_head_y < 1.32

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
	primary_weapon.weapon_killed_enemy.connect(_on_weapon_killed_enemy)

	sidearm_weapon = VRWeapon.new()
	sidearm_weapon.name = "SidearmWeapon"
	add_child(sidearm_weapon)
	sidearm_weapon.setup_weapon("pistol")
	sidearm_weapon.haptic_requested.connect(_on_weapon_haptic)
	sidearm_weapon.weapon_killed_enemy.connect(_on_weapon_killed_enemy)

	equip_slot(false)

func _on_weapon_killed_enemy(wpn_id: String, _was_crit: bool) -> void:
	# Symbiotic Auto-Loader Holster (#36 sd_symbiotic_holster)
	if GameData.has_relic("sd_symbiotic_holster"):
		if wpn_id == "pistol":
			primary_weapon.instant_refill_and_chamber()
			GameData.combat_message.emit("🔄 共生枪套：主武器已瞬间满膛！", Color(0.28, 0.94, 1.0))
		else:
			_primary_kill_symbiotic_accum += 1
			if _primary_kill_symbiotic_accum >= 3:
				_primary_kill_symbiotic_accum = 0
				sidearm_weapon.instant_refill_and_chamber()
				if GameData.grenades < GameData.max_grenades and randf() < 0.50:
					GameData.grenades += 1
					GameData.stats_changed.emit()

func switch_primary_weapon_model(new_id: String) -> void:
	if not GameData.WEAPONS.has(new_id):
		return
	GameData.selected_primary_id = new_id
	GameData.save_game()
	primary_weapon.setup_weapon(new_id)
	equip_slot(false)
	AudioManager.play_2d("bolt_rack", 0.0, 1.0)

func equip_slot(use_sidearm_slot: bool, is_quickdraw: bool = false) -> void:
	using_sidearm = use_sidearm_slot
	_offhand_grabbing_foregrip = false
	_foregrip_blend = 0.0
	if using_sidearm:
		active_weapon = sidearm_weapon
		sidearm_weapon.set_holstered(false)
		primary_weapon.set_holstered(true)
		if is_quickdraw:
			sidearm_weapon.notify_quickdraw()
	else:
		active_weapon = primary_weapon
		primary_weapon.set_holstered(false)
		sidearm_weapon.set_holstered(true)
	trigger_haptic(false, 0.45, 0.04)

func reload_all_weapons_full() -> void:
	primary_weapon.instant_refill_and_chamber()
	sidearm_weapon.instant_refill_and_chamber()

func _on_weapons_upgraded() -> void:
	primary_weapon.refresh_stats_from_upgrades()
	sidearm_weapon.refresh_stats_from_upgrades()

func _on_perks_changed() -> void:
	primary_weapon.refresh_stats_from_upgrades()
	sidearm_weapon.refresh_stats_from_upgrades()
	_update_wrist_hud()
	if is_instance_valid(palm_map_hud):
		palm_map_hud.rebuild_graph_visuals()

func _on_weapon_haptic(is_offhand: bool, amplitude: float, duration: float) -> void:
	trigger_haptic(is_offhand, amplitude, duration)

func trigger_haptic(is_offhand: bool, amplitude: float, duration: float) -> void:
	if not is_xr_active:
		return
	var ctrl := get_offhand_controller() if is_offhand else get_dominant_controller()
	if ctrl:
		ctrl.trigger_haptic_pulse("haptic", 160.0, clampf(amplitude, 0.05, 1.0), duration, 0.0)

# === WRIST BIOMETRIC HUD, PALM-UP 3D BRANCHING MAP & FLOATING SETTINGS MENU ===

func _build_wrist_hud() -> void:
	wrist_hud_root = Node3D.new()
	wrist_hud_root.name = "WristBiometricHUD"
	add_child(wrist_hud_root)

	var panel := HoloUI.make_panel_frame(wrist_hud_root, Vector2(0.185, 0.130), Vector3.ZERO, Color(0.22, 0.88, 1.0), 0.92)
	wrist_hp_label = HoloUI.make_label(panel, "HP 100 | 护甲 60", Vector3(0, 0.044, 0.012), 21, Color(0.95, 0.99, 1.0), 0.17, HORIZONTAL_ALIGNMENT_CENTER, 0.00054)

	var bar_bg_mat := MaterialFactory.mat_unshaded(Color(0.10, 0.14, 0.20), false, 4)
	var hp_fill_mat := MaterialFactory.mat_neon(Color(0.22, 0.96, 0.52), 1.8, 6)
	var ar_fill_mat := MaterialFactory.mat_neon(Color(0.22, 0.85, 1.0), 1.8, 6)

	HoloUI._add_bar(panel, Vector3(0.152, 0.010, 0.004), Vector3(0, 0.025, 0.009), bar_bg_mat)
	wrist_hp_bar = HoloUI._add_bar(panel, Vector3(0.152, 0.010, 0.006), Vector3(0, 0.025, 0.011), hp_fill_mat)

	HoloUI._add_bar(panel, Vector3(0.152, 0.008, 0.004), Vector3(0, 0.010, 0.009), bar_bg_mat)
	wrist_armor_bar = HoloUI._add_bar(panel, Vector3(0.152, 0.008, 0.006), Vector3(0, 0.010, 0.011), ar_fill_mat)

	wrist_info_label = HoloUI.make_label(panel, "神盾核心: 120", Vector3(0, -0.008, 0.012), 18, Color(1.0, 0.78, 0.25), 0.17, HORIZONTAL_ALIGNMENT_CENTER, 0.00052)
	HoloUI.make_button(panel, Vector2(0.074, 0.025), Vector3(-0.040, -0.039, 0.010), "设置 MENU", Callable(self, "toggle_floating_menu"), Color(0.25, 0.88, 1.0), 18, 0.00050)
	wrist_stance_btn = HoloUI.make_button(panel, Vector2(0.074, 0.025), Vector3(0.040, -0.039, 0.010), "星图 MAP", Callable(self, "_on_wrist_aux_button"), Color(0.25, 0.96, 0.65), 18, 0.00050)

func _on_wrist_aux_button() -> void:
	if GameData.in_run and not GameData.is_room_combat_active:
		_palm_map_pinned = not _palm_map_pinned
		_set_palm_map_visible(_palm_map_pinned)
	elif is_seated_mode():
		toggle_virtual_crouch()
	else:
		toggle_stance_mode()

func _build_palm_map_hud() -> void:
	palm_map_hud = PalmMapHUD.new()
	palm_map_hud.name = "OffhandPalmMapHUD"
	add_child(palm_map_hud)
	palm_map_hud.setup_map_view(true)
	palm_map_hud.visible = false
	HoloUI.set_panel_interactive(palm_map_hud, false)
	palm_map_hud.map_node_selected.connect(_on_palm_map_node_selected)

func _on_map_updated() -> void:
	if is_instance_valid(palm_map_hud):
		palm_map_hud.rebuild_graph_visuals()

func _on_palm_map_node_selected(node_id: String) -> void:
	_palm_map_pinned = false
	_set_palm_map_visible(false)
	map_node_chosen.emit(node_id)
	var main := get_tree().current_scene
	if main and main.has_method("travel_to_map_node"):
		main.call("travel_to_map_node", node_id)

func _set_palm_map_visible(vis: bool) -> void:
	if _palm_map_open == vis:
		return
	_palm_map_open = vis
	if is_instance_valid(palm_map_hud):
		if vis:
			palm_map_hud.rebuild_graph_visuals()
			_palm_click_guard = 0.20
			trigger_haptic(true, 0.28, 0.03)
		palm_map_hud.visible = vis
		HoloUI.set_panel_interactive(palm_map_hud, vis)

## Anatomical PICO 4 Off-Hand Palm-Up Alignment Dot Product (under pose = &"aim")
func evaluate_palm_up_alignment(off_basis: Basis, off_pos: Vector3, eye_pos: Vector3) -> float:
	var right_dom := str(GameData.settings.get("dominant_hand", "right")) == "right"
	var side_sign := 1.0 if right_dom else -1.0
	var palm_normal := (off_basis.x * (0.9397 * side_sign) - off_basis.y * 0.3420).normalized()
	var to_eye := eye_pos - off_pos
	var hand_to_eye := to_eye.normalized() if to_eye.length_squared() > 0.001 else Vector3.UP
	var u_ref := (Vector3.UP * 0.45 + hand_to_eye * 0.55).normalized()
	return palm_normal.dot(u_ref)

func _update_palm_up_map(delta: float) -> void:
	if _palm_click_guard > 0.0:
		_palm_click_guard = maxf(0.0, _palm_click_guard - delta)

	# Auto-hide immediately when combat starts or floating settings menu is open!
	var can_view_map := (not GameData.is_room_combat_active) and GameData.in_run and (not floating_menu_root.visible)
	if not can_view_map or is_instance_valid(held_grenade) or is_instance_valid(held_magazine) or _offhand_grabbing_foregrip:
		_palm_map_pinned = false
		_palm_open_hold = 0.0
		_palm_close_hold = 0.0
		_set_palm_map_visible(false)
		return

	var off := get_offhand_controller()
	var eye_pos := xr_camera.global_position

	if is_xr_active and not _palm_map_pinned:
		var align := evaluate_palm_up_alignment(off.global_transform.basis, off.global_position, eye_pos)
		if not _palm_map_open:
			if align >= 0.72:
				_palm_open_hold += delta
				if _palm_open_hold >= 0.10:
					_set_palm_map_visible(true)
			else:
				_palm_open_hold = 0.0
		else:
			if align < 0.48:
				_palm_close_hold += delta
				if _palm_close_hold >= 0.15:
					_set_palm_map_visible(false)
			else:
				_palm_close_hold = 0.0
	elif _palm_map_pinned and not _palm_map_open:
		_set_palm_map_visible(true)

	if _palm_map_open and is_instance_valid(palm_map_hud):
		var target_pos: Vector3
		if is_xr_active:
			target_pos = off.global_position + Vector3(0, 0.145, 0) + (eye_pos - off.global_position).normalized() * 0.04
		else:
			target_pos = xr_camera.global_transform * Vector3(-0.12, 0.06, -0.54)
		if palm_map_hud.global_position.distance_squared_to(target_pos) > 1.5:
			palm_map_hud.global_position = target_pos
		else:
			palm_map_hud.global_position = palm_map_hud.global_position.lerp(target_pos, 1.0 - exp(-22.0 * delta))
		palm_map_hud.look_at(eye_pos, Vector3.UP)
		palm_map_hud.rotate_object_local(Vector3.UP, PI)

func _is_ray_near_open_palm_map(ray_origin: Vector3, ray_dir: Vector3) -> bool:
	if not _palm_map_open or not is_instance_valid(palm_map_hud):
		return false
	var plane_n := palm_map_hud.global_transform.basis.z.normalized()
	var denom := ray_dir.dot(plane_n)
	if absf(denom) < 0.01:
		return false
	var t := (palm_map_hud.global_position - ray_origin).dot(plane_n) / denom
	if t < 0.02 or t > 2.5:
		return false
	var hit_world := ray_origin + ray_dir * t
	var local_pt := palm_map_hud.to_local(hit_world)
	# 4cm fire-suppression guard halo around the 0.32m x 0.42m holographic map!
	return absf(local_pt.x) <= (PalmMapHUD.PANEL_W * 0.5 + 0.045) and absf(local_pt.y) <= (PalmMapHUD.PANEL_H * 0.5 + 0.045)

func _update_wrist_hud() -> void:
	if not is_instance_valid(wrist_hp_label):
		return
	var ar_total := int(ceil(GameData.armor + GameData.overcharge_armor))
	HoloUI.set_label_text(wrist_hp_label, "生命 %d/%d | 护甲 %d" % [int(ceil(GameData.hp)), int(GameData.max_hp), ar_total])
	var hp_ratio := clampf(GameData.hp / maxf(1.0, GameData.max_hp), 0.001, 1.0)
	var ar_ratio := clampf((GameData.armor + GameData.overcharge_armor) / maxf(1.0, GameData.max_armor), 0.001, 1.25)
	wrist_hp_bar.scale.x = hp_ratio
	wrist_hp_bar.position.x = -0.152 * (1.0 - hp_ratio) * 0.5
	wrist_armor_bar.scale.x = minf(1.0, ar_ratio)
	wrist_armor_bar.position.x = -0.152 * (1.0 - minf(1.0, ar_ratio)) * 0.5

	if GameData.in_run:
		HoloUI.set_label_text(wrist_info_label, "层 %d/%d | ₵%d | 藏品:%d" % [GameData.current_room_index, GameData.TOTAL_ROOMS_PER_RUN, GameData.run_credits, GameData.active_perks.size()])
	else:
		var stance_short := ("坐姿:蹲" if _virtual_crouched else "坐姿:站") if is_seated_mode() else "站立模式"
		HoloUI.set_label_text(wrist_info_label, "%s | 核心:%d" % [stance_short, GameData.aegis_cores])

	if is_instance_valid(wrist_stance_btn):
		if GameData.in_run and not GameData.is_room_combat_active:
			HoloUI.set_button_text(wrist_stance_btn, "星图 MAP")
		elif is_seated_mode():
			HoloUI.set_button_text(wrist_stance_btn, "起立 STAND" if _virtual_crouched else "蹲姿 CROUCH")
		else:
			HoloUI.set_button_text(wrist_stance_btn, "切坐姿 SEAT")

	if is_instance_valid(grenade_count_label):
		HoloUI.set_label_text(grenade_count_label, "手雷 x%d [X/抓]" % GameData.grenades)
		grenade_slot_marker.visible = GameData.grenades > 0

func _build_floating_settings_menu() -> void:
	floating_menu_root = Node3D.new()
	floating_menu_root.name = "FloatingTacticalMenu"
	floating_menu_root.visible = false
	add_child(floating_menu_root)

	var frame := HoloUI.make_panel_frame(floating_menu_root, Vector2(1.28, 1.06), Vector3.ZERO, Color(0.22, 0.88, 1.0), 0.94)
	HoloUI.make_label(frame, "AEGIS TACTICAL & VR STANCE TERMINAL | 神盾坐姿/站姿与超清画质终端", Vector3(0, 0.45, 0.016), 23, Color(0.35, 0.94, 1.0), 1.20, HORIZONTAL_ALIGNMENT_CENTER, 0.0014)

	_menu_buttons["stance"] = HoloUI.make_button(frame, Vector2(1.14, 0.084), Vector3(0.0, 0.34, 0.014), "", Callable(self, "toggle_stance_mode"), Color(1.0, 0.78, 0.22), 22, 0.00135)
	_menu_buttons["resolution"] = HoloUI.make_button(frame, Vector2(1.14, 0.082), Vector3(0.0, 0.23, 0.014), "", Callable(self, "cycle_render_scale"), Color(0.22, 0.98, 0.68), 21, 0.00135)

	_menu_buttons["reload"] = HoloUI.make_button(frame, Vector2(0.55, 0.080), Vector3(-0.295, 0.12, 0.014), "", Callable(self, "_cycle_reload_mode"), Color(1.0, 0.65, 0.2), 20, 0.00132)
	_menu_buttons["hand"] = HoloUI.make_button(frame, Vector2(0.55, 0.080), Vector3(0.295, 0.12, 0.014), "", Callable(self, "_cycle_dominant_hand"), Color(0.25, 0.85, 1.0), 20, 0.00132)

	_menu_buttons["move"] = HoloUI.make_button(frame, Vector2(0.55, 0.080), Vector3(-0.295, 0.01, 0.014), "", Callable(self, "_cycle_move_mode"), Color(0.25, 0.92, 0.62), 20, 0.00132)
	_menu_buttons["turn"] = HoloUI.make_button(frame, Vector2(0.55, 0.080), Vector3(0.295, 0.01, 0.014), "", Callable(self, "_cycle_turn_mode"), Color(0.25, 0.92, 0.62), 20, 0.00132)

	_menu_buttons["vignette"] = HoloUI.make_button(frame, Vector2(0.55, 0.080), Vector3(-0.295, -0.10, 0.014), "", Callable(self, "_toggle_vignette"), Color(0.65, 0.62, 1.0), 20, 0.00132)
	_menu_buttons["laser"] = HoloUI.make_button(frame, Vector2(0.55, 0.080), Vector3(0.295, -0.10, 0.014), "", Callable(self, "_toggle_laser"), Color(0.32, 0.95, 0.78), 20, 0.00132)

	_menu_buttons["calibrate"] = HoloUI.make_button(frame, Vector2(0.55, 0.080), Vector3(-0.295, -0.21, 0.014), "重校当前身高 [1.70m]", Callable(self, "calibrate_seated_standing_height"), Color(1.0, 0.78, 0.28), 20, 0.00132)
	_menu_buttons["difficulty"] = HoloUI.make_button(frame, Vector2(0.55, 0.080), Vector3(0.295, -0.21, 0.014), "", Callable(self, "_cycle_difficulty"), Color(1.0, 0.42, 0.36), 20, 0.00132)

	HoloUI.make_button(frame, Vector2(0.55, 0.086), Vector3(-0.295, -0.36, 0.014), "返回基地大厅 [RETURN HUB]", Callable(self, "_request_return_hub"), Color(1.0, 0.45, 0.25), 21, 0.00135)
	HoloUI.make_button(frame, Vector2(0.55, 0.086), Vector3(0.295, -0.36, 0.014), "关闭菜单继续 [RESUME]", Callable(self, "toggle_floating_menu"), Color(0.22, 0.92, 0.55), 21, 0.00135)

	HoloUI.set_panel_interactive(floating_menu_root, false)

func toggle_floating_menu() -> void:
	var open_next := not floating_menu_root.visible
	floating_menu_root.visible = open_next
	HoloUI.set_panel_interactive(floating_menu_root, open_next)
	if open_next:
		_set_palm_map_visible(false)
		var cam_pos := xr_camera.global_position
		var fwd := -xr_camera.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() < 0.01:
			fwd = Vector3.FORWARD
		fwd = fwd.normalized()
		var menu_pos := cam_pos + fwd * 1.35 + Vector3(0, -0.05, 0)
		floating_menu_root.look_at_from_position(menu_pos, cam_pos, Vector3.UP)
		floating_menu_root.rotate_object_local(Vector3.UP, PI)
		_refresh_menu_labels()
		if not is_xr_active:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if not is_xr_active and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	menu_toggled.emit(open_next)

func _refresh_menu_labels() -> void:
	if _menu_buttons.is_empty():
		return
	HoloUI.set_button_text(_menu_buttons["stance"], "姿态模式: " + get_stance_label())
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
	var offset := clampf(desired - raw_cam_y, -0.45, 0.68)
	_virtual_crouched = false
	GameData.update_setting("player_height_offset", offset)

func _request_return_hub() -> void:
	floating_menu_root.visible = false
	HoloUI.set_panel_interactive(floating_menu_root, false)
	var main := get_tree().current_scene
	if main and main.has_method("return_to_hub"):
		main.call("return_to_hub")

func _on_settings_changed() -> void:
	if not is_seated_mode():
		_virtual_crouched = false
		_crouch_height_offset = 0.0
	var base_off := float(GameData.settings.get("player_height_offset", 0.0))
	xr_origin.position.y = base_off + _crouch_height_offset

	var right_dom := str(GameData.settings.get("dominant_hand", "right")) == "right"
	var seated := is_seated_mode()
	# Seated mode widens & raises ammo pouch clear of chair armrests/thighs; Upper-chest quickdraw holster stays accessible in both!
	ammo_pouch_marker.position = Vector3((-0.24 if seated else -0.21) if right_dom else (0.24 if seated else 0.21), 0.06 if seated else 0.0, -0.14 if seated else -0.09)
	sidearm_holster_marker.position = Vector3(0.16 if right_dom else -0.16, 0.22, -0.19)
	grenade_slot_marker.position = Vector3(-0.15 if right_dom else 0.15, 0.25, -0.19)

	_apply_xr_render_quality()
	_refresh_menu_labels()
	_update_wrist_hud()

func _build_teleport_and_grenade_visuals() -> void:
	var seg_mesh := MaterialFactory.make_low_sphere(0.022, 8, 4)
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

	# Live Grenade Parabolic Trajectory Preview Nodes + Ground Blast Radius Ring!
	var g_seg_mesh := MaterialFactory.make_low_sphere(0.020, 8, 4)
	var g_seg_mat := MaterialFactory.mat_unshaded(Color(1.0, 0.58, 0.16, 0.92), true, 12)
	for i in range(22):
		var gm := MeshInstance3D.new()
		gm.mesh = g_seg_mesh
		gm.material_override = g_seg_mat
		gm.visible = false
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gm)
		grenade_arc_nodes.append(gm)

	grenade_blast_ring = WeaponMeshBuilder._make_holo_ring(1.0, Color(1.0, 0.36, 0.14, 0.72))
	grenade_blast_ring.rotation_degrees.x = 90.0
	grenade_blast_ring.visible = false
	add_child(grenade_blast_ring)

# === MAIN FRAME & PHYSICS LOOP ===

func _physics_process(delta: float) -> void:
	if _snap_turn_cooldown > 0.0:
		_snap_turn_cooldown = maxf(0.0, _snap_turn_cooldown - delta)

	# Smooth Seated Virtual Stand/Crouch Camera Height Interpolation (-0.48m behind cover!)
	var target_crouch_y := -0.48 if (is_seated_mode() and _virtual_crouched) else 0.0
	_crouch_height_offset = lerpf(_crouch_height_offset, target_crouch_y, 1.0 - exp(-14.0 * delta))
	xr_origin.position.y = float(GameData.settings.get("player_height_offset", 0.0)) + _crouch_height_offset

	if is_xr_active:
		if not left_controller.get_has_tracking_data():
			left_controller.global_transform = xr_camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.22, -0.26, -0.40))
		if not right_controller.get_has_tracking_data():
			right_controller.global_transform = xr_camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.22, -0.26, -0.40))

	# Track controller velocities + 6-frame off-hand velocity ring buffer for reliable grenade release!
	var raw_l_vel := (left_controller.global_position - _left_prev_pos) / maxf(0.001, delta)
	var raw_r_vel := (right_controller.global_position - _right_prev_pos) / maxf(0.001, delta)
	_left_vel = _left_vel.lerp(raw_l_vel, 0.55)
	_right_vel = _right_vel.lerp(raw_r_vel, 0.55)
	_left_prev_pos = left_controller.global_position
	_right_prev_pos = right_controller.global_position

	var off_ctrl := get_offhand_controller()
	var inst_off_vel := raw_l_vel if off_ctrl == left_controller else raw_r_vel
	_off_vel_ring.append(inst_off_vel)
	if _off_vel_ring.size() > VEL_RING_SIZE:
		_off_vel_ring.pop_front()

	var pos_before_move := global_position

	_update_tactical_belt(delta)
	_update_wrist_hud_pose()
	_update_palm_up_map(delta)

	if is_xr_active:
		_process_xr_locomotion_and_actions(delta)
	else:
		_process_desktop_simulator(delta)

	# Track horizontal movement for SMG Kinetic Feeder (#23) & SMG Phase Bolt (#27)
	var horiz_step := Vector2(global_position.x - pos_before_move.x, global_position.z - pos_before_move.z).length()
	if horiz_step > 0.003:
		active_weapon.player_move_grace_timer = 2.0
		_move_dist_accum += horiz_step
		if _move_dist_accum >= 1.6:
			_move_dist_accum -= 1.6
			if GameData.has_relic("smg_kinetic_feeder"):
				primary_weapon.add_printed_ammo(4)

	active_weapon.player_camera_pos = xr_camera.global_position
	_tick_passive_relic_systems(delta)
	_update_weapon_transforms(delta)
	_update_vignette_and_flashes(delta)

func _tick_passive_relic_systems(delta: float) -> void:
	# 1. Universal Crouch Aegis (#45 uni_crouch_aegis): rapid 24/s shield charge while crouched!
	if GameData.has_relic("uni_crouch_aegis") and is_tactically_crouched():
		_crouch_charge_accum += delta
		if GameData.armor < GameData.max_armor:
			GameData.armor = minf(GameData.max_armor, GameData.armor + 24.0 * delta)
		if _crouch_charge_accum >= 0.60:
			GameData.crouch_charge_ready = true
	else:
		_crouch_charge_accum = 0.0

	# 2. Universal Tesla Shoulder Coil (#53 uni_tesla_shoulder_coil): every 2s zap enemy projectile or nearby enemy!
	if GameData.is_room_combat_active and GameData.has_relic("uni_tesla_shoulder_coil"):
		_tesla_coil_timer -= delta
		if _tesla_coil_timer <= 0.0:
			_tesla_coil_timer = 2.0
			var shoulder_pos := xr_camera.global_position + Vector3(-0.24, -0.12, 0.0)
			var intercepted := false
			for p in VFXPool.get_active_enemy_bolts():
				if is_instance_valid(p) and (p as Node3D).global_position.distance_to(shoulder_pos) <= 5.6:
					var pp := (p as Node3D).global_position
					VFXPool.spawn_tracer(shoulder_pos, pp, Color(0.25, 0.96, 1.0, 1.0), 0.14)
					VFXPool.spawn_impact_sparks(pp, Vector3.UP, Color(0.25, 0.96, 1.0), 5, 4.5)
					p.queue_free()
					intercepted = true
					break
			if not intercepted:
				for e in GameData.active_enemies.duplicate():
					if is_instance_valid(e) and e.get("is_dead") != true and (e as Node3D).global_position.distance_to(shoulder_pos) <= 5.6:
						var ep := (e as Node3D).global_position + Vector3(0, 1.2, 0)
						VFXPool.spawn_tracer(shoulder_pos, ep, Color(0.25, 0.96, 1.0, 1.0), 0.16)
						if e.has_method("strip_all_shields"):
							e.call("strip_all_shields")
						if e.has_method("apply_direct_perk_damage"):
							e.call("apply_direct_perk_damage", 80.0, Color(0.28, 0.94, 1.0))
						break

	# 3. Universal Overlord Exo-Link (#56 uni_overlord_exo_link): passive ammo print + Tier 3 lightning aura
	if GameData.overlord_stacks >= 1:
		_overlord_ammo_accum += delta
		if _overlord_ammo_accum >= 0.5:
			_overlord_ammo_accum = 0.0
			active_weapon.add_printed_ammo(1)
		if GameData.overlord_stacks >= 3 and GameData.is_room_combat_active:
			GameData.overlord_lightning_accum += delta
			if GameData.overlord_lightning_accum >= 1.2:
				GameData.overlord_lightning_accum = 0.0
				var cam_p := xr_camera.global_position
				for e in GameData.active_enemies.duplicate():
					if is_instance_valid(e) and e.get("is_dead") != true and (e as Node3D).global_position.distance_to(cam_p) <= 6.2:
						var ep := (e as Node3D).global_position + Vector3(0, 1.25, 0)
						VFXPool.spawn_tracer(cam_p + Vector3(0, 0.3, 0), ep, Color(1.0, 0.72, 0.22, 1.0), 0.16)
						if e.has_method("apply_direct_perk_damage"):
							e.call("apply_direct_perk_damage", 65.0, Color(1.0, 0.72, 0.22))
						break

	# 4. Active Holo Decoys (#46 uni_holo_decoy)
	for i in range(_active_decoys.size() - 1, -1, -1):
		var dec: Dictionary = _active_decoys[i]
		dec["life"] = float(dec["life"]) - delta
		var dn: Node3D = dec["node"]
		if is_instance_valid(dn):
			dn.rotate_y(delta * 2.4)
		if float(dec["life"]) <= 0.0 or not is_instance_valid(dn):
			if is_instance_valid(dn):
				var dp := dn.global_position + Vector3(0, 1.0, 0)
				VFXPool.spawn_shockwave(dp, 3.8, Color(0.25, 0.92, 1.0), 0.28)
				for e in GameData.active_enemies.duplicate():
					if is_instance_valid(e) and e.get("is_dead") != true and (e as Node3D).global_position.distance_to(dp) <= 3.8:
						if e.has_method("apply_emp_stun"):
							e.call("apply_emp_stun", 1.8, 35.0)
				dn.queue_free()
			_active_decoys.remove_at(i)

func _spawn_holo_decoy(pos: Vector3) -> void:
	if not GameData.has_relic("uni_holo_decoy"):
		return
	if _active_decoys.size() >= 2:
		var old: Dictionary = _active_decoys.pop_front()
		if is_instance_valid(old.get("node")):
			(old["node"] as Node3D).queue_free()
	var dec := Node3D.new()
	dec.name = "HoloAgentDecoy"
	dec.add_to_group("player_decoys")
	var holo_mat := MaterialFactory.mat_unshaded(Color(0.20, 0.92, 1.0, 0.52), true)
	WeaponMeshBuilder._add_box(dec, Vector3(0.42, 0.72, 0.24), Vector3(0, 1.05, 0), holo_mat)
	var head := MeshInstance3D.new()
	head.mesh = MaterialFactory.make_low_sphere(0.14, 10, 5)
	head.position = Vector3(0, 1.56, 0)
	head.material_override = holo_mat
	dec.add_child(head)
	get_tree().current_scene.add_child(dec)
	dec.global_position = Vector3(pos.x, 0.0, pos.z)
	_active_decoys.append({"node": dec, "life": 4.2})

func _update_tactical_belt(delta: float) -> void:
	var cam_local := xr_camera.position
	# In Seated mode, raise belt anchor slightly above lap/armrests so pouches never clip into the chair!
	var belt_drop := 0.44 if is_seated_mode() else 0.56
	var belt_min_y := 0.48 if is_seated_mode() else 0.42
	tactical_belt.position = Vector3(cam_local.x, maxf(belt_min_y, cam_local.y - belt_drop), cam_local.z)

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
	var h := clampf(cam_local.y + xr_origin.position.y, 1.02, 2.05)
	# 4cm deadzone prevents 90Hz Jolt Physics CapsuleShape3D AABB rebuilds from head micro-bobbing!
	if absf(cap.height - h) > 0.04:
		cap.height = h
		body_col_shape.position.y = h * 0.5

func _update_wrist_hud_pose() -> void:
	var off_ctrl := get_offhand_controller()
	var right_dom := str(GameData.settings.get("dominant_hand", "right")) == "right"
	var side_x := 0.055 if right_dom else -0.055
	wrist_hud_root.global_transform = off_ctrl.global_transform
	wrist_hud_root.translate_object_local(Vector3(side_x, 0.046, 0.10))
	wrist_hud_root.rotate_object_local(Vector3.RIGHT, deg_to_rad(-58.0))
	wrist_hud_root.visible = true

func _process_xr_locomotion_and_actions(delta: float) -> void:
	var dom := get_dominant_controller()
	var off := get_offhand_controller()

	var move_stick := off.get_vector2("primary")
	var turn_stick := dom.get_vector2("primary")
	var dom_trig := maxf(dom.get_float("trigger"), 1.0 if (dom.is_button_pressed("trigger_click") or dom.is_button_pressed("select_button")) else 0.0)
	var dom_grip := dom.get_float("grip") > 0.58 or dom.is_button_pressed("grip_click")
	var off_trig_val := maxf(off.get_float("trigger"), 1.0 if (off.is_button_pressed("trigger_click") or off.is_button_pressed("select_button")) else 0.0)
	var off_trig := off_trig_val > 0.55
	var off_grip := off.get_float("grip") > 0.55 or off.is_button_pressed("grip_click")

	var dom_ax := dom.is_button_pressed("ax_button")
	var dom_by := dom.is_button_pressed("by_button")
	var dom_stick_click := dom.is_button_pressed("primary_click")
	var off_stick_click := off.is_button_pressed("primary_click")
	var off_ax := off.is_button_pressed("ax_button")
	var off_by := off.is_button_pressed("by_button")
	var menu_btn := left_controller.is_button_pressed("menu_button") or right_controller.is_button_pressed("menu_button")

	# 1. Menu toggle (Menu button or Off-hand Y/B button)
	if (menu_btn and not _menu_btn_prev) or (off_by and not _off_by_prev):
		toggle_floating_menu()
	_menu_btn_prev = menu_btn
	_off_by_prev = off_by

	# 1b. Seated Mode One-Button Tactical Stand/Crouch Toggle!
	# Triggered by pulling Dominant Thumbstick Down (turn_stick.y < -0.65) OR clicking Off-hand Thumbstick!
	var pull_down_crouch := turn_stick.y < -0.65
	if is_seated_mode():
		if (pull_down_crouch and not _seated_stick_crouch_prev) or (off_stick_click and not _off_stick_click_prev):
			toggle_virtual_crouch()
	_seated_stick_crouch_prev = pull_down_crouch
	_off_stick_click_prev = off_stick_click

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
	var speed_mult := 1.30 if (GameData.stim_buff_timer > 0.0 or GameData.overlord_stacks >= 1) else 1.0
	if is_seated_mode() and _virtual_crouched:
		speed_mult *= 0.78
	var move_speed := 4.15 * speed_mult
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

	# 4. Dual-Hand UI Laser Interaction (with 0.20s Palm-Map click guard + 4cm fire-suppression halo!)
	var dom_dir := -dom.global_transform.basis.z.normalized()
	var off_dir := -off.global_transform.basis.z.normalized()
	var dom_click_edge := ((dom_trig >= 0.55 and not _dom_trig_click_prev) or (dom_ax and not _dom_ax_prev)) and (_palm_click_guard <= 0.0)
	var off_click_edge := (off_trig and not _off_trig_prev) and (_palm_click_guard <= 0.0)
	_dom_trig_click_prev = (dom_trig >= 0.55)

	var ui_hit := _update_dual_ui_laser_pointer(
		dom.global_position, dom_dir, dom_click_edge,
		off.global_position, off_dir, off_click_edge
	)
	var pointing_at_palm_map := _is_ray_near_open_palm_map(dom.global_position, dom_dir)

	# 5. Ergonomic Upper-Chest Quickdraw Sidearm Holster (clean rising-edge _dom_grip_prev + proximity haptic tick!)
	var near_sidearm := dom.global_position.distance_to(sidearm_holster_marker.global_position) < 0.23
	if near_sidearm and not _near_holster_prev:
		trigger_haptic(false, 0.18, 0.02)
	_near_holster_prev = near_sidearm

	if (dom_stick_click and not _dom_stick_click_prev) or (dom_grip and not _dom_grip_prev and near_sidearm):
		equip_slot(not using_sidearm, not using_sidearm)
	_dom_stick_click_prev = dom_stick_click
	_dom_grip_prev = dom_grip

	# 6. Dominant Hand Weapon Controls (suppressed when aiming at any UI or open Palm-Up Map!)
	if not ui_hit and not pointing_at_palm_map:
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
		if active_weapon.ammo_in_mag < active_weapon.max_mag and dom.global_position.distance_to(ammo_pouch_marker.global_position) < 0.28:
			active_weapon.start_quick_reload()

	# 7. Off-Hand Multi-Interaction (Foregrip, Physical Mag, Dual-Channel Grenade + Live Trajectory!)
	var off_ax_just := off_ax and not _off_ax_prev
	_process_offhand_interactions(off, off_grip, off_trig and not ui_hit, off_ax, off_ax_just and not ui_hit)
	_off_grip_prev = off_grip
	_off_trig_prev = off_trig
	_off_ax_prev = off_ax

## Computes hybrid seated/standing ergonomic throw velocity from 6-frame peak controller velocity + forward gaze assist
func compute_assisted_grenade_velocity(hand_pos: Vector3) -> Vector3:
	var peak_vel := Vector3.ZERO
	var peak_spd_sq := 0.0
	for v in _off_vel_ring:
		var s2 := v.length_squared()
		if s2 > peak_spd_sq:
			peak_spd_sq = s2
			peak_vel = v
	if peak_spd_sq < 0.001:
		var off := get_offhand_controller()
		peak_vel = _left_vel if off == left_controller else _right_vel

	var raw_speed := peak_vel.length()
	var cam_fwd := -xr_camera.global_transform.basis.z
	var flat_cam := Vector3(cam_fwd.x, 0.0, cam_fwd.z).normalized()
	if flat_cam.length_squared() < 0.01:
		flat_cam = Vector3.FORWARD

	# If player is holding grenade steady to aim with the live parabolic arc (or doing a seated wrist flick),
	# project cleanly along off-hand / camera aim direction so aiming with the preview arc is effortless!
	var off_fwd := -get_offhand_controller().global_transform.basis.z.normalized()
	var aim_dir := (off_fwd * 0.65 + (flat_cam + Vector3(0, 0.34, 0)).normalized() * 0.35).normalized()

	if raw_speed < 1.15:
		var dist_to_pouch := hand_pos.distance_to(grenade_slot_marker.global_position)
		if dist_to_pouch < 0.24:
			return Vector3.ZERO # Signals gentle cancel-return to chest pouch!
		# Aimed underhand/overhand lob along preview arc (9.2 m/s comfortable mid-room throw!)
		return aim_dir * 9.2 + Vector3(0, 1.35, 0)

	var swing_dir := peak_vel.normalized()
	var blended_dir := (swing_dir * 0.72 + aim_dir * 0.28).normalized()
	var boost := 1.52 if is_seated_mode() else 1.36
	var final_speed := clampf(raw_speed * boost + 2.2, 5.5, 16.5)
	return blended_dir * final_speed + Vector3(0, 1.15, 0)

func _update_grenade_trajectory_preview(start_pos: Vector3, launch_vel: Vector3) -> void:
	if launch_vel.length_squared() < 0.5:
		_hide_grenade_trajectory_visuals()
		return
	var space := get_world_3d().direct_space_state
	var p := start_pos
	var v := launch_vel
	var dt := 0.055
	var hit_ground := false
	var blast_r := 5.4

	for i in range(grenade_arc_nodes.size()):
		grenade_arc_nodes[i].global_position = p
		grenade_arc_nodes[i].visible = true
		var next_v := v - Vector3(0, TacticalGrenade.GRAVITY_Y * dt, 0)
		var next_p := p + v * dt - Vector3(0, 0.5 * TacticalGrenade.GRAVITY_Y * dt * dt, 0)
		_parabola_query.from = p
		_parabola_query.to = next_p
		var hit := space.intersect_ray(_parabola_query)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			grenade_blast_ring.global_position = hp + (hit["normal"] as Vector3) * 0.03
			grenade_blast_ring.scale = Vector3(blast_r, blast_r, 1.0)
			grenade_blast_ring.visible = true
			hit_ground = true
			for j in range(i + 1, grenade_arc_nodes.size()):
				grenade_arc_nodes[j].visible = false
			break
		p = next_p
		v = next_v

	if not hit_ground:
		grenade_blast_ring.visible = false

func _hide_grenade_trajectory_visuals() -> void:
	for gm in grenade_arc_nodes:
		gm.visible = false
	if is_instance_valid(grenade_blast_ring):
		grenade_blast_ring.visible = false

func _spawn_and_hold_grenade(off: XRController3D, via_button: bool) -> void:
	GameData.grenades -= 1
	GameData.stats_changed.emit()
	_offhand_grabbing_foregrip = false
	_grenade_drawn_via_button = via_button
	held_grenade = TacticalGrenade.new()
	held_grenade.is_held = true
	get_tree().current_scene.add_child(held_grenade)
	held_grenade.global_transform = off.global_transform
	AudioManager.play_3d("mag_out", off.global_position, -3.0, 0.05)
	trigger_haptic(true, 0.55, 0.05)

func _release_held_grenade(off: XRController3D) -> void:
	if not is_instance_valid(held_grenade):
		_hide_grenade_trajectory_visuals()
		return
	var launch_vel := compute_assisted_grenade_velocity(off.global_position)
	_hide_grenade_trajectory_visuals()

	# Gentle cancel-return near chest slot if pin was not manually armed!
	if launch_vel == Vector3.ZERO and not held_grenade.is_armed and not _grenade_drawn_via_button:
		held_grenade.queue_free()
		held_grenade = null
		GameData.grenades = mini(GameData.max_grenades, GameData.grenades + 1)
		GameData.stats_changed.emit()
		AudioManager.play_3d("mag_in", off.global_position, -4.0, 0.04)
		return

	if launch_vel == Vector3.ZERO:
		launch_vel = (-xr_camera.global_transform.basis.z.normalized() + Vector3(0, 0.32, 0)).normalized() * 8.8
	var throw_origin := off.global_position
	held_grenade.release_throw_direct(launch_vel)
	trigger_haptic(true, 0.48, 0.04)
	held_grenade = null

	# Pocket Artillery (#44 sd_pocket_artillery): spawn twin parallel phantom grenade!
	if GameData.has_relic("sd_pocket_artillery"):
		var side := xr_camera.global_transform.basis.x.normalized() * 0.24
		var twin := TacticalGrenade.new()
		twin.is_phantom_twin = true
		get_tree().current_scene.add_child(twin)
		twin.global_position = throw_origin + side
		twin.release_throw_direct(launch_vel.rotated(Vector3.UP, deg_to_rad(5.5)))

func _process_offhand_interactions(off: XRController3D, off_grip: bool, off_trig: bool, off_ax_held: bool, off_ax_just: bool) -> void:
	var off_pos := off.global_position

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
		var preview_vel := compute_assisted_grenade_velocity(off_pos)
		_update_grenade_trajectory_preview(off_pos, preview_vel)
		if off_trig and not _off_trig_prev:
			held_grenade.arm_pin()
			trigger_haptic(true, 0.55, 0.05)
		var keep_holding := off_ax_held if _grenade_drawn_via_button else off_grip
		if not keep_holding:
			_release_held_grenade(off)
		return
	else:
		_hide_grenade_trajectory_visuals()

	# Dual-Channel Quick Grenade Summon via Off-Hand X/A Button Hold!
	if off_ax_just and GameData.grenades > 0 and not floating_menu_root.visible and not _palm_map_open:
		_spawn_and_hold_grenade(off, true)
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
			_foregrip_blend = 0.0
		return

	if off_grip and not _off_grip_prev:
		if (active_weapon.bolt_locked_open or not active_weapon.chambered) and active_weapon.mag_inserted:
			if off_pos.distance_to(active_weapon.get_slide_world_pos()) < 0.19:
				_offhand_racking_bolt = true
				_rack_start_pos = off_pos
				trigger_haptic(true, 0.35, 0.03)
				return

		if off_pos.distance_to(ammo_pouch_marker.global_position) < 0.25:
			held_magazine = WeaponMeshBuilder.build_loose_magazine_node(active_weapon.weapon_id)
			get_tree().current_scene.add_child(held_magazine)
			held_magazine.global_transform = off.global_transform
			AudioManager.play_3d("mag_out", off_pos, -4.0, 0.06)
			trigger_haptic(true, 0.48, 0.04)
			return

		if GameData.grenades > 0 and off_pos.distance_to(grenade_slot_marker.global_position) < 0.24:
			_spawn_and_hold_grenade(off, false)
			return

		if fg_dist < 0.24:
			_offhand_grabbing_foregrip = true
			_foregrip_blend = 0.0
			# Capture initial rotational delta so grabbing the foregrip has ZERO barrel snap!
			var dom := get_dominant_controller()
			var aim_dir := (off_pos - dom.global_position).normalized()
			if aim_dir.length_squared() > 0.01:
				var dom_up := dom.global_transform.basis.y.normalized()
				if absf(aim_dir.dot(dom_up)) > 0.95:
					dom_up = Vector3.UP
				var two_hand_basis := Basis.looking_at(aim_dir, dom_up)
				_foregrip_initial_rot_offset = two_hand_basis.inverse() * dom.global_transform.basis
			else:
				_foregrip_initial_rot_offset = Basis.IDENTITY
			trigger_haptic(true, 0.42, 0.04)
			return

func _update_weapon_transforms(delta: float) -> void:
	var dom := get_dominant_controller()
	var off := get_offhand_controller()

	if is_xr_active:
		active_weapon.is_two_handed = _offhand_grabbing_foregrip
		active_weapon.global_position = dom.global_position
		if _offhand_grabbing_foregrip:
			_foregrip_blend = minf(1.0, _foregrip_blend + delta * 14.0)
			var aim_dir := (off.global_position - dom.global_position).normalized()
			if aim_dir.length_squared() > 0.01:
				var dom_up := dom.global_transform.basis.y.normalized()
				if absf(aim_dir.dot(dom_up)) > 0.95:
					dom_up = Vector3.UP
				var raw_two_hand := Basis.looking_at(aim_dir, dom_up)
				# Gradually relax initial grab offset to pure two-hand vector without any instant jump!
				var offset_relaxed := _foregrip_initial_rot_offset.slerp(Basis.IDENTITY, _foregrip_blend * 0.65)
				active_weapon.global_transform.basis = (raw_two_hand * offset_relaxed).orthonormalized()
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
	holstered_wpn.scale = Vector3(0.72, 0.72, 0.72)
	active_weapon.scale = Vector3.ONE

func _should_always_show_ui_laser() -> bool:
	if not GameData.in_run or floating_menu_root.visible or _palm_map_open or not GameData.is_room_combat_active:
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
	_ui_dom_query.from = dom_origin
	_ui_dom_query.to = dom_origin + dom_dir * 9.0
	var hit := space.intersect_ray(_ui_dom_query)
	var ray_origin := dom_origin
	var ray_dir := dom_dir
	var click_just_pressed := dom_click
	var is_off := false

	if hit.is_empty() and is_xr_active:
		_ui_off_query.from = off_origin
		_ui_off_query.to = off_origin + off_dir * 9.0
		var hit_off := space.intersect_ray(_ui_off_query)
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

		if is_xr_active and _should_always_show_ui_laser():
			var guide_len := 4.5
			var end_pt := dom_origin + dom_dir * guide_len
			_ui_world_query.from = dom_origin
			_ui_world_query.to = end_pt
			var wh := space.intersect_ray(_ui_world_query)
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

		_parabola_query.from = p
		_parabola_query.to = next_p
		var hit := space.intersect_ray(_parabola_query)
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
	var old_pos := xr_camera.global_position
	var cam_offset := xr_camera.global_position - global_position
	cam_offset.y = 0.0
	var new_root := dest - cam_offset
	var tp_dist := Vector2(new_root.x - global_position.x, new_root.z - global_position.z).length()
	global_position = new_root
	_current_vignette = 0.85
	active_weapon.player_move_grace_timer = 2.0
	if tp_dist >= 1.2:
		_spawn_holo_decoy(old_pos)
		if GameData.has_relic("smg_kinetic_feeder"):
			var prints := maxi(1, int(tp_dist / 1.6))
			primary_weapon.add_printed_ammo(4 * prints)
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
		right_controller.global_transform = xr_camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.17, -0.15, -0.35))
		left_controller.global_transform = xr_camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.22, -0.22, -0.38))
		if is_instance_valid(active_weapon):
			active_weapon.global_transform = right_controller.global_transform

# === DAMAGE, DIRECTIONAL HIT ARC, PHOENIX NOVA, EMP REACTIVE ARMOR & VIGNETTE ===

func receive_enemy_damage(raw_dmg: float, hit_origin: Vector3 = Vector3.ZERO) -> void:
	if GameData.hp <= 0.0:
		return
	var had_armor := (GameData.armor + GameData.overcharge_armor) > 1.0
	var res := GameData.apply_player_damage(raw_dmg)
	AudioManager.play_2d("player_hit", 0.5, 1.0)
	trigger_haptic(false, 0.85, 0.12)
	trigger_haptic(true, 0.85, 0.12)

	# Compute camera-relative directional hit UV for peripheral crescent indicator!
	if hit_origin != Vector3.ZERO:
		var local_hit := xr_camera.to_local(hit_origin)
		var dir_2d := Vector2(local_hit.x, -local_hit.y)
		if absf(local_hit.x) + absf(local_hit.z) > 0.05:
			# Map horizontal azimuth around player head: Left/Right -> X, Front -> Top (-Y), Behind -> Bottom (+Y)
			dir_2d = Vector2(local_hit.x, local_hit.z).normalized()
		if dir_2d.length_squared() > 0.001:
			_hit_dir_uv = dir_2d.normalized()
			_hit_dir_strength = 1.0

	if raw_dmg >= 16.0:
		_spawn_holo_decoy(xr_camera.global_position)

	if had_armor and (GameData.armor + GameData.overcharge_armor) > 0.0:
		_shield_flash = 0.85
	else:
		_damage_flash = 1.0

	if bool(res.get("phoenix_triggered", false)):
		_trigger_phoenix_solar_nova()
	elif bool(res.get("emp_triggered", false)):
		_trigger_emp_reactive_pulse()

	if bool(res.get("died", false)):
		player_died.emit()

func _trigger_phoenix_solar_nova() -> void:
	var center := xr_camera.global_position + Vector3(0, -0.4, 0)
	AudioManager.play_3d("explosion", center, 3.5, 0.05)
	VFXPool.spawn_shockwave(center, 15.0, Color(1.0, 0.72, 0.18), 0.55)
	GameData.combat_message.emit("🔥 涅槃力场觉醒 PHOENIX SOLAR NOVA! (3.5s 无敌)", Color(1.0, 0.76, 0.20))
	for proj in VFXPool.get_active_enemy_bolts():
		if is_instance_valid(proj):
			proj.queue_free()
	for enemy in GameData.active_enemies.duplicate():
		if is_instance_valid(enemy) and (enemy as Node3D).global_position.distance_to(center) <= 15.5:
			if enemy.has_method("apply_explosion_damage"):
				enemy.call("apply_explosion_damage", 280.0, center)
			if enemy.has_method("apply_emp_stun"):
				enemy.call("apply_emp_stun", 3.0)

func _trigger_emp_reactive_pulse() -> void:
	var center := xr_camera.global_position + Vector3(0, -0.5, 0)
	AudioManager.play_3d("emp_blast", center, 2.0, 0.02)
	VFXPool.spawn_shockwave(center, 8.5, Color(0.22, 0.82, 1.0), 0.45)
	GameData.combat_message.emit("⚡ 反应式 EMP 装甲脉冲！全弹幕蒸发！", Color(0.3, 0.88, 1.0))

	for proj in VFXPool.get_active_enemy_bolts():
		if is_instance_valid(proj) and (proj as Node3D).global_position.distance_to(center) <= 8.8:
			proj.queue_free()

	for enemy in GameData.active_enemies.duplicate():
		if is_instance_valid(enemy) and (enemy as Node3D).global_position.distance_to(center) <= 8.5:
			if enemy.has_method("strip_all_shields"):
				enemy.call("strip_all_shields")
			if enemy.has_method("apply_emp_stun"):
				enemy.call("apply_emp_stun", 2.5, 65.0)

func _update_vignette_and_flashes(delta: float) -> void:
	_damage_flash = move_toward(_damage_flash, 0.0, delta * 2.4)
	_shield_flash = move_toward(_shield_flash, 0.0, delta * 2.8)
	_hit_dir_strength = move_toward(_hit_dir_strength, 0.0, delta * 1.8)

	# Low-HP Tactical Heartbeat Warning (< 32% HP in active run)
	if GameData.in_run and GameData.hp > 0.0 and GameData.hp < GameData.max_hp * 0.32:
		_heartbeat_accum += delta
		if _heartbeat_accum >= 0.96:
			_heartbeat_accum = 0.0
			_low_hp_pulse = 0.78
			AudioManager.play_2d("low_hp_heartbeat", -1.5, 1.0)
	_low_hp_pulse = move_toward(_low_hp_pulse, 0.0, delta * 1.6)

	var any_overlay := (_current_vignette > 0.005) or (_damage_flash > 0.005) or (_shield_flash > 0.005) or (_hit_dir_strength > 0.005) or (_low_hp_pulse > 0.005)
	vignette_quad.visible = any_overlay
	if any_overlay and vignette_mat:
		vignette_mat.set_shader_parameter("vignette_strength", _current_vignette)
		vignette_mat.set_shader_parameter("damage_flash", _damage_flash)
		vignette_mat.set_shader_parameter("shield_flash", _shield_flash)
		vignette_mat.set_shader_parameter("low_hp_pulse", _low_hp_pulse)
		vignette_mat.set_shader_parameter("hit_dir_uv", _hit_dir_uv)
		vignette_mat.set_shader_parameter("hit_dir_strength", _hit_dir_strength)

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
		if mb.button_index == MOUSE_BUTTON_LEFT and not floating_menu_root.visible and not _palm_map_open and DisplayServer.get_name() != "headless":
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var ke := event as InputEventKey
		match ke.keycode:
			KEY_TAB, KEY_ESCAPE:
				toggle_floating_menu()
			KEY_M:
				if GameData.in_run and not GameData.is_room_combat_active:
					_palm_map_pinned = not _palm_map_pinned
					_set_palm_map_visible(_palm_map_pinned)
			KEY_C:
				if is_seated_mode():
					toggle_virtual_crouch()
			KEY_1:
				equip_slot(false)
			KEY_2:
				equip_slot(true, true)
			KEY_R:
				active_weapon.start_quick_reload()
			KEY_G:
				_desktop_throw_grenade()

func _desktop_throw_grenade() -> void:
	if GameData.grenades <= 0:
		return
	GameData.grenades -= 1
	GameData.stats_changed.emit()
	var fwd := -xr_camera.global_transform.basis.z.normalized()
	var origin := xr_camera.global_position + fwd * 0.45
	var launch_v := fwd * 11.8 + Vector3(0, 2.2, 0)
	var g := TacticalGrenade.new()
	get_tree().current_scene.add_child(g)
	g.global_position = origin
	g.release_throw_direct(launch_v)
	if GameData.has_relic("sd_pocket_artillery"):
		var twin := TacticalGrenade.new()
		twin.is_phantom_twin = true
		get_tree().current_scene.add_child(twin)
		twin.global_position = origin + xr_camera.global_transform.basis.x.normalized() * 0.24
		twin.release_throw_direct(launch_v.rotated(Vector3.UP, deg_to_rad(5.5)))

func _process_desktop_simulator(delta: float) -> void:
	var in_vec := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): in_vec.y += 1.0
	if Input.is_physical_key_pressed(KEY_S): in_vec.y -= 1.0
	if Input.is_physical_key_pressed(KEY_D): in_vec.x += 1.0
	if Input.is_physical_key_pressed(KEY_A): in_vec.x -= 1.0
	in_vec = in_vec.normalized()

	if not is_seated_mode():
		var crouch := Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C)
		xr_camera.position.y = lerpf(xr_camera.position.y, 1.12 if crouch else 1.68, delta * 12.0)
	else:
		xr_camera.position.y = 1.68

	var fwd := -xr_camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	var right := xr_camera.global_transform.basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.01 else Vector3.RIGHT

	var spd := 4.35 * (1.30 if (GameData.stim_buff_timer > 0.0 or GameData.overlord_stacks >= 1) else 1.0)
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
	if not ui_hit and not floating_menu_root.visible and not _palm_map_open:
		active_weapon.update_trigger_input(1.0 if lmb else 0.0, delta)
	else:
		active_weapon.update_trigger_input(0.0, delta)
