extends Node3D
## Automated multi-scene 3D OpenGL visual render showcase & QA capture harness.
## Captures 7 high-resolution 1600x900 in-engine gameplay screenshots across all sectors, weapons, UIs, and Boss fight.

const OUT_DIR := "/home/antigravity/aegis_protocol_vr/build/screenshots"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var main_packed := load("res://scenes/Main.tscn") as PackedScene
	var main := main_packed.instantiate()
	add_child(main)

	var player: VRPlayerRig = main.player

	# Reset clean display profile for crisp visual showcase
	GameData.aegis_cores = 240
	GameData.victories = 2
	GameData.total_runs = 4
	GameData.best_score = 12850
	main._refresh_hub_ui()

	# 1. Shot 01: Aegis Command Hub Overview & Breach Deployment Portal (ergonomic 3.6m VR distance)
	player.switch_primary_weapon_model("carbine")
	player.teleport_player_to(Vector3(0.0, 0.05, -5.0), 0.0)
	player.xr_camera.rotation = Vector3(deg_to_rad(-1.5), 0.0, 0.0)
	await _settle_and_capture("01_hub_breach_portal.png", 8)

	# 2. Shot 02: Armory Weapon Bench & Permanent Tech Upgrade Holo-Station
	player.teleport_player_to(Vector3(-2.4, 0.05, -3.2), deg_to_rad(58.0))
	player.xr_camera.rotation = Vector3(deg_to_rad(-3.0), deg_to_rad(58.0), 0.0)
	await _settle_and_capture("02_hub_armory_tech_lab.png", 8)

	# 3. Shot 03: Live-Fire Shooting Range with Collimator Holo-Sight ADS & Headshot Crit!
	player.teleport_player_to(Vector3(3.1, 0.05, -2.8), deg_to_rad(-82.0))
	player.xr_camera.rotation = Vector3(deg_to_rad(-2.5), deg_to_rad(-78.0), 0.0)
	player._desktop_ads = true
	await _wait_frames(18)
	player.active_weapon.try_fire()
	await _settle_and_capture("03_shooting_range_holo_ads.png", 1)
	player._desktop_ads = false

	# 4. Shot 04: Sector 01 Cryo Containment Lab Firefight (Enforcer Energy Shield + Trooper + Laser Sight)
	main.start_breach_run_at_room(2)
	player.switch_primary_weapon_model("carbine")
	await _wait_frames(6)
	player.teleport_player_to(Vector3(0.4, 0.05, 8.8), deg_to_rad(4.0))
	player.xr_camera.rotation = Vector3(deg_to_rad(-3.5), deg_to_rad(3.0), 0.0)
	player.active_weapon.try_fire()
	await _settle_and_capture("04_sector1_cryo_lab_combat.png", 3)

	# 5. Shot 05: Sector 02 Ordnance Testing Hangar (SG-9 Breacher Shotgun + Elevated Sniper Laser + Hover Drone)
	main.start_breach_run_at_room(4)
	player.switch_primary_weapon_model("shotgun")
	await _wait_frames(10)
	# Force sniper into active laser telegraph for visual inspection
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is TacticalEnemy and (e as TacticalEnemy).archetype == "sniper":
			(e as TacticalEnemy)._ai_timer = 0.0
	await _wait_frames(6)
	player.teleport_player_to(Vector3(-0.6, 0.05, 7.2), deg_to_rad(-4.0))
	player.xr_camera.rotation = Vector3(deg_to_rad(1.5), deg_to_rad(-4.0), 0.0)
	player.active_weapon.try_fire()
	await _settle_and_capture("05_sector2_hangar_shotgun_sniper.png", 2)

	# 6. Shot 06: 3-Choice Roguelite Tactical Chip Hologram & Floating VR Comfort Settings
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.has_method("apply_explosion_damage"):
			e.call("apply_explosion_damage", 9999.0, Vector3.ZERO)
	await _wait_frames(5)
	var ped_pos: Vector3 = main._room_refs["reward_anchor"]
	player.teleport_player_to(ped_pos + Vector3(0.0, 0.05, 2.55), 0.0)
	player.xr_camera.rotation = Vector3(deg_to_rad(-2.0), 0.0, 0.0)
	await _settle_and_capture("06_roguelite_perk_terminal.png", 6)

	# 7. Shot 07: Sector 03 Final Boss — TITAN-09 Heavy Siege Mech (Exposed Reactor Core Showdown!)
	main.start_breach_run_at_room(GameData.TOTAL_ROOMS_PER_RUN)
	player.switch_primary_weapon_model("smg")
	await _wait_frames(8)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is BossTitanMech:
			(e as BossTitanMech)._force_core_stagger()
	await _wait_frames(10)
	player.teleport_player_to(Vector3(0.0, 0.05, 4.2), 0.0)
	player.xr_camera.rotation = Vector3(deg_to_rad(3.5), 0.0, 0.0)
	player.active_weapon.try_fire()
	await _settle_and_capture("07_boss_titan09_reactor_core.png", 2)

	print("ALL 7 VISUAL SHOWCASE SCREENSHOTS CAPTURED SUCCESSFULLY.")
	get_tree().quit(0)

func _wait_frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
		await get_tree().process_frame

func _settle_and_capture(filename: String, frames: int) -> void:
	await _wait_frames(frames)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := OUT_DIR + "/" + filename
	img.save_png(path)
	print("Saved screenshot: ", path, " (", img.get_width(), "x", img.get_height(), ")")
