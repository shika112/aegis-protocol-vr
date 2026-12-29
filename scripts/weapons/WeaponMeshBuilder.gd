class_name WeaponMeshBuilder
extends RefCounted
## Builds detailed multi-part industrial sci-fi weapon assemblies with moving slides, triggers,
## Picatinny rails, collimator parallax holo-sights, side LED ammo counters, and laser emitters.

static func build_weapon_hierarchy(weapon_id: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "WeaponVisualRoot"

	var mat_steel := MaterialFactory.mat_gun_steel()
	var mat_dark := MaterialFactory.mat_gun_dark_receiver()
	var mat_poly := MaterialFactory.mat_gun_polymer()
	var mat_poly_tan := MaterialFactory.mat_gun_polymer(Color(0.16, 0.19, 0.24))
	var spec: Dictionary = GameData.WEAPONS[weapon_id]
	var accent_col: Color = spec["muzzle_color"]
	var mat_accent := MaterialFactory.mat_neon(accent_col, 1.8)

	# 1. Ergonomic Angled Pistol Grip (-16 deg matches Pico 4 controller grip pose)
	var grip_pivot := Node3D.new()
	grip_pivot.position = Vector3(0.0, -0.048, 0.015)
	grip_pivot.rotation_degrees.x = -16.0
	root.add_child(grip_pivot)
	_add_box(grip_pivot, Vector3(0.032, 0.105, 0.046), Vector3.ZERO, mat_poly)
	_add_box(grip_pivot, Vector3(0.034, 0.016, 0.050), Vector3(0, -0.052, 0.002), mat_dark)

	# Trigger Guard & Articulated Trigger
	_add_box(root, Vector3(0.014, 0.006, 0.052), Vector3(0, -0.034, -0.025), mat_dark)
	_add_box(root, Vector3(0.014, 0.032, 0.006), Vector3(0, -0.018, -0.050), mat_dark)
	var trigger_pivot := Node3D.new()
	trigger_pivot.position = Vector3(0.0, -0.006, -0.022)
	root.add_child(trigger_pivot)
	_add_box(trigger_pivot, Vector3(0.007, 0.022, 0.008), Vector3(0, -0.011, -0.003), mat_steel)

	# Common functional nodes
	var slide_node := Node3D.new()
	slide_node.name = "SlideOrBolt"
	root.add_child(slide_node)

	var mag_visual := Node3D.new()
	mag_visual.name = "InsertedMagazine"
	root.add_child(mag_visual)

	var mag_well := Marker3D.new()
	mag_well.name = "MagWellMarker"
	root.add_child(mag_well)

	var foregrip_marker := Marker3D.new()
	foregrip_marker.name = "ForegripMarker"
	root.add_child(foregrip_marker)

	var muzzle_marker := Marker3D.new()
	muzzle_marker.name = "MuzzleMarker"
	root.add_child(muzzle_marker)

	var eject_marker := Marker3D.new()
	eject_marker.name = "EjectMarker"
	root.add_child(eject_marker)

	var optic_mount := Vector3(0.0, 0.068, -0.05)
	var laser_origin := Vector3(0.0, 0.012, -0.26)

	if weapon_id == "carbine":
		# MK-18 VANGUARD Assault Carbine
		_add_box(root, Vector3(0.042, 0.052, 0.24), Vector3(0, 0.018, -0.055), mat_dark) # Upper/lower receiver
		_add_box(root, Vector3(0.036, 0.046, 0.16), Vector3(0, 0.014, 0.14), mat_poly_tan) # Tactical buttstock
		_add_box(root, Vector3(0.038, 0.092, 0.024), Vector3(0, -0.006, 0.22), mat_poly) # Buttpad
		# Handguard shroud with cooling vents & accent strips
		_add_box(root, Vector3(0.044, 0.048, 0.24), Vector3(0, 0.020, -0.285), mat_poly_tan)
		_add_box(root, Vector3(0.046, 0.005, 0.19), Vector3(0, 0.024, -0.285), mat_accent)
		# Precision Barrel & Muzzle Brake
		_add_cyl_z(root, 0.011, 0.16, Vector3(0, 0.022, -0.45), mat_steel)
		_add_box(root, Vector3(0.026, 0.026, 0.048), Vector3(0, 0.022, -0.535), mat_dark)
		# Brass chamber visible behind ejection port
		_add_box(root, Vector3(0.026, 0.016, 0.052), Vector3(0.008, 0.026, -0.068), MaterialFactory.mat_brass())
		# Top Picatinny Rail teeth
		_build_picatinny_rail(root, Vector3(0, 0.047, -0.17), 0.42, mat_steel)
		# Reciprocating Bolt Carrier + Left Charging Handle Knob
		_add_box(slide_node, Vector3(0.030, 0.020, 0.068), Vector3(0.007, 0.026, -0.068), mat_steel)
		_add_box(slide_node, Vector3(0.036, 0.010, 0.016), Vector3(-0.028, 0.034, -0.085), mat_steel)
		# Angled Tactical Magazine
		mag_well.position = Vector3(0.0, -0.048, -0.105)
		mag_visual.position = mag_well.position
		_build_mag_geometry(mag_visual, weapon_id)
		# Angled Foregrip under handguard
		foregrip_marker.position = Vector3(0.0, -0.018, -0.30)
		_add_box(root, Vector3(0.026, 0.045, 0.038), Vector3(0, -0.020, -0.30), mat_poly)
		muzzle_marker.position = Vector3(0.0, 0.022, -0.565)
		eject_marker.position = Vector3(0.028, 0.028, -0.068)
		optic_mount = Vector3(0.0, 0.052, -0.075)
		laser_origin = Vector3(0.0, -0.002, -0.395)

	elif weapon_id == "shotgun":
		# SG-9 BREACHER Tactical Combat Shotgun
		_add_box(root, Vector3(0.048, 0.058, 0.26), Vector3(0, 0.020, -0.065), mat_dark)
		_add_box(root, Vector3(0.040, 0.048, 0.15), Vector3(0, 0.010, 0.13), mat_poly)
		_add_box(root, Vector3(0.042, 0.095, 0.026), Vector3(0, -0.010, 0.21), mat_poly)
		# Heavy Bore Barrel + Under-slung Tube Magazine
		_add_cyl_z(root, 0.016, 0.42, Vector3(0, 0.032, -0.39), mat_steel)
		_add_cyl_z(root, 0.014, 0.36, Vector3(0, 0.002, -0.36), mat_dark)
		_add_box(root, Vector3(0.038, 0.038, 0.055), Vector3(0, 0.032, -0.605), mat_dark) # Breacher stand-off choke
		_add_box(root, Vector3(0.050, 0.006, 0.22), Vector3(0, 0.024, -0.07), mat_accent)
		_build_picatinny_rail(root, Vector3(0, 0.052, -0.10), 0.24, mat_steel)
		# Reciprocating Pump Forend + Bolt Cover
		_add_box(slide_node, Vector3(0.032, 0.022, 0.074), Vector3(0.009, 0.030, -0.08), mat_steel)
		_add_box(slide_node, Vector3(0.054, 0.046, 0.17), Vector3(0.0, -0.002, -0.34), mat_poly_tan)
		# Box Drum/Detachable Tactical Shell Mag
		mag_well.position = Vector3(0.0, -0.046, -0.125)
		mag_visual.position = mag_well.position
		_build_mag_geometry(mag_visual, weapon_id)
		foregrip_marker.position = Vector3(0.0, -0.006, -0.34)
		muzzle_marker.position = Vector3(0.0, 0.032, -0.635)
		eject_marker.position = Vector3(0.030, 0.032, -0.08)
		optic_mount = Vector3(0.0, 0.056, -0.085)
		laser_origin = Vector3(0.0, 0.002, -0.545)

	elif weapon_id == "smg":
		# SMG-45 VIPER High-RPM Pulse Submachine Gun
		_add_box(root, Vector3(0.038, 0.054, 0.25), Vector3(0, 0.020, -0.075), mat_dark)
		_add_box(root, Vector3(0.034, 0.040, 0.14), Vector3(0, 0.018, -0.255), mat_poly_tan)
		# Folding skeleton stock bars
		_add_box(root, Vector3(0.010, 0.012, 0.14), Vector3(0.012, 0.028, 0.11), mat_steel)
		_add_box(root, Vector3(0.010, 0.012, 0.14), Vector3(-0.012, 0.028, 0.11), mat_steel)
		_add_box(root, Vector3(0.032, 0.078, 0.018), Vector3(0, 0.008, 0.18), mat_poly)
		_add_cyl_z(root, 0.013, 0.09, Vector3(0, 0.020, -0.36), mat_dark) # Integrated suppressor shroud
		_add_box(root, Vector3(0.042, 0.005, 0.20), Vector3(0, 0.026, -0.14), mat_accent)
		_build_picatinny_rail(root, Vector3(0, 0.050, -0.12), 0.28, mat_steel)
		_add_box(slide_node, Vector3(0.028, 0.018, 0.062), Vector3(0.007, 0.026, -0.085), mat_steel)
		_add_box(slide_node, Vector3(0.034, 0.009, 0.014), Vector3(-0.026, 0.034, -0.185), mat_steel)
		# Forward vector-style slanted magwell
		mag_well.position = Vector3(0.0, -0.050, -0.145)
		mag_visual.position = mag_well.position
		_build_mag_geometry(mag_visual, weapon_id)
		# Compact vertical foregrip
		foregrip_marker.position = Vector3(0.0, -0.026, -0.255)
		_add_box(root, Vector3(0.022, 0.052, 0.026), Vector3(0, -0.026, -0.255), mat_poly)
		muzzle_marker.position = Vector3(0.0, 0.020, -0.41)
		eject_marker.position = Vector3(0.024, 0.028, -0.085)
		optic_mount = Vector3(0.0, 0.054, -0.09)
		laser_origin = Vector3(0.0, 0.002, -0.325)

	else:
		# P-226 SENTINEL Tactical Sidearm Pistol
		_add_box(root, Vector3(0.028, 0.024, 0.175), Vector3(0, 0.008, -0.055), mat_poly_tan) # Lower frame
		_add_cyl_z(root, 0.008, 0.155, Vector3(0, 0.024, -0.065), mat_steel) # Inner barrel
		_add_box(root, Vector3(0.022, 0.014, 0.055), Vector3(0, 0.024, -0.035), MaterialFactory.mat_brass())
		# Full reciprocating top slide with glowing tritium iron sights + micro reflex mount
		_add_box(slide_node, Vector3(0.031, 0.028, 0.182), Vector3(0, 0.028, -0.056), mat_dark)
		_add_box(slide_node, Vector3(0.033, 0.004, 0.12), Vector3(0, 0.026, -0.07), mat_accent)
		# Tritium iron sights
		_add_box(slide_node, Vector3(0.005, 0.007, 0.008), Vector3(0, 0.045, -0.138), MaterialFactory.mat_neon(Color(0.2, 1.0, 0.45), 2.5))
		_add_box(slide_node, Vector3(0.005, 0.007, 0.008), Vector3(-0.008, 0.045, 0.024), MaterialFactory.mat_neon(Color(0.2, 1.0, 0.45), 2.2))
		_add_box(slide_node, Vector3(0.005, 0.007, 0.008), Vector3(0.008, 0.045, 0.024), MaterialFactory.mat_neon(Color(0.2, 1.0, 0.45), 2.2))
		# Grip base magazine well
		mag_well.position = Vector3(0.0, -0.098, 0.030)
		mag_visual.position = mag_well.position
		_build_mag_geometry(mag_visual, weapon_id)
		foregrip_marker.position = Vector3(0.0, -0.035, 0.005) # Two-handed teacup/thumbs-forward pistol grip!
		muzzle_marker.position = Vector3(0.0, 0.025, -0.155)
		eject_marker.position = Vector3(0.020, 0.034, -0.040)
		optic_mount = Vector3(0.0, 0.043, -0.012)
		laser_origin = Vector3(0.0, -0.002, -0.135)

	# 2. Collimator Holographic Sight Housing & Parallax Shader Lens
	var optic_root := Node3D.new()
	optic_root.position = optic_mount
	if weapon_id == "pistol":
		slide_node.add_child(optic_root)
		optic_root.scale = Vector3(0.68, 0.68, 0.68)
	else:
		root.add_child(optic_root)

	_add_box(optic_root, Vector3(0.038, 0.008, 0.056), Vector3(0, 0.004, 0), mat_dark) # Base clamp
	_add_box(optic_root, Vector3(0.005, 0.034, 0.046), Vector3(-0.018, 0.023, 0), mat_dark) # Left hood
	_add_box(optic_root, Vector3(0.005, 0.034, 0.046), Vector3(0.018, 0.023, 0), mat_dark) # Right hood
	_add_box(optic_root, Vector3(0.040, 0.005, 0.048), Vector3(0, 0.040, 0), mat_dark) # Top hood

	var holo_lens := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.031, 0.029)
	holo_lens.mesh = quad
	holo_lens.position = Vector3(0, 0.023, 0)
	var holo_mat := ShaderMaterial.new()
	holo_mat.shader = load("res://shaders/holo_reticle.gdshader") as Shader
	holo_mat.set_shader_parameter("reticle_style", int(spec["reticle_style"]))
	holo_mat.set_shader_parameter("reticle_color", Color(accent_col.r, accent_col.g, accent_col.b, 0.96))
	holo_mat.set_shader_parameter("reticle_scale", 5.8 if weapon_id != "pistol" else 4.6)
	holo_lens.material_override = holo_mat
	holo_lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	optic_root.add_child(holo_lens)

	# 3. Side Tactical Holographic Ammo Display (angled toward shooter's eyes)
	var hud_panel := Node3D.new()
	hud_panel.position = Vector3(-0.026, 0.024, -0.02) if weapon_id != "pistol" else Vector3(-0.019, 0.014, -0.02)
	hud_panel.rotation_degrees = Vector3(0.0, -78.0, 12.0)
	root.add_child(hud_panel)
	_add_box(hud_panel, Vector3(0.046, 0.024, 0.004), Vector3.ZERO, MaterialFactory.mat_unshaded(Color(0.04, 0.07, 0.11, 0.92), true))

	var ammo_label := Label3D.new()
	var font := load("res://assets/fonts/NotoSansSC-Bold.ttf") as Font
	if font:
		ammo_label.font = font
	ammo_label.font_size = 36
	ammo_label.outline_size = 6
	ammo_label.pixel_size = 0.00042
	ammo_label.position = Vector3(0, 0, 0.003)
	ammo_label.text = "30"
	ammo_label.modulate = Color(0.28, 0.92, 1.0)
	hud_panel.add_child(ammo_label)

	# 4. Under-barrel Tactical Laser Module, Beam & Surface Dot
	_add_box(root, Vector3(0.018, 0.016, 0.044), laser_origin + Vector3(0, 0, 0.022), mat_dark)
	var laser_emitter := Marker3D.new()
	laser_emitter.position = laser_origin
	root.add_child(laser_emitter)

	var laser_beam := MeshInstance3D.new()
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(0.0022, 0.0022, 1.0)
	laser_beam.mesh = beam_mesh
	laser_beam.material_override = MaterialFactory.mat_unshaded(Color(0.18, 0.96, 0.72, 0.42), true)
	laser_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(laser_beam)

	var laser_dot := MeshInstance3D.new()
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.014
	dot_mesh.height = 0.028
	laser_dot.mesh = dot_mesh
	laser_dot.material_override = MaterialFactory.mat_unshaded(Color(0.25, 1.0, 0.78, 0.95), true)
	laser_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(laser_dot)

	# 5. Multi-Petal Star Muzzle Flash + Flash OmniLight
	var muzzle_flash := Node3D.new()
	muzzle_flash.position = muzzle_marker.position
	muzzle_flash.visible = false
	root.add_child(muzzle_flash)
	var flash_mat := MaterialFactory.mat_unshaded(Color(accent_col.r, accent_col.g, accent_col.b, 0.92), true)
	for angle in [0.0, 45.0, 90.0, 135.0]:
		var petal := _add_box(muzzle_flash, Vector3(0.11, 0.018, 0.012), Vector3(0, 0, -0.02), flash_mat)
		petal.rotation_degrees.z = angle
		petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core_cone := _add_box(muzzle_flash, Vector3(0.026, 0.026, 0.12), Vector3(0, 0, -0.06), flash_mat)
	core_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var muzzle_light := OmniLight3D.new()
	muzzle_light.light_color = accent_col
	muzzle_light.light_energy = 2.2
	muzzle_light.omni_range = 4.5
	muzzle_flash.add_child(muzzle_light)

	# 6. Foregrip & Mag-Well Holographic Assist Rings (shown when off-hand is nearby or mag ejected)
	var foregrip_ring := _make_holo_ring(0.036, Color(0.22, 0.92, 1.0, 0.65))
	foregrip_ring.position = foregrip_marker.position
	foregrip_ring.visible = false
	root.add_child(foregrip_ring)

	var mag_funnel_ring := _make_holo_ring(0.034, Color(1.0, 0.65, 0.18, 0.78))
	mag_funnel_ring.position = mag_well.position
	mag_funnel_ring.visible = false
	root.add_child(mag_funnel_ring)

	return {
		"root": root,
		"trigger_pivot": trigger_pivot,
		"slide_node": slide_node,
		"slide_rest_pos": slide_node.position,
		"mag_visual": mag_visual,
		"mag_well": mag_well,
		"mag_funnel_ring": mag_funnel_ring,
		"foregrip_marker": foregrip_marker,
		"foregrip_ring": foregrip_ring,
		"muzzle_marker": muzzle_marker,
		"muzzle_flash": muzzle_flash,
		"eject_marker": eject_marker,
		"ammo_label": ammo_label,
		"laser_emitter": laser_emitter,
		"laser_beam": laser_beam,
		"laser_dot": laser_dot
	}

static func build_loose_magazine_node(weapon_id: String = "carbine") -> Node3D:
	var n := Node3D.new()
	n.name = "PhysicalMagazine"
	_build_mag_geometry(n, weapon_id)
	return n

static func _build_mag_geometry(parent: Node3D, weapon_id: String) -> void:
	var mat_poly := MaterialFactory.mat_gun_polymer(Color(0.11, 0.13, 0.16))
	var mat_brass := MaterialFactory.mat_brass()
	var mat_accent := MaterialFactory.mat_neon(Color(1.0, 0.65, 0.18), 1.6)
	if weapon_id == "shotgun":
		_add_box(parent, Vector3(0.038, 0.105, 0.068), Vector3(0, -0.032, 0), mat_poly)
		_add_box(parent, Vector3(0.042, 0.014, 0.072), Vector3(0, -0.084, 0), mat_accent)
		_add_cyl_z(parent, 0.009, 0.052, Vector3(0, 0.022, 0), mat_brass)
	elif weapon_id == "smg":
		var p := Node3D.new()
		p.rotation_degrees.x = 14.0
		parent.add_child(p)
		_add_box(p, Vector3(0.022, 0.145, 0.034), Vector3(0, -0.045, 0), mat_poly)
		_add_box(p, Vector3(0.024, 0.010, 0.036), Vector3(0, -0.115, 0), MaterialFactory.mat_neon(Color(0.25, 0.9, 1.0), 1.6))
		_add_cyl_z(p, 0.005, 0.024, Vector3(0, 0.028, 0), mat_brass)
	elif weapon_id == "pistol":
		var p := Node3D.new()
		p.rotation_degrees.x = -16.0
		parent.add_child(p)
		_add_box(p, Vector3(0.020, 0.095, 0.030), Vector3(0, 0.035, 0), mat_poly)
		_add_box(p, Vector3(0.028, 0.010, 0.038), Vector3(0, -0.012, 0), mat_accent)
		_add_cyl_z(p, 0.0045, 0.020, Vector3(0, 0.084, 0), mat_brass)
	else:
		var p := Node3D.new()
		p.rotation_degrees.x = 9.0
		parent.add_child(p)
		_add_box(p, Vector3(0.024, 0.135, 0.056), Vector3(0, -0.040, 0), mat_poly)
		_add_box(p, Vector3(0.026, 0.055, 0.006), Vector3(0, -0.038, 0.027), mat_accent) # Translucent ammo window strip
		_add_cyl_z(p, 0.0055, 0.038, Vector3(0, 0.028, -0.004), mat_brass) # Top visible brass round!

static func build_grenade_mesh() -> Dictionary:
	var root := Node3D.new()
	root.name = "GrenadeVisual"
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.030
	cyl.bottom_radius = 0.030
	cyl.height = 0.086
	cyl.radial_segments = 12
	body.mesh = cyl
	body.material_override = MaterialFactory.mat_dark_armor(Color(0.15, 0.22, 0.18))
	root.add_child(body)

	# Glowing plasma band + safety spoon + pin ring
	var band := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.032
	bcyl.bottom_radius = 0.032
	bcyl.height = 0.016
	bcyl.radial_segments = 12
	band.mesh = bcyl
	var led_mat := MaterialFactory.mat_neon(Color(0.22, 0.95, 0.55), 2.0)
	band.material_override = led_mat
	root.add_child(band)

	_add_box(root, Vector3(0.018, 0.022, 0.022), Vector3(0, 0.050, 0), MaterialFactory.mat_gun_steel())
	_add_box(root, Vector3(0.006, 0.058, 0.012), Vector3(0.024, 0.020, 0), MaterialFactory.mat_gun_steel())
	return {"root": root, "band": band}

static func _build_picatinny_rail(parent: Node3D, center: Vector3, length: float, mat: Material) -> void:
	_add_box(parent, Vector3(0.020, 0.005, length), center, mat)
	var teeth := int(length / 0.016)
	var start_z := center.z - length * 0.5 + 0.008
	for i in range(teeth):
		_add_box(parent, Vector3(0.022, 0.004, 0.007), Vector3(center.x, center.y + 0.004, start_z + i * 0.016), mat)

static func _make_holo_ring(radius: float, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.80
	torus.outer_radius = radius
	torus.rings = 16
	torus.ring_segments = 8
	m.mesh = torus
	m.material_override = MaterialFactory.mat_unshaded(col, true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _add_cyl_z(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees.x = 90.0
	mi.material_override = mat
	parent.add_child(mi)
	return mi
