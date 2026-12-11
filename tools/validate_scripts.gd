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

func _inspect_imported_model(path: String) -> void:
	print("GLB_INSPECT_BEGIN ", path)
	var packed := load(path) as PackedScene
	if packed == null:
		print("GLB_INSPECT_LOAD_FAILED ", path)
		return
	var root_node := packed.instantiate() as Node3D
	if root_node == null:
		print("GLB_INSPECT_ROOT_NOT_NODE3D ", path)
		return
	print("GLB_ROOT ", root_node.name, " ", root_node.get_class(), " pos=", root_node.position, " scale=", root_node.scale, " rotation=", root_node.rotation)
	var queue: Array[Node] = [root_node]
	var count := 0
	while not queue.is_empty() and count < 160:
		var node: Node = queue.pop_front()
		count += 1
		if node is MeshInstance3D:
			var mesh_node := node as MeshInstance3D
			var bounds := mesh_node.get_aabb() if mesh_node.mesh != null else AABB()
			print("GLB_NODE mesh ", str(node.name), " pos=", mesh_node.position, " rot=", mesh_node.rotation, " scale=", mesh_node.scale, " aabb=", bounds, " surfaces=", mesh_node.mesh.get_surface_count() if mesh_node.mesh != null else -1)
		else:
			print("GLB_NODE ", str(node.name), " ", node.get_class(), " pos=", node.position if node is Node3D else Vector3.ZERO, " scale=", node.scale if node is Node3D else Vector3.ONE)
		for child in node.get_children():
			queue.append(child)
	print("GLB_INSPECT_END ", path, " nodes=", count)
	root_node.free()

func _inspect_new_imported_models() -> void:
	for path in [
		"res://assets/imported_models/starter_room_walls/starter_room_walls.glb",
		"res://assets/imported_models/player_prison_door_v3/player_prison_door_v3.glb",
		"res://assets/imported_models/new_flashlight/new_flashlight.glb"
	]:
		_inspect_imported_model(path)

func _initialize() -> void:
	for script_path in SCRIPT_PATHS:
		var script_resource: Resource = load(script_path)
		if script_resource == null:
			push_error("GDScript parse/load failed: " + script_path)
			quit(1)
			return

	_inspect_new_imported_models()
	if not ResourceLoader.exists("res://assets/sounds/dirty_water_flow.wav") or not ResourceLoader.exists("res://assets/sounds/toilet_flush.wav"):
		push_error("Dirty-water sink/flush sound assets are missing.")
		quit(1)
		return
	if not _test_imported_models():
		quit(1)
		return
	if not _test_interaction_prompts():
		quit(1)
		return
	if not _test_held_item_handling():
		quit(1)
		return
	print("All GDScript files loaded; supplied GLBs, four drawers, player controls, full-size props and animations passed.")
	call_deferred("_run_scene_collision_tests")

func _test_settings_page_layout() -> bool:
	var menu_scene := load("res://scenes/main_menu.tscn") as PackedScene
	if menu_scene == null:
		push_error("Main menu scene could not be loaded for settings validation.")
		return false
	var menu := menu_scene.instantiate() as Control
	root.add_child(menu)
	await process_frame
	var settings_page := menu.get("_settings_page") as Control
	var difficulty := menu.get("difficulty_option") as OptionButton
	var panels := settings_page.find_children("*", "PanelContainer", true, false) if settings_page != null else []
	var scrolls := settings_page.find_children("*", "ScrollContainer", true, false) if settings_page != null else []
	if settings_page == null or difficulty == null or difficulty.get_item_count() < 5 or panels.is_empty() or scrolls.is_empty():
		push_error("Settings page must expose the five difficulty choices inside a scrollable panel.")
		menu.queue_free()
		await process_frame
		return false
	menu.call("_show_page", settings_page, false)
	await process_frame
	var settings_panel := panels[0] as PanelContainer
	var settings_scroll := scrolls[0] as ScrollContainer
	var atmosphere_viewport := menu.find_child("CellAtmosphereViewport", true, false) as SubViewport
	var post_process := menu.find_child("FilmPostProcess", true, false) as ColorRect
	var ambience := menu.find_child("ProceduralCellAmbience", true, false) as AudioStreamPlayer
	var display_title := menu.get("_title_label") as Label
	var title_font_ready := display_title != null and display_title.has_theme_font_override("font")
	var font_license_ready := FileAccess.file_exists("res://assets/fonts/SpecialElite-LICENSE.txt")
	var passed := settings_panel.custom_minimum_size.y >= 560.0 and settings_scroll.size.y >= 160.0 and atmosphere_viewport != null and post_process != null and ambience != null and ambience.stream is AudioStreamGenerator and title_font_ready and font_license_ready
	print("MENU_ATMOSPHERE_CHECK settings=", settings_panel.custom_minimum_size.y >= 560.0 and settings_scroll.size.y >= 160.0, " viewport=", atmosphere_viewport != null, " post=", post_process != null, " audio=", ambience != null and ambience.stream is AudioStreamGenerator, " font=", title_font_ready, " license=", font_license_ready)
	if not passed:
		push_error("Menu must retain usable settings and build its 3D cell, post-process and procedural ambience.")
	menu.queue_free()
	await process_frame
	return passed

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
	if not await _test_settings_page_layout():
		quit(1)
		return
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
	var load_wait_frames := 0
	while not bool(game_instance.get("loading_finished")) and load_wait_frames < 3600:
		await process_frame
		load_wait_frames += 1
	if not bool(game_instance.get("loading_finished")):
		push_error("Gameplay loading did not finish within 3600 rendered frames.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await physics_frame
	await physics_frame
	await physics_frame

	# Only the prison cell is allowed in this phase.
	var required_nodes := ["CellFloor", "CellCeiling", "StarterRoomWallsVisual", "PrisonCellDoor", "PrisonWardrobe", "FourRandomizedDrawers", "BedCollision", "ToiletCollisionBody", "SinkCollisionBody", "PrisonWardrobe/WardrobeShellCollision", "PrisonWardrobe/WardrobeSingleDoorPhysics/WardrobeDoorInteraction", "PrisonCellDoor/PrisonDoorInteraction", "SinkInteraction", "ToiletInteraction", "CellNorthWallLeftCollision", "CellNorthWallRightCollision", "CellNorthDoorLintelCollision", "CellSouthWallCollision", "CellWestWallCollision", "CellEastWallCollision"]
	for required_node in required_nodes:
		if game_instance.get_node_or_null(required_node) == null:
			push_error("Prison room is missing required object: " + required_node)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	for forbidden_node in ["GroundFloorWest", "UpperFloorWest", "BasementFloorSlab", "AtticFloorSlab", "MainFloor", "EntranceHallFloor", "StudyFloor", "KitchenFloor", "IsolationBlockFloor", "EastWingGroundFloorWest"]:
		if game_instance.get_node_or_null(forbidden_node) != null:
			push_error("Old map section is still present: " + forbidden_node)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	for texture_path in ["res://assets/textures/plaster_color.jpg", "res://assets/textures/cell_floor_color.jpg", "res://assets/textures/wood_floor_color.jpg", "res://assets/textures/concrete_color.jpg", "res://assets/textures/blood_pool_decal.png"]:
		if not ResourceLoader.exists(texture_path):
			push_error("Prison room texture is missing: " + texture_path)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	for model_path in ["res://assets/models/user_antagonist.glb",
		"res://assets/models/antagonist_machete.glb",
		"res://assets/models/user_prison_door.glb",
		"res://assets/imported_models/starter_room_walls/starter_room_walls.glb",
		"res://assets/imported_models/player_prison_door_v3/player_prison_door_v3.glb",
		"res://assets/imported_models/new_flashlight/new_flashlight.glb", "res://assets/models/user_prison_bed.glb", "res://assets/models/user_toilet.glb", "res://assets/models/user_sink.glb", "res://assets/models/user_wardrobe_body.glb", "res://assets/models/user_wardrobe_door.glb", "res://assets/models/user_drawer_cabinet_body.glb", "res://assets/models/user_drawer.glb", "res://assets/models/user_lockpick.glb", "res://assets/models/prison_cell_wall.glb", "res://assets/models/prison_cell_door.glb", "res://assets/models/haunted_portrait.glb"]:
		if not ResourceLoader.exists(model_path) or load(model_path) == null:
			push_error("Imported prison prop is missing or invalid: " + model_path)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	var drawers := get_nodes_in_group("prison_drawer")
	if drawers.size() != 4:
		push_error("Prison room must contain exactly four searchable drawers.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var lockpick_drawers := 0
	for drawer in drawers:
		if bool(drawer.get("drawer_contains_lockpick")):
			lockpick_drawers += 1
	if lockpick_drawers != 1:
		push_error("Exactly one of the four drawers must contain the lockpick.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for drawer in drawers:
		var drawer_body := drawer.get("drawer_visual") as Node3D
		var drawer_collision_parts := drawer_body.find_children("*", "CollisionShape3D", true, false)
		var storage_areas := drawer_body.find_children("*", "Area3D", true, false)
		var has_storage_zone := false
		for storage_area in storage_areas:
			if str(storage_area.name).begins_with("DrawerStorageZone"):
				has_storage_zone = true
		if not (drawer_body is AnimatableBody3D) or drawer_collision_parts.size() < 5 or not has_storage_zone:
			push_error("Every moving drawer must have a hollow tray and a dropped-item storage sensor.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	# A point in each drawer's target volume must hit only that drawer, never its neighbour.
	var drawer_space: PhysicsDirectSpaceState3D = game_instance.get_world_3d().direct_space_state
	for drawer_area in drawers:
		var drawer_point := PhysicsPointQueryParameters3D.new()
		drawer_point.position = drawer_area.global_position
		drawer_point.collision_mask = 2
		drawer_point.collide_with_areas = true
		drawer_point.collide_with_bodies = false
		var point_hits: Array[Dictionary] = drawer_space.intersect_point(drawer_point, 16)
		var matching_drawer_hits := 0
		for point_hit in point_hits:
			if point_hit.get("collider") in drawers:
				matching_drawer_hits += 1
				if point_hit.get("collider") != drawer_area:
					push_error("One drawer interaction point overlaps a neighbouring drawer target.")
					await _cleanup_collision_test(null, game_instance)
					quit(1)
					return
		if matching_drawer_hits != 1:
			push_error("Aiming at a single drawer target does not resolve to exactly one drawer.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	var keyhole := game_instance.get_meta("cell_door_area", null) as Area3D
	var prison_door_body := game_instance.get_node("PrisonCellDoor") as AnimatableBody3D
	var leaf_width := float(game_instance.get_meta("cell_door_leaf_width", 0.0))
	var requested_aperture_width := float(game_instance.get_meta("cell_door_aperture_width", 0.0))
	var leaf_height := float(game_instance.get_meta("cell_door_height", 0.0))
	var expected_door_pivot_x := float(game_instance.get_meta("cell_door_center_x", 0.0)) - leaf_width * 0.5
	if absf(leaf_width - requested_aperture_width) > 0.01 or absf(leaf_height - 2.598) > 0.001 or absf(prison_door_body.position.x - expected_door_pivot_x) > 0.005 or absf(prison_door_body.position.z - float(game_instance.get_meta("cell_door_position_z", -4.485))) > 0.001 or keyhole == null or keyhole.position.x < leaf_width * 0.60:
		push_error("Prison door must pivot at its visible left hinges and keep the keyhole on the opposite handle side.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if keyhole == null or str(keyhole.get("kind")) != "lockpick":
		push_error("The door does not expose a dedicated keyhole interaction target.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return


	var door_interaction := game_instance.get_meta("cell_door_interaction", null) as Area3D
	if door_interaction == null or str(door_interaction.get("kind")) != "door":
		push_error("The door panel does not expose a normal E interaction target.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var door_shape := door_interaction.get("blocking_shape") as CollisionShape3D
	if absf(float(door_interaction.get("door_open_angle")) - 92.0) > 0.1:
		push_error("The opposite-side door hinge must swing in the mirrored direction.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if door_shape == null or door_shape.disabled:
		push_error("The locked door must keep its physical collision enabled.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var door_aim_shapes := door_interaction.find_children("*", "CollisionShape3D", true, false)
	var door_aim_shape := door_aim_shapes[0] as CollisionShape3D if not door_aim_shapes.is_empty() else null
	if door_aim_shape == null or not (door_aim_shape.shape is CylinderShape3D):
		push_error("Door aim volume must be yaw-independent so the door remains selectable at every opening angle.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var door_target_cylinder := door_aim_shape.shape as CylinderShape3D
	if door_target_cylinder.radius < 0.75 or door_target_cylinder.height < 2.30:
		push_error("Door aim volume is too small to select the opened leaf from oblique angles.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var keyhole_shapes := keyhole.find_children("*", "CollisionShape3D", true, false)
	var keyhole_collision := keyhole_shapes[0] as CollisionShape3D if not keyhole_shapes.is_empty() else null
	var keyhole_sphere := keyhole_collision.shape as SphereShape3D if keyhole_collision != null else null
	var expected_keyhole_z := float(game_instance.get_meta("cell_door_position_z", -4.485)) + float(game_instance.get_meta("cell_door_thickness", 0.22)) * 0.5 + 0.01
	var expected_keyhole_x := float(game_instance.get_meta("cell_door_visual_width", 1.752)) * 0.90
	if keyhole_sphere == null or keyhole_sphere.radius < 0.065 or keyhole_sphere.radius > 0.075 or keyhole.collision_layer != 4 or absf(keyhole.global_position.z - expected_keyhole_z) > 0.005 or absf(keyhole.position.x - expected_keyhole_x) > 0.005 or absf(keyhole.position.y - 1.20) > 0.005:
		push_error("The keyhole target must be a small sphere on the room-facing surface, aligned to the real lock position.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var keyhole_test_directions: Array[Vector3] = [
		Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK,
		Vector3(1.0, 0.4, 1.0).normalized(), Vector3(-1.0, -0.4, 1.0).normalized(),
		Vector3(1.0, 0.4, -1.0).normalized(), Vector3(-1.0, -0.4, -1.0).normalized()
	]
	for keyhole_direction in keyhole_test_directions:
		var keyhole_ray := PhysicsRayQueryParameters3D.create(
			keyhole.global_position + keyhole_direction * 0.65,
			keyhole.global_position - keyhole_direction * 0.65,
			4
		)
		keyhole_ray.collide_with_areas = true
		keyhole_ray.collide_with_bodies = false
		var keyhole_hit: Dictionary = game_instance.get_world_3d().direct_space_state.intersect_ray(keyhole_ray)
		if keyhole_hit.is_empty() or keyhole_hit.get("collider") != keyhole:
			push_error("Lockpick target cannot be reached from one of the ten front/back/side/diagonal approaches.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	# The left wall ends at the physical jamb. The physical door collider keeps 1 mm
	# side clearance; the visible leaf overlaps the opening slightly to hide gaps.
	var door_leaf := game_instance.get_node("PrisonCellDoor/UserPrisonDoorLeaf") as Node3D
	if door_leaf == null or door_leaf.scale.x <= 0.0 or absf(door_leaf.rotation.y) > 0.005 or game_instance.get_node_or_null("PrisonCellDoor/PrisonDoorVisibleBacking") != null:
		push_error("The original imported prison-door orientation/materials were not restored.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var world_environment := game_instance.get_node("PrisonWorldEnvironment") as WorldEnvironment
	if world_environment == null or world_environment.environment == null or absf(world_environment.environment.ambient_light_energy - 0.12) > 0.005:
		push_error("The prison room ambient balance has drifted from the approved dim setting.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var door_meshes: Array[Node] = door_leaf.find_children("*", "MeshInstance3D", true, false) if door_leaf != null else []
	if door_leaf is MeshInstance3D:
		door_meshes.append(door_leaf)
	var door_mesh := door_meshes[0] as MeshInstance3D if not door_meshes.is_empty() else null
	var walls_visual := game_instance.get_node("StarterRoomWallsVisual") as Node3D
	if door_mesh == null or walls_visual == null:
		push_error("The steel door or supplied starter-room wall model is missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var door_material := door_mesh.get_active_material(0) as StandardMaterial3D
	if door_material == null or door_material.albedo_texture == null or door_material.albedo_color.r < 0.95 or not door_material.emission_enabled or door_material.metallic > 0.01 or door_material.roughness < 0.90 or door_material.cull_mode != BaseMaterial3D.CULL_DISABLED or not door_material.normal_enabled or door_material.normal_texture == null:
		push_error("The first-room door must retain its embedded rust albedo and normal detail with readable matte double-sided shading.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var door_bounds: AABB = game_instance.call("_combined_mesh_bounds", door_leaf, game_instance)
	var door_height := float(game_instance.get_meta("cell_door_height", 0.0))
	var visual_door_height := float(game_instance.get_meta("cell_door_visual_height", 2.608))
	if door_height < 2.50 or absf(door_bounds.position.y) > 0.015 or absf(door_bounds.size.y - visual_door_height) > 0.015 or door_bounds.end.y > visual_door_height + 0.005:
		push_error("The complete imported steel door must fit the measured doorway height with a tight top clearance.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var aperture_center_x := float(walls_visual.get_meta("door_aperture_center_x", 999.0))
	var aperture_width := float(walls_visual.get_meta("door_aperture_width", 0.0))
	var aperture_left := aperture_center_x - aperture_width * 0.5
	var aperture_right := aperture_center_x + aperture_width * 0.5
	var door_center_x := (door_bounds.position.x + door_bounds.end.x) * 0.5
	var left_clearance := door_bounds.position.x - aperture_left
	var right_clearance := aperture_right - door_bounds.end.x
	var wall_meshes: Array[Node] = walls_visual.find_children("*", "MeshInstance3D", true, false)
	if walls_visual is MeshInstance3D:
		wall_meshes.append(walls_visual)
	var expected_side_clearance := (aperture_width - leaf_width) * 0.5
	var visual_door_width := float(game_instance.get_meta("cell_door_visual_width", 1.752))
	var expected_visual_overlap := (visual_door_width - aperture_width) * 0.5
	var actual_panel_left := prison_door_body.position.x
	var actual_panel_right := actual_panel_left + leaf_width
	var actual_left_clearance := actual_panel_left - aperture_left
	var actual_right_clearance := aperture_right - actual_panel_right
	var actual_visual_left_overlap := aperture_left - door_bounds.position.x
	var actual_visual_right_overlap := door_bounds.end.x - aperture_right
	if aperture_width < 1.73 or absf(door_center_x - aperture_center_x) > 0.01 or absf(door_bounds.size.x - visual_door_width) > 0.015 or absf(actual_visual_left_overlap - expected_visual_overlap) > 0.005 or absf(actual_visual_right_overlap - expected_visual_overlap) > 0.005 or absf(actual_left_clearance - expected_side_clearance) > 0.005 or absf(actual_right_clearance - expected_side_clearance) > 0.005 or expected_side_clearance < 0.001 or expected_side_clearance > 0.01 or expected_visual_overlap < 0.004 or expected_visual_overlap > 0.01 or wall_meshes.is_empty():
		push_error("The visible leaf must overlap each jamb by about 6 mm while its physical collider keeps 1 mm clearance.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for wall_collision_name in ["CellNorthWallLeftCollision", "CellNorthWallRightCollision", "CellNorthDoorLintelCollision", "CellSouthWallCollision", "CellWestWallCollision", "CellEastWallCollision"]:
		var wall_body := game_instance.get_node_or_null(wall_collision_name) as StaticBody3D
		var wall_shapes: Array[Node] = wall_body.find_children("*", "CollisionShape3D", false, false) if wall_body != null else []
		var wall_shape := wall_shapes[0] as CollisionShape3D if not wall_shapes.is_empty() else null
		if wall_shape == null or not (wall_shape.shape is BoxShape3D) or wall_body.collision_layer != 1 or wall_body.collision_mask != 1:
			push_error("Wall collision %s must be a simple, enabled box to avoid triangle-mesh snagging." % wall_collision_name)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	
	var left_jamb_body := game_instance.get_node("CellNorthWallLeftCollision") as StaticBody3D
	var right_jamb_body := game_instance.get_node("CellNorthWallRightCollision") as StaticBody3D
	var lintel_body := game_instance.get_node("CellNorthDoorLintelCollision") as StaticBody3D
	var south_wall_body := game_instance.get_node("CellSouthWallCollision") as StaticBody3D
	var west_wall_body := game_instance.get_node("CellWestWallCollision") as StaticBody3D
	var east_wall_body := game_instance.get_node("CellEastWallCollision") as StaticBody3D
	var left_jamb_box := (left_jamb_body.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).shape as BoxShape3D
	var right_jamb_box := (right_jamb_body.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).shape as BoxShape3D
	var lintel_box := (lintel_body.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).shape as BoxShape3D
	var south_wall_box := (south_wall_body.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).shape as BoxShape3D
	var west_wall_box := (west_wall_body.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).shape as BoxShape3D
	var east_wall_box := (east_wall_body.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).shape as BoxShape3D
	var aperture_left_edge := aperture_center_x - aperture_width * 0.5
	var aperture_right_edge := aperture_center_x + aperture_width * 0.5
	var actual_left_edge := left_jamb_body.position.x + left_jamb_box.size.x * 0.5
	var actual_right_edge := right_jamb_body.position.x - right_jamb_box.size.x * 0.5
	var expected_lintel_height := 3.25 - door_height
	var expected_lintel_y := (3.25 + door_height) * 0.5
	var wall_collision_thickness := float(game_instance.get_meta("cell_wall_collision_thickness", 0.0))
	if absf(actual_left_edge - aperture_left_edge) > 0.005 or absf(actual_right_edge - aperture_right_edge) > 0.005 or absf(lintel_box.size.x - aperture_width) > 0.005 or absf(lintel_box.size.y - expected_lintel_height) > 0.01 or absf(lintel_body.position.y - expected_lintel_y) > 0.01 or wall_collision_thickness < 0.39 or left_jamb_box.size.z + 0.001 < wall_collision_thickness or right_jamb_box.size.z + 0.001 < wall_collision_thickness or south_wall_box.size.z + 0.001 < wall_collision_thickness or west_wall_box.size.x + 0.001 < wall_collision_thickness or east_wall_box.size.x + 0.001 < wall_collision_thickness:
		push_error("Wall collision planes must seal the room shell and match the actual full doorway aperture.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if walls_visual.get_node_or_null("ImportedWallCollision") != null:
		push_error("The expensive concave triangle-mesh wall collision must not be attached to the imported wall shell.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for duplicate_wall_name in ["CellWestWall", "CellEastWall", "CellSouthWall", "CellNorthWallLeft", "CellNorthWallRight", "CellDoorJambLeft", "CellDoorJambRight", "CellDoorLintel"]:
		if game_instance.get_node_or_null(duplicate_wall_name) != null:
			push_error("A second hand-built wall collider remains: " + duplicate_wall_name)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	for removed_hinge_name in ["CellWallHingeMount1", "CellWallHingeMount2", "CellWallHingeMount3"]:
		if game_instance.get_node_or_null(removed_hinge_name) != null:
			push_error("The three protruding square hinge plates must not be present beside the prison door.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	var wardrobe_interaction := game_instance.get_node_or_null("PrisonWardrobe/WardrobeSingleDoorPhysics/WardrobeDoorInteraction") as Area3D
	if wardrobe_interaction == null or wardrobe_interaction.get("wardrobe_body") == null:
		push_error("Single-door wardrobe interaction is missing from the actual door leaf.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var actual_wardrobe_leaf := wardrobe_interaction.get_parent() as AnimatableBody3D
	var wardrobe_hit_shapes := wardrobe_interaction.find_children("*", "CollisionShape3D", true, false)
	if actual_wardrobe_leaf == null or actual_wardrobe_leaf.name != "WardrobeSingleDoorPhysics" or wardrobe_hit_shapes.is_empty():
		push_error("Wardrobe E-target is not attached to the physical door panel.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var wardrobe_hit_box := (wardrobe_hit_shapes[0] as CollisionShape3D).shape as BoxShape3D
	if wardrobe_hit_box == null or wardrobe_hit_box.size.x < 1.0 or wardrobe_hit_box.size.y < 1.8 or wardrobe_hit_box.size.z > 0.10:
		push_error("Wardrobe interaction target is not tightly fitted to the door leaf.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var wardrobe_target_before_rotation := wardrobe_interaction.global_position
	var wardrobe_leaf_rotation := actual_wardrobe_leaf.rotation.y
	actual_wardrobe_leaf.rotation.y = deg_to_rad(18.0)
	# AnimatableBody3D is synchronized by the physics server; read the child target after that sync.
	await physics_frame
	if wardrobe_interaction.global_position.distance_to(wardrobe_target_before_rotation) < 0.02:
		push_error("Wardrobe interaction target stays in the doorway instead of following the door.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	actual_wardrobe_leaf.rotation.y = wardrobe_leaf_rotation
	await physics_frame
	var wardrobe_body := wardrobe_interaction.get("wardrobe_body") as Node3D
	var wardrobe_floor_collision := wardrobe_body.get_node_or_null("WardrobeShellCollision/WardrobeInteriorFloorCollision") as CollisionShape3D
	var wardrobe_floor_box := wardrobe_floor_collision.shape as BoxShape3D if wardrobe_floor_collision != null else null
	var wardrobe_floor_top := wardrobe_floor_collision.position.y + wardrobe_floor_box.size.y * 0.5 if wardrobe_floor_collision != null and wardrobe_floor_box != null else -1.0
	if wardrobe_floor_box == null or wardrobe_floor_top < 0.025 or wardrobe_floor_top > 0.05:
		push_error("The wardrobe must have a real inner floor collider so dropped items cannot fall through its base.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if wardrobe_body.find_child("UserWardrobeBody", true, false) == null:
		push_error("The active wardrobe is not the imported antique CC0 model.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var wardrobe_doors: Array = wardrobe_interaction.get("wardrobe_doors")
	if wardrobe_doors.size() != 1:
		push_error("The supplied wardrobe must have exactly one separate hinged door.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for door_index in range(wardrobe_doors.size()):
		var leaf_body := wardrobe_doors[door_index] as AnimatableBody3D
		if leaf_body == null or leaf_body.collision_layer == 0:
			push_error("Each wardrobe door must be an active physical body.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
		var leaf_shapes := leaf_body.find_children("*", "CollisionShape3D", true, false)
		if leaf_shapes.is_empty() or (leaf_shapes[0] as CollisionShape3D).disabled:
			push_error("Wardrobe door %d is missing its solid collision." % door_index)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	var wardrobe_model := wardrobe_body.get_node_or_null("UserWardrobeBody") as Node3D
	if wardrobe_model == null or wardrobe_model.find_children("*", "MeshInstance3D", true, false).is_empty():
		push_error("The supplied hollow wardrobe body mesh is missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	# The antique cabinet and drawer chest sit very close to the inner wall face but never intersect it.
	var wardrobe_bounds: AABB = game_instance.call("_combined_mesh_bounds", wardrobe_model, game_instance)
	var wardrobe_wall_gap := 4.73 - (wardrobe_bounds.position.x + wardrobe_bounds.size.x)
	if wardrobe_wall_gap < 0.005 or wardrobe_wall_gap > 0.07:
		push_error("Supplied wardrobe is either embedded in the east wall or too far away from it.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	var chest_model := game_instance.get_node_or_null("FourRandomizedDrawers") as StaticBody3D
	if chest_model == null or chest_model.find_children("*", "CollisionShape3D", true, false).is_empty():
		push_error("Imported drawer chest has no physical body collision.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var chest_body_shape := chest_model.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var chest_box := chest_body_shape.shape as BoxShape3D
	var chest_bounds: AABB = chest_body_shape.global_transform * AABB(-chest_box.size * 0.5, chest_box.size)
	var cabinet_wall_gap := chest_bounds.position.x - (-4.73)
	if cabinet_wall_gap < 0.005 or cabinet_wall_gap > 0.07:
		push_error("Drawer cabinet is embedded in the west wall or not pushed close enough to it.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var cabinet_visual := chest_model.get_node("UserDrawerCabinetBody") as Node3D
	var cabinet_local_bounds: AABB = game_instance.call("_combined_mesh_bounds", cabinet_visual, chest_model)
	for drawer_area in drawers:
		var drawer_pivot := drawer_area.get("drawer_visual") as Node3D
		var drawer_body: CollisionObject3D = drawer_pivot as CollisionObject3D
		var drawer_mesh := drawer_pivot.get_node("IndependentDrawerModel%d" % (drawers.find(drawer_area) + 1)) as Node3D
		var drawer_local_bounds: AABB = game_instance.call("_combined_mesh_bounds", drawer_mesh, chest_model)
		var left_fill := drawer_local_bounds.position.x - cabinet_local_bounds.position.x
		var right_fill := cabinet_local_bounds.end.x - drawer_local_bounds.end.x
		if left_fill < 0.012 or right_fill < 0.012 or left_fill > 0.045 or right_fill > 0.045:
			push_error("Drawer mesh leaves an excessive gap at the cabinet's left/right edge.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
		var target_shapes := drawer_area.find_children("*", "CollisionShape3D", true, false)
		var target_shape := target_shapes[0] as CollisionShape3D if not target_shapes.is_empty() else null
		var target_box := target_shape.shape as BoxShape3D if target_shape != null else null
		if target_box == null or target_box.size.x < 1.08 or target_box.size.z < 0.37 or target_box.size.y > 0.14:
			push_error("A drawer's reach target does not cover its side surfaces without covering the tray.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
		# The same drawer target must be reachable by a ray from each of its four sides.
		var test_y: float = drawer_area.position.y
		var side_ray_starts: Array[Vector3] = [
			Vector3(0.0, test_y, 0.42),
			Vector3(0.0, test_y, -0.42),
			Vector3(0.65, test_y, -0.012),
			Vector3(-0.65, test_y, -0.012)
		]
		var side_ray_ends: Array[Vector3] = [
			Vector3(0.0, test_y, -0.25),
			Vector3(0.0, test_y, 0.25),
			Vector3(0.40, test_y, -0.012),
			Vector3(-0.40, test_y, -0.012)
		]
		for side_index in range(side_ray_starts.size()):
			var side_from: Vector3 = drawer_body.to_global(side_ray_starts[side_index])
			var side_to: Vector3 = drawer_body.to_global(side_ray_ends[side_index])
			var side_query := PhysicsRayQueryParameters3D.create(side_from, side_to, 2)
			side_query.collide_with_areas = true
			side_query.collide_with_bodies = false
			var side_hit: Dictionary = drawer_space.intersect_ray(side_query)
			if side_hit.is_empty() or side_hit.get("collider") != drawer_area:
				push_error("A drawer cannot be selected from one of its four sides.")
				await _cleanup_collision_test(null, game_instance)
				quit(1)
				return


	# The cell must remain genuinely dim; no broad ambient wash or bright ceiling lamp.
	var prison_environments: Array = get_nodes_in_group("prison_world_environment")
	if prison_environments.size() != 1:
		push_error("Prison cell must have exactly one tagged WorldEnvironment.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var environment_under_test := prison_environments[0] as WorldEnvironment
	var ambient_energy := environment_under_test.environment.ambient_light_energy
	print("PRISON_AMBIENT_ENERGY ", ambient_energy)
	print("VALIDATOR_STEP ambient-value-read")
	if ambient_energy < 0.06 or ambient_energy > 0.13:
		push_error("Prison cell ambient fill does not match the earlier visible-without-flashlight lighting.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	print("VALIDATOR_STEP ambient-range-pass")
	var subtle_fill_lights := game_instance.find_children("SubtleAmbientFill", "DirectionalLight3D", true, false)
	print("VALIDATOR_STEP subtle-fill-count ", subtle_fill_lights.size())
	if subtle_fill_lights.size() != 1 or absf((subtle_fill_lights[0] as DirectionalLight3D).light_energy - 0.015) > 0.001:
		push_error("The earlier subtle directional ambient fill has not been restored.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	print("VALIDATOR_STEP subtle-fill-pass")
	var ceiling_lights := game_instance.find_children("*", "OmniLight3D", true, false)
	var player_for_fill_test := game_instance.get("player") as Node3D
	var camera_for_fill_test := player_for_fill_test.get("camera") as Camera3D if player_for_fill_test != null else null
	var unexpected_omni_lights: Array[Node] = []
	for omni_node in ceiling_lights:
		if str(omni_node.name) != "FlashlightCloseRangeFill" or camera_for_fill_test == null or omni_node.get_parent() != camera_for_fill_test:
			unexpected_omni_lights.append(omni_node)
	print("VALIDATOR_STEP ceiling-light-count ", ceiling_lights.size(), " unexpected=", unexpected_omni_lights.size())
	if unexpected_omni_lights.size() > 0 or ceiling_lights.size() != 1:
		push_error("Only the player's no-shadow FlashlightCloseRangeFill may use an OmniLight; wall/ceiling lights remain forbidden.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	print("VALIDATOR_STEP ceiling-lights-pass")
	var spot_lights := game_instance.find_children("*", "SpotLight3D", true, false)
	print("VALIDATOR_STEP spot-light-count ", spot_lights.size())
	if spot_lights.size() != 1 or str(spot_lights[0].name) != "GrannyStyleFlashlight":
		push_error("The player should have exactly one first-person flashlight.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	print("VALIDATOR_STEP flashlight-count-pass")
	var flashlight_visuals: Array[Node] = game_instance.find_children("FlashlightVisual", "Node3D", true, false)
	print("VALIDATOR_FLASHLIGHT_VISUAL_COUNT ", flashlight_visuals.size())
	if flashlight_visuals.size() != 1:
		push_error("The supplied 3D flashlight model is not attached to the first-person camera.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var flashlight_meshes: Array[Node] = flashlight_visuals[0].find_children("*", "MeshInstance3D", true, false)
	if flashlight_meshes.is_empty():
		push_error("The first-person flashlight visual contains no renderable mesh.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var restored_flashlight := spot_lights[0] as SpotLight3D
	var flashlight_model_forward := (flashlight_visuals[0] as Node3D).global_basis.z.normalized()
	var flashlight_beam_forward := -restored_flashlight.global_basis.z.normalized()
	print("VALIDATOR_FLASHLIGHT_DIRECTION dot=", flashlight_model_forward.dot(flashlight_beam_forward), " model_forward=", flashlight_model_forward, " beam_forward=", flashlight_beam_forward)
	if flashlight_model_forward.dot(flashlight_beam_forward) < 0.90:
		push_error("The visible flashlight lens and its actual beam must point in the same direction.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	print("VALIDATOR_FLASHLIGHT_SETTINGS energy=", restored_flashlight.light_energy, " range=", restored_flashlight.spot_range, " angle=", restored_flashlight.spot_angle, " shadows=", restored_flashlight.shadow_enabled)
	if absf(restored_flashlight.light_energy - 3.2) > 0.01 or absf(restored_flashlight.spot_range - 9.0) > 0.01 or absf(restored_flashlight.spot_angle - 40.0) > 0.01 or absf(restored_flashlight.spot_attenuation - 0.85) > 0.01 or restored_flashlight.distance_fade_enabled or restored_flashlight.shadow_enabled:
		print("VALIDATOR_FAIL flashlight-settings")
		push_error("The flashlight must use its narrower 9 m beam, reduced cone and no real-time shadow map.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# The user-supplied wall set replaces the old individual plaster panels and window module.
	var starter_wall_models: Array = get_nodes_in_group("starter_room_walls")
	if starter_wall_models.size() != 1 or starter_wall_models[0] != walls_visual:
		push_error("The supplied starter-room walls must be the one active wall set.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if wall_meshes.is_empty():
		push_error("The supplied starter-room walls contain no mesh.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var wall_mesh_instance := wall_meshes[0] as MeshInstance3D
	var wall_material := wall_mesh_instance.get_active_material(0) as StandardMaterial3D
	if wall_mesh_instance.mesh == null or wall_material == null or wall_material.albedo_texture == null:
		push_error("The supplied starter-room wall mesh must keep its imported textured material.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var room_wall_bounds: AABB = game_instance.call("_combined_mesh_bounds", walls_visual, game_instance)
	if absf(room_wall_bounds.size.x - 10.0) > 0.12 or room_wall_bounds.end.y < 3.24 or room_wall_bounds.position.y > 0.02 or absf(room_wall_bounds.size.z - 9.0) > 0.12:
		push_error("The supplied wall model must fit the current room bounds without ceiling or floor seams.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for obsolete_wall_visual in ["CellNorthDoorLintelVisual", "CellWindowWallTopFiller", "CellNorthPlasterLeft", "CellNorthPlasterRight", "CellWestPlaster", "CellEastPlaster"]:
		if game_instance.get_node_or_null(obsolete_wall_visual) != null:
			push_error("The legacy generated wall panel is still overlapping the supplied wall model: " + obsolete_wall_visual)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	# All drawer aim volumes must be vertically separated so one reticle hit opens one drawer.
	var sorted_drawers: Array = drawers.duplicate()
	sorted_drawers.sort_custom(func(left, right): return left.global_position.y < right.global_position.y)
	for index in range(1, sorted_drawers.size()):
		var previous_area := sorted_drawers[index - 1] as Area3D
		var current_area := sorted_drawers[index] as Area3D
		var previous_shape := previous_area.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
		var current_shape := current_area.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
		var previous_box := previous_shape.shape as BoxShape3D
		var current_box := current_shape.shape as BoxShape3D
		var vertical_gap := current_area.global_position.y - previous_area.global_position.y
		if vertical_gap <= (previous_box.size.y + current_box.size.y) * 0.5:
			push_error("Adjacent drawer interaction volumes overlap vertically.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	# Compare the bed collider against the AABB of every mesh in the imported bed model.
	var bed_visual := game_instance.get_node_or_null("ImportedCellBed") as Node3D
	var bed_body := game_instance.get_node_or_null("BedCollision") as StaticBody3D
	var bed_shapes: Array = bed_body.find_children("*", "CollisionShape3D", true, false) if bed_body != null else []
	if bed_visual == null or bed_body == null or bed_shapes.is_empty():
		push_error("Imported bed visual or fitted collision is missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var bed_collision := bed_shapes[0] as CollisionShape3D
	var bed_bounds: AABB = game_instance.call("_combined_mesh_bounds", bed_visual, game_instance)
	var bed_box := bed_collision.shape as BoxShape3D
	if bed_box == null or bed_box.size.distance_to(bed_bounds.size + Vector3(0.025, 0.025, 0.025)) > 0.02:
		push_error("Bed collision does not match the actual imported model bounds.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if bed_body.global_position.distance_to(bed_bounds.get_center()) > 0.02:
		push_error("Bed collision center is offset from the imported bed mesh.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if bed_bounds.size.z < 1.75 or bed_bounds.size.x < 0.88:
		push_error("The imported bed is still child-sized instead of a full adult bed.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var bed_wall_gap := bed_bounds.position.x - (-4.73)
	if bed_wall_gap < 0.025 or bed_wall_gap > 0.12:
		push_error("The adult bed is either embedded in the west wall or floating too far away from it.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# The toilet and sink are separate imported models and have a deliberate physical gap.
	var toilet_visual := game_instance.get_node_or_null("ToiletVisual") as Node3D
	var sink_visual := game_instance.get_node_or_null("SinkVisual") as Node3D
	var toilet_body := game_instance.get_node_or_null("ToiletCollisionBody") as StaticBody3D
	var sink_body := game_instance.get_node_or_null("SinkCollisionBody") as StaticBody3D
	if toilet_visual == null or sink_visual == null or toilet_body == null or sink_body == null:
		push_error("Separate imported toilet and sink models/collisions are missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var toilet_bounds: AABB = game_instance.call("_combined_mesh_bounds", toilet_visual, game_instance)
	var sink_bounds: AABB = game_instance.call("_combined_mesh_bounds", sink_visual, game_instance)
	if toilet_bounds.size.y < 0.60 or sink_bounds.size.y < 0.80 or sink_bounds.size.z < 0.70:
		push_error("The toilet or sink is still undersized relative to a real bathroom fixture.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var east_wall_inner_face := 4.73
	if toilet_bounds.end.x > east_wall_inner_face or sink_bounds.end.x > east_wall_inner_face:
		push_error("Toilet or sink mesh is embedded in the east plaster wall.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if absf(toilet_visual.global_position.z - sink_visual.global_position.z) < 0.70:
		push_error("Toilet and sink are placed too close together.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var toilet_shapes: Array = toilet_body.find_children("*", "CollisionShape3D", true, false)
	var sink_shapes: Array = sink_body.find_children("*", "CollisionShape3D", true, false)
	if toilet_shapes.is_empty() or sink_shapes.is_empty():
		push_error("Separate sanitary fixture collision shapes are missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var toilet_collision_shape := toilet_shapes[0] as CollisionShape3D
	var sink_collision_shape := sink_shapes[0] as CollisionShape3D
	var toilet_box := toilet_collision_shape.shape as BoxShape3D
	var sink_box := sink_collision_shape.shape as BoxShape3D
	var toilet_aabb: AABB = toilet_collision_shape.global_transform * AABB(-toilet_box.size * 0.5, toilet_box.size)
	var sink_aabb: AABB = sink_collision_shape.global_transform * AABB(-sink_box.size * 0.5, sink_box.size)
	if toilet_aabb.intersects(sink_aabb):
		push_error("The toilet and sink collision bounds overlap.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var live_player := game_instance.get("player") as CharacterBody3D
	var live_stalker := game_instance.get("stalker") as CharacterBody3D
	if live_player == null or live_stalker == null:
		push_error("Player or Stalker did not spawn in the prison room.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if absf(live_player.safe_margin - 0.01) > 0.001 or live_player.max_slides < 6 or (live_player.get("interaction_ray") as RayCast3D).collision_mask != 6 or not live_player.get_collision_exceptions().has(live_stalker):
		push_error("Player wall sliding must retain the fitted safe margin, six slide iterations and no Stalker push-collision.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	# Move the real player capsule into the north wall. It must stop before crossing
	# the visible wall plane, without bouncing between overlapping wall colliders.
	var saved_player_transform := live_player.global_transform
	var saved_player_velocity := live_player.velocity
	var stalker_was_processing := live_stalker.is_physics_processing()
	live_stalker.set_physics_process(false)
	live_player.global_position = Vector3(2.5, live_player.global_position.y, -3.35)
	live_player.rotation = Vector3.ZERO
	live_player.velocity = Vector3.ZERO
	live_player.set("capture_locked", false)
	live_player.set("spectator_mode", false)
	live_player.set("is_hidden", false)
	Input.action_press("move_forward")
	for wall_test_frame in range(60):
		await physics_frame
	Input.action_release("move_forward")
	var wall_test_end_z := live_player.global_position.z
	live_player.global_transform = saved_player_transform
	live_player.velocity = saved_player_velocity
	live_stalker.set_physics_process(stalker_was_processing)
	if wall_test_end_z < -4.02 or wall_test_end_z > -3.55:
		push_error("Player capsule crossed the north wall plane or failed to move into the wall collision.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	# A dropped prop inside the closed wardrobe must land on the cabinet's own floor,
	# remain retrievable there, and notify the Stalker about the hidden noise source.
	var saved_hidden_state := bool(live_player.get("is_hidden"))
	var saved_hidden_spot: Node3D = live_player.get("hidden_from") as Node3D
	var saved_hidden_position := live_player.global_position
	var saved_stalker_processing := live_stalker.is_physics_processing()
	var saved_stalker_noise_flag := bool(live_stalker.get("heard_hidden_wardrobe_noise"))
	live_stalker.set_physics_process(false)
	live_player.set("is_hidden", true)
	live_player.set("hidden_from", wardrobe_interaction)
	live_player.global_position = wardrobe_body.to_global(Vector3(0.0, 0.03, 0.04))
	var wardrobe_drop_target: Vector3 = game_instance.call("spawn_dropped_item", "fuse", "Проверка предмета внутри шкафа", Vector3.ZERO, Vector3.ZERO)
	var wardrobe_drop_body: RigidBody3D = null
	for drop_lookup_frame in range(8):
		for dropped_node in get_nodes_in_group("dropped_item_physics"):
			if dropped_node is RigidBody3D and str(dropped_node.get_meta("dropped_item_title", "")) == "Проверка предмета внутри шкафа":
				wardrobe_drop_body = dropped_node as RigidBody3D
				break
		if wardrobe_drop_body != null:
			break
		await physics_frame
	if wardrobe_drop_body == null:
		push_error("A dropped item inside the wardrobe did not create its physical rigid body.")
		live_player.set("is_hidden", saved_hidden_state)
		live_player.set("hidden_from", saved_hidden_spot)
		live_player.global_position = saved_hidden_position
		live_stalker.set_physics_process(saved_stalker_processing)
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for wardrobe_drop_frame in range(240):
		if bool(wardrobe_drop_body.get_meta("settled_on_surface", false)):
			break
		await physics_frame
	var wardrobe_drop_local := wardrobe_body.to_local(wardrobe_drop_body.global_position)
	var wardrobe_drop_inside := absf(wardrobe_drop_local.x) < 0.43 and wardrobe_drop_local.z > -0.34 and wardrobe_drop_local.z < 0.40
	if not bool(wardrobe_drop_body.get_meta("settled_on_surface", false)) or not wardrobe_drop_inside or wardrobe_drop_body.global_position.distance_to(wardrobe_drop_target) > 0.18:
		push_error("A dropped prop must settle visibly on the interior wardrobe floor, not under or outside the cabinet.")
		wardrobe_drop_body.queue_free()
		live_player.set("is_hidden", saved_hidden_state)
		live_player.set("hidden_from", saved_hidden_spot)
		live_player.global_position = saved_hidden_position
		live_stalker.set("heard_hidden_wardrobe_noise", saved_stalker_noise_flag)
		live_stalker.set_physics_process(saved_stalker_processing)
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var dropped_item_impact_made_noise := bool(wardrobe_drop_body.get_meta("impact_noise_emitted", false))
	var stalker_heard_wardrobe_noise := bool(live_stalker.get("heard_hidden_wardrobe_noise"))
	wardrobe_drop_body.queue_free()
	live_player.set("is_hidden", saved_hidden_state)
	live_player.set("hidden_from", saved_hidden_spot)
	live_player.global_position = saved_hidden_position
	live_stalker.set("heard_hidden_wardrobe_noise", saved_stalker_noise_flag)
	live_stalker.set_physics_process(saved_stalker_processing)
	if not dropped_item_impact_made_noise or not stalker_heard_wardrobe_noise:
		push_error("A physical item impact inside the wardrobe did not produce noise that the Stalker registered.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# The Stalker itself must use world collision and stop at the same north wall.
	var stalker_collision_nodes := live_stalker.find_children("*", "CollisionShape3D", false, false)
	var stalker_collision := stalker_collision_nodes[0] as CollisionShape3D if not stalker_collision_nodes.is_empty() else null
	var stalker_capsule := stalker_collision.shape as CapsuleShape3D if stalker_collision != null else null
	print("STALKER_CAPSULE_DIAGNOSTIC layer=", live_stalker.collision_layer, " mask=", live_stalker.collision_mask, " safe_margin=", live_stalker.safe_margin, " max_slides=", live_stalker.max_slides, " shape=", stalker_collision.shape.get_class() if stalker_collision != null and stalker_collision.shape != null else "missing", " radius=", stalker_capsule.radius if stalker_capsule != null else -1.0, " height=", stalker_capsule.height if stalker_capsule != null else -1.0)
	if live_stalker.collision_layer != 1 or live_stalker.collision_mask != 1 or absf(live_stalker.safe_margin - 0.025) > 0.001 or live_stalker.max_slides < 8 or stalker_capsule == null or stalker_capsule.radius < 0.439 or stalker_capsule.height < 2.099:
		push_error("Stalker must use a full-width 42 cm world-collision capsule, 25 mm safe margin and robust wall sliding.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var saved_stalker_transform := live_stalker.global_transform
	var saved_stalker_velocity := live_stalker.velocity
	var saved_stalker_state := str(live_stalker.get("state"))
	var saved_stalker_last_known: Vector3 = live_stalker.get("last_known_position")
	var saved_stalker_search_time := float(live_stalker.get("search_time"))
	var saved_navigation_ready := bool(live_stalker.get("navigation_ready"))
	var saved_temporary_patrol := bool(live_stalker.get("temporary_patrol_active"))
	var saved_player_hidden := bool(live_player.get("is_hidden"))
	var saved_player_hidden_from: Node = live_player.get("hidden_from")
	live_player.set("is_hidden", true)
	live_player.set("hidden_from", null)
	live_stalker.global_position = Vector3(2.5, 0.0, -3.35)
	live_stalker.velocity = Vector3.ZERO
	live_stalker.set("state", "search")
	live_stalker.set("last_known_position", Vector3(2.5, 0.0, -6.0))
	live_stalker.set("search_time", 30.0)
	live_stalker.set("navigation_ready", false)
	live_stalker.set("navigation_refresh_timer", 10.0)
	live_stalker.set("temporary_patrol_active", false)
	live_stalker.set("heard_hidden_wardrobe_noise", false)
	live_stalker.set("door_pause_timer", 0.0)
	live_stalker.set_physics_process(true)
	for stalker_wall_frame in range(90):
		await physics_frame
	var stalker_wall_end_z := live_stalker.global_position.z
	live_stalker.set_physics_process(false)
	live_stalker.global_transform = saved_stalker_transform
	live_stalker.velocity = saved_stalker_velocity
	live_stalker.set("state", saved_stalker_state)
	live_stalker.set("last_known_position", saved_stalker_last_known)
	live_stalker.set("search_time", saved_stalker_search_time)
	live_stalker.set("navigation_ready", saved_navigation_ready)
	live_stalker.set("temporary_patrol_active", saved_temporary_patrol)
	live_player.set("is_hidden", saved_player_hidden)
	live_player.set("hidden_from", saved_player_hidden_from)
	live_stalker.set_physics_process(stalker_was_processing)
	if stalker_wall_end_z < -4.08 or stalker_wall_end_z > -3.72:
		push_error("The Stalker crossed the solid north wall instead of stopping at its collision plane.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	var stalker_animation_player := live_stalker.get("visual_animation_player") as AnimationPlayer
	if stalker_animation_player == null:
		push_error("The supplied antagonist has no imported AnimationPlayer after rigging.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for required_animation in ["idle", "walk", "run", "attack"]:
		var animation_found := false
		for imported_animation in stalker_animation_player.get_animation_list():
			if str(imported_animation).to_lower().ends_with(required_animation):
				animation_found = true
				break
		if not animation_found:
			push_error("The supplied antagonist is missing animation: " + required_animation)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	var attack_clip: Animation = null
	for imported_animation in stalker_animation_player.get_animation_list():
		if str(imported_animation).to_lower().ends_with("attack"):
			attack_clip = stalker_animation_player.get_animation(imported_animation)
			break
	if attack_clip == null:
		push_error("The antagonist's Attack clip could not be loaded.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for track_index in range(attack_clip.get_track_count()):
		var attack_track_path := str(attack_clip.track_get_path(track_index))
		if attack_track_path.contains("Head") or attack_track_path.contains("Chest"):
			push_error("The antagonist's Attack clip still contains head/chest sway.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	var stalker_visual := live_stalker.get("visual_model") as Node3D
	var stalker_skeletons: Array[Node] = stalker_visual.find_children("*", "Skeleton3D", true, false) if stalker_visual != null else []
	if stalker_skeletons.is_empty():
		push_error("The live antagonist has no skeleton for its held machete.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var machete_attachment := (stalker_skeletons[0] as Skeleton3D).find_child("AntagonistMacheteAttachment", true, false) as BoneAttachment3D
	if machete_attachment == null or machete_attachment.bone_name != "RightHand" or machete_attachment.bone_idx != (stalker_skeletons[0] as Skeleton3D).find_bone("RightHand"):
		push_error("The machete is not attached to the antagonist's right-hand bone.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var machete_node := machete_attachment.get_node_or_null("AntagonistMachete") as Node3D
	if machete_node == null:
		push_error("The right hand is missing its machete model.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var machete_axis := machete_node.transform.basis.x.normalized()
	var machete_grip_position := machete_node.position + machete_node.transform.basis * Vector3(-0.40, 0.092, 0.0)
	if machete_axis.y > -0.10 or machete_axis.z > -0.75 or machete_node.position.length() > 0.40 or machete_grip_position.distance_to(Vector3(0.012, 0.085, 0.045)) > 0.005 or absf(machete_node.scale.x - 0.32) > 0.005:
		push_error("Machete grip must sit in the right palm with the blade pointing down and slightly forward.")
	var machete_meshes: Array[Node] = machete_node.find_children("*", "MeshInstance3D", true, false)
	if machete_meshes.is_empty() and machete_node is GeometryInstance3D:
		machete_meshes.append(machete_node)
	for machete_mesh_node in machete_meshes:
		if (machete_mesh_node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			push_error("The antagonist machete must not cast flashlight shadows.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	print("VALIDATOR_STEP machete-shadow-pass")
	for user_model in [stalker_visual, game_instance.get_node("ImportedCellBed"), game_instance.get_node("ToiletVisual"), game_instance.get_node("SinkVisual"), game_instance.get_node("PrisonWardrobe/UserWardrobeBody"), game_instance.get_node("FourRandomizedDrawers/UserDrawerCabinetBody"), game_instance.get_node("PrisonCellDoor/UserPrisonDoorLeaf")]:
		var user_meshes: Array[Node] = user_model.find_children("*", "MeshInstance3D", true, false)
		if user_model is MeshInstance3D:
			user_meshes.append(user_model)
		if user_meshes.is_empty():
			push_error("A supplied model has no mesh instance: " + str(user_model.name))
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
		for mesh_node in user_meshes:
			var mesh_instance := mesh_node as MeshInstance3D
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				var material := mesh_instance.get_surface_override_material(surface_index) as BaseMaterial3D
				if material == null or material.cull_mode != BaseMaterial3D.CULL_DISABLED:
					push_error("A supplied model surface is still single-sided and may show backface holes: " + str(user_model.name))
					await _cleanup_collision_test(null, game_instance)
					quit(1)
					return
	if live_player.global_position.distance_to(Vector3(0.0, 0.03, 2.2)) > 0.2:
		push_error("Player spawn is not inside the prison cell.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# Walking parallel to a wall must not catch on imported mesh triangles.
	var spawn_position_before_wall_test := live_player.global_position
	var spawn_rotation_before_wall_test := live_player.rotation
	live_stalker.set_physics_process(false)
	live_player.global_position = Vector3(4.47, 0.03, 1.90)
	live_player.rotation = Vector3.ZERO
	live_player.velocity = Vector3.ZERO
	Input.action_press("move_backward")
	for wall_slide_frame in range(24):
		await physics_frame
	Input.action_release("move_backward")
	var wall_slide_position := live_player.global_position
	if wall_slide_position.z < 2.45 or wall_slide_position.z > 3.65 or absf(wall_slide_position.x - 4.47) > 0.025:
		push_error("Player stalled or jittered while moving parallel to the wall; simplified wall collision did not pass the slide test.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_player.global_position = spawn_position_before_wall_test
	live_player.rotation = spawn_rotation_before_wall_test
	live_player.velocity = Vector3.ZERO
	live_stalker.set_physics_process(true)
	var game_state_node: Node = root.get_node_or_null("GameState")
	if game_state_node == null:
		var game_state_script: Script = load("res://scripts/game_state.gd")
		game_state_node = game_state_script.new()
		game_state_node.name = "GameState"
		root.add_child(game_state_node)
	var original_difficulty := str(game_state_node.get("difficulty"))
	game_state_node.set("difficulty", "ghost")
	var ghost_enemy := (load("res://scripts/stalker.gd") as Script).new() as CharacterBody3D
	root.add_child(ghost_enemy)
	ghost_enemy.set("target", live_player)
	ghost_enemy.set_physics_process(false)
	if float(ghost_enemy.get("base_speed")) <= 0.0 or float(ghost_enemy.get("vision_distance")) != 0.0:
		push_error("Ghost difficulty must keep the Stalker moving while disabling player vision.")
		ghost_enemy.queue_free()
		game_state_node.set("difficulty", original_difficulty)
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	ghost_enemy.set("state", "chase")
	ghost_enemy.call("_physics_process", 0.016)
	if str(ghost_enemy.get("state")) != "patrol":
		push_error("Ghost difficulty still inherits chase/attack state instead of normal patrol.")
		ghost_enemy.queue_free()
		game_state_node.set("difficulty", original_difficulty)
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	ghost_enemy.queue_free()
	game_state_node.set("difficulty", original_difficulty)

	# Run the interaction mechanics against the actual instantiated room objects.
	live_player.set("spectator_mode", true)
	live_player.collision_layer = 0
	live_player.collision_mask = 0

	# The drawer must animate outward and return to its original position.
	var test_drawer: Area3D
	for drawer_area in drawers:
		if not bool(drawer_area.get("drawer_contains_lockpick")):
			test_drawer = drawer_area as Area3D
			break
	if test_drawer == null:
		push_error("No non-reward drawer available for open/close regression test.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var drawer_pivot := test_drawer.get("drawer_visual") as Node3D
	var drawer_closed: Vector3 = test_drawer.get("drawer_closed_position")
	test_drawer.call("interact", live_player)
	if not bool(test_drawer.get("opened")):
		push_error("Drawer did not enter the open state.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(1.05).timeout
	if drawer_pivot.position.distance_to(drawer_closed + Vector3(0.0, 0.0, 0.34)) > 0.025:
		push_error("Imported drawer assembly did not slide out to its open position.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	# This regression isolates the drawer animation; do not make a gameplay
	# cooldown determine whether the closing tween itself works.
	test_drawer.set("action_cooldown_until_msec", 0)
	test_drawer.call("interact", live_player)
	await create_timer(0.60).timeout
	print("VALIDATOR_DRAWER_CLOSE opened=", test_drawer.get("opened"), " pivot=", drawer_pivot.position, " closed=", drawer_closed, " distance=", drawer_pivot.position.distance_to(drawer_closed))
	if bool(test_drawer.get("opened")) or drawer_pivot.position.distance_to(drawer_closed) > 0.025:
		push_error("Drawer did not slide back to its closed position.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# The lockpick must be a real child of the reward drawer, at the tray floor, and move with it.
	var reward_drawer: Area3D
	for drawer_area in drawers:
		if bool(drawer_area.get("drawer_contains_lockpick")):
			reward_drawer = drawer_area as Area3D
			break
	if reward_drawer == null:
		push_error("Randomized lockpick drawer is missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var reward_pivot := reward_drawer.get("drawer_visual") as Node3D
	reward_drawer.call("interact", live_player)
	await create_timer(1.05).timeout
	var lockpick_in_drawer := reward_pivot.get_node_or_null("LockpickRestingInsideDrawer") as Area3D
	if lockpick_in_drawer == null or lockpick_in_drawer.get_parent() != reward_pivot or absf(lockpick_in_drawer.position.y - 0.065) > 0.002:
		push_error("The lockpick does not rest inside the open drawer on its tray floor.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var drawer_item_local_position: Vector3 = lockpick_in_drawer.position
	var opened_item_global_position: Vector3 = lockpick_in_drawer.global_position
	var reward_target_shape := reward_drawer.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var reward_target_box := reward_target_shape.shape as BoxShape3D
	var target_bottom_in_drawer := reward_drawer.position.y + reward_target_shape.position.y - reward_target_box.size.y * 0.5
	# First ray is expected to hit the large drawer area. The controller's second
	# ray excludes every drawer area and must then resolve the lockpick itself.
	var item_ray_from: Vector3 = opened_item_global_position + Vector3.UP * 0.25
	var item_ray_to: Vector3 = opened_item_global_position - Vector3.UP * 0.20
	var first_item_query := PhysicsRayQueryParameters3D.create(item_ray_from, item_ray_to, 2)
	first_item_query.collide_with_areas = true
	first_item_query.collide_with_bodies = false
	first_item_query.hit_from_inside = true
	var first_item_exclusions: Array[RID] = [live_player.get_rid()]
	for drawer_node in drawers:
		if drawer_node != reward_drawer:
			first_item_exclusions.append((drawer_node as Area3D).get_rid())
	first_item_query.exclude = first_item_exclusions
	var first_item_hit: Dictionary = drawer_space.intersect_ray(first_item_query)
	if first_item_hit.is_empty() or first_item_hit.get("collider") != reward_drawer:
		push_error("The drawer overlap regression setup did not hit the drawer first.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var item_priority_query := PhysicsRayQueryParameters3D.create(item_ray_from, item_ray_to, 2)
	item_priority_query.collide_with_areas = true
	item_priority_query.collide_with_bodies = false
	var item_priority_exclusions: Array[RID] = [live_player.get_rid()]
	for drawer_node in drawers:
		item_priority_exclusions.append((drawer_node as Area3D).get_rid())
	item_priority_query.exclude = item_priority_exclusions
	var item_priority_hit: Dictionary = drawer_space.intersect_ray(item_priority_query)
	if item_priority_hit.is_empty() or item_priority_hit.get("collider") != lockpick_in_drawer:
		push_error("A ray through the drawer does not select the lockpick after drawer areas are excluded.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var camera_for_drawer_item := live_player.get("camera") as Camera3D
	var saved_drawer_camera_transform := camera_for_drawer_item.global_transform
	camera_for_drawer_item.global_position = opened_item_global_position + Vector3(0.0, 0.055, 0.85)
	camera_for_drawer_item.look_at(opened_item_global_position, Vector3.UP)
	await physics_frame
	var aimed_drawer_item: Object = live_player.call("get_aimed_interactable")
	if aimed_drawer_item != lockpick_in_drawer:
		push_error("Aiming directly at the lockpick from a shallow angle still selects the drawer instead of the item.")
		camera_for_drawer_item.global_transform = saved_drawer_camera_transform
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_player.call("_update_aim_highlight")
	var lockpick_meshes := lockpick_in_drawer.find_children("*", "MeshInstance3D", true, false)
	if lockpick_meshes.is_empty():
		push_error("The lockpick model contains no meshes to highlight.")
		camera_for_drawer_item.global_transform = saved_drawer_camera_transform
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for lockpick_mesh_node in lockpick_meshes:
		if (lockpick_mesh_node as GeometryInstance3D).material_overlay == null:
			push_error("The aimed lockpick did not receive its green hover highlight.")
			camera_for_drawer_item.global_transform = saved_drawer_camera_transform
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	live_player.call("_set_hovered_item_target", null)
	camera_for_drawer_item.global_transform = saved_drawer_camera_transform

	# The item sphere must be selectable from every horizontal side and from above/below.
	var item_ray_directions: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.UP, Vector3.DOWN]
	for ray_direction in item_ray_directions:
		var angled_query := PhysicsRayQueryParameters3D.create(
			opened_item_global_position + ray_direction * 0.30,
			opened_item_global_position - ray_direction * 0.30,
			2
		)
		angled_query.collide_with_areas = true
		angled_query.collide_with_bodies = false
		angled_query.hit_from_inside = true
		var angled_exclusions: Array[RID] = [live_player.get_rid()]
		for drawer_node in drawers:
			angled_exclusions.append((drawer_node as Area3D).get_rid())
			var drawer_body := drawer_node.get_parent() as CollisionObject3D
			if drawer_body != null:
				angled_exclusions.append(drawer_body.get_rid())
		angled_query.exclude = angled_exclusions
		var angled_hit: Dictionary = drawer_space.intersect_ray(angled_query)
		if angled_hit.is_empty() or angled_hit.get("collider") != lockpick_in_drawer:
			push_error("The lockpick target cannot be reached from one of the six approach directions.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	reward_drawer.call("interact", live_player)
	await create_timer(1.05).timeout
	if lockpick_in_drawer.get_parent() != reward_pivot or lockpick_in_drawer.global_position.distance_to(opened_item_global_position) < 0.30:
		push_error("Closing the drawer did not carry the lockpick back inside it.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	reward_drawer.call("interact", live_player)
	await create_timer(1.05).timeout
	if reward_pivot.get_node_or_null("LockpickRestingInsideDrawer") != lockpick_in_drawer or lockpick_in_drawer.position.distance_to(drawer_item_local_position) > 0.002:
		push_error("Reopening the reward drawer did not reveal the same lockpick in its original tray position.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	# The first two toggles are immediate; the third starts a one-second cooldown.
	var cooldown_probe := Area3D.new()
	cooldown_probe.set_script(load("res://scripts/interactable.gd"))
	cooldown_probe.name = "ThreeToggleCooldownRegression"
	cooldown_probe.set("kind", "drawer")
	cooldown_probe.set("title", "Проверка механизма")
	game_instance.add_child(cooldown_probe)
	live_player.set("last_toggled_interactable", null)
	live_player.set("consecutive_toggle_count", 0)
	live_player.set("last_toggle_action_msec", 0)
	cooldown_probe.call("interact", live_player)
	if int(cooldown_probe.get("action_cooldown_until_msec")) > Time.get_ticks_msec():
		push_error("The first drawer toggle must not start a cooldown.")
		cooldown_probe.queue_free()
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	cooldown_probe.call("interact", live_player)
	if int(cooldown_probe.get("action_cooldown_until_msec")) > Time.get_ticks_msec():
		push_error("The second drawer toggle must not start a cooldown.")
		cooldown_probe.queue_free()
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	cooldown_probe.call("interact", live_player)
	var cooldown_after_third := int(cooldown_probe.get("action_cooldown_until_msec"))
	var opened_after_third := bool(cooldown_probe.get("opened"))
	if cooldown_after_third <= Time.get_ticks_msec():
		push_error("The third consecutive toggle must start the cooldown.")
		cooldown_probe.queue_free()
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	cooldown_probe.call("interact", live_player)
	if bool(cooldown_probe.get("opened")) != opened_after_third:
		push_error("A fourth toggle must be blocked while the three-toggle cooldown is active.")
		cooldown_probe.queue_free()
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(1.05).timeout
	cooldown_probe.call("interact", live_player)
	if bool(cooldown_probe.get("opened")) == opened_after_third:
		push_error("The drawer did not become usable again after the three-toggle cooldown expired.")
		cooldown_probe.queue_free()
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	cooldown_probe.queue_free()
	reward_drawer.call("interact", live_player)
	await create_timer(1.05).timeout

	# Sink and toilet stay dry for now; their controls must not spawn water meshes or audio.
	var sink_interaction := game_instance.get_node("SinkInteraction") as Area3D
	var toilet_interaction := game_instance.get_node("ToiletInteraction") as Area3D
	if sink_interaction.get("device_water_mesh") != null or sink_interaction.get("device_water_stream") != null or toilet_interaction.get("device_water_mesh") != null:
		push_error("Sink/toilet water visuals must remain disabled.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if sink_interaction.get("device_audio_player") != null or toilet_interaction.get("device_audio_player") != null:
		push_error("Sink/toilet water audio must remain disabled.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_stalker.set("state", "patrol")
	live_player.set("spectator_mode", false)
	sink_interaction.call("interact", live_player)
	if not bool(sink_interaction.get("device_active")) or str(live_stalker.get("state")) != "search":
		push_error("Dry sink interaction did not alert the antagonist.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	sink_interaction.call("interact", live_player)
	if bool(sink_interaction.get("device_active")):
		push_error("Second dry sink interaction did not toggle off.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_stalker.set("state", "patrol")
	toilet_interaction.call("interact", live_player)
	var toilet_cooldown := int(toilet_interaction.get("toilet_cooldown_until_msec"))
	if toilet_cooldown <= Time.get_ticks_msec() or str(live_stalker.get("state")) != "search":
		push_error("Dry toilet interaction did not start its cooldown and alert the antagonist.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	toilet_interaction.call("interact", live_player)
	if int(toilet_interaction.get("toilet_cooldown_until_msec")) != toilet_cooldown:
		push_error("Toilet flush ignored its ten-second cooldown.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_stalker.set("state", "patrol")
	var impact_probe := RigidBody3D.new()
	impact_probe.name = "DroppedItemImpactProbe"
	game_instance.add_child(impact_probe)
	impact_probe.global_position = live_stalker.global_position + Vector3(1.0, 0.0, 0.0)
	game_instance.call("_on_dropped_item_impact", game_instance.get_node("CellFloor"), impact_probe)
	if str(live_stalker.get("state")) != "search" or not bool(impact_probe.get_meta("impact_noise_emitted", false)):
		push_error("The Stalker did not hear the dropped item at physical impact.")
		await _cleanup_collision_test(impact_probe, game_instance)
		quit(1)
		return
	impact_probe.queue_free()

	# A real Q-style drop must stop moving and remain still after touching the floor.
	var expected_drop_position: Vector3 = game_instance.call("spawn_dropped_item", "fuse", "Проверка физики", Vector3(0.0, 0.0, 0.0), Vector3(0.0, 1.35, 0.0))
	var settled_test_body: RigidBody3D = null
	for dropped_node in get_nodes_in_group("dropped_item_physics"):
		if dropped_node is RigidBody3D and str(dropped_node.get_meta("dropped_item_title", "")) == "Проверка физики" and dropped_node.get_meta("drop_target_position", Vector3.ZERO) == expected_drop_position:
			settled_test_body = dropped_node as RigidBody3D
			break
	if settled_test_body == null or not settled_test_body.lock_rotation:
		push_error("Dropped props must use a stable, rotation-locked rigid body.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for settle_frame in range(240):
		if settled_test_body.sleeping:
			break
		await physics_frame
	var frozen_position := settled_test_body.global_position
	for freeze_confirm_frame in range(12):
		await physics_frame
	var frozen_drift := settled_test_body.global_position.distance_to(frozen_position)
	print("VALIDATOR_DROPPED_ITEM expected=", expected_drop_position, " state pos=", settled_test_body.global_position, " linear_property=", settled_test_body.linear_velocity, " contacts=", settled_test_body.get_contact_count(), " freeze=", settled_test_body.freeze, " frozen_drift=", frozen_drift, " meta_settled=", settled_test_body.get_meta("settled_on_surface", false))
	if not settled_test_body.sleeping or not bool(settled_test_body.get_meta("settled_on_surface", false)) or frozen_drift > 0.002 or settled_test_body.global_position.distance_to(expected_drop_position) > 0.12:
		push_error("A dropped item fell through the floor, left the safe room bounds or kept moving after it settled.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	settled_test_body.queue_free()
	live_player.set("spectator_mode", true)

	# Open the wardrobe, then line the test character up directly with the actual door opening.
	live_player.global_position = Vector3(3.0, 0.03, 0.55)
	live_player.velocity = Vector3.ZERO
	live_player.rotation.y = -PI * 0.5
	live_stalker.set_physics_process(false)
	live_player.set("spectator_mode", false)
	live_player.collision_layer = 1
	live_player.collision_mask = 1
	wardrobe_interaction.call("interact", live_player)
	if not bool(wardrobe_interaction.get("wardrobe_open")) or bool(live_player.get("is_hidden")):
		push_error("Wardrobe auto-hid the player instead of opening its doors first.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var wardrobe_open_angles: Array = wardrobe_interaction.get("wardrobe_open_angles")
	if wardrobe_open_angles.size() != 1 or absf(float(wardrobe_open_angles[0]) - deg_to_rad(-90.0)) > 0.001:
		push_error("Wardrobe door must open to a perpendicular 90-degree position.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	# Closing from outside must work without first entering the cabinet.
	await create_timer(1.05).timeout
	wardrobe_interaction.call("interact", live_player)
	if bool(wardrobe_interaction.get("wardrobe_open")):
		push_error("Wardrobe door could not be closed from outside.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(1.05).timeout
	wardrobe_interaction.call("interact", live_player)
	if not wardrobe_interaction.get("wardrobe_open"):
		push_error("Wardrobe door could not be reopened after an outside close.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(0.38).timeout
	# Reset only the test start point/velocity before the walk; the measured entry remains entirely physical.
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_backward")
	Input.action_release("move_forward")
	live_player.global_position = Vector3(3.0, 0.03, 0.55)
	live_player.velocity = Vector3.ZERO
	live_player.rotation.y = -PI * 0.5

	# Move forward through the open door under normal CharacterBody3D movement; no hiding-position teleport is used.
	var entry_position: Vector3 = live_player.global_position
	Input.action_press("move_forward")
	for entry_frame in range(22):
		await physics_frame
	Input.action_release("move_forward")
	var entry_local_position: Vector3 = wardrobe_body.to_local(live_player.global_position)
	if live_player.global_position.distance_to(entry_position) < 1.0 or entry_local_position.z < -0.18 or entry_local_position.z > 0.29 or absf(entry_local_position.x) > 0.39:
		push_error("Player could not physically walk through the open wardrobe doors into the cabinet interior.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# Face the actual door and use the exact camera ray target to close it.
	live_player.rotation.y = PI * 0.5
	await physics_frame
	if live_player.call("get_aimed_interactable") != wardrobe_interaction:
		push_error("Aiming from inside the cabinet does not target the real wardrobe doors.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(0.35).timeout
	wardrobe_interaction.call("interact", live_player)
	if not bool(live_player.get("is_hidden")) or bool(wardrobe_interaction.get("wardrobe_open")):
		push_error("The wardrobe could not close after the player physically entered.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(1.05).timeout

	var hidden_capsule := (live_player.get("body_collision") as CollisionShape3D).shape as CapsuleShape3D
	if absf(hidden_capsule.radius - 0.18) > 0.01:
		push_error("Player capsule was not fitted to the antique wardrobe interior.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var closed_angles: Array = wardrobe_interaction.get("wardrobe_closed_angles")
	for door_index in range(wardrobe_doors.size()):
		var leaf_body := wardrobe_doors[door_index] as AnimatableBody3D
		if absf(leaf_body.rotation.y - float(closed_angles[door_index])) > 0.03:
			push_error("Wardrobe door %d did not close to its viewing-slit position." % door_index)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	# The player must remain free to move while hidden behind the closed wardrobe doors.
	var hidden_move_start: Vector3 = live_player.global_position
	Input.action_press("move_right")
	for hidden_frame in range(5):
		await physics_frame
	Input.action_release("move_right")
	if live_player.global_position.distance_to(hidden_move_start) < 0.06:
		push_error("Player movement freezes after hiding inside the wardrobe.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var hidden_local_after_move: Vector3 = wardrobe_body.to_local(live_player.global_position)
	if absf(hidden_local_after_move.x) > 0.39 or hidden_local_after_move.z < -0.18 or hidden_local_after_move.z > 0.29:
		push_error("Player movement inside the closed wardrobe escapes its interior bounds.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	# The player must still be able to look around and toggle the flashlight while hidden.
	var hidden_yaw_before := live_player.rotation.y
	var hidden_pitch_before: float = (live_player.get("camera") as Camera3D).rotation.x
	var previous_mouse_mode := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var look_event := InputEventMouseMotion.new()
	look_event.relative = Vector2(32.0, 24.0)
	live_player.call("_unhandled_input", look_event)
	var mouse_look_worked := not is_equal_approx(hidden_yaw_before, live_player.rotation.y) and not is_equal_approx(hidden_pitch_before, (live_player.get("camera") as Camera3D).rotation.x)
	Input.mouse_mode = previous_mouse_mode
	if not mouse_look_worked:
		push_error("Mouse look is disabled while the player is hidden in the wardrobe.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var hidden_flashlight := live_player.get("flashlight") as SpotLight3D
	var hidden_flashlight_fill := live_player.get("flashlight_fill") as OmniLight3D
	var flashlight_state_before := hidden_flashlight.visible
	var flashlight_fill_state_before := hidden_flashlight_fill.visible if hidden_flashlight_fill != null else false
	# X toggles only the beam; F toggles only free-fly spectator mode.
	var flashlight_key_bound := false
	var flashlight_has_f_key := false
	if InputMap.has_action("flashlight"):
		for input_event in InputMap.action_get_events("flashlight"):
			if input_event is InputEventKey and (input_event as InputEventKey).physical_keycode == KEY_X:
				flashlight_key_bound = true
			if input_event is InputEventKey and (input_event as InputEventKey).physical_keycode == KEY_F:
				flashlight_has_f_key = true
	var spectator_key_bound := false
	if InputMap.has_action("spectator"):
		for input_event in InputMap.action_get_events("spectator"):
			if input_event is InputEventKey and (input_event as InputEventKey).physical_keycode == KEY_F:
				spectator_key_bound = true
	live_player.call("_toggle_flashlight")
	if hidden_flashlight.visible == flashlight_state_before or hidden_flashlight_fill == null or hidden_flashlight_fill.visible == flashlight_fill_state_before or not flashlight_key_bound or flashlight_has_f_key or not spectator_key_bound:
		push_error("The flashlight toggle or its X key binding is unavailable while hidden.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# Raycast each closed leaf from outside to inside. The right leaf must not be a pass-through.
	var ward_space: PhysicsDirectSpaceState3D = game_instance.get_world_3d().direct_space_state
	for leaf_index in range(1):
		var local_leaf_x := 0.0
		var ray_start: Vector3 = wardrobe_body.to_global(Vector3(local_leaf_x, 1.10, 0.66))
		var ray_end: Vector3 = wardrobe_body.to_global(Vector3(local_leaf_x, 1.10, 0.0))
		var leaf_query := PhysicsRayQueryParameters3D.create(ray_start, ray_end, 1)
		var excluded_rids: Array[RID] = [live_player.get_rid(), live_stalker.get_rid()]
		leaf_query.exclude = excluded_rids
		var leaf_hit: Dictionary = ward_space.intersect_ray(leaf_query)
		if leaf_hit.is_empty() or leaf_hit.get("collider") != wardrobe_doors[leaf_index]:
			push_error("Wardrobe door %d does not physically block the doorway." % leaf_index)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	# E while aiming at the actual door opens both leaves only. It must not teleport or push the player.
	live_player.rotation.y = PI * 0.5
	await physics_frame
	if live_player.call("get_aimed_interactable") != wardrobe_interaction:
		push_error("Aiming from inside the wardrobe does not reacquire its actual door.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var position_before_exit: Vector3 = live_player.global_position
	# Simulate a still-active cooldown: the player must be able to exit immediately.
	wardrobe_interaction.set("action_cooldown_until_msec", Time.get_ticks_msec() + 5000)
	wardrobe_interaction.call("interact", live_player)
	if bool(live_player.get("is_hidden")):
		push_error("Aimed E on wardrobe door did not release hiding mode.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if live_player.global_position.distance_to(position_before_exit) > 0.001:
		push_error("Wardrobe exit moved the player forward instead of only opening the doors.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var restored_capsule := (live_player.get("body_collision") as CollisionShape3D).shape as CapsuleShape3D
	if absf(restored_capsule.radius - 0.18) > 0.01:
		push_error("Player capsule should stay narrow until the player physically exits the wardrobe.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(0.38).timeout
	var open_angles: Array = wardrobe_interaction.get("wardrobe_open_angles")
	for door_index in range(wardrobe_doors.size()):
		var leaf_body := wardrobe_doors[door_index] as AnimatableBody3D
		if absf(leaf_body.rotation.y - float(open_angles[door_index])) > 0.03:
			push_error("Wardrobe door %d did not reopen for manual exit." % door_index)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	# After E opens the doors, the player walks out under their own control.
	Input.action_press("move_forward")
	for exit_frame in range(45):
		await physics_frame
	Input.action_release("move_forward")
	if live_player.global_position.x > 3.9:
		push_error("Player could not physically walk out after opening the wardrobe doors.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var restored_after_exit := (live_player.get("body_collision") as CollisionShape3D).shape as CapsuleShape3D
	if absf(restored_after_exit.radius - 0.32) > 0.01:
		push_error("Player capsule did not return to normal size after physically leaving the wardrobe.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_stalker.set_physics_process(true)
	live_player.set("spectator_mode", true)
	live_player.collision_layer = 0
	live_player.collision_mask = 0

	# Holding on the exact keyhole displays a proportional ring; lockpicking only unlocks.
	live_player.set("lockpick_target", keyhole)
	live_player.set("lockpick_progress", 0.5)
	game_instance.call("_process", 0.0)
	var progress_ring := game_instance.get("lockpick_ring") as Control
	var ring_progress := float(progress_ring.get("progress")) if progress_ring != null else -1.0
	var persistent_crosshair := game_instance.get("crosshair_dot") as Control
	var crosshair_root := persistent_crosshair.get_parent() as Control if persistent_crosshair != null else null
	var crosshair_layer := crosshair_root.get_parent() as CanvasLayer if crosshair_root != null else null
	var persistent_dot_style := persistent_crosshair.get_theme_stylebox("panel") as StyleBoxFlat if persistent_crosshair is Panel else null
	if persistent_crosshair == null or not persistent_crosshair.visible or crosshair_layer == null or crosshair_layer.layer != 127 or crosshair_layer.process_mode != Node.PROCESS_MODE_ALWAYS or crosshair_root.process_mode != Node.PROCESS_MODE_ALWAYS or not (persistent_crosshair is Panel) or persistent_dot_style == null or persistent_dot_style.corner_radius_top_left < 2 or persistent_dot_style.corner_radius_bottom_right < 2:
		push_error("The small centre aiming dot must be circular and stay visible on its dedicated top-level CanvasLayer.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if progress_ring == null or not progress_ring.visible or absf(ring_progress - 0.5) > 0.01:
		push_error("Lockpick circular progress ring did not reflect the held-button progress.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_player.set("lockpick_target", null)
	live_player.set("lockpick_progress", 0.0)
	live_player.set("is_hidden", true)
	live_player.set("hidden_from", wardrobe_interaction)
	game_instance.call("_process", 0.0)
	var hidden_crosshair_ring := game_instance.get("crosshair_ring") as Control
	if not persistent_crosshair.visible or hidden_crosshair_ring == null or not hidden_crosshair_ring.visible or live_player.call("get_aimed_interactable") != wardrobe_interaction or str(live_player.call("get_interaction_prompt")).is_empty():
		push_error("The circular reticle and wardrobe exit target must be active immediately while hiding, without pressing E.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_player.set("is_hidden", false)
	live_player.set("hidden_from", null)
	game_instance.call("_process", 0.0)
	if not persistent_crosshair.visible:
		push_error("The centre dot disappeared when the player was not aiming at an interactable.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# An E press on a locked door rattles it but must not open it or disable its collider.
	door_interaction.call("interact", live_player)
	if bool(door_interaction.get("door_open")):
		push_error("Locked cell door opened before its lock was picked.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(0.24).timeout
	if bool(door_interaction.get("door_animating")) or bool(door_interaction.get("door_open")) or door_shape.disabled:
		push_error("Locked door rattle changed the lock state or disabled collision.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_player.add_item("lockpick", "Отмычка")
	var held_item_anchor := live_player.get("held_item_anchor") as Node3D
	var held_flashlight_model := live_player.get("flashlight_model") as Node3D
	var held_flashlight_beam := live_player.get("flashlight") as SpotLight3D
	var flashlight_fill := live_player.get("flashlight_fill") as OmniLight3D
	var camera_for_flashlight := live_player.get("camera") as Camera3D
	var beam_forward := -held_flashlight_beam.global_basis.z.normalized() if held_flashlight_beam != null else Vector3.ZERO
	var camera_forward := -camera_for_flashlight.global_basis.z.normalized() if camera_for_flashlight != null else Vector3.ZERO
	if held_item_anchor == null or held_item_anchor.position.x < 0.40 or held_item_anchor.position.y > -0.26 or held_item_anchor.position.z > -0.68 or held_item_anchor.rotation.z > deg_to_rad(-20.0) or held_flashlight_model == null or held_flashlight_model.position.x > -0.53 or held_flashlight_model.position.y > -0.43 or absf(held_flashlight_model.scale.x - 0.10) > 0.005 or held_flashlight_beam == null or held_flashlight_beam.position.x > -0.50 or held_flashlight_beam.position.distance_to(Vector3(-0.524, -0.405, -0.571)) > 0.01 or absf(held_flashlight_beam.spot_range - 9.0) > 0.01 or absf(held_flashlight_beam.spot_angle - 40.0) > 0.01 or absf(held_flashlight_beam.light_energy - 3.2) > 0.01 or absf(held_flashlight_beam.spot_attenuation - 0.85) > 0.01 or beam_forward.dot(camera_forward) < 0.97 or flashlight_fill == null or absf(flashlight_fill.omni_range - 1.35) > 0.01 or absf(flashlight_fill.light_energy - 0.32) > 0.01:
		push_error("The flashlight must be smaller and partly cropped at lower-left, its beam narrow, and held items angled in the lower-right.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var flashlight_visual := live_player.get("flashlight_model") as Node3D
	var flashlight_beam := live_player.get("flashlight") as SpotLight3D
	if flashlight_visual == null or flashlight_visual.position.x >= 0.0 or flashlight_beam == null or flashlight_beam.position.x >= 0.0:
		push_error("The flashlight must remain on the player's left side while ordinary items use the right hand.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var held_pick_visual := live_player.get("held_item_visual") as Node3D
	if held_pick_visual == null:
		push_error("The held lockpick visual was not created.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var held_pick_meshes: Array[Node] = held_pick_visual.find_children("*", "MeshInstance3D", true, false)
	for held_mesh_node in held_pick_meshes:
		if (held_mesh_node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			push_error("Held items must not cast flashlight shadows.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return
	keyhole.call("complete_lockpick", live_player)
	if not bool(keyhole.get("already_used")) or not bool(door_interaction.get("already_used")) or bool(door_interaction.get("door_open")):
		push_error("Lockpick did not unlock the door without automatically opening it.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	if live_player.has_item("lockpick") or door_shape.disabled:
		push_error("Lockpick was not consumed or the unlocked door lost its collision.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(1.05).timeout
	door_interaction.call("interact", live_player)
	await create_timer(1.05).timeout
	if not bool(door_interaction.get("door_open")) or door_shape.disabled or absf(float((door_interaction.get("door_visual") as Node3D).rotation.y) - deg_to_rad(92.0)) > 0.05:
		push_error("Unlocked door did not swing from its visible left hinges in the mirrored direction.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	door_interaction.call("interact", live_player)
	await create_timer(1.05).timeout
	if bool(door_interaction.get("door_open")) or door_shape.disabled:
		push_error("Unlocked door did not close with E while retaining collision.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# Spectator is fully non-interactive to the Stalker and has no collision layer.
	if bool(live_stalker.call("_can_see_target")):
		push_error("Stalker can see the player in spectator mode.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var old_state := str(live_stalker.get("state"))
	live_stalker.call("hear_noise", live_player.global_position, 100.0)
	if str(live_stalker.get("state")) != old_state:
		push_error("Stalker reacted to spectator-mode noise.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# Spectator mode can pick up items with E, but remains invisible to the Stalker.
	live_player.global_position = Vector3(0.0, 0.03, 1.8)
	live_player.rotation.y = 0.0
	live_player.set("pitch", 0.0)
	(live_player.get("camera") as Camera3D).rotation = Vector3.ZERO
	var spectator_item := Area3D.new()
	spectator_item.set_script(load("res://scripts/interactable.gd"))
	spectator_item.name = "SpectatorPickupRegressionItem"
	spectator_item.collision_layer = 2
	spectator_item.collision_mask = 0
	spectator_item.set("kind", "item")
	spectator_item.set("item_id", "lockpick")
	spectator_item.set("title", "Отмычка для теста")
	spectator_item.set("game_manager", game_instance)
	var spectator_item_shape := CollisionShape3D.new()
	var spectator_item_box := BoxShape3D.new()
	spectator_item_box.size = Vector3(0.28, 0.20, 0.16)
	spectator_item_shape.shape = spectator_item_box
	spectator_item.add_child(spectator_item_shape)
	spectator_item.position = live_player.global_position + Vector3(0.0, 1.62, -0.85)
	game_instance.add_child(spectator_item)
	if live_player.call("get_aimed_interactable") != spectator_item:
		push_error("Spectator interaction ray did not resolve the item under the crosshair.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_player.call("_try_interact_spectator")
	if not live_player.has_item("lockpick"):
		push_error("Spectator mode could not pick up an item with E.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# A normal Q-drop must fall vertically onto a real solid surface at its current X/Z.
	live_player.set("spectator_mode", false)
	live_player.set("is_hidden", false)
	live_player.set("capture_locked", false)
	live_player.set_physics_process(false)
	live_player.collision_layer = 1
	live_player.collision_mask = 1
	var drop_player_shape := live_player.get("body_collision") as CollisionShape3D
	if drop_player_shape != null:
		drop_player_shape.disabled = false
	live_player.global_position = Vector3(0.0, 0.03, 1.8)
	live_player.rotation = Vector3.ZERO
	live_stalker.set_physics_process(false)
	var drop_platform := StaticBody3D.new()
	drop_platform.name = "DroppedItemRegressionPlatform"
	drop_platform.collision_layer = 1
	drop_platform.collision_mask = 1
	drop_platform.position = Vector3(0.58, 0.60, 0.92)
	var drop_platform_shape := CollisionShape3D.new()
	var drop_platform_box := BoxShape3D.new()
	drop_platform_box.size = Vector3(0.8, 0.20, 0.8)
	drop_platform_shape.shape = drop_platform_box
	drop_platform.add_child(drop_platform_shape)
	game_instance.add_child(drop_platform)
	live_player.call("add_item", "lockpick", "Контрольный сброс на платформу")
	var held_anchor_for_drop := live_player.get("held_item_anchor") as Node3D
	var expected_hand_drop_origin := held_anchor_for_drop.global_position
	var replaced_item_body: RigidBody3D = null
	for previous_drop in get_nodes_in_group("dropped_item_physics"):
		if previous_drop is RigidBody3D and str(previous_drop.get_meta("dropped_item_title", "")) == "Отмычка для теста":
			replaced_item_body = previous_drop as RigidBody3D
	if replaced_item_body == null or Vector2(
		replaced_item_body.global_position.x - expected_hand_drop_origin.x,
		replaced_item_body.global_position.z - expected_hand_drop_origin.z
	).length() < 0.20:
		push_error("Replacing a held item must drop the previous item clear of the new hand item.")
		await _cleanup_collision_test(replaced_item_body, game_instance)
		quit(1)
		return
	var normal_drop_ok: bool = live_player.call("_drop_held_item", false, false)
	var normal_drop_body: RigidBody3D = null
	for dropped_node in get_nodes_in_group("dropped_item_physics"):
		if dropped_node is RigidBody3D and str(dropped_node.get_meta("dropped_item_title", "")) == "Контрольный сброс на платформу":
			normal_drop_body = dropped_node as RigidBody3D
	if not normal_drop_ok or normal_drop_body == null:
		push_error("A normal Q-drop did not create its physical rigid body.")
		await _cleanup_collision_test(normal_drop_body, game_instance)
		quit(1)
		return
	var initial_drop_position: Vector3 = normal_drop_body.get_meta("drop_initial_position", Vector3.ZERO)
	if Vector2(normal_drop_body.linear_velocity.x, normal_drop_body.linear_velocity.z).length() > 0.02 or normal_drop_body.linear_velocity.y > 0.02 or initial_drop_position.distance_to(expected_hand_drop_origin) > 0.08:
		push_error("A normal item drop must start at the visible right-hand anchor without a forward/upward impulse.")
		await _cleanup_collision_test(normal_drop_body, game_instance)
		quit(1)
		return
	for normal_drop_frame in range(240):
		if not is_instance_valid(normal_drop_body) or normal_drop_body.sleeping:
			break
		await physics_frame
	var platform_top_world := drop_platform.to_global(Vector3(0.0, drop_platform_box.size.y * 0.5, 0.0))
	var platform_center_world := drop_platform.global_position
	var expected_platform_landing_y := platform_top_world.y + 0.05 * 0.5 + 0.015
	var colliding_bodies := normal_drop_body.get_colliding_bodies() if is_instance_valid(normal_drop_body) else []
	var drop_touches_test_platform := colliding_bodies.has(drop_platform)
	var collides_with_another_dropped_item := false
	for contact_body in colliding_bodies:
		if contact_body is RigidBody3D and contact_body != normal_drop_body and contact_body.name == "DroppedItemPhysics":
			collides_with_another_dropped_item = true
	var diagnostic_colliders: Array[String] = []
	for diagnostic_collider in colliding_bodies:
		diagnostic_colliders.append(str(diagnostic_collider.name))
	var drop_shape_description := "missing"
	var drop_direct_children: Array[String] = []
	if is_instance_valid(normal_drop_body):
		for drop_child in normal_drop_body.get_children():
			drop_direct_children.append("%s:%s" % [str(drop_child.name), str(drop_child.get_class())])
		var drop_shape_nodes := normal_drop_body.find_children("*", "CollisionShape3D", true, false)
		var drop_shape_descriptions: Array[String] = []
		for drop_shape_variant in drop_shape_nodes:
			var drop_shape_node := drop_shape_variant as CollisionShape3D
			if drop_shape_node == null:
				continue
			var shape_size_description := str(drop_shape_node.shape.get_class()) if drop_shape_node.shape != null else "no-shape"
			if drop_shape_node.shape is BoxShape3D:
				shape_size_description = str((drop_shape_node.shape as BoxShape3D).size)
			drop_shape_descriptions.append("name=%s parent=%s shape=%s local=%s world=%s scale=%s disabled=%s" % [
				str(drop_shape_node.name),
				str(drop_shape_node.get_parent().name if drop_shape_node.get_parent() != null else "none"),
				shape_size_description,
				str(drop_shape_node.position),
				str(drop_shape_node.global_position),
				str(drop_shape_node.global_basis.get_scale()),
				str(drop_shape_node.disabled)
			])
		if not drop_shape_descriptions.is_empty():
			drop_shape_description = "; ".join(drop_shape_descriptions)
	var platform_shape_description := "missing"
	if drop_platform_shape != null and drop_platform_shape.shape is BoxShape3D:
		platform_shape_description = "size=%s local=%s world=%s global_scale=%s" % [
			str((drop_platform_shape.shape as BoxShape3D).size),
			str(drop_platform_shape.position),
			str(drop_platform_shape.global_position),
			str(drop_platform_shape.global_basis.get_scale())
		]
	var physics_server_transform := Transform3D.IDENTITY
	var physics_server_velocity := Vector3.ZERO
	var platform_physics_transform := Transform3D.IDENTITY
	if is_instance_valid(normal_drop_body):
		physics_server_transform = PhysicsServer3D.body_get_state(normal_drop_body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
		physics_server_velocity = PhysicsServer3D.body_get_state(normal_drop_body.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	platform_physics_transform = PhysicsServer3D.body_get_state(drop_platform.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
	print("NORMAL_DROP_DIAGNOSTIC node_position=", normal_drop_body.global_position if is_instance_valid(normal_drop_body) else Vector3.ZERO, " physics_position=", physics_server_transform.origin, " node_velocity=", normal_drop_body.linear_velocity if is_instance_valid(normal_drop_body) else Vector3.ZERO, " physics_velocity=", physics_server_velocity, " contacts=", normal_drop_body.get_contact_count() if is_instance_valid(normal_drop_body) else -1, " colliders=", diagnostic_colliders, " freeze=", normal_drop_body.freeze if is_instance_valid(normal_drop_body) else true, " drop_children=", drop_direct_children, " drop_shapes=", drop_shape_description, " platform_shape=", platform_shape_description, " platform_node_position=", drop_platform.global_position, " platform_physics_position=", platform_physics_transform.origin, " platform_world_top=", platform_top_world, " expected_y=", expected_platform_landing_y)
	var drop_platform_half_extents := drop_platform_box.size * 0.5
	var drop_inside_platform_bounds := (
		absf(normal_drop_body.global_position.x - platform_center_world.x) <= drop_platform_half_extents.x - 0.07
		and absf(normal_drop_body.global_position.z - platform_center_world.z) <= drop_platform_half_extents.z - 0.07
	)
	if not is_instance_valid(normal_drop_body) or not normal_drop_body.sleeping or not bool(normal_drop_body.get_meta("settled_on_surface", false)) or not drop_touches_test_platform or collides_with_another_dropped_item or absf(normal_drop_body.global_position.x - initial_drop_position.x) > 0.10 or absf(normal_drop_body.global_position.z - initial_drop_position.z) > 0.10 or not drop_inside_platform_bounds or absf(normal_drop_body.global_position.y - expected_platform_landing_y) > 0.08:
		push_error("A dropped item must physically settle on the solid platform inside its surface bounds, retaining its spawn X/Z instead of teleporting to the floor.")
		await _cleanup_collision_test(normal_drop_body, game_instance)
		quit(1)
		return
	normal_drop_body.queue_free()
	var recovery_probe := RigidBody3D.new()
	recovery_probe.name = "DroppedItemRecoveryProbe"
	recovery_probe.position = Vector3(drop_platform.position.x, -0.25, drop_platform.position.z)
	recovery_probe.set_meta("item_half_height", 0.025)
	game_instance.add_child(recovery_probe)
	game_instance.call("_recover_dropped_item_to_surface", recovery_probe)
	var recovered_probe_position := recovery_probe.global_position
	if recovered_probe_position.y > 0.06 or absf(recovered_probe_position.x - drop_platform.position.x) > 0.01 or absf(recovered_probe_position.z - drop_platform.position.z) > 0.01:
		push_error("Emergency item recovery must never teleport a fallen item up onto an overhead platform.")
		await _cleanup_collision_test(recovery_probe, game_instance)
		quit(1)
		return
	recovery_probe.queue_free()
	drop_platform.queue_free()
	await physics_frame
	await physics_frame
	live_player.call("add_item", "lockpick", "Отмычка для теста")

	# A hidden drop starts inside the wardrobe and lands on its real floor.
	live_player.set("spectator_mode", false)
	live_player.set("is_hidden", true)
	live_player.set("hidden_from", wardrobe_interaction)
	live_player.global_position = wardrobe_body.to_global(Vector3(0.0, 0.03, 0.04))
	wardrobe_interaction.set_meta("entry_was_seen", false)
	wardrobe_interaction.set("wardrobe_open", false)
	var hidden_dropped: bool = live_player.call("_drop_held_item", false, false)
	var hidden_drop_body: RigidBody3D = null
	for dropped_node in get_nodes_in_group("dropped_item_physics"):
		if dropped_node is RigidBody3D and str(dropped_node.get_meta("dropped_item_title", "")) == "Отмычка для теста":
			hidden_drop_body = dropped_node as RigidBody3D
	if not hidden_dropped or hidden_drop_body == null or absf(hidden_drop_body.global_position.x - wardrobe_body.global_position.x) > 0.8 or absf(hidden_drop_body.global_position.z - wardrobe_body.global_position.z) > 0.8:
		push_error("A hidden player must drop items inside the wardrobe instead of through a wall.")
		await _cleanup_collision_test(hidden_drop_body, game_instance)
		quit(1)
		return
	for hidden_drop_frame in range(120):
		if not is_instance_valid(hidden_drop_body) or hidden_drop_body.sleeping:
			break
		await physics_frame
	if not is_instance_valid(hidden_drop_body) or not hidden_drop_body.sleeping or hidden_drop_body.global_position.y < -0.01 or not bool(hidden_drop_body.get_meta("settled_on_surface", false)):
		push_error("An item dropped inside the wardrobe fell through its floor or failed to settle.")
		await _cleanup_collision_test(hidden_drop_body, game_instance)
		quit(1)
		return

	# Noise inside a closed, previously unseen wardrobe must reveal it to the Stalker.
	live_stalker.set_physics_process(false)
	live_stalker.global_position = wardrobe_interaction.global_position + Vector3(0.0, 0.0, 1.5)
	live_stalker.set("state", "patrol")
	live_stalker.call("hear_noise", hidden_drop_body.global_position, 8.0)
	if not live_stalker.get("heard_hidden_wardrobe_noise"):
		push_error("Stalker did not associate a sound emitted inside the wardrobe with its hiding place.")
		await _cleanup_collision_test(hidden_drop_body, game_instance)
		quit(1)
		return
	live_stalker.call("_physics_process", 0.016)
	if not bool(wardrobe_interaction.get("wardrobe_open")):
		push_error("Stalker did not open a wardrobe after hearing an item dropped inside it.")
		await _cleanup_collision_test(hidden_drop_body, game_instance)
		quit(1)
		return

	var reticle_layer := game_instance.get("crosshair_canvas_layer") as CanvasLayer
	var reticle_dot := reticle_layer.get_node_or_null("CrosshairRoot/CrosshairDot") as Control if reticle_layer != null else null
	var reticle_outline := reticle_layer.get_node_or_null("CrosshairRoot/CrosshairDotOutline") as Control if reticle_layer != null else null
	game_instance.call("_show_pause")
	var reticle_hidden_during_pause := reticle_layer != null and not reticle_layer.visible and reticle_dot != null and reticle_outline != null and not reticle_dot.is_visible_in_tree() and not reticle_outline.is_visible_in_tree()
	game_instance.call("_resume_game")
	if not reticle_hidden_during_pause or reticle_layer == null or not reticle_layer.visible or reticle_dot == null or not reticle_dot.is_visible_in_tree():
		push_error("The crosshair dot and dark outline must disappear in pause and return after resume.")
		await _cleanup_collision_test(hidden_drop_body, game_instance)
		quit(1)
		return
	await _cleanup_collision_test(hidden_drop_body, game_instance)
	print("Prison-cell validation passed: wall recovery, 44 cm Stalker collision, widened flat door without square plates, narrow cropped flashlight, diagonal held items, pause reticle, four drawers and interactions.")
	quit(0)

func _find_door_area(door_title: String) -> Area3D:
	for node in get_nodes_in_group("interactable_door"):
		if node is Area3D and str(node.get_meta("door_title", "")) == door_title:
			return node as Area3D
	return null

func _test_imported_models() -> bool:
	var asset_paths: Array[String] = [
		"res://assets/models/user_antagonist.glb",
		"res://assets/models/antagonist_machete.glb",
		"res://assets/models/user_prison_door.glb",
		"res://assets/models/user_prison_bed.glb",
		"res://assets/models/user_toilet.glb",
		"res://assets/models/user_sink.glb",
		"res://assets/models/user_wardrobe_body.glb",
		"res://assets/models/user_wardrobe_door.glb",
		"res://assets/models/user_drawer_cabinet_body.glb",
		"res://assets/models/user_drawer.glb",
		"res://assets/models/user_lockpick.glb",
		"res://assets/models/furniture_desk.glb",
		"res://assets/models/furniture_bookcase.glb",
		"res://assets/models/furniture_chair.glb",
		"res://assets/models/furniture_box.glb",
		"res://assets/models/furniture_radio.glb",
		"res://assets/models/furniture_wall_lamp.glb",
		"res://assets/models/furniture_books.glb",
		"res://assets/models/archive_keycard.glb",
		"res://assets/models/prison_bed.glb",
		"res://assets/models/prison_toilet.glb",
		"res://assets/models/prison_sink.glb",
		"res://assets/models/prison_cell_wall.glb",
		"res://assets/models/prison_cell_door.glb",
		"res://assets/models/prison_toilet_sink.glb",
		"res://assets/models/prison_wardrobe.glb",
		"res://assets/models/prison_drawer_chest.glb",
		"res://assets/models/haunted_portrait.glb",
		"res://assets/models/louvered_utility_door.glb",
		"res://assets/models/old_wardrobe.glb",
	]
	for asset_path in asset_paths:
		var packed_scene := load(asset_path) as PackedScene
		if packed_scene == null:
			push_error("Imported GLB could not be loaded: " + asset_path)
			return false


	var stalker_scene := load("res://assets/models/user_antagonist.glb") as PackedScene
	var stalker_model := stalker_scene.instantiate() as Node3D
	var animation_nodes: Array[Node] = stalker_model.find_children("*", "AnimationPlayer", true, false)
	if animation_nodes.is_empty() or stalker_model.find_children("*", "Skeleton3D", true, false).is_empty():
		push_error("The supplied antagonist has no imported Skeleton3D/AnimationPlayer rig.")
		stalker_model.free()
		return false
	var animation_player := animation_nodes[0] as AnimationPlayer
	var imported_animations: Array[String] = []
	for animation_name in animation_player.get_animation_list():
		imported_animations.append(str(animation_name).to_lower())
	for animation_name in ["idle", "walk", "run", "attack"]:
		var animation_found := false
		for imported_animation in imported_animations:
			if imported_animation.ends_with(animation_name):
				animation_found = true
				break
		if not animation_found:
			push_error("The supplied antagonist is missing the %s animation." % animation_name)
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
	if str(door.call("get_prompt", test_player)) != "E — открыть: Кладовая (сначала вскрой замок отмычкой)":
		push_error("Locked door prompt test failed.")
		return false
	if bool(door.call("can_stalker_open")):
		push_error("The normal Stalker door action must still respect the player's key lock.")
		return false
	if door.has_method("force_open_for_stalker"):
		push_error("Locked prison doors must not expose a force-open action to the Stalker.")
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
	if not noises.is_empty():
		push_error("Replacing the held item emitted noise before it hit a surface.")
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
	if not noises.is_empty():
		push_error("Q drop emitted noise before physical impact.")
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
