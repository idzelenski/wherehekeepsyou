extends CharacterBody3D

signal item_collected(item_id: String, item_title: String)
signal hint_requested(message: String)
signal noise_emitted(noise_position: Vector3, hearing_radius: float)

const WALK_SPEED := 3.7
const SPRINT_SPEED := 5.1
const CROUCH_SPEED := 2.1
const MOUSE_SENSITIVITY := 0.0022

var camera: Camera3D
var head: Node3D
var body_collision: CollisionShape3D
var interaction_ray: RayCast3D
var flashlight: SpotLight3D
var inventory: Dictionary = {}
var held_item_id: String = ""
var held_item_title: String = ""
var is_hidden: bool = false
var is_sprinting: bool = false
var hidden_from: Node3D
var game_manager
var pitch := 0.0
var stamina := 100.0
var gravity := 9.8
var noise_cooldown := 0.0

func _ready() -> void:
	_build_player_body()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_player_body() -> void:
	# Extra clearance prevents grazing through thin wall seams at oblique angles.
	safe_margin = 0.04
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.85
	body_collision = CollisionShape3D.new()
	body_collision.shape = capsule
	body_collision.position.y = 0.93
	add_child(body_collision)

	head = Node3D.new()
	head.name = "Head"
	head.position.y = 1.62
	add_child(head)
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 76.0
	camera.far = 35.0
	head.add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.light_color = Color("#d9e8d9")
	flashlight.light_energy = 2.0
	flashlight.spot_range = 15.0
	flashlight.spot_angle = 38.0
	flashlight.shadow_enabled = false
	camera.add_child(flashlight)

	interaction_ray = RayCast3D.new()
	interaction_ray.target_position = Vector3(0, 0, -2.2)
	interaction_ray.collision_mask = 2
	interaction_ray.collide_with_areas = true
	interaction_ray.collide_with_bodies = false
	interaction_ray.hit_from_inside = true
	camera.add_child(interaction_ray)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not is_hidden:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		pitch = clampf(pitch - event.relative.y * MOUSE_SENSITIVITY, deg_to_rad(-83), deg_to_rad(83))
		camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
	noise_cooldown = maxf(noise_cooldown - delta, 0.0)

	if is_hidden:
		velocity = Vector3.ZERO
		if Input.is_action_just_pressed("interact"):
			leave_hiding_spot()
			return
		move_and_slide()
		return

	if Input.is_action_just_pressed("drop_item"):
		_drop_held_item()
	if Input.is_action_just_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
	if Input.is_action_just_pressed("interact"):
		_try_interact()

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var move_direction := (global_transform.basis * Vector3(input_vector.x, 0, input_vector.y)).normalized()
	var wants_crouch := Input.is_action_pressed("crouch")
	head.position.y = move_toward(head.position.y, 1.08 if wants_crouch else 1.62, 3.5 * delta)
	if body_collision.shape is CapsuleShape3D:
		var capsule_shape := body_collision.shape as CapsuleShape3D
		capsule_shape.height = move_toward(capsule_shape.height, 1.25 if wants_crouch else 1.85, 2.5 * delta)
		body_collision.position.y = capsule_shape.height * 0.5
	is_sprinting = Input.is_action_pressed("sprint") and not wants_crouch and stamina > 1.0 and input_vector.length() > 0.1
	var speed := WALK_SPEED
	if wants_crouch:
		speed = CROUCH_SPEED
	elif is_sprinting:
		speed = SPRINT_SPEED

	if is_sprinting:
		stamina = maxf(0.0, stamina - 22.0 * delta)
	else:
		stamina = minf(100.0, stamina + 14.0 * delta)

	velocity.x = move_direction.x * speed
	velocity.z = move_direction.z * speed
	move_and_slide()
	_update_movement_noise(input_vector, wants_crouch)

func _update_movement_noise(input_vector: Vector2, wants_crouch: bool) -> void:
	if input_vector.length() < 0.1 or noise_cooldown > 0.0:
		return

	var hearing_radius := 4.8
	var cooldown := 1.15
	if wants_crouch:
		hearing_radius = 1.8
		cooldown = 1.7
	elif is_sprinting:
		hearing_radius = 10.5
		cooldown = 0.8

	noise_emitted.emit(global_position, hearing_radius)
	noise_cooldown = cooldown

func _try_interact() -> void:
	var target := get_aimed_interactable()
	if target != null and target.has_method("interact"):
		target.interact(self)

func get_aimed_interactable() -> Object:
	if is_hidden:
		return null
	interaction_ray.force_raycast_update()
	if not interaction_ray.is_colliding():
		return null

	var target: Object = interaction_ray.get_collider()
	if target != null and target.has_method("get_prompt") and target.has_method("interact"):
		return target
	return null

func get_interaction_prompt() -> String:
	if is_hidden:
		return "E — выбраться из укрытия"

	var target := get_aimed_interactable()
	if target != null:
		return str(target.get_prompt(self))
	return ""

func add_item(item_id: String, item_title: String) -> void:
	var replaced_title := ""
	if held_item_id != "":
		replaced_title = held_item_title
		_drop_held_item(false)

	inventory.clear()
	held_item_id = item_id
	held_item_title = item_title
	inventory[item_id] = true
	item_collected.emit(item_id, item_title)
	if replaced_title != "":
		show_hint("%s выпал из рук. Ты подобрал: %s." % [replaced_title, item_title])

func has_item(item_id: String) -> bool:
	return bool(inventory.get(item_id, false))

func has_held_item() -> bool:
	return held_item_id != ""

func get_held_item_title() -> String:
	return held_item_title if held_item_id != "" else "пусто"

func consume_item(item_id: String) -> bool:
	if not has_item(item_id):
		return false
	inventory.erase(item_id)
	if held_item_id == item_id:
		held_item_id = ""
		held_item_title = ""
	return true

func _drop_held_item(show_message: bool = true) -> bool:
	if held_item_id == "":
		return false

	var dropped_id := held_item_id
	var dropped_title := held_item_title
	var forward: Vector3 = -transform.basis.z
	var origin_position := position
	if is_inside_tree():
		forward = -global_transform.basis.z
		origin_position = global_position
	var drop_position := origin_position + forward * 0.9
	if game_manager != null and game_manager.has_method("spawn_dropped_item"):
		var resolved_position: Variant = game_manager.spawn_dropped_item(dropped_id, dropped_title, drop_position)
		if typeof(resolved_position) == TYPE_VECTOR3:
			drop_position = resolved_position

	inventory.erase(dropped_id)
	held_item_id = ""
	held_item_title = ""
	# Dropping an object makes a sound; the Stalker can investigate its location.
	noise_emitted.emit(drop_position, 8.0)
	if show_message:
		show_hint("Ты выбросил: %s. Смотритель мог услышать." % dropped_title)
	return true

func show_hint(message: String) -> void:
	hint_requested.emit(message)

func toggle_hiding_spot(spot: Node3D) -> void:
	if is_hidden:
		leave_hiding_spot()
		return
	if GameState.modifiers.get("locked_hiding", false):
		show_hint("Это укрытие заблокировано выбранным усложнением.")
		return
	is_hidden = true
	hidden_from = spot
	is_sprinting = false
	camera.position = Vector3(0, -1.0, 0)
	show_hint("Ты спрятался. Не выходи, пока Смотритель рядом.")

func leave_hiding_spot() -> void:
	is_hidden = false
	hidden_from = null
	camera.position = Vector3.ZERO
	show_hint("Ты выбрался из укрытия.")
