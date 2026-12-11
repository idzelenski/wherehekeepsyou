extends CharacterBody3D

signal item_collected(item_id: String, item_title: String)
signal hint_requested(message: String)
signal noise_emitted(noise_position: Vector3, hearing_radius: float)

const WALK_SPEED := 3.7
const SPRINT_SPEED := 5.1
const CROUCH_SPEED := 2.1
const MOUSE_SENSITIVITY := 0.0022
const MODEL_FIRST_PERSON_FLASHLIGHT := "res://assets/imported_models/new_flashlight/new_flashlight.glb"

var camera: Camera3D
var head: Node3D
var body_collision: CollisionShape3D
var interaction_ray: RayCast3D
var flashlight: SpotLight3D
var flashlight_fill: OmniLight3D
var flashlight_model: Node3D
var hovered_item_target: Node
var aim_highlight_refresh_timer := 0.0
var held_item_anchor: Node3D
var held_item_visual: Node3D
var held_item_bob_time := 0.0
var inventory: Dictionary = {}
var held_item_id: String = ""
var held_item_title: String = ""
var is_hidden: bool = false
var is_sprinting: bool = false
var hidden_from: Node3D
var wardrobe_entry_clearance_spot: Node3D
var game_manager
var pitch := 0.0
var stamina := 100.0
var gravity := 9.8
var noise_cooldown := 0.0
var spectator_mode := false
var capture_fall_in_progress := false
var capture_locked := false
const SPECTATOR_SPEED := 8.0
var lockpick_target: Node = null
var lockpick_hold_time := 0.0
var lockpick_progress := 0.0
var last_toggled_interactable: Node
var consecutive_toggle_count := 0
var last_toggle_action_msec := 0
const LOCKPICK_REQUIRED_TIME := 1.65
const TOGGLE_ACTIONS_BEFORE_COOLDOWN := 3
const TOGGLE_ACTION_COOLDOWN_MSEC := 1000
const TOGGLE_STREAK_RESET_MSEC := 5000

func _ready() -> void:
	_build_player_body()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_player_body() -> void:
	# Extra clearance prevents grazing through thin wall seams at oblique angles.
	# A small margin avoids repeated depenetration while sliding along a wall.
	safe_margin = 0.01
	max_slides = 6
	floor_snap_length = 0.18
	floor_max_angle = deg_to_rad(48.0)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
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
	camera.far = 30.0
	head.add_child(camera)

	held_item_anchor = Node3D.new()
	held_item_anchor.name = "HeldItemAnchor"
	# Keep held objects comfortably inside the view and away from the near clip plane.
	held_item_anchor.position = Vector3(0.42, -0.30, -0.72)
	# Granny-style viewmodel: held objects enter from the lower-right at a clear diagonal.
	held_item_anchor.rotation = Vector3(deg_to_rad(-8.0), deg_to_rad(-10.0), deg_to_rad(-25.0))
	held_item_anchor.visible = false
	camera.add_child(held_item_anchor)

	flashlight = SpotLight3D.new()
	flashlight.name = "GrannyStyleFlashlight"
	# Restored flashlight behaviour from the earlier build.
	flashlight.light_color = Color("#d9e8d9")
	flashlight.light_energy = 3.2
	flashlight.spot_range = 9.0
	flashlight.spot_angle = 40.0
	flashlight.spot_attenuation = 0.85
	flashlight.distance_fade_enabled = false
	# Disable the noisy real-time shadow map. The 3D spotlight still illuminates
	# surfaces, while eliminating crawling shadow noise on distant plaster walls.
	flashlight.shadow_enabled = false
	camera.add_child(flashlight)

	var flashlight_scene := load(MODEL_FIRST_PERSON_FLASHLIGHT) as PackedScene
	if flashlight_scene == null:
		push_error("Could not load the supplied first-person flashlight model: " + MODEL_FIRST_PERSON_FLASHLIGHT)
	else:
		flashlight_model = flashlight_scene.instantiate() as Node3D
		if flashlight_model == null:
			push_error("The supplied flashlight scene has no Node3D root.")
		else:
			flashlight_model.name = "FlashlightVisual"
			flashlight_model.scale = Vector3.ONE * 0.10
			# Keep the flashlight compact and low in the lower-left, without the oversized barrel filling the view.
			flashlight_model.position = Vector3(-0.54, -0.44, -0.48)
			# The imported lens faces +Z. Its slight inward yaw matches the narrowed beam.
			camera.add_child(flashlight_model)
			for mesh_node in flashlight_model.find_children("*", "MeshInstance3D", true, false):
				(mesh_node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flashlight_model.rotation = Vector3(0.0, PI - deg_to_rad(10.0), 0.0)
			# The smaller model's lens is at the forward end of its +Z source mesh after the 170-degree yaw.
			flashlight.position = Vector3(-0.524, -0.405, -0.571)
			flashlight.rotation = Vector3(0.0, deg_to_rad(-10.0), 0.0)

	# Soft close-range illumination prevents nearby walls/wardrobe from going black.
	flashlight_fill = OmniLight3D.new()
	flashlight_fill.name = "FlashlightCloseRangeFill"
	flashlight_fill.light_color = Color("#d9e8d9")
	flashlight_fill.light_energy = 0.32
	flashlight_fill.omni_range = 1.35
	flashlight_fill.shadow_enabled = false
	flashlight_fill.position = Vector3(-0.43, -0.31, -0.44)
	camera.add_child(flashlight_fill)

	interaction_ray = RayCast3D.new()
	interaction_ray.target_position = Vector3(0, 0, -2.2)
	interaction_ray.collision_mask = 6
	interaction_ray.collide_with_areas = true
	interaction_ray.collide_with_bodies = false
	interaction_ray.hit_from_inside = true
	camera.add_child(interaction_ray)

func _unhandled_input(event: InputEvent) -> void:
	if capture_locked:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not is_hidden:
			var target := get_aimed_interactable()
			if target != null and str(target.get("kind")) == "lockpick":
				if has_item("lockpick"):
					lockpick_target = target
					lockpick_hold_time = 0.0
					lockpick_progress = 0.0
					show_hint("Удерживай ПКМ, не отпуская отмычку...")
				else:
					show_hint("Нужна отмычка. Проверь четыре ящика.")
		elif not event.pressed:
			lockpick_target = null
			lockpick_hold_time = 0.0
			lockpick_progress = 0.0
	# Looking around must continue to work after the wardrobe door closes.
	if event is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or is_hidden):
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		pitch = clampf(pitch - event.relative.y * MOUSE_SENSITIVITY, deg_to_rad(-83), deg_to_rad(83))
		camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if capture_locked:
		_set_hovered_item_target(null)
		velocity = Vector3.ZERO
		return
	noise_cooldown = maxf(noise_cooldown - delta, 0.0)
	aim_highlight_refresh_timer -= delta
	if aim_highlight_refresh_timer <= 0.0:
		_update_aim_highlight()
		aim_highlight_refresh_timer = 0.06
	if is_instance_valid(flashlight_fill):
		flashlight_fill.visible = is_instance_valid(flashlight) and flashlight.visible
		flashlight_fill.light_energy = 0.42 if is_hidden else 0.32
		flashlight_fill.omni_range = 1.60 if is_hidden else 1.35
	# Lockpicking is a normal interaction, so its hold/update logic also runs in spectator mode.
	if lockpick_target != null:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or get_aimed_interactable() != lockpick_target or not has_item("lockpick"):
			lockpick_target = null
			lockpick_hold_time = 0.0
			lockpick_progress = 0.0
		else:
			lockpick_hold_time += delta
			lockpick_progress = clampf(lockpick_hold_time / LOCKPICK_REQUIRED_TIME, 0.0, 1.0)
			if lockpick_hold_time >= LOCKPICK_REQUIRED_TIME:
				if lockpick_target.has_method("complete_lockpick"):
					lockpick_target.complete_lockpick(self)
				lockpick_target = null
				lockpick_hold_time = 0.0
				lockpick_progress = 0.0
	# F is only the spectator toggle. It must never be treated as flashlight input.
	if Input.is_action_just_pressed("spectator"):
		_toggle_spectator_mode()
	if spectator_mode:
		_process_spectator(delta)
		if Input.is_action_just_pressed("drop_item"):
			_drop_held_item()
		if Input.is_action_just_pressed("flashlight"):
			_toggle_flashlight()
		if Input.is_action_just_pressed("interact"):
			_try_interact()
		return

	if Input.is_action_just_pressed("drop_item"):
		_drop_held_item()
	# The flashlight remains available inside the wardrobe.
	if Input.is_action_just_pressed("flashlight"):
		_toggle_flashlight()
	if Input.is_action_just_pressed("interact"):
		# The same raycast is used while hidden, so E only works when aiming at the actual door.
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
	is_sprinting = not is_hidden and Input.is_action_pressed("sprint") and not wants_crouch and stamina > 1.0 and input_vector.length() > 0.1
	var speed := WALK_SPEED
	if is_hidden:
		speed = CROUCH_SPEED
	elif wants_crouch:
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
	_update_wardrobe_entry_clearance()
	_update_movement_noise(input_vector, wants_crouch)
	_update_held_item_bob(delta)

func _toggle_flashlight() -> void:
	if not is_instance_valid(flashlight):
		return
	flashlight.visible = not flashlight.visible
	if is_instance_valid(flashlight_fill):
		flashlight_fill.visible = flashlight.visible

func _toggle_spectator_mode() -> void:
	spectator_mode = not spectator_mode
	is_hidden = false
	hidden_from = null
	if is_instance_valid(camera):
		camera.position = Vector3.ZERO
	velocity = Vector3.ZERO
	body_collision.set_deferred("disabled", spectator_mode)
	collision_layer = 0 if spectator_mode else 1
	collision_mask = 0 if spectator_mode else 1
	if spectator_mode:
		is_hidden = false
		if is_instance_valid(game_manager) and is_instance_valid(game_manager.stalker):
			game_manager.stalker.set("state", "patrol")
			game_manager.stalker.set("chase_lost_sight_time", 0.0)
		set_physics_process(true)
		noise_cooldown = 999999.0
	else:
		noise_cooldown = 0.0
	if is_instance_valid(held_item_anchor):
		held_item_anchor.visible = not spectator_mode and held_item_id != ""
	if spectator_mode:
		show_hint("РЕЖИМ СПЕКТАТОРА: WASD + мышь, Space/Ctrl — вверх/вниз. F — выйти.")
	else:
		show_hint("Режим спектатора выключен.")

func _process_spectator(delta: float) -> void:
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var local_direction := Vector3(input_vector.x, 0.0, input_vector.y)
	var direction := (global_transform.basis * local_direction).normalized()
	if Input.is_key_pressed(KEY_SPACE):
		direction.y += 1.0
	if Input.is_action_pressed("crouch"):
		direction.y -= 1.0
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	global_position += direction * SPECTATOR_SPEED * delta
	velocity = Vector3.ZERO

func is_spectator() -> bool:
	return spectator_mode

func _update_movement_noise(input_vector: Vector2, wants_crouch: bool) -> void:
	if spectator_mode or input_vector.length() < 0.1 or noise_cooldown > 0.0:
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

func lock_for_capture() -> void:
	capture_locked = true
	lockpick_target = null
	lockpick_hold_time = 0.0
	lockpick_progress = 0.0
	velocity = Vector3.ZERO

func _try_interact() -> void:
	if capture_locked:
		return
	var target := get_aimed_interactable()
	if target != null and target.has_method("interact"):
		target.interact(self)

func _try_interact_spectator() -> void:
	if capture_locked:
		return
	# Spectator dispatches the same interaction method as normal gameplay.
	_try_interact()

func _update_aim_highlight() -> void:
	var aimed := get_aimed_interactable()
	var next_item: Node = null
	if aimed is Node and str(aimed.get("kind")) == "item":
		next_item = aimed as Node
	_set_hovered_item_target(next_item)


func _set_hovered_item_target(next_item: Node) -> void:
	if hovered_item_target == next_item:
		return
	if is_instance_valid(hovered_item_target) and hovered_item_target.has_method("set_hovered"):
		hovered_item_target.call("set_hovered", false)
	hovered_item_target = next_item
	if is_instance_valid(hovered_item_target) and hovered_item_target.has_method("set_hovered"):
		hovered_item_target.call("set_hovered", true)


func register_toggle_action(interactable: Node) -> void:
	if not is_instance_valid(interactable):
		return
	var now := Time.get_ticks_msec()
	if last_toggled_interactable != interactable or last_toggle_action_msec <= 0 or now - last_toggle_action_msec > TOGGLE_STREAK_RESET_MSEC:
		consecutive_toggle_count = 0
	consecutive_toggle_count += 1
	last_toggled_interactable = interactable
	last_toggle_action_msec = now
	if consecutive_toggle_count >= TOGGLE_ACTIONS_BEFORE_COOLDOWN:
		interactable.set("action_cooldown_until_msec", now + TOGGLE_ACTION_COOLDOWN_MSEC)
		consecutive_toggle_count = 0
		show_hint("Механизм заклинило на секунду после частых движений.")


func get_aimed_interactable() -> Object:
	# Inside an open wardrobe, resolve its own door interaction from the scene group.
	# Do not rely on wardrobe_entry_clearance_spot here: movement/clearance updates can
	# clear that temporary reference while the player is still physically inside.
	if not is_hidden:
		for wardrobe_candidate in get_tree().get_nodes_in_group("hiding_wardrobe"):
			if not is_instance_valid(wardrobe_candidate) or not wardrobe_candidate.has_method("get_prompt"):
				continue
			if str(wardrobe_candidate.get("kind")) != "wardrobe" or not bool(wardrobe_candidate.get("wardrobe_open")):
				continue
			var candidate_body := wardrobe_candidate.get("wardrobe_body") as Node3D
			if not is_instance_valid(candidate_body):
				continue
			var candidate_local_position: Vector3 = candidate_body.to_local(global_position)
			var physically_inside_wardrobe := (
				candidate_local_position.z >= -0.18
				and candidate_local_position.z <= 0.29
				and absf(candidate_local_position.x) <= 0.39
			)
			if physically_inside_wardrobe:
				return wardrobe_candidate
	# While hidden, retain the exact wardrobe interaction for the exit action.
	# If the reference was cleared while entering/hiding, reacquire the wardrobe
	# physically surrounding the player instead of waiting for an E press.
	if is_hidden:
		if is_instance_valid(hidden_from) and str(hidden_from.get("kind")) == "wardrobe":
			return hidden_from
		for hidden_wardrobe in get_tree().get_nodes_in_group("hiding_wardrobe"):
			if not is_instance_valid(hidden_wardrobe) or str(hidden_wardrobe.get("kind")) != "wardrobe":
				continue
			var hidden_wardrobe_body := hidden_wardrobe.get("wardrobe_body") as Node3D
			if not is_instance_valid(hidden_wardrobe_body):
				continue
			var hidden_local_position: Vector3 = hidden_wardrobe_body.to_local(global_position)
			if hidden_local_position.z >= -0.18 and hidden_local_position.z <= 0.29 and absf(hidden_local_position.x) <= 0.39:
				hidden_from = hidden_wardrobe
				return hidden_wardrobe
	var ray_from: Vector3 = interaction_ray.global_position
	var ray_to: Vector3 = interaction_ray.to_global(interaction_ray.target_position)
	var world_ray_direction := (ray_to - ray_from).normalized()

	# When the player has a lockpick, query its dedicated layer first. The broad
	# door interaction cylinder must not mask the small keyhole Area3D in front view.
	if has_item("lockpick"):
		var lockpick_query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 4)
		lockpick_query.collide_with_areas = true
		lockpick_query.collide_with_bodies = false
		lockpick_query.hit_from_inside = true
		lockpick_query.exclude = [get_rid()]
		var lockpick_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(lockpick_query)
		if not lockpick_hit.is_empty():
			var lockpick_candidate: Object = lockpick_hit.get("collider")
			if lockpick_candidate != null and lockpick_candidate.has_method("get_prompt") and str(lockpick_candidate.get("kind")) == "lockpick":
				return lockpick_candidate

	interaction_ray.force_raycast_update()

	var primary_target: Object = null
	if interaction_ray.is_colliding():
		primary_target = interaction_ray.get_collider()

	# The moving drawer body can be the first physical hit when aiming from
	# inside the cabinet. Resolve it back to its own drawer interaction Area.
	if primary_target is CollisionObject3D:
		for drawer_node in get_tree().get_nodes_in_group("prison_drawer"):
			if drawer_node.get("drawer_visual") == primary_target:
				primary_target = drawer_node
				break

	var allow_item_through_drawer := false
	if primary_target != null and primary_target.has_method("get_prompt"):
		var primary_kind := str(primary_target.get("kind"))
		if primary_kind == "item":
			# A lockpick inside a closed drawer must never override opening it.
			# In an open drawer, the drawer remains selected by default; pickup
			# requires a deliberate downward aim into the tray.
			var item_owner: Node = primary_target.get_parent()
			var containing_drawer: Area3D = null
			var ancestor_depth := 0
			while item_owner != null and ancestor_depth < 4:
				for sibling in item_owner.get_children():
					if sibling is Area3D and str((sibling as Area3D).get("kind")) == "drawer":
						containing_drawer = sibling as Area3D
						break
				if containing_drawer != null:
					break
				item_owner = item_owner.get_parent()
				ancestor_depth += 1
			if containing_drawer != null:
				if not bool(containing_drawer.get("opened")):
					return null if is_hidden else containing_drawer
				allow_item_through_drawer = true
			if is_hidden:
				return null
			return primary_target
		if primary_kind == "drawer":
			if not bool(primary_target.get("opened")):
				return null if is_hidden else primary_target
			allow_item_through_drawer = true
		elif primary_kind != "door":
			return null if is_hidden else primary_target

	# Exclude moving drawer bodies and their broad interaction volumes, but not the
	# small item Area3D that lives inside the tray.
	if primary_target == null or allow_item_through_drawer:
		var item_query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, interaction_ray.collision_mask)
		item_query.collide_with_areas = true
		item_query.collide_with_bodies = false
		item_query.hit_from_inside = true
		var item_exclusions: Array[RID] = [get_rid()]
		for drawer_node in get_tree().get_nodes_in_group("prison_drawer"):
			if drawer_node is CollisionObject3D:
				item_exclusions.append((drawer_node as CollisionObject3D).get_rid())
			var drawer_body := drawer_node.get_parent() as CollisionObject3D
			if drawer_body != null:
				item_exclusions.append(drawer_body.get_rid())
		item_query.exclude = item_exclusions
		var item_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(item_query)
		if not item_hit.is_empty():
			var item_target: Object = item_hit.get("collider")
			if item_target != null and item_target.has_method("get_prompt") and str(item_target.get("kind")) == "item":
				if is_hidden:
					return null
				return item_target

	if primary_target != null and primary_target.has_method("get_prompt") and primary_target.has_method("interact"):
		if str(primary_target.get("kind")) == "door":
			var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, interaction_ray.collision_mask)
			query.collide_with_areas = true
			query.collide_with_bodies = false
			query.hit_from_inside = true
			query.exclude = [get_rid(), primary_target.get_rid()]
			var secondary_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
			if not secondary_hit.is_empty():
				var secondary_target: Object = secondary_hit.get("collider")
				if secondary_target != null and secondary_target.has_method("get_prompt") and str(secondary_target.get("kind")) == "lockpick":
					primary_target = secondary_target
		if is_hidden and str(primary_target.get("kind")) != "wardrobe":
			return null
		return primary_target
	return null

func get_interaction_prompt() -> String:
	var target := get_aimed_interactable()
	if target != null:
		return str(target.get_prompt(self))
	if is_hidden:
		return "Наведи на дверцу шкафа — E, чтобы выйти"
	return ""

func add_item(item_id: String, item_title: String) -> void:
	var replaced_title := ""
	if held_item_id != "":
		replaced_title = held_item_title
		# Keep the replaced item clear of the new item that will occupy the hand.
		_drop_held_item(false, true, true)

	inventory.clear()
	held_item_id = item_id
	held_item_title = item_title
	inventory[item_id] = true
	_refresh_held_item_visual()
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
		_animate_held_item_exit()
	return true


func _drop_held_item(show_message: bool = true, animate_exit: bool = true, offset_replacement: bool = false) -> bool:
	if held_item_id == "":
		return false

	var dropped_id := held_item_id
	var dropped_title := held_item_title
	# The validator also exercises item replacement before the player is added to
	# the SceneTree. Use composed local transforms in that case; global_transform
	# getters log errors for nodes outside the tree.
	var player_world_transform: Transform3D = global_transform if is_inside_tree() else transform
	var origin_position: Vector3 = player_world_transform.origin
	var forward: Vector3 = -player_world_transform.basis.z
	var hand_position: Vector3 = origin_position + player_world_transform.basis * Vector3(0.0, 1.25, -0.30)
	if is_instance_valid(camera):
		var camera_world_transform: Transform3D = camera.global_transform if camera.is_inside_tree() else player_world_transform * head.transform * camera.transform
		hand_position = camera_world_transform.origin + forward * 0.30
	if is_hidden:
		# The hand model is hidden inside the cabinet; release from the player's
		# actual position so the item remains inside the wardrobe shell.
		hand_position = origin_position + Vector3(0.0, 0.52, 0.0)
	elif is_instance_valid(held_item_anchor):
		# Spawn at the same transform as the visible right-hand model, not at the
		# camera origin. The rigid body then falls vertically under gravity.
		var hand_anchor_transform: Transform3D = held_item_anchor.global_transform if held_item_anchor.is_inside_tree() else player_world_transform * head.transform * camera.transform * held_item_anchor.transform
		hand_position = hand_anchor_transform.origin
	if offset_replacement:
		# The old item must not overlap the new item when inventory is replaced.
		hand_position += player_world_transform.basis.z * 0.32

	var drop_position := hand_position
	var throw_origin := hand_position
	if game_manager != null and game_manager.has_method("spawn_dropped_item"):
		var resolved_position: Variant = game_manager.spawn_dropped_item(dropped_id, dropped_title, drop_position, throw_origin)
		if typeof(resolved_position) == TYPE_VECTOR3:
			drop_position = resolved_position

	inventory.erase(dropped_id)
	held_item_id = ""
	held_item_title = ""
	if animate_exit:
		_animate_held_item_exit()
	else:
		if is_instance_valid(held_item_visual):
			held_item_visual.queue_free()
		held_item_visual = null
		if is_instance_valid(held_item_anchor):
			held_item_anchor.visible = false
	# The impact callback emits noise only after the rigid body touches a surface.
	if show_message:
		show_hint("Предмет выброшен: %s." % dropped_title)
	return true
func drop_held_item_for_capture() -> void:
	# The world item drops from the hand, but its first-person mesh disappears immediately.
	_drop_held_item(false, false)


func play_capture_fall() -> void:
	if capture_fall_in_progress:
		return
	capture_fall_in_progress = true
	velocity = Vector3.ZERO
	spectator_mode = false
	if is_instance_valid(body_collision):
		body_collision.set_deferred("disabled", true)
	if is_instance_valid(camera):
		# A sharp recoil at contact makes the hit readable before the body collapses.
		var impact := create_tween()
		impact.set_parallel(true)
		impact.set_trans(Tween.TRANS_EXPO)
		impact.set_ease(Tween.EASE_OUT)
		impact.tween_property(camera, "rotation:x", deg_to_rad(-11.0), 0.075)
		impact.tween_property(camera, "rotation:z", deg_to_rad(8.0), 0.075)
		impact.tween_property(camera, "fov", 91.0, 0.075)
		await get_tree().create_timer(0.075).timeout
		var fall := create_tween()
		fall.set_parallel(true)
		fall.set_trans(Tween.TRANS_QUINT)
		fall.set_ease(Tween.EASE_IN)
		fall.tween_property(head, "position:y", 0.48, 0.58)
		fall.tween_property(camera, "rotation:x", deg_to_rad(30.0), 0.58)
		fall.tween_property(camera, "rotation:z", 0.0, 0.58)
		fall.tween_property(camera, "fov", 70.0, 0.58)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_physics_process(false)

func _animate_held_item_exit() -> void:
	if not is_instance_valid(held_item_visual):
		held_item_visual = null
		if is_instance_valid(held_item_anchor):
			held_item_anchor.visible = false
		return
	var visual_to_remove := held_item_visual
	held_item_visual = null
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(visual_to_remove, "scale", Vector3.ZERO, 0.14)
	tween.tween_callback(visual_to_remove.queue_free)
	if held_item_id == "" and is_instance_valid(held_item_anchor):
		held_item_anchor.visible = false

func _disable_cast_shadows_recursive(root_node: Node) -> void:
	if root_node is GeometryInstance3D:
		(root_node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in root_node.get_children():
		_disable_cast_shadows_recursive(child)

func _refresh_held_item_visual() -> void:
	if not is_instance_valid(held_item_anchor):
		return
	if is_instance_valid(held_item_visual):
		held_item_visual.queue_free()
	held_item_visual = null
	if held_item_id == "":
		held_item_anchor.visible = false
		return

	held_item_anchor.visible = true
	held_item_visual = Node3D.new()
	held_item_visual.name = "Held_%s" % held_item_id
	held_item_anchor.add_child(held_item_visual)

	if held_item_id == "key":
		var metal := _held_material(Color("#d8ae5b"), 0.24)
		metal.metallic = 0.72
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.045
		ring_mesh.outer_radius = 0.068
		ring_mesh.ring_segments = 10
		ring_mesh.rings = 16
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.rotation.x = PI * 0.5
		ring.position = Vector3(-0.09, 0.0, 0.0)
		ring.material_override = metal
		held_item_visual.add_child(ring)
		var shaft_mesh := CylinderMesh.new()
		shaft_mesh.top_radius = 0.013
		shaft_mesh.bottom_radius = 0.013
		shaft_mesh.height = 0.22
		var shaft := MeshInstance3D.new()
		shaft.mesh = shaft_mesh
		shaft.rotation.z = PI * 0.5
		shaft.position = Vector3(0.045, 0.0, 0.0)
		shaft.material_override = metal
		held_item_visual.add_child(shaft)
		var tooth := MeshInstance3D.new()
		var tooth_mesh := BoxMesh.new()
		tooth_mesh.size = Vector3(0.05, 0.02, 0.04)
		tooth.mesh = tooth_mesh
		tooth.position = Vector3(0.12, -0.05, 0.0)
		tooth.material_override = metal
		held_item_visual.add_child(tooth)
	elif held_item_id == "fuse" or held_item_id == "archive_fuse":
		var fuse := MeshInstance3D.new()
		var fuse_mesh := CylinderMesh.new()
		fuse_mesh.top_radius = 0.06
		fuse_mesh.bottom_radius = 0.06
		fuse_mesh.height = 0.29
		fuse.mesh = fuse_mesh
		fuse.material_override = _held_material(Color("#9dbb9a"), 0.32)
		held_item_visual.add_child(fuse)
		var cap := MeshInstance3D.new()
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.068
		cap_mesh.bottom_radius = 0.068
		cap_mesh.height = 0.035
		cap.mesh = cap_mesh
		cap.position.y = 0.15
		cap.material_override = _held_material(Color("#7f8982"), 0.24)
		held_item_visual.add_child(cap)
	elif held_item_id == "archive_pass":
		_attach_held_model("res://assets/models/archive_keycard.glb", 0.68, Vector3(0.001, 0.087, 0.0))
	elif held_item_id == "archive_file":
		_attach_held_model("res://assets/models/furniture_books.glb", 2.0, Vector3(0.075, 0.052, -0.04725))
	elif held_item_id == "lockpick":
		_attach_held_model("res://assets/models/user_lockpick.glb", 0.25, Vector3(-0.2045, 0.081, 0.0), Vector3(0.0, 0.0, deg_to_rad(-10.0)))
	else:
		var fallback := MeshInstance3D.new()
		var fallback_mesh := BoxMesh.new()
		fallback_mesh.size = Vector3(0.18, 0.1, 0.24)
		fallback.mesh = fallback_mesh
		fallback.material_override = _held_material(Color("#bd9b55"), 0.45)
		held_item_visual.add_child(fallback)

	_disable_cast_shadows_recursive(held_item_visual)
	held_item_visual.scale = Vector3.ONE * 0.08
	var pickup_tween := create_tween()
	pickup_tween.set_trans(Tween.TRANS_BACK)
	pickup_tween.set_ease(Tween.EASE_OUT)
	pickup_tween.tween_property(held_item_visual, "scale", Vector3.ONE, 0.22)

func _attach_held_model(model_path: String, model_scale: float, model_center: Vector3, model_rotation: Vector3 = Vector3.ZERO) -> void:
	var packed_scene := load(model_path) as PackedScene
	if packed_scene == null or held_item_visual == null:
		return
	var model := packed_scene.instantiate() as Node3D
	if model == null:
		return
	model.scale = Vector3.ONE * model_scale
	model.position = -(model_center * model_scale)
	model.rotation = model_rotation
	held_item_visual.add_child(model)

func _held_material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _update_held_item_bob(delta: float) -> void:
	if not is_instance_valid(held_item_anchor) or not is_instance_valid(held_item_visual):
		return
	var is_moving := Vector2(velocity.x, velocity.z).length() > 0.25
	held_item_bob_time += delta * (7.5 if is_moving else 1.8)
	var amplitude := 0.012 if is_moving else 0.003
	held_item_anchor.position.y = -0.30 + sin(held_item_bob_time) * amplitude

func show_hint(message: String) -> void:
	hint_requested.emit(message)

func set_wardrobe_entry_clearance(spot: Node3D, enabled: bool) -> void:
	if enabled:
		wardrobe_entry_clearance_spot = spot
		if body_collision.shape is CapsuleShape3D:
			(body_collision.shape as CapsuleShape3D).radius = 0.18
		return
	wardrobe_entry_clearance_spot = null
	if not is_hidden and body_collision.shape is CapsuleShape3D:
		(body_collision.shape as CapsuleShape3D).radius = 0.32

func _update_wardrobe_entry_clearance() -> void:
	if is_hidden or not is_instance_valid(wardrobe_entry_clearance_spot):
		return
	var wardrobe_body := wardrobe_entry_clearance_spot.get("wardrobe_body") as Node3D
	if not is_instance_valid(wardrobe_body):
		set_wardrobe_entry_clearance(wardrobe_entry_clearance_spot, false)
		return
	var local_position: Vector3 = wardrobe_body.to_local(global_position)
	# Keep the narrow capsule while approaching/inside the open cabinet; restore it only after
	# walking well clear of the doorway or moving away around the side.
	if local_position.z > 1.70 or absf(local_position.x) > 0.85:
		set_wardrobe_entry_clearance(wardrobe_entry_clearance_spot, false)

func toggle_hiding_spot(spot: Node3D, preserve_position: bool = false) -> void:
	if is_hidden:
		leave_hiding_spot()
		return
	if GameState.modifiers.get("locked_hiding", false):
		show_hint("Это укрытие заблокировано выбранным усложнением.")
		return
	var stalker_can_see_entry := bool(spot.get_meta("entry_was_seen", false))
	if is_instance_valid(game_manager) and is_instance_valid(game_manager.stalker):
		stalker_can_see_entry = stalker_can_see_entry or game_manager.stalker.call("_can_see_target")
	spot.set_meta("entry_was_seen", stalker_can_see_entry)
	is_hidden = true
	hidden_from = spot
	is_sprinting = false
	# A narrow cabinet requires a smaller capsule radius, but the body remains physical
	# so the player can walk inside and cannot clip through the wardrobe shell.
	var is_wardrobe_spot := spot.get("wardrobe_body") is Node3D
	wardrobe_entry_clearance_spot = spot if is_wardrobe_spot else null
	if body_collision.shape is CapsuleShape3D:
		(body_collision.shape as CapsuleShape3D).radius = 0.18 if is_wardrobe_spot else 0.32
	if not preserve_position and spot.get("hidden_position") is Vector3:
		global_position = spot.get("hidden_position")
	# Keep the viewpoint at normal eye height so the slits line up naturally.
	camera.position = Vector3.ZERO
	if is_instance_valid(held_item_anchor):
		held_item_anchor.visible = false
	show_hint("Ты спрятался. Не выходи, пока Смотритель рядом.")

func leave_hiding_spot() -> void:
	# Opening the wardrobe door only releases the hiding state. Keep the narrow physical
	# capsule until the player has actually walked clear of the cabinet.
	var previous_spot := hidden_from
	is_hidden = false
	hidden_from = null
	var still_in_wardrobe := is_instance_valid(previous_spot) and previous_spot.get("wardrobe_body") is Node3D
	wardrobe_entry_clearance_spot = previous_spot if still_in_wardrobe else null
	if body_collision.shape is CapsuleShape3D:
		(body_collision.shape as CapsuleShape3D).radius = 0.18 if still_in_wardrobe else 0.32
	camera.position = Vector3.ZERO
	if held_item_id != "" and is_instance_valid(held_item_anchor):
		held_item_anchor.visible = true
	show_hint("Дверца открыта. Теперь можешь самостоятельно выйти.")
