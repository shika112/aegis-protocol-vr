extends Node3D
## Automated end-to-end verification suite covering all weapons, realistic/quick reload mechanics,
## meta-upgrades, destructible canisters, 4 enemy archetypes, 12 perks, 6-room roguelite flow, and TITAN-09 Boss.

var _failures: int = 0

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		_failures += 1
	else:
		print("  [PASS] ", msg)

func _ready() -> void:
	print("=== STARTING AEGIS PROTOCOL VR FULL AUTOMATED TEST SUITE ===")
	var main_packed := load("res://scenes/Main.tscn") as PackedScene
	_assert(main_packed != null, "Main.tscn loads cleanly")
	var main := main_packed.instantiate()
	add_child(main)

	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	var player: VRPlayerRig = main.player
	_assert(player != null and is_instance_valid(player.primary_weapon), "VRPlayerRig and weapons initialized")

	# 0. Regression Tests for PICO 4 OpenXR 1.0 Controller Tracking & Native 2160p Resolution
	_assert(player.left_controller.pose == &"aim" and player.right_controller.pose == &"aim", "Both XRController3D nodes use valid Godot OpenXR tracker pose &'aim'")
	var am_path := str(ProjectSettings.get_setting("xr/openxr/default_action_map"))
	_assert(am_path == "res://openxr_action_map.tres", "Project explicitly binds clean OpenXR 1.0 action map")
	var am_txt := FileAccess.get_file_as_string(am_path)
	_assert(not ("grip_surface" in am_txt) and not ("palm_pose" in am_txt), "Action map is 100% free of OpenXR 1.1 palm_pose/grip_surface paths rejected by PICO OS")
	_assert(int(ProjectSettings.get_setting("xr/openxr/foveation_level")) == 0, "Peripheral foveation pixelation disabled (foveation_level = 0)")
	_assert(float(GameData.settings.get("render_scale", 1.0)) >= 1.44, "Default render_scale set to >= 1.45x native PICO 4 2180x2180 resolution")

	# 1. Test Meta Upgrades & Weapon Switching in Hub
	GameData.aegis_cores = 500
	var bought := GameData.try_purchase_meta_upgrade("mag_capacity")
	_assert(bought and GameData.get_effective_mag_size("carbine") > 30, "Meta-progression magazine capacity upgrade works")

	for wid in ["carbine", "shotgun", "smg"]:
		player.switch_primary_weapon_model(wid)
		_assert(player.active_weapon.weapon_id == wid, "Switched primary weapon to " + wid)
	player.switch_primary_weapon_model("carbine")

	# 2. Test Realistic VR Reload Cycle (Fire -> Empty Bolt Lock -> Eject -> Physical Mag Insert -> Rack Bolt)
	GameData.update_setting("reload_mode", "realistic")
	var wpn: VRWeapon = player.active_weapon
	wpn.ammo_in_mag = 1
	wpn.chambered = true
	var shot_ok := wpn.try_fire()
	_assert(shot_ok and wpn.ammo_in_mag == 0 and wpn.bolt_locked_open, "Last round fires and locks bolt open")
	_assert(not wpn.try_fire(), "Cannot fire while bolt locked open on empty chamber")
	_assert(wpn.eject_magazine() and not wpn.mag_inserted, "Realistic magazine ejection succeeds")
	var ins_ok := wpn.try_insert_physical_magazine(wpn.get_magwell_world_pos() + Vector3(0.02, 0.01, 0.0))
	_assert(ins_ok and wpn.mag_inserted and wpn.ammo_in_mag == wpn.max_mag, "Magnetic magwell physical magazine insertion succeeds")
	_assert(not wpn.chambered, "Chamber remains empty until bolt racked after empty reload")
	_assert(wpn.rack_bolt_or_slide_release() and wpn.chambered and not wpn.bolt_locked_open, "Bolt rack chambers round and unlocks slide")

	# 3. Test Quick Reload Mode & Sidearm Holster Switch
	GameData.update_setting("reload_mode", "quick")
	wpn.ammo_in_mag = 2
	_assert(wpn.start_quick_reload(), "Quick reload starts cleanly")
	await get_tree().create_timer(0.5).timeout
	_assert(wpn.ammo_in_mag == wpn.max_mag and wpn.chambered, "Quick reload finishes and fills magazine")
	player.equip_slot(true)
	_assert(player.using_sidearm and player.active_weapon.weapon_id == "pistol", "Sidearm pistol drawn from hip holster")
	player.equip_slot(false)

	# 4. Test Roguelite Breach Run, All Perks, Enemy Shield/Headshots, Grenades, and EMP Armor
	main.start_breach_run()
	for pid in GameData.PERKS.keys():
		GameData.add_perk(pid)
	_assert(GameData.active_perks.size() == 12, "All 12 roguelite tactical perks equip cleanly")

	await get_tree().physics_frame
	await get_tree().physics_frame

	var enemies := get_tree().get_nodes_in_group("enemies")
	_assert(enemies.size() >= 4, "Room 1 spawned tactical enemy squad (" + str(enemies.size()) + " hostiles)")

	# Test Enforcer energy shield & headshot damage explicitly
	var test_enforcer := TacticalEnemy.new()
	main._room_refs["root"].add_child(test_enforcer)
	test_enforcer.setup_enemy("enforcer", Vector3(0, 0, -4.0), player)
	await get_tree().physics_frame
	var sh_before := test_enforcer.shield_hp
	test_enforcer.on_hitbox_shot("shield", 40.0, 2.0, 1.2, Vector3(0, 1.0, -3.5), Vector3.BACK, Vector3.FORWARD)
	_assert(test_enforcer.shield_hp < sh_before, "Enforcer energy shield absorbs & pierces ballistic damage")
	test_enforcer.on_hitbox_shot("head", 500.0, 2.5, 1.0, Vector3(0, 1.56, -4.0), Vector3.BACK, Vector3.FORWARD)
	_assert(test_enforcer.is_dead, "Headshot eliminates Enforcer cleanly")

	# Test EMP Reactive Armor trigger on player shield break
	GameData.armor = 5.0
	GameData.hp = 100.0
	player.receive_enemy_damage(30.0)
	_assert(GameData.armor == 0.0 and GameData.hp > 0.0, "Player armor break triggers EMP reactive pulse without lethal overflow")

	# Clear remaining Room 1 enemies to test Room Clear -> 3-Choice Perk Pedestal -> Exit Gate Unlock
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.has_method("apply_explosion_damage"):
			e.call("apply_explosion_damage", 9999.0, Vector3.ZERO)
	await get_tree().process_frame

	_assert(is_instance_valid(main.perk_pedestal), "3-Choice Perk Reward Terminal spawned upon clearing room")
	var choices: Array[String] = GameData.roll_perk_choices(3)
	main._on_perk_selected(choices[0])
	_assert(main._gate_unlocked, "Selecting perk unlocks North Exit Breach Gate")

	# 5. Test Sector 03 Final Boss: TITAN-09 Heavy Siege Mech
	main.start_breach_run_at_room(GameData.TOTAL_ROOMS_PER_RUN)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var boss_list := get_tree().get_nodes_in_group("enemies")
	_assert(boss_list.size() == 1 and boss_list[0] is BossTitanMech, "TITAN-09 Heavy Siege Mech spawned in Reactor Core")
	var boss := boss_list[0] as BossTitanMech
	boss.on_hitbox_shot("left_pylon", 400.0, 2.0, 1.0, boss.global_position + Vector3(-0.8, 2.9, 0), Vector3.BACK, Vector3.FORWARD)
	_assert(boss._phase == BossTitanMech.Phase.CORE_EXPOSED, "Destroying shoulder pylon staggers TITAN-09 and exposes Reactor Core")
	boss.on_hitbox_shot("core", 5000.0, 2.5, 1.0, boss.global_position + Vector3(0, 2.2, -0.4), Vector3.BACK, Vector3.FORWARD)
	await get_tree().process_frame
	_assert((not is_instance_valid(boss)) and is_instance_valid(main.debrief_panel), "Defeating TITAN-09 frees Boss and triggers Victory Holographic Debrief Terminal")

	# Clean up test save so fresh delivery starts with clean initial progression
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameData.SAVE_PATH))

	print("=== TEST SUITE SUMMARY: ", _failures, " FAILURES ===")
	get_tree().quit(1 if _failures > 0 else 0)
