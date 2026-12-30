extends Node3D
## Comprehensive v2.0 End-to-End Automated Test Suite for AEGIS PROTOCOL: BREACH (PICO 4).
## Verifies:
## - OpenXR 1.0 PICO 4 controller pose/action-map/2180p invariants
## - Seated vs. Standing play modes + One-button Virtual Stand/Crouch toggle + Crouch Aegis shield charge
## - 9-Floor Slay-the-Spire Planar Branching DAG Map + Off-Hand Palm-Up 3D Gesture Math & Hysteresis
## - All 56 Mechanic-Driven Relics (4 rarity tiers: 16/16/14/10; 5 weapon pools: 11/11/11/11/12; strict weapon pool exclusivity; zero plain stat sticks)
## - Upper-Chest Quickdraw Pistol (1.35s holster auto-reload, Quickdraw Rail, Bounty Coin mid-air ricochet) & Live-Trajectory Shootable Grenade Airburst
## - All 8 Regular/Elite Enemy Archetypes, 5 Combat Terrains, Black Market Shop, Safe-Room Campfire, Anomaly Random Events, TITAN-09 & VALKYRIE-X Bosses.

var _failures: int = 0

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		_failures += 1
	else:
		print("  [PASS] ", msg)

func _ready() -> void:
	print("=== STARTING AEGIS PROTOCOL VR v2.0 FULL AUTOMATED TEST SUITE ===")
	var main_packed := load("res://scenes/Main.tscn") as PackedScene
	_assert(main_packed != null, "Main.tscn loads cleanly")
	var main := main_packed.instantiate()
	add_child(main)

	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	var player: VRPlayerRig = main.player
	_assert(player != null and is_instance_valid(player.primary_weapon), "VRPlayerRig and weapons initialized")

	# -------------------------------------------------------------------------
	# 0. PICO 4 OpenXR 1.0 & Native 2180p Resolution Invariants
	# -------------------------------------------------------------------------
	_assert(player.left_controller.pose == &"aim" and player.right_controller.pose == &"aim", "Both XRController3D nodes use valid Godot OpenXR tracker pose &'aim'")
	var am_path := str(ProjectSettings.get_setting("xr/openxr/default_action_map"))
	_assert(am_path == "res://openxr_action_map.tres", "Project explicitly binds clean OpenXR 1.0 action map")
	var am_txt := FileAccess.get_file_as_string(am_path)
	_assert(not ("grip_surface" in am_txt) and not ("palm_pose" in am_txt), "Action map is 100% free of OpenXR 1.1 palm_pose/grip_surface paths rejected by PICO OS")
	_assert(int(ProjectSettings.get_setting("xr/openxr/foveation_level")) == 0, "Peripheral foveation pixelation disabled (foveation_level = 0)")
	_assert(float(GameData.settings.get("render_scale", 1.0)) >= 1.44, "Default render_scale set to >= 1.45x native PICO 4 2180x2180 resolution")

	# -------------------------------------------------------------------------
	# 1. Seated vs. Standing Play Mode + One-Button Stand/Crouch Toggle
	# -------------------------------------------------------------------------
	GameData.update_setting("stance_mode", "standing")
	_assert(not player.is_seated_mode(), "Default standing play mode active")
	player.toggle_stance_mode()
	_assert(player.is_seated_mode() and str(GameData.settings["stance_mode"]) == "seated", "Switched to Seated Play Mode cleanly")
	_assert(not player.is_tactically_crouched(), "Seated mode starts in virtual standing posture")
	player.toggle_virtual_crouch()
	_assert(player.is_tactically_crouched(), "One-button Seated Stand/Crouch toggle enters tactical crouch")
	for _i in range(18):
		await get_tree().physics_frame
	_assert(player._crouch_height_offset < -0.30, "Seated virtual crouch smoothly lowers XROrigin camera height behind cover (%.2fm)" % player._crouch_height_offset)
	player.toggle_virtual_crouch()
	_assert(not player.is_tactically_crouched(), "One-button Seated Stand/Crouch toggle returns to standing posture")
	player.toggle_stance_mode()
	_assert(not player.is_seated_mode(), "Returned to Standing Play Mode cleanly")

	# -------------------------------------------------------------------------
	# 2. 56 Tiered, Weapon-Specific, Non-Stat-Stick Relics Audit
	# -------------------------------------------------------------------------
	var all_relics := RelicCatalog.RELICS
	_assert(all_relics.size() == 56, "RelicCatalog contains 56 distinct mechanic-driven relics (got %d)" % all_relics.size())
	var rar_counts := {"COMMON": 0, "RARE": 0, "EPIC": 0, "LEGENDARY": 0}
	var pool_counts := {"carbine": 0, "shotgun": 0, "smg": 0, "sidearm_grenade": 0, "universal": 0}
	for rid in all_relics.keys():
		var r: Dictionary = all_relics[rid]
		rar_counts[str(r["rarity"])] = int(rar_counts.get(str(r["rarity"]), 0)) + 1
		pool_counts[str(r["pool"])] = int(pool_counts.get(str(r["pool"]), 0)) + 1
	_assert(rar_counts["COMMON"] == 16 and rar_counts["RARE"] == 16 and rar_counts["EPIC"] == 14 and rar_counts["LEGENDARY"] == 10,
		"4-tier rarity distribution matches 16 COMMON / 16 RARE / 14 EPIC / 10 LEGENDARY")
	_assert(pool_counts["carbine"] == 11 and pool_counts["shotgun"] == 11 and pool_counts["smg"] == 11 and pool_counts["sidearm_grenade"] == 11 and pool_counts["universal"] == 12,
		"5-pool weapon/system distribution matches 11/11/11/11/12")

	# Verify weapon-exclusive draft filtering (0 shotgun/smg relics when equipping carbine!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for primary_test in ["carbine", "shotgun", "smg"]:
		var leaked := false
		for _trial in range(25):
			var rolled := RelicCatalog.roll_weighted_relics(rng, primary_test, {}, 4, true)
			for rid in rolled:
				var p := str(RelicCatalog.RELICS[rid]["pool"])
				if p in ["carbine", "shotgun", "smg"] and p != primary_test:
					leaked = true
		_assert(not leaked, "Weapon-exclusive relic pool filtering strictly isolates " + primary_test)

	# -------------------------------------------------------------------------
	# 3. Slay-the-Spire 9-Floor Planar DAG Map & Off-Hand Palm-Up Detection Math
	# -------------------------------------------------------------------------
	var dag := BranchingMapGenerator.generate_campaign_map(20261229)
	_assert(dag.size() == 9, "Branching map generator produces 9 floors")
	var type_seen := {}
	var valid_edges := true
	for f in range(dag.size()):
		for node in dag[f]:
			type_seen[str(node["type"])] = true
			if f < dag.size() - 1 and (node["next"] as Array).is_empty():
				valid_edges = false
	_assert(valid_edges, "Every non-Boss map node has >= 1 forward connected branch")
	_assert(type_seen.has("COMBAT") and type_seen.has("ELITE") and type_seen.has("SHOP") and type_seen.has("CAMPFIRE") and type_seen.has("EVENT") and type_seen.has("BOSS"),
		"Campaign map contains all 6 Slay-the-Spire encounter types (COMBAT, ELITE, SHOP, CAMPFIRE, EVENT, BOSS)")

	# Test Palm-Up alignment vector math on left controller (supinated palm facing upward/eyes vs pronated palm down)
	var eye_p := Vector3(0.0, 1.68, 0.0)
	var hand_p := Vector3(-0.20, 1.28, -0.36)
	# Supinated left hand: controller rolled -90 deg around Z so local +X points toward sky/eyes!
	var basis_palm_up := Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(85.0)))
	var basis_palm_down := Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(-95.0)))
	var align_up := player.evaluate_palm_up_alignment(basis_palm_up, hand_p, eye_p)
	var align_down := player.evaluate_palm_up_alignment(basis_palm_down, hand_p, eye_p)
	_assert(align_up >= 0.74 and align_down < 0.0, "PICO 4 off-hand Palm-Up vector math distinguishes palm-up (%.2f) from palm-down (%.2f)" % [align_up, align_down])

	# -------------------------------------------------------------------------
	# 4. Realistic Reload, Upper-Chest Quickdraw Pistol 1.35s Auto-Reload & Trajectory Grenade
	# -------------------------------------------------------------------------
	GameData.update_setting("reload_mode", "realistic")
	player.switch_primary_weapon_model("carbine")
	var wpn: VRWeapon = player.active_weapon
	wpn.ammo_in_mag = 1
	wpn.chambered = true
	_assert(wpn.try_fire() and wpn.ammo_in_mag == 0 and wpn.bolt_locked_open, "Last round fires and locks bolt open")
	_assert(wpn.eject_magazine() and not wpn.mag_inserted, "Realistic magazine ejection succeeds")
	_assert(wpn.try_insert_physical_magazine(wpn.get_magwell_world_pos() + Vector3(0.02, 0.01, 0.0)), "Magnetic magwell insertion succeeds")
	_assert(wpn.rack_bolt_or_slide_release() and wpn.chambered, "Bolt rack chambers round")

	# Empty pistol -> holster -> verify 1.35s automatic holster reload!
	player.equip_slot(true, true)
	var pistol := player.sidearm_weapon
	pistol.ammo_in_mag = 0
	pistol.chambered = false
	pistol.bolt_locked_open = true
	player.equip_slot(false)
	pistol._process(1.42)
	_assert(pistol.ammo_in_mag == pistol.max_mag and pistol.chambered and not pistol.bolt_locked_open, "Holstered sidearm automatically refills & chambers after 1.35s")

	# Hybrid Grenade Trajectory Velocity Assist
	var assisted_vel := player.compute_assisted_grenade_velocity(player.left_controller.global_position + Vector3(0, 0, -0.4))
	_assert(assisted_vel.length() >= 5.5, "Hybrid VR grenade throw velocity assist produces reliable forward parabola (%.2f m/s)" % assisted_vel.length())

	# -------------------------------------------------------------------------
	# 5. Combat Terrains, All 8 Enemy Archetypes & Active Relic Mechanics
	# -------------------------------------------------------------------------
	main.start_breach_run()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(GameData.is_room_combat_active, "Combat room sets is_room_combat_active = true (locks Palm-Up map during firefight)")

	# Equip signature relics across systems and verify live mechanics!
	for rid in ["cb_gauss_overdrive", "cb_resonance_spike", "sd_quickdraw_rail", "sd_ricochet_coin_shot", "sd_deadeye_shoot_nade", "sd_cryo_stasis_nade", "uni_graze_chrono", "uni_phoenix_aegis_core", "uni_elite_trophy_hunter"]:
		GameData.add_perk(rid)

	# Verify all 8 TacticalEnemy archetypes instantiate & run AI physics cleanly
	var all_8_types: Array[String] = ["trooper", "enforcer", "drone", "sniper", "berserker", "grenadier", "medic_drone", "elite_warden"]
	for idx in range(all_8_types.size()):
		var et: String = all_8_types[idx]
		var te := TacticalEnemy.new()
		main._room_refs["root"].add_child(te)
		te.setup_enemy(et, Vector3(-6.0 + float(idx) * 1.6, 0.0, -5.0), player)
		te._physics_process(0.05)
		_assert(is_instance_valid(te) and te.max_hp > 0.0, "Enemy archetype '%s' initialized & ticked cleanly (HP %.0f)" % [et, te.max_hp])

	# Verify Cryo Freeze forces body hits to score Critical Headshot multiplier!
	var dummy_enemy := TacticalEnemy.new()
	main._room_refs["root"].add_child(dummy_enemy)
	dummy_enemy.setup_enemy("trooper", Vector3(0, 0, -4.0), player)
	dummy_enemy.apply_cryo_freeze(2.5)
	var cryo_res := dummy_enemy.on_hitbox_shot("body", 25.0, 2.0, 1.0, Vector3(0, 1.0, -4.0), Vector3.BACK, Vector3.FORWARD)
	_assert(bool(cryo_res.get("crit", false)), "Cryo Stasis Freeze (#38) turns body shots into guaranteed Critical Hits")

	# Verify Shootable Mid-Air Grenade Thermonuclear Airburst (#37 sd_deadeye_shoot_nade)
	GameData.grenades = 1
	var test_nade := TacticalGrenade.new()
	main._room_refs["root"].add_child(test_nade)
	test_nade.global_position = Vector3(0, 1.8, -4.0)
	test_nade.release_throw_direct(Vector3(0, 1.0, -6.0))
	test_nade.on_midair_shot()
	_assert(GameData.grenades == 2, "Shooting mid-air grenade with Deadeye Airburst (#37) detonates & refunds +1 grenade")

	# Verify Chrono-Graze Localized Bullet-Time (#49 uni_graze_chrono)
	var grazed := GameData.trigger_graze_bullet_time()
	GameData._process(0.02)
	_assert(grazed and is_equal_approx(GameData.enemy_time_scale, 0.40) and is_equal_approx(Engine.time_scale, 1.0),
		"Graze Chrono (#49) slows enemies/projectiles to 0.40x while keeping VR Engine.time_scale at 1.00x 90Hz")

	# Verify Phoenix Aegis Core Cheat-Death (#55 uni_phoenix_aegis_core)
	GameData.armor = 0.0
	GameData.overcharge_armor = 0.0
	GameData.hp = 15.0
	player.receive_enemy_damage(200.0, Vector3(0, 1.5, -3.0))
	_assert(GameData.hp >= 49.0 and GameData.phoenix_invuln_timer > 3.0, "Phoenix Aegis Core (#55) prevents lethal damage, restores 50 HP + full armor, and activates invulnerability")

	# Clear room -> verify 4-choice Relic Terminal (from uni_elite_trophy_hunter) & Palm-Up Map availability!
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.has_method("apply_explosion_damage"):
			e.call("apply_explosion_damage", 99999.0, Vector3.ZERO)
	await get_tree().process_frame

	_assert(not GameData.is_room_combat_active, "Clearing hostiles sets is_room_combat_active = false (unlocks Palm-Up 3D Map)")
	_assert(is_instance_valid(main.perk_pedestal), "Post-combat Relic Draft Terminal spawned")
	var draft4 := GameData.roll_perk_choices()
	_assert(draft4.size() == 4, "Elite Trophy Hunter (#54) upgrades Relic Draft Terminal to 4 choices")
	main._on_perk_selected(draft4[0])
	_assert(main._gate_unlocked and is_instance_valid(main.exit_map_table), "Selecting relic unlocks gate & spawns synchronized Room-Exit Branching Map Table")

	# -------------------------------------------------------------------------
	# 6. Non-Combat Encounters: Black Market Shop, Safe-Room Campfire & Random Events
	# -------------------------------------------------------------------------
	main.start_breach_run_at_room(3, "SHOP")
	await get_tree().process_frame
	GameData.run_credits = 500
	var relics_before_shop := GameData.active_perks.size()
	main._shop_buy_relic(0)
	_assert(GameData.active_perks.size() == relics_before_shop + 1 and GameData.run_credits < 500, "Black Market Shop purchases & installs relic cleanly")

	main.start_breach_run_at_room(4, "CAMPFIRE")
	await get_tree().process_frame
	var cal_before := GameData.run_weapon_calibrate_level
	main._on_campfire_choice("calibrate")
	_assert(GameData.run_weapon_calibrate_level == cal_before + 1 and main._gate_unlocked, "Safe-Room Campfire weapon calibration upgrades weapon & unlocks branching map")

	main.start_breach_run_at_room(5, "EVENT")
	await get_tree().process_frame
	var cr_before := GameData.run_credits
	main._on_event_choice("gain_80_credits")
	_assert(GameData.run_credits == cr_before + 80 and main._gate_unlocked, "Quantum Anomaly Random Event resolves choice & unlocks branching map")

	# -------------------------------------------------------------------------
	# 7. Dual Final Bosses: TITAN-09 Siege Mech & VALKYRIE-X Aerial Gunship
	# -------------------------------------------------------------------------
	main.start_breach_run_at_room(GameData.TOTAL_ROOMS_PER_RUN, "BOSS", "valkyrie_gunship")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var v_list := get_tree().get_nodes_in_group("bosses")
	_assert(v_list.size() == 1 and v_list[0] is BossValkyrieGunship, "VALKYRIE-X Aerial VTOL Gunship Boss spawned cleanly")
	var valkyrie := v_list[0] as BossValkyrieGunship
	valkyrie.on_hitbox_shot("left_engine", 450.0, 2.0, 1.0, valkyrie.global_position, Vector3.BACK, Vector3.FORWARD)
	_assert(valkyrie._phase == BossValkyrieGunship.Phase.VENTRAL_CORE_EXPOSED, "Destroying vector turbofan engine forces VALKYRIE-X crash-hover & exposes Ventral Core")
	valkyrie.on_hitbox_shot("core", 6000.0, 2.5, 1.0, valkyrie.global_position, Vector3.DOWN, Vector3.UP)
	await get_tree().process_frame
	_assert((not is_instance_valid(valkyrie)) and is_instance_valid(main.debrief_panel), "Defeating VALKYRIE-X triggers Victory Debrief")

	main.start_breach_run_at_room(GameData.TOTAL_ROOMS_PER_RUN, "BOSS", "titan_mech")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var t_list := get_tree().get_nodes_in_group("bosses")
	_assert(t_list.size() == 1 and t_list[0] is BossTitanMech, "TITAN-09 Heavy Siege Mech Boss spawned cleanly")
	var titan := t_list[0] as BossTitanMech
	titan.on_hitbox_shot("left_pylon", 450.0, 2.0, 1.0, titan.global_position, Vector3.BACK, Vector3.FORWARD)
	_assert(titan._phase == BossTitanMech.Phase.CORE_EXPOSED, "Destroying shoulder pylon exposes TITAN-09 Reactor Core")
	titan.on_hitbox_shot("core", 6000.0, 2.5, 1.0, titan.global_position, Vector3.BACK, Vector3.FORWARD)
	await get_tree().process_frame
	_assert((not is_instance_valid(titan)) and is_instance_valid(main.debrief_panel), "Defeating TITAN-09 triggers Victory Debrief")

	# Clean up test save so fresh delivery starts clean
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameData.SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameData.SAVE_PATH + ".tmp"))

	print("=== v2.0 TEST SUITE SUMMARY: ", _failures, " FAILURES ===")
	get_tree().quit(1 if _failures > 0 else 0)
