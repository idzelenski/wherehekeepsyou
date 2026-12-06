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

func _ready() -> void:
	match GameState.difficulty:
		"ghost":
			base_speed = 0.0
			vision_distance = 0.0
		"easy":
			base_speed = 2.7
			vision_distance = 8.0
		"normal":
			base_speed = 3.8
			vision_distance = 11.0
		"hard":
			base_speed = 4.5
			vision_distance = 13.0
		"extreme":
			base_speed = 5.0
			vision_distance = 15.0
	if GameState.modifiers.get("fast_stalker", false):
		base_speed += 1.0

func hear_noise(noise_position: Vector3, hearing_radius: float) -> void:
	if target == null or base_speed <= 0.0 or state == "chase":
		return

	var noise_distance: float = global_position.distance_to(noise_position)
	if noise_distance > hearing_radius:
		return

	state = "search"
	last_known_position = noise_position
	search_time = 5.0 if hearing_radius >= 8.0 else 3.5

func _physics_process(delta: float) -> void:
	if target == null or base_speed <= 0.0:
		velocity = Vector3.ZERO
		return
	if target.is_hidden:
		if state == "chase":
			state = "search"
			search_time = 3.5
	else:
		if _can_see_target():
			state = "chase"
			last_known_position = target.global_position
			search_time = 4.0

	var destination := patrol_points[patrol_index]
	var speed := base_speed * 0.72
	if state == "chase":
		destination = target.global_position
		speed = base_speed
	elif state == "search":
		destination = last_known_position
		search_time -= delta
		if search_time <= 0.0 or global_position.distance_to(destination) < 0.8:
			state = "patrol"
	elif state == "patrol" and global_position.distance_to(destination) < 0.7:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		destination = patrol_points[patrol_index]

	var flat_direction := destination - global_position
	flat_direction.y = 0.0
	if flat_direction.length() > 0.15:
		flat_direction = flat_direction.normalized()
		velocity.x = flat_direction.x * speed
		velocity.z = flat_direction.z * speed
		look_at(global_position + flat_direction, Vector3.UP)
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 3.0)
		velocity.z = move_toward(velocity.z, 0.0, speed * 3.0)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()

	if state == "chase" and not target.is_hidden and global_position.distance_to(target.global_position) < 1.15:
		if game_manager != null:
			game_manager.on_player_caught()

func _can_see_target() -> bool:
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
