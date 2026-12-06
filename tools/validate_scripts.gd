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
		push_error("Could not load gameplay scene.")
		quit(1)
		return
	var game_instance := game_scene.instantiate()
	root.add_child(game_instance)
	await process_frame
	await physics_frame
	await physics_frame
	await physics_frame

	# The old one-way greybox and attached expansion must not be instantiated.
	for legacy_node in ["MainFloor", "EntranceHallFloor", "StudyFloor", "DiningRoomFloor", "KitchenFloor", "IsolationBlockFloor", "EastWingGroundFloorWest"]:
		if game_instance.get_node_or_null(legacy_node) != null:
			push_error("Legacy map geometry is still present: " + legacy_node)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	# Full replacement map: four corridor-facing wings on each of three levels,
	# plus the attic and three stair connections.
	var required_nodes := [
		"GroundFloorWest", "GroundFloorEast", "MainHallWestNorth", "CrossHallNorthWest",
		"UpperFloorWest", "UpperFloorCenterCore", "BasementFloorSlab", "AtticFloorSlab",
		"StairsToUpper_00", "StairsToBasement_00", "StairsToAttic_00"
	]
	for required_node in required_nodes:
		if game_instance.get_node_or_null(required_node) == null:
			push_error("New corridor-based map is missing: " + required_node)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	var texture_paths := [
		"res://assets/textures/plaster_color.jpg",
		"res://assets/textures/wood_floor_color.jpg",
		"res://assets/textures/concrete_color.jpg",
		"res://assets/textures/carpet_color.jpg"
	]
	for texture_path in texture_paths:
		if not ResourceLoader.exists(texture_path):
			push_error("Required CC0 surface texture is missing: " + texture_path)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	var spawned_items := get_nodes_in_group("world_item")
	if spawned_items.size() != 5:
		push_error("Expected five randomized puzzle collectibles, got %d." % spawned_items.size())
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var live_player := game_instance.get("player") as CharacterBody3D
	var live_stalker := game_instance.get("stalker") as CharacterBody3D
	if live_player == null or live_stalker == null:
		push_error("Player or Stalker did not spawn in the new map.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if live_player.global_position.distance_to(Vector3(0.0, 0.03, 18.5)) > 0.2:
		push_error("Player did not spawn in the new southern entrance hall.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if not bool(live_stalker.get("navigation_ready")):
		push_error("Stalker navigation grid did not initialize.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if not InputMap.has_action("flashlight") or not InputMap.has_action("spectator"):
		push_error("X flashlight or F spectator action is missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	var required_doors := ["Кладовая", "Архив", "Хранилище архива", "Столовая", "Гостиная", "Главный выход", "Парадный вход"]
	for door_title in required_doors:
		var door_area := _find_door_area(door_title)
		if door_area == null:
			push_error("New map is missing a required corridor door: " + door_title)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
		var blocker := door_area.get("blocking_shape") as CollisionShape3D
		if blocker == null or blocker.disabled:
			push_error("Door has no enabled physical leaf: " + door_title)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	# Check that the Stalker can route along the cross-corridor and detour around
	# an obstacle without using the removed side-wing coordinates.
	var route_blocker := StaticBody3D.new()
	route_blocker.name = "TemporaryNavigationTestBlocker"
	route_blocker.collision_layer = 1
	route_blocker.collision_mask = 1
	var route_shape := CollisionShape3D.new()
	var route_box := BoxShape3D.new()
	route_box.size = Vector3(1.0, 1.8, 1.25)
	route_shape.shape = route_box
	route_shape.position.y = 0.9
	route_blocker.add_child(route_shape)
	route_blocker.position = Vector3(0.0, 0.0, 0.0)
	game_instance.add_child(route_blocker)
	await physics_frame
	live_stalker.call("_build_navigation_grid")
	var start_cell: Vector2i = live_stalker.call("_world_to_navigation_cell", Vector3(-15.0, 0.0, 0.0))
	var goal_cell: Vector2i = live_stalker.call("_world_to_navigation_cell", Vector3(15.0, 0.0, 0.0))
	var route: PackedVector2Array = live_stalker.get("navigation_grid").get_point_path(start_cell, goal_cell, true)
	var detoured := false
	for point in route:
		if absf(point.x) < 0.9 and absf(point.y) > 0.9:
			detoured = true
	if route.is_empty() or not detoured:
		push_error("Stalker cannot detour around an obstacle in the new cross-corridor.")
		route_blocker.queue_free()
		await physics_frame
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	route_blocker.queue_free()
	await physics_frame

	# Physical throw regression: a key must settle on the new corridor floor
	# without accumulating angular jitter.
	game_instance.call("spawn_dropped_item", "key", "Physics test key", Vector3(0.0, 0.2, 15.0), Vector3(0.0, 1.4, 15.0))
	var thrown := get_nodes_in_group("world_item").filter(func(node: Node) -> bool: return node is Area3D and str(node.get("title")) == "Physics test key")
	if thrown.is_empty() or not (thrown[0].get_parent() is RigidBody3D):
		push_error("Thrown key did not create a physical rigid body.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var thrown_body := thrown[0].get_parent() as RigidBody3D
	await create_timer(1.8).timeout
	if thrown_body.global_position.y > 0.3 or thrown_body.angular_velocity.length() > 0.01 or not thrown_body.lock_rotation:
		push_error("Dropped key is still jittering or rotating after landing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	await _cleanup_collision_test(null, game_instance)
	print("New map validation passed: old greybox removed, all floors/stairs/textures/doors present, Stalker detour and stable item drop passed.")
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
