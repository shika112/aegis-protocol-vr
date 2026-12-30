extends Node3D
## Automated v2.0 3D OpenGL Visual Render Showcase & QA Capture Harness.
## Captures 9 high-resolution 1600x900 in-engine gameplay screenshots across Hub Seated/Standing controls,
## Palm-Up Slay-the-Spire 3D Map, New Terrains & Enemies, Black Market Shop, Safe-Room Campfire, 4-Choice Relic Draft,
## Live Grenade Trajectory Arc, TITAN-09 Siege Mech, and VALKYRIE-X Aerial Gunship.

const OUT_DIR := "/home/antigravity/aegis_protocol_vr/build/screenshots"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var main_packed := load("res://scenes/Main.tscn") as PackedScene
	var main := main_packed.instantiate()
	add_child(main)

	var player: VRPlayerRig = main.player

	GameData.aegis_cores = 280
	GameData.victories = 3
	GameData.total_runs = 5
	GameData.best_score = 18450
	GameData.best_combo = 7
	main._refresh_hub_ui()

	# 1. Shot 01: Aegis Command Hub v2.0 (Seated/Standing Stance Toggle + 2180p + Spire Breach Portal)
	player.switch_primary_weapon_model("carbine")
	player.teleport_player_to(Vector3(0.0, 0.05, -5.0), 0.0)
	player.xr_camera.rotation = Vector3(deg_to_rad(-1.5), 0.0, 0.0)
	await _settle_and_capture("01_hub_breach_portal.png", 8)

	# 2. Shot 02: Off-Hand Palm-Up 3D Holographic Branching Spire Map!
	main.start_breach_run()
	GameData.add_perk("cb_gauss_overdrive")
	GameData.add_perk("sd_quickdraw_rail")
	GameData.add_perk("uni_graze_chrono")
	await _wait_frames(4)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.has_method("apply_explosion_damage"):
			e.call("apply_explosion_damage", 99999.0, Vector3.ZERO)
	await _wait_frames(4)
	player._palm_map_pinned = true
	player._set_palm_map_visible(true)
	await _settle_and_capture("02_palm_up_branching_map.png", 6)
	player._palm_map_pinned = false
	player._set_palm_map_visible(false)

	# 3. Shot 03: 4-Choice Weapon-Specific Tiered Relic Terminal (Legendary / Epic / Rare)
	GameData.add_perk("uni_elite_trophy_hunter")
	if is_instance_valid(main.perk_pedestal):
		main.perk_pedestal.queue_free()
	var showcase_relics: Array[String] = ["cb_orbital_laser_link", "cb_holo_smartlock", "sd_singularity_nade", "uni_tesla_shoulder_coil"]
	main.perk_pedestal = ArenaBuilder.build_perk_reward_pedestal(main._room_refs["root"], main._room_refs["reward_anchor"], showcase_relics, Callable(main, "_on_perk_selected"))
	var ped_pos: Vector3 = main._room_refs["reward_anchor"]
	player.teleport_player_to(ped_pos + Vector3(0.0, 0.05, 2.75), 0.0)
	player.xr_camera.rotation = Vector3(deg_to_rad(-2.0), 0.0, 0.0)
	await _settle_and_capture("03_four_tier_relic_terminal.png", 6)

	# 4. Shot 04: Black Market Shop Room (5 Relic Pedestals + Flash Sale + Field Services)
	main.start_breach_run_at_room(3, "SHOP")
	GameData.run_credits = 320
	main._refresh_shop_ui()
	player.teleport_player_to(Vector3(0.3, 0.05, 1.35), deg_to_rad(-6.0))
	player.xr_camera.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(-6.0), 0.0)
	await _settle_and_capture("04_black_market_shop.png", 8)

	# 5. Shot 05: Safe-Room Plasma Campfire & Anomaly Rest Terminal
	main.start_breach_run_at_room(4, "CAMPFIRE")
	player.teleport_player_to(Vector3(0.0, 0.05, 1.45), 0.0)
	player.xr_camera.rotation = Vector3(deg_to_rad(-4.0), 0.0, 0.0)
	await _settle_and_capture("05_safe_room_campfire.png", 8)

	# 6. Shot 06: Elite Warden + Split Plasma Bridge Terrain + Live Grenade Parabolic Trajectory Preview!
	var split_node := {"id": "F5_C0", "floor": 5, "type": "ELITE", "sector": 2, "terrain": "split_bridge", "next": []}
	main._load_combat_encounter(6, split_node)
	player.switch_primary_weapon_model("shotgun")
	await _wait_frames(8)
	player.teleport_player_to(Vector3(-1.2, 0.05, 7.2), deg_to_rad(-5.0))
	player.xr_camera.rotation = Vector3(deg_to_rad(-5.0), deg_to_rad(-5.0), 0.0)
	# Show live glowing grenade trajectory preview arc + ground blast ring!
	var preview_origin := player.left_controller.global_position
	player._update_grenade_trajectory_preview(preview_origin, Vector3(0.5, 4.2, -10.5))
	player.active_weapon.try_fire()
	await _settle_and_capture("06_elite_split_bridge_grenade_arc.png", 2)
	player._hide_grenade_trajectory_visuals()

	# 7. Shot 07: Quickdraw P-226 Sentinel Pistol + Mid-Air Bounty Coin Ricochet in Armored Glass Killhouse!
	var kh_node := {"id": "F4_C1", "floor": 4, "type": "COMBAT", "sector": 2, "terrain": "killhouse_maze", "next": []}
	main._load_combat_encounter(5, kh_node)
	GameData.add_perk("sd_ricochet_coin_shot")
	player.equip_slot(true, true)
	await _wait_frames(8)
	player.teleport_player_to(Vector3(0.2, 0.05, 7.5), 0.0)
	player.xr_camera.rotation = Vector3(deg_to_rad(-2.0), 0.0, 0.0)
	VFXPool.spawn_bounty_coin(player.xr_camera.global_position + Vector3(-0.08, 0.06, -1.5), Vector3(0, 0.4, -0.5))
	player.active_weapon.try_fire()
	await _settle_and_capture("07_quickdraw_pistol_killhouse_coin.png", 2)
	player.equip_slot(false)

	# 8. Shot 08: Final Boss Option B — VALKYRIE-X Aerial VTOL Gunship (Exposed Ventral Core!)
	main.start_breach_run_at_room(GameData.TOTAL_ROOMS_PER_RUN, "BOSS", "valkyrie_gunship")
	player.switch_primary_weapon_model("smg")
	await _wait_frames(8)
	for e in get_tree().get_nodes_in_group("bosses"):
		if e is BossValkyrieGunship:
			(e as BossValkyrieGunship)._force_crash_hover()
	await _wait_frames(10)
	player.teleport_player_to(Vector3(0.0, 0.05, 3.8), 0.0)
	player.xr_camera.rotation = Vector3(deg_to_rad(6.0), 0.0, 0.0)
	player.active_weapon.try_fire()
	await _settle_and_capture("08_boss_valkyrie_gunship.png", 2)

	# 9. Shot 09: Final Boss Option A — TITAN-09 Heavy Siege Mech + Floating Stance Settings Terminal
	main.start_breach_run_at_room(GameData.TOTAL_ROOMS_PER_RUN, "BOSS", "titan_mech")
	player.switch_primary_weapon_model("carbine")
	await _wait_frames(8)
	for e in get_tree().get_nodes_in_group("bosses"):
		if e is BossTitanMech:
			(e as BossTitanMech)._force_core_stagger()
	await _wait_frames(10)
	player.teleport_player_to(Vector3(0.0, 0.05, 4.2), 0.0)
	player.xr_camera.rotation = Vector3(deg_to_rad(3.5), 0.0, 0.0)
	player.active_weapon.try_fire()
	await _settle_and_capture("09_boss_titan09_reactor_core.png", 2)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameData.SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameData.SAVE_PATH + ".tmp"))
	print("ALL 9 v2.0 VISUAL SHOWCASE SCREENSHOTS CAPTURED SUCCESSFULLY.")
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
