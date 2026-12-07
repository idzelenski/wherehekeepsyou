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
	if not _test_held_item_handling():
		quit(1)
		return
	print("All GDScript files loaded; user models, six independent drawers, wardrobe look/flashlight, full-size props and animations passed.")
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

	# Only the prison cell is allowed in this phase.
	var required_nodes := ["CellFloor", "CellCeiling", "CellWestWall", "CellEastWall", "CellSouthWall", "PrisonCellDoor", "PrisonWardrobe", "SixRandomizedDrawers", "BedCollision", "ToiletCollisionBody", "SinkCollisionBody", "PrisonWardrobe/WardrobeShellCollision", "WardrobeDoorInteraction", "PrisonCellDoor/PrisonDoorInteraction", "CellDoorJambLeft", "CellDoorJambRight", "CellNorthPlasterLeft", "CellNorthPlasterRight", "CellWestPlaster", "CellEastPlaster"]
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

	for model_path in ["res://assets/models/user_antagonist.glb", "res://assets/models/user_prison_bed.glb", "res://assets/models/user_toilet.glb", "res://assets/models/user_sink.glb", "res://assets/models/user_wardrobe_body.glb", "res://assets/models/user_wardrobe_door.glb", "res://assets/models/user_drawer_cabinet_body.glb", "res://assets/models/user_drawer.glb", "res://assets/models/user_lockpick.glb", "res://assets/models/prison_cell_wall.glb", "res://assets/models/prison_cell_door.glb", "res://assets/models/haunted_portrait.glb"]:
		if not ResourceLoader.exists(model_path) or load(model_path) == null:
			push_error("Imported prison prop is missing or invalid: " + model_path)
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	var drawers := get_nodes_in_group("prison_drawer")
	if drawers.size() != 6:
		push_error("Prison room must contain exactly six searchable drawers.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var lockpick_drawers := 0
	for drawer in drawers:
		if bool(drawer.get("drawer_contains_lockpick")):
			lockpick_drawers += 1
	if lockpick_drawers != 1:
		push_error("Exactly one of the six drawers must contain the lockpick.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	for drawer in drawers:
		var drawer_body := drawer.get("drawer_visual") as Node3D
		if not (drawer_body is AnimatableBody3D) or drawer_body.find_children("*", "CollisionShape3D", true, false).is_empty():
			push_error("Every moving drawer must have its own solid AnimatableBody3D collision.")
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
	if door_shape == null or door_shape.disabled:
		push_error("The locked door must keep its physical collision enabled.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# Both plaster panels must overlap the imported steel-door bounds slightly; no daylight slit.
	var door_mesh := game_instance.get_node("PrisonCellDoor").find_child("Cell_Door", true, false) as MeshInstance3D
	var north_left := game_instance.get_node("CellNorthPlasterLeft") as MeshInstance3D
	var north_right := game_instance.get_node("CellNorthPlasterRight") as MeshInstance3D
	if door_mesh == null or north_left == null or north_right == null:
		push_error("The steel door or its adjacent wall panels are missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var door_bounds: AABB = door_mesh.global_transform * door_mesh.get_aabb()
	if door_bounds.position.y < -0.01 or door_bounds.end.y > 2.60:
		push_error("Imported steel door extends beyond the 2.60 m wall opening.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var left_wall_bounds: = north_left.global_transform * north_left.get_aabb()
	var right_wall_bounds: AABB = north_right.global_transform * north_right.get_aabb()
	var left_overlap := left_wall_bounds.intersection(door_bounds)
	var right_overlap := right_wall_bounds.intersection(door_bounds)
	if left_overlap.size.x < 0.02 or right_overlap.size.x < 0.02:
		push_error("A visible gap remains between the steel door frame and the north wall.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var wardrobe_interaction := game_instance.get_node_or_null("WardrobeDoorInteraction") as Area3D
	if wardrobe_interaction == null or wardrobe_interaction.get("wardrobe_body") == null:
		push_error("Single-door wardrobe interaction is missing.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var wardrobe_body := wardrobe_interaction.get("wardrobe_body") as Node3D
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

	var chest_model := game_instance.get_node_or_null("SixRandomizedDrawers") as StaticBody3D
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


	# The cell must remain genuinely dim; no broad ambient wash or bright ceiling lamp.
	var prison_environments: Array = get_nodes_in_group("prison_world_environment")
	if prison_environments.size() != 1:
		push_error("Prison cell must have exactly one tagged WorldEnvironment.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var world_environment := prison_environments[0] as WorldEnvironment
	print("PRISON_AMBIENT_ENERGY ", world_environment.environment.ambient_light_energy)
	if world_environment.environment.ambient_light_energy > 0.20:
		push_error("Prison cell ambient light is too bright for the intended horror mood.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var ceiling_lights := game_instance.find_children("*", "OmniLight3D", true, false)
	for ceiling_light in ceiling_lights:
		if ceiling_light.light_energy > 0.30:
			push_error("A prison-cell light exceeds the intended low-light atmosphere.")
			await _cleanup_collision_test(null, game_instance)
			quit(1)
			return

	# Only one wall may use the barred-window module; all other walls are textured plaster.
	var windowed_walls: Array = get_nodes_in_group("single_barred_window_wall")
	if windowed_walls.size() != 1 or str(windowed_walls[0].name) != "CellWindowWallOppositeDoor":
		push_error("There must be exactly one barred window, on the wall opposite the entrance.")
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
	if live_player.global_position.distance_to(Vector3(0.0, 0.03, 2.2)) > 0.2:
		push_error("Player spawn is not inside the prison cell.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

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
	await create_timer(0.42).timeout
	if drawer_pivot.position.distance_to(drawer_closed + Vector3(0.0, 0.0, 0.34)) > 0.025:
		push_error("Imported drawer assembly did not slide out to its open position.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	test_drawer.call("interact", live_player)
	await create_timer(0.42).timeout
	if bool(test_drawer.get("opened")) or drawer_pivot.position.distance_to(drawer_closed) > 0.025:
		push_error("Drawer did not slide back to its closed position.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return

	# Open the wardrobe, then line the test character up directly with the actual door opening.
	live_player.global_position = Vector3(3.0, 0.03, 0.55)
	live_player.velocity = Vector3.ZERO
	live_player.rotation.y = -PI * 0.5
	live_stalker.set_physics_process(false)
	live_player.set("spectator_mode", false)
	live_player.collision_layer = 1
	live_player.collision_mask = 1
	wardrobe_interaction.call("interact", live_player)
	print("WARDROBE CLEARANCE IMMEDIATE radius=", ((live_player.get("body_collision") as CollisionShape3D).shape as CapsuleShape3D).radius, " spot_valid=", is_instance_valid(live_player.get("wardrobe_entry_clearance_spot")), " hidden=", live_player.get("is_hidden"))
	if not bool(wardrobe_interaction.get("wardrobe_open")) or bool(live_player.get("is_hidden")):
		push_error("Wardrobe auto-hid the player instead of opening its doors first.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(0.38).timeout
	print("WARDROBE CLEARANCE AFTER TIMER radius=", ((live_player.get("body_collision") as CollisionShape3D).shape as CapsuleShape3D).radius, " spot_valid=", is_instance_valid(live_player.get("wardrobe_entry_clearance_spot")))
	print("WARDROBE DOOR ANGLE=", (wardrobe_doors[0] as Node3D).rotation.y)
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
	print("WARDROBE ENTRY DEBUG start=", entry_position, " end=", live_player.global_position, " local=", entry_local_position, " delta=", live_player.global_position.distance_to(entry_position))
	for collision_index in range(live_player.get_slide_collision_count()):
		var entry_collision := live_player.get_slide_collision(collision_index)
		var entry_collider := entry_collision.get_collider() as Node
		print("WARDROBE ENTRY BLOCKER=", entry_collider.get_path() if is_instance_valid(entry_collider) else "freed", " hit=", entry_collision.get_position(), " normal=", entry_collision.get_normal())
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
	wardrobe_interaction.call("interact", live_player)
	if not bool(live_player.get("is_hidden")) or bool(wardrobe_interaction.get("wardrobe_open")):
		push_error("The wardrobe could not close after the player physically entered.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	await create_timer(0.42).timeout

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
	var look_event := InputEventMouseMotion.new()
	look_event.relative = Vector2(32.0, 24.0)
	live_player.call("_unhandled_input", look_event)
	if is_equal_approx(hidden_yaw_before, live_player.rotation.y) or is_equal_approx(hidden_pitch_before, live_player.get("camera").rotation.x):
		push_error("Mouse look is disabled while the player is hidden in the wardrobe.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	var hidden_flashlight := live_player.get("flashlight") as SpotLight3D
	var flashlight_state_before := hidden_flashlight.visible
	Input.action_press("flashlight")
	live_player.call("_physics_process", 0.016)
	Input.action_release("flashlight")
	if hidden_flashlight.visible == flashlight_state_before:
		push_error("The flashlight cannot be toggled while the player is hidden in the wardrobe.")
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
	if absf(restored_after_exit.radius - 0.36) > 0.01:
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
	if progress_ring == null or not progress_ring.visible or absf(ring_progress - 0.5) > 0.01:
		push_error("Lockpick circular progress ring did not reflect the held-button progress.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	live_player.set("lockpick_target", null)
	live_player.set("lockpick_progress", 0.0)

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
	door_interaction.call("interact", live_player)
	await create_timer(0.82).timeout
	if not bool(door_interaction.get("door_open")) or door_shape.disabled:
		push_error("Unlocked door did not open with E while retaining collision.")
		await _cleanup_collision_test(null, game_instance)
		quit(1)
		return
	door_interaction.call("interact", live_player)
	await create_timer(0.82).timeout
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

	await _cleanup_collision_test(null, game_instance)
	print("Prison-cell validation passed: one cell, six independent drawers, single-door wardrobe look/flashlight, full-size user props, animated antagonist, lockpick and door collisions.")
	quit(0)

func _find_door_area(door_title: String) -> Area3D:
	for node in get_nodes_in_group("interactable_door"):
		if node is Area3D and str(node.get_meta("door_title", "")) == door_title:
			return node as Area3D
	return null

func _test_imported_models() -> bool:
	var asset_paths: Array[String] = [
		"res://assets/models/user_antagonist.glb",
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
