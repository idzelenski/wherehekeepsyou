extends SceneTree

const ITEM_LAYOUTS_SCRIPT := preload("res://scripts/item_layouts.gd")

class PromptTestPlayer:
	extends RefCounted
	var items: Dictionary = {}

	func has_item(item_id: String) -> bool:
		return bool(items.get(item_id, false))

	func has_held_item() -> bool:
		return not items.is_empty()

class PromptTestGameManager:
	extends RefCounted
	var exit_powered: bool = false
	var dropped_items: Array[Dictionary] = []

	func spawn_dropped_item(item_id: String, item_title: String, world_position: Vector3, throw_origin: Vector3 = Vector3.ZERO) -> Vector3:
		dropped_items.append({"id": item_id, "title": item_title, "position": world_position, "throw_origin": throw_origin})
		return world_position

const SCRIPT_PATHS := [
	"res://scripts/game_state.gd",
	"res://scripts/main_menu.gd",
	"res://scripts/game.gd",
	"res://scripts/item_layouts.gd",
	"res://scripts/player_controller.gd",
	"res://scripts/interactable.gd",
	"res://scripts/stalker.gd"
]

func _initialize() -> void:
	for script_path in SCRIPT_PATHS:
		var script_resource: Resource = load(script_path)
		if script_resource == null:
			push_error("GDScript parse/load failed: " + script_path)
			quit(1)
			return

	if not _test_imported_models():
		quit(1)
		return
	if not _test_interaction_prompts():
		quit(1)
		return
	if not _test_item_layouts():
		quit(1)
		return
	if not _test_held_item_handling():
		quit(1)
		return
	print("All GDScript files loaded; interaction, 81 solvable layouts and one-item hand/drop tests passed.")
	call_deferred("_run_scene_collision_tests")

func _cleanup_collision_test(test_body: Node, game_instance: Node) -> void:
	if is_instance_valid(test_body):
		test_body.queue_free()
	if is_instance_valid(game_instance):
		game_instance.queue_free()
	# Let both the scene tree and the physics server flush deferred removals.
	await process_frame
	await physics_frame
	await process_frame
	await physics_frame

func _run_scene_collision_tests() -> void:
	await process_frame
	if not _test_stalker_hearing():
		quit(1)
		return
	var game_scene := load("res://scenes/game.tscn") as PackedScene
	if game_scene == null:
		push_error("Could not load gameplay scene for collision tests.")
		quit(1)
		return
	var game_instance := game_scene.instantiate()
	root.add_child(game_instance)
	await process_frame
	await physics_frame
	await physics_frame
	await physics_frame

	var spawned_items := get_nodes_in_group("world_item")
	if spawned_items.size() != 5:
		push_error("Expected five initial collectible item spawns, got %d." % spawned_items.size())
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for spawned_item in spawned_items:
		if spawned_item is Area3D:
			var item_height := (spawned_item as Area3D).global_position.y
			if item_height < 0.05 or item_height > 1.45:
				push_error("Collectible spawned at an invalid floating height: %.3f" % item_height)
				await _cleanup_collision_test(null, game_instance)
				quit(1)
				return

	var floor_drop: Vector3 = game_instance.call("spawn_dropped_item", "fuse", "Test floor fuse", Vector3(0.0, 1.5, 0.0))
	if floor_drop.y < 0.17 or floor_drop.y > 0.20:
		push_error("Dropped item did not settle on the floor: %.3f" % floor_drop.y)
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var desk_drop: Vector3 = game_instance.call("spawn_dropped_item", "fuse", "Test desk fuse", Vector3(1.0, 1.5, 6.0))
	if desk_drop.y < 1.20 or desk_drop.y > 1.40:
		push_error("Dropped item did not settle on the lobby desk: %.3f" % desk_drop.y)
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	var porch_drop: Vector3 = game_instance.call("spawn_dropped_item", "fuse", "Test porch fuse", Vector3(0.0, 1.5, 21.1))
	if porch_drop.y < 0.29 or porch_drop.y > 0.32:
		push_error("Front porch has no valid walkable floor under the exterior door: %.3f" % porch_drop.y)
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	var main_floor_body := game_instance.get_node_or_null("MainFloor") as StaticBody3D
	var main_floor_mesh: MeshInstance3D
	if main_floor_body != null:
		for child in main_floor_body.get_children():
			if child is MeshInstance3D:
				main_floor_mesh = child as MeshInstance3D
				break
	var floor_box := main_floor_mesh.mesh as BoxMesh if main_floor_mesh != null else null
	if floor_box == null or absf(floor_box.size.z - 21.8) > 0.001:
		push_error("Main floor still overlaps the entrance/study floor edge and may z-fight.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	game_instance.call("spawn_dropped_item", "key", "Physics test key", Vector3(0.0, 0.2, 0.0), Vector3(0.0, 1.4, 0.0))
	var thrown_key_area := get_nodes_in_group("world_item").filter(func(node: Node) -> bool: return node is Area3D and str(node.get("title")) == "Physics test key")
	if thrown_key_area.is_empty() or not (thrown_key_area[0].get_parent() is RigidBody3D):
		push_error("Thrown key did not become a rigid body with a physical collider.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var thrown_key_body := thrown_key_area[0].get_parent() as RigidBody3D
	await create_timer(2.0).timeout
	if thrown_key_body.global_position.y > 0.28 or thrown_key_body.angular_velocity.length() > 0.01 or not thrown_key_body.lock_rotation:
		push_error("Thrown key did not settle naturally on the floor.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	var yard_body := game_instance.get_node_or_null("FrontYardGround") as StaticBody3D
	var yard_shape: CollisionShape3D
	if yard_body != null:
		for child in yard_body.get_children():
			if child is CollisionShape3D:
				yard_shape = child as CollisionShape3D
				break
	var yard_box := yard_shape.shape as BoxShape3D if yard_shape != null else null
	if yard_box == null or yard_body.position.y + yard_box.size.y * 0.5 >= -0.05:
		push_error("Exterior yard ground is coplanar with the walkway and can cause floor z-fighting.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	var entrance_door := _find_door_area("Вестибюль")
	var exterior_door := _find_door_area("Парадный вход")
	if entrance_door == null or exterior_door == null:
		push_error("Entrance hall connection or exterior entrance door is missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	var live_player := game_instance.get("player") as CharacterBody3D
	if live_player == null:
		push_error("Gameplay scene did not create its player before first-person item testing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if live_player.global_position.distance_to(Vector3(0.0, 0.03, 15.8)) > 0.2:
		push_error("Player did not start in the entrance hall.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if game_instance.get_node_or_null("EastWingGroundFloorWest") == null or game_instance.get_node_or_null("UpperFloorSlabWest") == null or game_instance.get_node_or_null("BasementFloor") == null or game_instance.get_node_or_null("AtticFloor") == null:
		push_error("The multi-floor corridor wing is incomplete.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if game_instance.get_node_or_null("StairsToUpper") == null or game_instance.get_node_or_null("StairsToBasement") == null or game_instance.get_node_or_null("AtticStairs") == null:
		push_error("One or more vertical stair connections are missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if not InputMap.has_action("flashlight") or not InputMap.has_action("spectator"):
		push_error("Flashlight or spectator test input action is missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var player_script := load("res://scripts/player_controller.gd") as Script
	if player_script == null:
		push_error("Player controller script failed to load.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var live_stalker := game_instance.get("stalker") as CharacterBody3D
	if live_stalker == null:
		push_error("The Stalker is missing in the expanded house scene.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var dining_door := _find_door_area("Столовая")
	var kitchen_door := _find_door_area("Кухня")
	if dining_door == null or kitchen_door == null or game_instance.get_node_or_null("DiningRoomFloor") == null or game_instance.get_node_or_null("KitchenFloor") == null:
		push_error("The new dining room and kitchen are not fully connected to the house.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var kitchen_nav_cell: Vector2i = live_stalker.call("_world_to_navigation_cell", Vector3(-25.0, 0.0, 15.0))
	if kitchen_nav_cell.x <= 0 or kitchen_nav_cell.x >= 80:
		push_error("Stalker navigation grid does not cover the new kitchen wing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var house_nav_cell: Vector2i = live_stalker.call("_world_to_navigation_cell", Vector3(0.0, 0.0, 19.0))
	if house_nav_cell.y <= 32 or house_nav_cell.y >= 65:
		push_error("Stalker navigation grid does not cover the new entrance hall.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if not bool(live_stalker.get("navigation_ready")):
		push_error("Stalker navigation grid did not initialize.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var kitchen_route_start: Vector2i = live_stalker.call("_world_to_navigation_cell", Vector3(-22.5, 0.0, 15.0))
	var kitchen_route_goal: Vector2i = live_stalker.call("_world_to_navigation_cell", Vector3(-2.0, 0.0, 15.0))
	var kitchen_route: PackedVector2Array = live_stalker.get("navigation_grid").get_point_path(kitchen_route_start, kitchen_route_goal, true)
	if kitchen_route.is_empty():
		push_error("Stalker cannot find a route from the kitchen through the unlocked dining/foyer doors.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_player.add_item("key", "Тестовый ключ")
	var held_visual := live_player.get("held_item_visual") as Node3D
	var held_anchor := live_player.get("held_item_anchor") as Node3D
	if held_visual == null or held_anchor == null or not held_anchor.visible:
		push_error("Live player did not display the picked-up item in first-person view.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_player.consume_item("key")
	await process_frame

	var test_body := CharacterBody3D.new()
	test_body.name = "CollisionRegressionBody"
	test_body.collision_layer = 8
	test_body.collision_mask = 1
	test_body.safe_margin = 0.04
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.85
	var capsule_collision := CollisionShape3D.new()
	capsule_collision.shape = capsule
	capsule_collision.position.y = 0.93
	test_body.add_child(capsule_collision)
	root.add_child(test_body)
	await physics_frame

	var cases: Array[Dictionary] = [
		{"title": "Кладовая", "start": Vector3(-3.65, 0.02, -4.2), "motion": Vector3(1.25, 0.0, 0.0)},
		{"title": "Техническая дверь", "start": Vector3(3.65, 0.02, -6.6), "motion": Vector3(-1.25, 0.0, 0.0)},
		{"title": "Главный выход", "start": Vector3(0.0, 0.02, -10.15), "motion": Vector3(0.0, 0.0, -1.25)},
		{"title": "Архив", "start": Vector3(-2.3, 0.02, 4.8), "motion": Vector3(-1.25, 0.0, 0.0)},
		{"title": "Хранилище архива", "start": Vector3(-6.8, 0.02, 5.65), "motion": Vector3(0.0, 0.0, 1.25)},
		{"title": "Парадный вход", "start": Vector3(0.0, 0.02, 18.35), "motion": Vector3(0.0, 0.0, 1.25)},
		{"title": "Кабинет", "start": Vector3(4.4, 0.02, 15.0), "motion": Vector3(1.25, 0.0, 0.0)}
	]
	for test_case in cases:
		var door_area := _find_door_area(str(test_case["title"]))
		if door_area == null:
			push_error("Missing door interaction area: " + str(test_case["title"]))
			await _cleanup_collision_test(test_body, game_instance)
			quit(1)
			return
		var blocker := door_area.get("blocking_shape") as CollisionShape3D
		if blocker == null or blocker.disabled:
			push_error("Door has no enabled physics blocker: " + str(test_case["title"]))
			await _cleanup_collision_test(test_body, game_instance)
			quit(1)
			return
		test_body.global_position = test_case["start"]
		if not test_body.test_move(test_body.global_transform, test_case["motion"]):
			push_error("Player capsule passed through closed door: " + str(test_case["title"]))
			await _cleanup_collision_test(test_body, game_instance)
			quit(1)
			return

	# Put a temporary obstacle across the foyer route and verify A* goes around it.
	var route_blocker := StaticBody3D.new()
	route_blocker.name = "TemporaryNavigationTestBlocker"
	route_blocker.collision_layer = 1
	route_blocker.collision_mask = 1
	var route_blocker_shape := CollisionShape3D.new()
	var route_blocker_box := BoxShape3D.new()
	route_blocker_box.size = Vector3(1.0, 1.8, 2.2)
	route_blocker_shape.shape = route_blocker_box
	route_blocker_shape.position.y = 0.9
	route_blocker.add_child(route_blocker_shape)
	route_blocker.position = Vector3(0.0, 0.0, 15.0)
	game_instance.add_child(route_blocker)
	await physics_frame
	live_stalker.call("_build_navigation_grid")
	var detour_start: Vector2i = live_stalker.call("_world_to_navigation_cell", Vector3(-3.2, 0.0, 15.0))
	var detour_goal: Vector2i = live_stalker.call("_world_to_navigation_cell", Vector3(3.2, 0.0, 15.0))
	var detour_path: PackedVector2Array = live_stalker.get("navigation_grid").get_point_path(detour_start, detour_goal, true)
	var route_detours := false
	for point in detour_path:
		if absf(point.x) < 0.9 and absf(point.y - 15.0) > 1.25:
			route_detours = true
	if detour_path.is_empty() or not route_detours:
		push_error("Stalker pathfinding did not route around a solid obstacle in the foyer.")
		route_blocker.queue_free()
		await physics_frame
		await _cleanup_collision_test(test_body, game_instance)
		quit(1)
		return
	route_blocker.queue_free()
	await physics_frame
	live_stalker.call("_build_navigation_grid")

	# Verify the Stalker can operate an unlocked door and waits for the swing.
	live_stalker.global_position = Vector3(-14.1, 0.02, 15.0)
	live_stalker.rotation.y = PI * 0.5
	if not bool(live_stalker.call("_try_open_nearby_door")) or not bool(kitchen_door.get("door_open")):
		push_error("Stalker did not open the unlocked kitchen door when reaching it.")
		await _cleanup_collision_test(test_body, game_instance)
		quit(1)
		return
	if float(live_stalker.get("door_pause_timer")) < 0.8:
		push_error("Stalker did not pause while the door was opening.")
		await _cleanup_collision_test(test_body, game_instance)
		quit(1)
		return
	await create_timer(0.95).timeout
	if bool(kitchen_door.get("door_animating")):
		push_error("Stalker door did not finish its opening animation.")
		await _cleanup_collision_test(test_body, game_instance)
		quit(1)
		return

	# A clear line from the kitchen threshold into the room must not be blocked
	# by the moved sideboard or central island.
	test_body.global_position = Vector3(-16.35, 0.02, 15.0)
	if test_body.test_move(test_body.global_transform, Vector3(-2.2, 0.0, 0.0)):
		push_error("Kitchen entrance route is still blocked by furniture.")
		await _cleanup_collision_test(test_body, game_instance)
		quit(1)
		return

	# Check solid wall surfaces as well as the leaves themselves.
	var wall_cases: Array[Dictionary] = [
		{"start": Vector3(-9.9, 0.02, 1.0), "motion": Vector3(-0.9, 0.0, 0.0), "name": "west exterior wall"},
		{"start": Vector3(-2.3, 0.02, 2.0), "motion": Vector3(-1.25, 0.0, 0.0), "name": "corridor west wall"}
	]
	for wall_case in wall_cases:
		test_body.global_position = wall_case["start"]
		if not test_body.test_move(test_body.global_transform, wall_case["motion"]):
			push_error("Player capsule clipped through " + str(wall_case["name"]))
			await _cleanup_collision_test(test_body, game_instance)
			quit(1)
			return

	# Open the hinge without disabling its collider: the doorway must clear,
	# while the rotated physical leaf must still stop the player capsule.
	var storage_door := _find_door_area("Кладовая")
	var storage_blocker := storage_door.get("blocking_shape") as CollisionShape3D
	var storage_hinge := storage_door.get("door_visual") as Node3D
	storage_blocker.set_deferred("disabled", false)
	storage_hinge.rotation.y = deg_to_rad(float(storage_door.get("door_open_angle")))
	await physics_frame
	await physics_frame
	await physics_frame
	if storage_blocker.disabled:
		push_error("Opening the storage door disabled its physical leaf collider.")
		await _cleanup_collision_test(test_body, game_instance)
		quit(1)
		return

	test_body.global_position = Vector3(-3.65, 0.02, -4.2)
	if test_body.test_move(test_body.global_transform, Vector3(1.25, 0.0, 0.0)):
		push_error("Open storage door did not swing clear of its doorway.")
		await _cleanup_collision_test(test_body, game_instance)
		quit(1)
		return

	test_body.global_position = Vector3(-2.15, 0.02, -4.0)
	if not test_body.test_move(test_body.global_transform, Vector3(0.0, 0.0, -1.25)):
		push_error("Opened door leaf has no collision at its rotated position.")
		await _cleanup_collision_test(test_body, game_instance)
		quit(1)
		return

	storage_hinge = null
	storage_blocker = null
	storage_door = null
	await _cleanup_collision_test(test_body, game_instance)
	print("Runtime collision tests passed: all seven closed doors block the player; the opened door clears the doorway but its rotated leaf remains solid.")
	quit(0)

func _find_door_area(door_title: String) -> Area3D:
	for node in get_nodes_in_group("interactable_door"):
		if node is Area3D and str(node.get_meta("door_title", "")) == door_title:
			return node as Area3D
	return null

func _test_imported_models() -> bool:
	var asset_paths: Array[String] = [
		"res://assets/models/blind_stalker.glb",
		"res://assets/models/furniture_desk.glb",
		"res://assets/models/furniture_bookcase.glb",
		"res://assets/models/furniture_chair.glb",
		"res://assets/models/furniture_box.glb",
		"res://assets/models/furniture_radio.glb",
		"res://assets/models/furniture_wall_lamp.glb",
		"res://assets/models/furniture_books.glb",
		"res://assets/models/archive_keycard.glb"
	]
	for asset_path in asset_paths:
		var packed_scene := load(asset_path) as PackedScene
		if packed_scene == null:
			push_error("Imported GLB could not be loaded: " + asset_path)
			return false

	var stalker_scene := load("res://assets/models/blind_stalker.glb") as PackedScene
	var stalker_model := stalker_scene.instantiate() as Node3D
	var animation_nodes: Array[Node] = stalker_model.find_children("*", "AnimationPlayer", true, false)
	if animation_nodes.is_empty():
		push_error("Blind Stalker model has no imported AnimationPlayer.")
		stalker_model.free()
		return false
	var animation_player := animation_nodes[0] as AnimationPlayer
	var imported_animations: Array[String] = []
	for animation_name in animation_player.get_animation_list():
		imported_animations.append(str(animation_name).to_lower())
	for animation_name in ["idle", "walk", "run", "attack", "roar", "die"]:
		if not imported_animations.has(animation_name):
			push_error("Blind Stalker model is missing the %s animation." % animation_name)
			stalker_model.free()
			return false
	stalker_model.free()
	return true

func _test_interaction_prompts() -> bool:
	var interactable_script: Script = load("res://scripts/interactable.gd")
	var game_state_node: Node = root.get_node_or_null("GameState")
	if game_state_node == null:
		var game_state_script: Script = load("res://scripts/game_state.gd")
		game_state_node = game_state_script.new()
		game_state_node.name = "GameState"
		root.add_child(game_state_node)

	var test_player := PromptTestPlayer.new()

	var item: Node = interactable_script.new()
	item.set("kind", "item")
	item.set("title", "Старый ключ")
	if str(item.call("get_prompt", test_player)) != "E — взять: Старый ключ":
		push_error("Item interaction prompt test failed.")
		return false

	var door: Node = interactable_script.new()
	door.set("kind", "door")
	door.set("title", "Кладовая")
	door.set("required_item", "key")
	if str(door.call("get_prompt", test_player)) != "E — открыть: Кладовая (нужен ключ)":
		push_error("Locked door prompt test failed.")
		return false
	if bool(door.call("can_stalker_open")):
		push_error("Stalker must not open a door that still requires a key.")
		return false
	test_player.items["key"] = true
	door.set("already_used", true)
	if not bool(door.call("can_stalker_open")):
		push_error("Stalker should be able to open a door after its key lock has been used.")
		return false
	if str(door.call("get_prompt", test_player)) != "E — открыть: Кладовая":
		push_error("Unlocked door prompt test failed.")
		return false
	door.set("door_open", true)
	if str(door.call("get_prompt", test_player)) != "E — закрыть: Кладовая":
		push_error("Open door prompt test failed.")
		return false

	var fusebox: Node = interactable_script.new()
	fusebox.set("kind", "fusebox")
	if str(fusebox.call("get_prompt", test_player)) != "Нужен предохранитель — щиток":
		push_error("Fuse box without fuse prompt test failed.")
		return false
	test_player.items["fuse"] = true
	if str(fusebox.call("get_prompt", test_player)) != "E — установить предохранитель":
		push_error("Fuse box with fuse prompt test failed.")
		return false
	fusebox.set("already_used", true)
	if str(fusebox.call("get_prompt", test_player)) != "Питание восстановлено":
		push_error("Used fuse box prompt test failed.")
		return false

	var hiding_spot: Node = interactable_script.new()
	hiding_spot.set("kind", "hide")
	hiding_spot.set("title", "Шкаф")
	var modifiers: Dictionary = game_state_node.get("modifiers")
	modifiers["locked_hiding"] = false
	if str(hiding_spot.call("get_prompt", test_player)) != "E — спрятаться: Шкаф":
		push_error("Hiding spot prompt test failed.")
		return false
	modifiers["locked_hiding"] = true
	if str(hiding_spot.call("get_prompt", test_player)) != "Укрытие недоступно":
		push_error("Locked hiding prompt test failed.")
		return false
	modifiers["locked_hiding"] = false

	var exit_area: Node = interactable_script.new()
	exit_area.set("kind", "exit")
	var test_manager := PromptTestGameManager.new()
	exit_area.set("game_manager", test_manager)
	if str(exit_area.call("get_prompt", test_player)) != "Выход обесточен":
		push_error("Unpowered exit prompt test failed.")
		return false
	test_manager.exit_powered = true
	if str(exit_area.call("get_prompt", test_player)) != "E — покинуть комплекс":
		push_error("Powered exit prompt test failed.")
		return false

	# These standalone Area3D test doubles are outside the tree; free them explicitly.
	item.free()
	door.free()
	fusebox.free()
	hiding_spot.free()
	exit_area.free()
	return true

func _test_item_layouts() -> bool:
	var layouts: Array[Dictionary] = ITEM_LAYOUTS_SCRIPT.get_layouts()
	if layouts.size() != 81:
		push_error("Expected nine curated item layouts (3 key spots x 3 fuse spots).")
		return false

	var layout_ids: Dictionary = {}
	var key_spawn_ids: Dictionary = {}
	var fuse_spawn_ids: Dictionary = {}
	var pass_spawn_ids: Dictionary = {}
	var archive_fuse_spawn_ids: Dictionary = {}
	for layout in layouts:
		var layout_id := str(layout.get("id", ""))
		if layout_id.is_empty() or layout_ids.has(layout_id):
			push_error("Item layout ID is empty or duplicated: " + layout_id)
			return false
		layout_ids[layout_id] = true
		if not ITEM_LAYOUTS_SCRIPT.is_solvable(layout):
			push_error("Item layout failed dependency/zone validation: " + layout_id)
			return false
		key_spawn_ids[str(layout.get("key_spawn_id", ""))] = true
		fuse_spawn_ids[str(layout.get("fuse_spawn_id", ""))] = true
		pass_spawn_ids[str(layout.get("pass_spawn_id", ""))] = true
		archive_fuse_spawn_ids[str(layout.get("archive_fuse_spawn_id", ""))] = true

	if key_spawn_ids.size() != 3 or fuse_spawn_ids.size() != 3 or pass_spawn_ids.size() != 3 or archive_fuse_spawn_ids.size() != 3:
		push_error("Item layout catalogue does not expose three distinct locations for all four collectibles.")
		return false

	for attempt in range(40):
		var selected: Dictionary = ITEM_LAYOUTS_SCRIPT.choose_random_layout()
		var selected_id := str(selected.get("id", ""))
		if selected.is_empty() or not layout_ids.has(selected_id) or not ITEM_LAYOUTS_SCRIPT.is_solvable(selected):
			push_error("Random item layout selection returned an invalid layout.")
			return false

	return true

func _test_held_item_handling() -> bool:
	var game_state_node: Node = root.get_node_or_null("GameState")
	if game_state_node == null:
		var game_state_script: Script = load("res://scripts/game_state.gd")
		game_state_node = game_state_script.new()
		game_state_node.name = "GameState"
		root.add_child(game_state_node)
	if game_state_node.has_method("_ensure_input_actions"):
		game_state_node.call("_ensure_input_actions")

	if not InputMap.has_action("drop_item"):
		push_error("Drop item input action is missing.")
		return false
	var q_is_bound := false
	for input_event in InputMap.action_get_events("drop_item"):
		if input_event is InputEventKey and input_event.physical_keycode == KEY_Q:
			q_is_bound = true
	if not q_is_bound:
		push_error("Drop item action is not bound to Q.")
		return false

	var player_script: Script = load("res://scripts/player_controller.gd")
	var test_player: CharacterBody3D = player_script.new()
	var test_manager := PromptTestGameManager.new()
	root.add_child(test_player)
	test_player.set("game_manager", test_manager)
	var noises: Array[Dictionary] = []
	test_player.noise_emitted.connect(func(noise_position: Vector3, hearing_radius: float) -> void:
		noises.append({"position": noise_position, "radius": hearing_radius})
	)

	test_player.add_item("key", "Старый ключ")
	if not test_player.has_item("key"):
		push_error("First picked-up item was not stored.")
		test_player.free()
		return false

	test_player.add_item("fuse", "Предохранитель")
	if test_player.has_item("key") or not test_player.has_item("fuse") or test_player.inventory.size() != 1:
		push_error("Picking up a second item did not replace the first hand slot.")
		test_player.free()
		return false
	if test_manager.dropped_items.size() != 1 or str(test_manager.dropped_items[0].get("id", "")) != "key":
		push_error("Previous held item was not spawned back into the world.")
		test_player.free()
		return false
	var launch_position: Vector3 = test_manager.dropped_items[0].get("throw_origin", Vector3.ZERO)
	if launch_position.y < 1.0:
		push_error("Replaced held item did not receive a hand-height throw origin.")
		test_player.free()
		return false
	if noises.size() != 1 or float(noises[0].get("radius", 0.0)) < 7.5:
		push_error("Replacing the held item did not emit a detectable drop noise.")
		test_player.free()
		return false

	if not bool(test_player.call("_drop_held_item")):
		push_error("Q drop handler did not drop the held item.")
		test_player.free()
		return false
	if not test_player.inventory.is_empty() or test_player.held_item_id != "":
		push_error("Q drop did not clear the held item slot.")
	if test_manager.dropped_items.size() != 2 or str(test_manager.dropped_items[1].get("id", "")) != "fuse":
		push_error("Q drop did not return the held item to the world.")
		test_player.free()
		return false
	if noises.size() != 2:
		push_error("Q drop did not emit an item-drop sound.")
		test_player.free()
		return false

	test_player.free()
	return true

func _test_stalker_hearing() -> bool:
	var stalker_script: Script = load("res://scripts/stalker.gd")
	var test_target := Node3D.new()
	var test_stalker: Node = stalker_script.new()
	test_stalker.set("base_speed", 3.0)
	root.add_child(test_stalker)
	root.add_child(test_target)
	test_stalker.set("target", test_target)
	test_stalker.call("hear_noise", Vector3(3.0, 0.0, 4.0), 8.0)
	var passed := str(test_stalker.get("state")) == "search"
	passed = passed and test_stalker.get("last_known_position") == Vector3(3.0, 0.0, 4.0)
	if not passed:
		push_error("Stalker did not store and investigate the heard noise position.")
	# Free immediately before the deferred navigation callback can run.
	test_stalker.free()
	test_target.free()
	return passed
