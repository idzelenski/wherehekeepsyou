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
var acceleration := 5.5
var turn_rate := 5.0
var chase_lost_sight_time := 0.0
const CHASE_MEMORY_SECONDS := 4.5
var visual_model: Node3D
var visual_animation_player: AnimationPlayer
var current_visual_animation := ""
var navigation_grid: AStarGrid2D = AStarGrid2D.new()
var navigation_ready: bool = false
var navigation_refresh_timer: float = 0.0
const NAV_CELLS_X: int = 80
const NAV_CELLS_Z: int = 65
const NAV_CELL_SIZE: float = 0.625
const NAV_OFFSET_X: float = -27.5
const NAV_OFFSET_Z: float = -10.0
var door_pause_timer: float = 0.0
var capture_in_progress: bool = false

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
	_update_visual_animation("idle")

func _begin_attack_and_capture() -> void:
	if capture_in_progress:
		return
	capture_in_progress = true
	velocity = Vector3.ZERO
	_update_visual_animation("attack")
	# Let the supplied attack clip visibly play before the game-over overlay pauses the tree.
	await get_tree().create_timer(0.58).timeout
	if is_instance_valid(game_manager):
		game_manager.on_player_caught()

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
					visual_animation_player.play(imported_key, 0.18)
					current_visual_animation = imported_key
				return

func _ready() -> void:
	match GameState.difficulty:
		"ghost":
			base_speed = 0.0
			vision_distance = 0.0
			acceleration = 0.0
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
	if GameState.modifiers.get("fast_stalker", false):
		base_speed += 0.8
	safe_margin = 0.06
	max_slides = 8
	call_deferred("_build_navigation_grid")

func hear_noise(noise_position: Vector3, hearing_radius: float) -> void:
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
	capsule.radius = 0.46
	capsule.height = 1.8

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

	for radius in range(1, 7):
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
		return global_position

	var path: PackedVector2Array = navigation_grid.get_point_path(start_cell, goal_cell, true)
	if path.is_empty():
		return global_position

	var current_position := Vector2(global_position.x, global_position.z)
	for path_point in path:
		if current_position.distance_to(path_point) > 0.42:
			return Vector3(path_point.x, goal.y, path_point.y)
	return goal

func _try_open_nearby_door() -> bool:
	if door_pause_timer > 0.0:
		return true
	for door in get_tree().get_nodes_in_group("stalker_door"):
		if not is_instance_valid(door) or not door.has_method("can_stalker_open"):
			continue
		if not bool(door.call("can_stalker_open")):
			continue
		var door_position: Vector3 = door.global_position
		var horizontal_distance := Vector2(global_position.x, global_position.z).distance_to(Vector2(door_position.x, door_position.z))
		if horizontal_distance > 1.65:
			continue
		# Do not open doors behind the Stalker; it must be moving toward the panel.
		var to_door: Vector3 = door_position - global_position
		to_door.y = 0.0
		var forward := -global_transform.basis.z
		if to_door.length_squared() > 0.01 and forward.dot(to_door.normalized()) < -0.15:
			continue
		if bool(door.call("open_for_stalker")):
			door_pause_timer = 0.88
			velocity.x = 0.0
			velocity.z = 0.0
			_update_visual_animation("idle")
			return true
	return false

func _physics_process(delta: float) -> void:
	if capture_in_progress:
		velocity = Vector3.ZERO
		return
	if target == null or (target.has_method("is_spectator") and target.is_spectator()) or base_speed <= 0.0:
		velocity = Vector3.ZERO
		return
	if door_pause_timer > 0.0:
		door_pause_timer = maxf(door_pause_timer - delta, 0.0)
		velocity = Vector3.ZERO
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		_update_visual_animation("idle")
		return
	var sees_player: bool = not target.is_hidden and _can_see_target()
	if target.is_hidden and target.hidden_from != null and bool(target.hidden_from.get_meta("entry_was_seen", false)):
		var hiding_spot: Node = target.hidden_from
		var hiding_position: Vector3 = hiding_spot.global_position
		var to_wardrobe := hiding_position - global_position
		to_wardrobe.y = 0.0
		if to_wardrobe.length() < 1.25:
			if hiding_spot.has_method("open_wardrobe_for_stalker"):
				hiding_spot.open_wardrobe_for_stalker()
			_begin_attack_and_capture()
			return
		state = "chase"
		last_known_position = hiding_position
	elif sees_player:
		state = "chase"
		last_known_position = target.global_position
		chase_lost_sight_time = CHASE_MEMORY_SECONDS
	elif state == "chase":
		chase_lost_sight_time -= delta
		if target.is_hidden or chase_lost_sight_time <= 0.0:
			state = "search"
			search_time = 4.0

	var destination := patrol_points[patrol_index]
	var speed := base_speed * 0.62
	if state == "chase":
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

	navigation_refresh_timer -= delta
	if navigation_refresh_timer <= 0.0:
		destination = _navigation_destination(destination)
		navigation_refresh_timer = 0.22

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
		navigation_refresh_timer = 0.0

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var requested_animation := "idle"
	if horizontal_speed > 0.15:
		requested_animation = "sprint" if state == "chase" else "walk"
	_update_visual_animation(requested_animation)

	if state == "chase" and sees_player and not target.is_hidden and global_position.distance_to(target.global_position) < 1.05:
		_begin_attack_and_capture()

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
