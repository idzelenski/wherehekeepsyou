extends CharacterBody3D

var target
var game_manager
var patrol_points: Array[Vector3] = [Vector3(0, 0, -8.5), Vector3(0, 0, -4.5), Vector3(0, 0, 1.0)]
var patrol_index := 0
var state := "patrol"
var last_known_position := Vector3.ZERO
var search_time := 0.0
var gravity := 9.8
var base_speed := 2.6
var vision_distance := 12.0
var acceleration := 3.0
var turn_rate := 3.0
var chase_lost_sight_time := 0.0
const CHASE_MEMORY_SECONDS := 4.5
var visual_model: Node3D
var visual_animation_player: AnimationPlayer
var current_visual_animation := ""
var navigation_grid: AStarGrid2D = AStarGrid2D.new()
var navigation_ready: bool = false
var navigation_refresh_timer: float = 0.0
const NAV_CELLS_X: int = 18
const NAV_CELLS_Z: int = 16
const NAV_CELL_SIZE: float = 0.62
const NAV_OFFSET_X: float = -5.6
const NAV_OFFSET_Z: float = -4.8
const STALKER_COLLISION_RADIUS: float = 0.44
const STALKER_COLLISION_HEIGHT: float = 2.1
var door_pause_timer: float = 0.0
var capture_in_progress: bool = false
var stationary_elapsed: float = 0.0
var stationary_check_position: Vector3 = Vector3.ZERO
var temporary_patrol_destination: Vector3 = Vector3.ZERO
var temporary_patrol_active: bool = false
var heard_hidden_wardrobe_noise: bool = false
var wardrobe_inspection_active: bool = false

func _target_is_hidden() -> bool:
	if not is_instance_valid(target):
		return false
	for property_info in target.get_property_list():
		if str(property_info.get("name", "")) == "is_hidden":
			return target.get("is_hidden") == true
	return false

func set_visual_model(model: Node3D) -> void:
	visual_model = model
	var animation_nodes: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	if not animation_nodes.is_empty():
		visual_animation_player = animation_nodes[0] as AnimationPlayer
		for animation_name in visual_animation_player.get_animation_list():
			var animation := visual_animation_player.get_animation(animation_name)
			if animation == null:
				continue
			var normalized_name := str(animation_name).to_lower()
			if normalized_name.ends_with("idle") or normalized_name.ends_with("walk") or normalized_name.ends_with("run"):
				animation.loop_mode = Animation.LOOP_LINEAR
		_strip_attack_head_chest_tracks()
	_update_visual_animation("idle")

func _strip_attack_head_chest_tracks() -> void:
	if not is_instance_valid(visual_animation_player):
		return
	for animation_name in visual_animation_player.get_animation_list():
		if not str(animation_name).to_lower().ends_with("attack"):
			continue
		var source_animation := visual_animation_player.get_animation(animation_name)
		if source_animation == null:
			continue
		var cleaned_animation := source_animation.duplicate() as Animation
		var changed := false
		for track_index in range(cleaned_animation.get_track_count() - 1, -1, -1):
			var track_path := str(cleaned_animation.track_get_path(track_index))
			if track_path.contains("Head") or track_path.contains("Chest"):
				cleaned_animation.remove_track(track_index)
				changed = true
		if changed:
			var animation_key := str(animation_name)
			var library_separator := animation_key.find("/")
			var library_name := ""
			var local_animation_name := animation_key
			if library_separator >= 0:
				library_name = animation_key.substr(0, library_separator)
				local_animation_name = animation_key.substr(library_separator + 1)
			var animation_library: AnimationLibrary = visual_animation_player.get_animation_library(library_name)
			if animation_library == null:
				push_error("Could not find AnimationLibrary for Attack clip: " + animation_key)
				continue
			animation_library.remove_animation(local_animation_name)
			var add_result := animation_library.add_animation(local_animation_name, cleaned_animation)
			if add_result != OK:
				push_error("Could not replace cleaned Attack clip: " + animation_key)


func _begin_attack_and_capture() -> void:
	if capture_in_progress:
		return
	capture_in_progress = true
	velocity = Vector3.ZERO
	_update_visual_animation("attack")
	_reset_attack_face_pose()
	if is_instance_valid(game_manager) and game_manager.has_method("begin_jumpscare"):
		game_manager.begin_jumpscare(target)
	# Match the Granny-style capture beat: face-to-face close-up, weapon wind-up,
	# downward strike, then the player's impact/fall. Do not drop the camera early.
	await get_tree().create_timer(0.64).timeout
	if is_instance_valid(target) and target.has_method("play_capture_fall"):
		target.play_capture_fall()
	if is_instance_valid(game_manager) and game_manager.has_method("jumpscare_impact"):
		game_manager.jumpscare_impact()
	await get_tree().create_timer(0.92).timeout
	if is_instance_valid(game_manager):
		game_manager.on_player_caught()

func _reset_attack_face_pose() -> void:
	if not is_instance_valid(visual_model):
		return
	var skeleton_nodes: Array[Node] = visual_model.find_children("*", "Skeleton3D", true, false)
	if skeleton_nodes.is_empty():
		return
	var skeleton := skeleton_nodes[0] as Skeleton3D
	for bone_name in ["Chest", "Neck", "Head"]:
		var bone_index := skeleton.find_bone(bone_name)
		if bone_index >= 0:
			skeleton.reset_bone_pose(bone_index)

func _update_visual_animation(animation_name: String) -> void:
	if not is_instance_valid(visual_animation_player):
		return
	var candidates: Array[String] = []
	match animation_name.to_lower():
		"idle":
			candidates = ["Idle", "idle"]
		"walk":
			candidates = ["Walk", "walk"]
		"sprint", "run":
			candidates = ["Run", "run", "Sprint", "sprint"]
		"attack":
			candidates = ["Attack", "attack"]
		"roar":
			candidates = ["Roar", "roar"]
		"die", "death":
			candidates = ["Die", "die", "Death", "death"]
	for candidate in candidates:
		for imported_name in visual_animation_player.get_animation_list():
			var imported_key := str(imported_name)
			if imported_key.to_lower() == candidate.to_lower() or imported_key.to_lower().ends_with("|" + candidate.to_lower()):
				if current_visual_animation != imported_key:
					var blend_time := 0.0 if animation_name.to_lower() == "attack" else 0.18
					visual_animation_player.play(imported_key, blend_time)
					current_visual_animation = imported_key
				return

func _get_game_state() -> Node:
	var scene_tree := get_tree()
	if scene_tree == null:
		return null
	return scene_tree.root.get_node_or_null("GameState")

func _ready() -> void:
	var game_state_node := _get_game_state()
	var selected_difficulty := str(game_state_node.get("difficulty")) if game_state_node != null else "normal"
	match selected_difficulty:
		"ghost":
			# Ghost difficulty removes vision/chasing, not patrol movement.
			base_speed = 2.25
			vision_distance = 0.0
			acceleration = 5.0
		"easy":
			base_speed = 2.0
			vision_distance = 7.5
		"normal":
			base_speed = 2.7
			vision_distance = 9.5
		"hard":
			base_speed = 3.4
			vision_distance = 12.0
		"extreme":
			base_speed = 4.0
			vision_distance = 14.0
	if game_state_node != null and (game_state_node.get("modifiers") as Dictionary).get("fast_stalker", false):
		base_speed += 0.8
	# Explicit world collision: Stalker must collide with the same solid wall boxes as the player.
	collision_layer = 1
	collision_mask = 1
	safe_margin = 0.025
	floor_snap_length = 0.20
	floor_max_angle = deg_to_rad(48.0)
	floor_constant_speed = false
	max_slides = 8
	stationary_check_position = global_position
	call_deferred("_build_navigation_grid")

func hear_noise(noise_position: Vector3, hearing_radius: float) -> void:
	if _target_is_hidden():
		var hiding_spot := target.get("hidden_from") as Node3D
		if is_instance_valid(hiding_spot) and noise_position.distance_to(hiding_spot.global_position) <= hearing_radius + 1.0:
			heard_hidden_wardrobe_noise = true
	if target == null or (target.has_method("is_spectator") and target.is_spectator()) or base_speed <= 0.0 or state == "chase":
		return

	var noise_distance: float = global_position.distance_to(noise_position)
	if noise_distance > hearing_radius:
		return

	state = "search"
	last_known_position = noise_position
	search_time = 5.0 if hearing_radius >= 8.0 else 3.5

func _build_navigation_grid() -> void:
	if not is_inside_tree() or target == null:
		return

	navigation_grid.region = Rect2i(0, 0, NAV_CELLS_X, NAV_CELLS_Z)
	navigation_grid.cell_size = Vector2(NAV_CELL_SIZE, NAV_CELL_SIZE)
	# AStarGrid2D returns points at offset + cell_id * cell_size.
	# Shift by half a cell so its path points match the sampled cell centers.
	navigation_grid.offset = Vector2(NAV_OFFSET_X + NAV_CELL_SIZE * 0.5, NAV_OFFSET_Z + NAV_CELL_SIZE * 0.5)
	navigation_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	navigation_grid.update()

	var capsule := CapsuleShape3D.new()
	capsule.radius = STALKER_COLLISION_RADIUS
	capsule.height = STALKER_COLLISION_HEIGHT

	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = [get_rid(), target.get_rid()]
	# Doors that are unlocked are navigable targets, not permanent walls.
	# Keep locked doors in the grid, but let the Stalker approach unlocked ones
	# so it can play its opening animation instead of stopping at the blocked panel.
	for door in get_tree().get_nodes_in_group("stalker_door"):
		if not is_instance_valid(door):
			continue
		var can_open := bool(door.call("can_stalker_open")) if door.has_method("can_stalker_open") else false
		var is_open := bool(door.get("door_open"))
		if can_open or is_open:
			var door_body := door.get_parent() as CollisionObject3D
			if door_body != null:
				query.exclude.append(door_body.get_rid())

	var space_state := get_world_3d().direct_space_state
	for x in range(NAV_CELLS_X):
		for z in range(NAV_CELLS_Z):
			var cell := Vector2i(x, z)
			var world_x := NAV_OFFSET_X + (float(x) + 0.5) * NAV_CELL_SIZE
			var world_z := NAV_OFFSET_Z + (float(z) + 0.5) * NAV_CELL_SIZE
			query.transform = Transform3D(Basis(), Vector3(world_x, 1.05, world_z))
			var overlaps := space_state.intersect_shape(query, 1)
			navigation_grid.set_point_solid(cell, not overlaps.is_empty())
		if x % 3 == 2:
			await get_tree().process_frame

	navigation_ready = true
	navigation_refresh_timer = 0.0

func refresh_navigation() -> void:
	call_deferred("_build_navigation_grid")

func _world_to_navigation_cell(world_position: Vector3) -> Vector2i:
	var cell_x := floori((world_position.x - NAV_OFFSET_X) / NAV_CELL_SIZE)
	var cell_z := floori((world_position.z - NAV_OFFSET_Z) / NAV_CELL_SIZE)
	return Vector2i(
		clampi(cell_x, 0, NAV_CELLS_X - 1),
		clampi(cell_z, 0, NAV_CELLS_Z - 1)
	)

func _nearest_walkable_cell(requested_cell: Vector2i) -> Vector2i:
	if not navigation_grid.region.has_point(requested_cell):
		requested_cell = Vector2i(
			clampi(requested_cell.x, 0, NAV_CELLS_X - 1),
			clampi(requested_cell.y, 0, NAV_CELLS_Z - 1)
		)
	if not navigation_grid.is_point_solid(requested_cell):
		return requested_cell

	for radius in range(1, 13):
		for x in range(requested_cell.x - radius, requested_cell.x + radius + 1):
			for z in range(requested_cell.y - radius, requested_cell.y + radius + 1):
				if abs(x - requested_cell.x) != radius and abs(z - requested_cell.y) != radius:
					continue
				var candidate := Vector2i(x, z)
				if navigation_grid.region.has_point(candidate) and not navigation_grid.is_point_solid(candidate):
					return candidate
	return requested_cell

func _navigation_destination(goal: Vector3) -> Vector3:
	if not navigation_ready:
		return goal

	var start_cell := _nearest_walkable_cell(_world_to_navigation_cell(global_position))
	var goal_cell := _nearest_walkable_cell(_world_to_navigation_cell(goal))
	if navigation_grid.is_point_solid(start_cell) or navigation_grid.is_point_solid(goal_cell):
		return _find_chase_detour(goal)

	var path: PackedVector2Array = navigation_grid.get_point_path(start_cell, goal_cell, true)
	if path.is_empty():
		return _find_chase_detour(goal)

	var current_position := Vector2(global_position.x, global_position.z)
	for path_point in path:
		if current_position.distance_to(path_point) > 0.42:
			return Vector3(path_point.x, goal.y, path_point.y)
	return goal

func _find_chase_detour(goal: Vector3) -> Vector3:
	var capsule := CapsuleShape3D.new()
	capsule.radius = STALKER_COLLISION_RADIUS
	capsule.height = STALKER_COLLISION_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = [get_rid()]
	if is_instance_valid(target):
		query.exclude.append(target.get_rid())
	var to_goal := goal - global_position
	to_goal.y = 0.0
	if to_goal.length_squared() < 0.01:
		return global_position
	var forward := to_goal.normalized()
	var best_point: Vector3 = global_position
	var best_score := INF
	var space_state := get_world_3d().direct_space_state
	# Check the complete short route, not only its endpoint. This lets the Stalker
	# choose a real side-step around a dresser instead of selecting a point through it.
	# Four broad side-step directions and three distances limit collision queries per frame.
	for angle_degrees in [-90.0, -45.0, 45.0, 90.0]:
		var candidate_direction := forward.rotated(Vector3.UP, deg_to_rad(angle_degrees))
		for distance in [0.90, 1.35, 1.80]:
			var candidate := global_position + candidate_direction * float(distance)
			var sample_count := maxi(2, ceili(float(distance) / 0.55))
			var route_clear := true
			for sample_index in range(1, sample_count + 1):
				var t := float(sample_index) / float(sample_count)
				var sample_position: Vector3 = global_position.lerp(candidate, t)
				query.transform = Transform3D(Basis(), Vector3(sample_position.x, 1.05, sample_position.z))
				if not space_state.intersect_shape(query, 1).is_empty():
					route_clear = false
					break
			if not route_clear:
				continue
			var goal_distance := candidate.distance_to(goal)
			var progress_penalty := 0.0 if goal_distance < global_position.distance_to(goal) else 0.55
			var score := goal_distance + float(distance) * 0.18 + progress_penalty
			if score < best_score:
				best_score = score
				best_point = candidate
	return best_point

func _hold_at_locked_door(delta: float) -> bool:
	for door in get_tree().get_nodes_in_group("stalker_door"):
		if not is_instance_valid(door):
			continue
		var door_node: Node3D = door as Node3D
		if door_node == null or not door_node.has_method("can_stalker_open"):
			continue
		if bool(door_node.get("door_open")) or bool(door_node.call("can_stalker_open")):
			continue
		# The interaction Area sits at the centre of the leaf. The parent body origin
		# is the hinge pivot, so measuring from it made the Stalker stop/turn at a
		# misleading point and oscillate against the door collision.
		var door_normal := door_node.global_transform.basis.z.normalized()
		var player_side: float = (target.global_position - door_node.global_position).dot(door_normal)
		var stalker_side: float = (global_position - door_node.global_position).dot(door_normal)
		# Stop only if the player is genuinely across this locked door.
		if player_side * stalker_side >= 0.0:
			continue
		var to_door: Vector3 = door_node.global_position - global_position
		to_door.y = 0.0
		if to_door.length() <= 1.02:
			velocity = Vector3.ZERO
			if not is_on_floor():
				velocity.y = -gravity * delta
			move_and_slide()
			_update_visual_animation("idle")
			return true
	return false

func _try_open_nearby_door() -> bool:
	if door_pause_timer > 0.0:
		return true
	for door in get_tree().get_nodes_in_group("stalker_door"):
		if not is_instance_valid(door) or not door.has_method("can_stalker_open"):
			continue
		# The prison lock is player-only: the Stalker may open this leaf only
		# after the player has completed the lockpick interaction.
		if not bool(door.call("can_stalker_open")):
			continue
		var door_position: Vector3 = door.global_position
		var horizontal_distance := Vector2(global_position.x, global_position.z).distance_to(Vector2(door_position.x, door_position.z))
		if horizontal_distance > 1.65:
			continue
		if bool(door.call("open_for_stalker")):
			door_pause_timer = 0.62
			velocity.x = 0.0
			velocity.z = 0.0
			_update_visual_animation("idle")
			return true
	return false

func _recover_from_wall_stuck() -> bool:
	if not is_inside_tree() or get_slide_collision_count() == 0:
		return false
	var push_direction := Vector3.ZERO
	for collision_index in range(get_slide_collision_count()):
		var collision := get_slide_collision(collision_index)
		var normal := collision.get_normal()
		if absf(normal.y) < 0.55:
			push_direction += normal
	if push_direction.length_squared() < 0.01:
		push_direction = Vector3(-velocity.x, 0.0, -velocity.z)
	if push_direction.length_squared() < 0.01:
		return false
	push_direction = push_direction.normalized()
	var capsule := CapsuleShape3D.new()
	capsule.radius = STALKER_COLLISION_RADIUS
	capsule.height = STALKER_COLLISION_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = [get_rid()]
	if is_instance_valid(target):
		query.exclude.append(target.get_rid())
	var space_state := get_world_3d().direct_space_state
	for push_distance in [0.08, 0.14, 0.20]:
		var candidate := global_position + push_direction * float(push_distance)
		query.transform = Transform3D(Basis.IDENTITY, candidate + Vector3.UP * (STALKER_COLLISION_HEIGHT * 0.5))
		if space_state.intersect_shape(query, 1).is_empty():
			global_position = candidate
			velocity.x = 0.0
			velocity.z = 0.0
			stationary_elapsed = 0.0
			stationary_check_position = global_position
			temporary_patrol_active = false
			navigation_refresh_timer = 0.0
			return true
	return false

func _find_temporary_patrol_destination() -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = STALKER_COLLISION_RADIUS
	capsule.height = STALKER_COLLISION_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = [get_rid()]
	if is_instance_valid(target):
		query.exclude.append(target.get_rid())
	var space_state := get_world_3d().direct_space_state
	for index in range(8):
		var angle := TAU * float(index) / 8.0 + float(patrol_index) * 0.37
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var clear_path := true
		for distance in [0.55, 1.10, 1.65, 2.20]:
			var sample := global_position + direction * float(distance)
			query.transform = Transform3D(Basis(), Vector3(sample.x, 1.05, sample.z))
			if not space_state.intersect_shape(query, 1).is_empty():
				clear_path = false
				break
		if clear_path:
			temporary_patrol_destination = global_position + direction * 2.20
			temporary_patrol_active = true
			return true
	return false

func _physics_process(delta: float) -> void:
	if capture_in_progress:
		velocity = Vector3.ZERO
		return
	if target == null:
		velocity = Vector3.ZERO
		_update_visual_animation("idle")
		return
	if target.has_method("is_spectator") and target.is_spectator():
		velocity = Vector3.ZERO
		_update_visual_animation("idle")
		return
	if not _target_is_hidden():
		heard_hidden_wardrobe_noise = false
	if wardrobe_inspection_active:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= gravity * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		_update_visual_animation("idle")
		return
	if door_pause_timer > 0.0:
		door_pause_timer = maxf(door_pause_timer - delta, 0.0)
		velocity = Vector3.ZERO
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		_update_visual_animation("idle")
		return
	var game_state_node := _get_game_state()
	var ghost_mode := game_state_node != null and str(game_state_node.get("difficulty")) == "ghost"
	var sees_player: bool = not ghost_mode and not target.is_hidden and _can_see_target()
	var current_hiding_spot: Node3D = target.get("hidden_from") as Node3D if _target_is_hidden() else null
	if not ghost_mode and current_hiding_spot != null and (bool(current_hiding_spot.get_meta("entry_was_seen", false)) or heard_hidden_wardrobe_noise):
		var hiding_spot: Node = current_hiding_spot
		var wardrobe_body := hiding_spot.get("wardrobe_body") as Node3D
		if is_instance_valid(wardrobe_body):
			# Approach the front of the cabinet, not its centre. This keeps the capsule
			# outside the shell while the Stalker opens the door and investigates.
			var outward := wardrobe_body.global_basis.z
			outward.y = 0.0
			if outward.length_squared() < 0.01:
				outward = Vector3.LEFT
			outward = outward.normalized()
			var door_front := wardrobe_body.global_position + outward * 0.50
			var inspection_position := wardrobe_body.global_position + outward * 1.25
			inspection_position.y = global_position.y
			var to_door := door_front - global_position
			to_door.y = 0.0
			if to_door.length() < 1.85 and not bool(hiding_spot.get("wardrobe_open")) and hiding_spot.has_method("open_wardrobe_for_stalker"):
				hiding_spot.open_wardrobe_for_stalker()
			var to_inspection := inspection_position - global_position
			to_inspection.y = 0.0
			if to_inspection.length() < 0.42:
				# Stop in front of the opened door, turn toward it, and deliberately inspect
				# the source of the noise before the capture is allowed to begin.
				velocity.x = 0.0
				velocity.z = 0.0
				var look_direction := door_front - global_position
				look_direction.y = 0.0
				if look_direction.length_squared() > 0.01:
					var look_basis := Basis.looking_at(look_direction.normalized(), Vector3.UP)
					global_transform.basis = global_transform.basis.slerp(look_basis, clampf(turn_rate * delta, 0.0, 1.0)).orthonormalized()
				wardrobe_inspection_active = true
				_update_visual_animation("idle")
				await get_tree().create_timer(1.05).timeout
				if is_instance_valid(target) and _target_is_hidden():
					_begin_attack_and_capture()
				wardrobe_inspection_active = false
				return
			state = "chase"
			temporary_patrol_active = false
			last_known_position = inspection_position
		else:
			state = "search"
			last_known_position = hiding_spot.global_position
	elif sees_player:
		# A fresh sighting supersedes any stale furniture detour.
		temporary_patrol_active = false
		state = "chase"
		last_known_position = target.global_position
		chase_lost_sight_time = CHASE_MEMORY_SECONDS
	elif ghost_mode:
		state = "patrol"
		search_time = 0.0
	elif state == "chase":
		chase_lost_sight_time -= delta
		if target.is_hidden or chase_lost_sight_time <= 0.0:
			state = "search"
			search_time = 4.0

	var destination := patrol_points[patrol_index]
	var speed := base_speed * 0.62
	if temporary_patrol_active:
		destination = temporary_patrol_destination
		speed = maxf(base_speed * 0.55, 1.0)
	elif state == "chase":
		destination = target.global_position if sees_player else last_known_position
		speed = base_speed
	elif state == "search":
		destination = last_known_position
		search_time -= delta
		if search_time <= 0.0 or global_position.distance_to(destination) < 0.8:
			state = "patrol"
	elif state == "patrol" and global_position.distance_to(destination) < 0.7:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		destination = patrol_points[patrol_index]

	if _try_open_nearby_door():
		if door_pause_timer > 0.0:
			if not is_on_floor():
				velocity.y -= gravity * delta
			move_and_slide()
			return
	# Do not push into a locked prison door. Stop at a stable stand-off distance;
	# it can become traversable only after the player has used the lockpick.
	if _hold_at_locked_door(delta):
		stationary_elapsed = 0.0
		stationary_check_position = global_position
		return

	if not temporary_patrol_active:
		navigation_refresh_timer -= delta
		if navigation_refresh_timer <= 0.0:
			destination = _navigation_destination(destination)
			navigation_refresh_timer = 0.85

	var flat_direction := destination - global_position
	flat_direction.y = 0.0
	if flat_direction.length() > 0.15:
		flat_direction = flat_direction.normalized()
		var desired_velocity := flat_direction * speed
		velocity.x = move_toward(velocity.x, desired_velocity.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, desired_velocity.z, acceleration * delta)
		var target_basis := Basis.looking_at(flat_direction, Vector3.UP)
		global_transform.basis = global_transform.basis.slerp(target_basis, clampf(turn_rate * delta, 0.0, 1.0)).orthonormalized()
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if is_on_wall():
		# Do not rebuild the route every physics frame while pressed against a wall.
		# The stationary watchdog below requests a throttled detour instead.
		navigation_refresh_timer = maxf(navigation_refresh_timer, 0.18)

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var requested_animation := "idle"
	if horizontal_speed > 0.15:
		requested_animation = "sprint" if state == "chase" else "walk"
	_update_visual_animation(requested_animation)

	# Capture only when the physical bodies are almost touching, not from arm's length.
	if state == "chase" and sees_player and not target.is_hidden and global_position.distance_to(target.global_position) < 0.80:
		_begin_attack_and_capture()
	var travelled := global_position.distance_to(stationary_check_position)
	if travelled < 0.025:
		stationary_elapsed += delta
	else:
		stationary_elapsed = 0.0
		stationary_check_position = global_position
	if temporary_patrol_active and global_position.distance_to(temporary_patrol_destination) < 0.42:
		temporary_patrol_active = false
		patrol_index = (patrol_index + 1) % patrol_points.size()
		stationary_elapsed = 0.0
		stationary_check_position = global_position
	elif stationary_elapsed >= 1.15 and (state == "chase" or state == "search"):
		# Separate from the actual wall contact, then commit to a clear side-step around it.
		var recovered_from_wall := _recover_from_wall_stuck()
		stationary_elapsed = 0.0
		stationary_check_position = global_position
		navigation_refresh_timer = 0.0
		var chase_detour: Vector3 = _find_chase_detour(last_known_position)
		if chase_detour.distance_to(global_position) > 0.30:
			temporary_patrol_destination = chase_detour
			temporary_patrol_active = true
		elif recovered_from_wall:
			_find_temporary_patrol_destination()
	elif stationary_elapsed >= 1.8 and state == "patrol":
		# A short watchdog prevents a patrol route from pinning the model inside a wall seam.
		_recover_from_wall_stuck()
		patrol_index = (patrol_index + 1) % patrol_points.size()
		state = "patrol"
		search_time = 0.0
		stationary_elapsed = 0.0
		stationary_check_position = global_position
		if not _find_temporary_patrol_destination():
			# A final nearby waypoint lets normal navigation choose the nearest walkable cell.
			temporary_patrol_destination = patrol_points[patrol_index]
			temporary_patrol_active = true

func _can_see_target() -> bool:
	if target == null or (target.has_method("is_spectator") and target.is_spectator()) or target.is_hidden:
		return false
	var from := global_position + Vector3(0, 1.55, 0)
	var to: Vector3 = target.global_position + Vector3(0, 1.35, 0)
	var direction: Vector3 = to - from
	var distance: float = direction.length()
	if distance > vision_distance or distance < 0.1:
		return false
	var forward := -global_transform.basis.z
	if forward.dot(direction.normalized()) < 0.2:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == target
