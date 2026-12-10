extends Area3D

var kind: String = "item"
var item_id: String = ""
var title: String = "Предмет"
var required_item: String = ""
var message: String = ""
var game_manager
var blocking_shape: CollisionShape3D
var door_visual: Node3D
var door_open_angle: float = 90.0
var door_open := false
var door_animating := false
var already_used := false
var drawer_visual: Node3D
var drawer_closed_position := Vector3.ZERO
var drawer_contains_lockpick := false
var drawer_reward_revealed := false
var device_water_mesh: Node3D
var device_water_stream: Node3D
var device_audio_player: AudioStreamPlayer3D
var toilet_cooldown_until_msec: int = 0
var device_active := false
var door_interaction: Area3D
var wardrobe_door: Node3D
var wardrobe_doors: Array[Node3D] = []
var wardrobe_open_angles: Array[float] = []
var wardrobe_closed_angles: Array[float] = []
var wardrobe_body: Node3D
var hidden_position := Vector3.ZERO
var exit_position := Vector3.ZERO
var opened := false
var wardrobe_open := false
var action_cooldown_until_msec: int = 0
var item_hovered := false
var hover_overlay_material: StandardMaterial3D

func get_prompt(player) -> String:
	match kind:
		"item":
			if player.has_method("has_held_item") and player.has_held_item():
				return "E — взять: %s (предмет в руке выпадет)" % title
			return "E — взять: %s" % title
		"door":
			if door_animating:
				return "Дверь движется..."
			if door_open:
				return "E — закрыть: %s" % title
			if required_item != "" and not already_used:
				return "E — открыть: %s (сначала вскрой замок отмычкой)" % title
			return "E — открыть: %s" % title
		"fusebox":
			if already_used:
				return "Питание восстановлено"
			if not player.has_item("fuse"):
				return "Нужен предохранитель — щиток"
			return "E — установить предохранитель"
		"lockpick":
			if already_used:
				return "Замок уже вскрыт"
			return "ПКМ удерживать — вскрыть точную скважину" if player.has_item("lockpick") else "Нужна отмычка — поищи в ящиках"
		"drawer":
			return "E — задвинуть: %s" % title if opened else "E — выдвинуть: %s" % title
		"sink":
			return "E — выключить воду" if device_active else "E — включить воду"
		"toilet":
			var remaining := maxi(0, int(ceil(float(toilet_cooldown_until_msec - Time.get_ticks_msec()) / 1000.0)))
			return "Смыв остывает: %d с" % remaining if remaining > 0 else "E — смыть воду"
		"wardrobe":
			if player.is_hidden:
				return "E — открыть дверцу и выйти"
			return "E — закрыть дверцу шкафа" if wardrobe_open else "E — открыть дверцу шкафа"
		"hide":
			if GameState.modifiers.get("locked_hiding", false):
				return "Укрытие недоступно"
			return "E — спрятаться: %s" % title
		"exit":
			if game_manager != null and bool(game_manager.exit_powered):
				return "E — покинуть комплекс"
			return "Выход обесточен"
	return "E — взаимодействовать"

func interact(player) -> void:
	if kind == "door" and door_animating:
		return
	if kind == "door" or kind == "drawer" or kind == "wardrobe":
		var now := Time.get_ticks_msec()
		var is_wardrobe_exit := kind == "wardrobe" and player != null and bool(player.get("is_hidden"))
		if now < action_cooldown_until_msec and not is_wardrobe_exit:
			if player != null and player.has_method("show_hint"):
				player.show_hint("Подожди секунду перед следующим движением.")
			return
	match kind:
		"item":
			if not already_used:
				already_used = true
				player.add_item(item_id, title)
				var item_root := get_parent()
				if item_root is RigidBody3D:
					item_root.queue_free()
				else:
					queue_free()
		"door":
			var was_open := door_open
			_use_door(player)
			if door_open != was_open and player != null and player.has_method("register_toggle_action"):
				player.register_toggle_action(self)
		"drawer":
			var was_open := opened
			_open_drawer(player)
			if opened != was_open and player != null and player.has_method("register_toggle_action"):
				player.register_toggle_action(self)
		"sink":
			_toggle_sink_water(player)
		"toilet":
			_flush_toilet(player)
		"wardrobe":
			var was_open := wardrobe_open
			var was_hidden := bool(player.get("is_hidden")) if player != null else false
			_toggle_wardrobe(player)
			var is_hidden_now := bool(player.get("is_hidden")) if player != null else false
			if (wardrobe_open != was_open or is_hidden_now != was_hidden) and player != null and player.has_method("register_toggle_action"):
				player.register_toggle_action(self)
		"lockpick":
			player.show_hint("Наведи точно на скважину и удерживай ПКМ с отмычкой.")
		"fusebox":
			_use_fusebox(player)
		"hide":
			player.toggle_hiding_spot(self)
		"exit":
			if game_manager != null and bool(game_manager.exit_powered):
				game_manager.complete_escape()
			else:
				player.show_hint("На выходе нет питания. Нужно запустить генератор.")


func set_hovered(value: bool) -> void:
	if kind != "item" or item_hovered == value:
		return
	item_hovered = value
	if value and hover_overlay_material == null:
		hover_overlay_material = StandardMaterial3D.new()
		hover_overlay_material.albedo_color = Color(0.40, 1.0, 0.58, 0.26)
		hover_overlay_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hover_overlay_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hover_overlay_material.emission_enabled = true
		hover_overlay_material.emission = Color(0.10, 0.90, 0.30)
		hover_overlay_material.emission_energy_multiplier = 0.75
		hover_overlay_material.render_priority = 1
	for mesh_node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as GeometryInstance3D
		if mesh_instance != null:
			mesh_instance.material_overlay = hover_overlay_material if value else null

func _open_drawer(player) -> void:
	opened = not opened
	if drawer_visual != null:
		var target_position := drawer_closed_position + Vector3(0.0, 0.0, 0.34 if opened else 0.0)
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(drawer_visual, "position", target_position, 0.32)
		if game_manager != null and game_manager.has_method("refresh_stalker_navigation"):
			tween.finished.connect(game_manager.refresh_stalker_navigation)
	if opened and drawer_contains_lockpick and not drawer_reward_revealed and game_manager != null and game_manager.has_method("spawn_lockpick"):
		drawer_reward_revealed = true
		game_manager.spawn_lockpick(self)
		player.show_hint("Внутри ящика лежит отмычка!")
	elif opened:
		player.show_hint("Ящик выдвинут. Нажми E ещё раз, чтобы задвинуть его.")
	else:
		player.show_hint("Ящик закрыт.")

func _toggle_sink_water(player) -> void:
	device_active = not device_active
	if is_instance_valid(device_water_mesh):
		device_water_mesh.visible = device_active
	if is_instance_valid(device_water_stream):
		device_water_stream.visible = device_active
	if is_instance_valid(device_audio_player):
		if device_active:
			device_audio_player.play()
		else:
			device_audio_player.stop()
	if game_manager != null and game_manager.has_method("emit_world_noise"):
		game_manager.emit_world_noise(global_position, 8.5 if device_active else 6.0)
	player.show_hint("Кран включён." if device_active else "Кран выключен.")

func _flush_toilet(player) -> void:
	var now := Time.get_ticks_msec()
	if now < toilet_cooldown_until_msec:
		var left := int(ceil(float(toilet_cooldown_until_msec - now) / 1000.0))
		player.show_hint("Смыв ещё не готов: %d сек." % left)
		return
	toilet_cooldown_until_msec = now + 10000
	if is_instance_valid(device_water_mesh):
		var swirl := create_tween()
		swirl.set_parallel(true)
		swirl.set_trans(Tween.TRANS_CUBIC)
		swirl.set_ease(Tween.EASE_IN_OUT)
		swirl.tween_property(device_water_mesh, "rotation:y", device_water_mesh.rotation.y + TAU * 2.0, 1.2)
		swirl.tween_property(device_water_mesh, "scale", Vector3(0.02, 1.0, 0.02), 0.62)
		swirl.chain().tween_property(device_water_mesh, "scale", Vector3.ONE, 0.55)
	if is_instance_valid(device_audio_player):
		device_audio_player.play()
	if game_manager != null and game_manager.has_method("emit_world_noise"):
		game_manager.emit_world_noise(global_position, 10.5)
	player.show_hint("Смыв сработал.")

func _animate_wardrobe_doors(open: bool, duration: float = 0.34) -> void:
	var doors_to_animate: Array[Node3D] = wardrobe_doors.duplicate()
	if doors_to_animate.is_empty() and is_instance_valid(wardrobe_door):
		doors_to_animate.append(wardrobe_door)
	for index in range(doors_to_animate.size()):
		var door := doors_to_animate[index]
		if not is_instance_valid(door):
			continue
		var closed_angle := wardrobe_closed_angles[index] if index < wardrobe_closed_angles.size() else 0.0
		var open_angle := wardrobe_open_angles[index] if index < wardrobe_open_angles.size() else deg_to_rad(-82.0)
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(door, "rotation:y", open_angle if open else closed_angle, duration)

func open_wardrobe_for_stalker() -> void:
	wardrobe_open = true
	_animate_wardrobe_doors(true, 0.24)
	if wardrobe_body != null:
		wardrobe_body.set_meta("door_forced_open", true)

func _toggle_wardrobe(player) -> void:
	if player.is_hidden:
		# E while aiming at the real wardrobe door only opens it. No teleport or impulse.
		wardrobe_open = true
		_animate_wardrobe_doors(true, 0.24)
		player.leave_hiding_spot()
		set_meta("entry_was_seen", false)
		player.show_hint("Дверцы открылись. Теперь самостоятельно выйди из шкафа.")
		return

	if not wardrobe_open:
		wardrobe_open = true
		_animate_wardrobe_doors(true)
		if player.has_method("set_wardrobe_entry_clearance"):
			player.set_wardrobe_entry_clearance(self, true)
		player.show_hint("Дверцы шкафа открыты. Зайди внутрь и наведи на дверцу, чтобы закрыться.")
		return

	if not is_instance_valid(wardrobe_body):
		player.show_hint("Шкаф недоступен.")
		return
	var local_player_position: Vector3 = wardrobe_body.to_local(player.global_position)
	# From outside, E must close the open door instead of demanding that the
	# player enter the cabinet first. Only a player physically inside may hide.
	var player_is_inside := local_player_position.z >= -0.18 and local_player_position.z <= 0.29 and absf(local_player_position.x) <= 0.39
	if not player_is_inside:
		wardrobe_open = false
		_animate_wardrobe_doors(false)
		if player.has_method("set_wardrobe_entry_clearance"):
			player.set_wardrobe_entry_clearance(self, false)
		player.show_hint("Дверца шкафа закрыта.")
		return
	player.toggle_hiding_spot(self, true)
	wardrobe_open = false
	_animate_wardrobe_doors(false)
	player.show_hint("Ты внутри. Двигайся осторожно и смотри через щель между дверцами.")

func complete_lockpick(player) -> void:
	if already_used:
		return
	if not player.has_item("lockpick"):
		player.show_hint("Отмычки больше нет.")
		return
	already_used = true
	player.consume_item("lockpick")
	# Keep the door collider active: unlocking does not open or ghost the door.
	if is_instance_valid(door_interaction):
		door_interaction.set("already_used", true)
	player.lockpick_progress = 0.0
	player.show_hint("Щёлк! Замок вскрыт. Теперь наведи на дверь и нажми E, чтобы открыть её.")

func _use_door(player) -> void:
	if door_animating:
		return
	# A Stalker may force the physical leaf open, but that does not consume or
	# replace the player's lockpick. The player can still close the open leaf.
	if not door_open and not already_used:
		if door_visual != null:
			door_animating = true
			var shake := create_tween()
			shake.set_trans(Tween.TRANS_SINE)
			shake.tween_property(door_visual, "rotation:y", deg_to_rad(1.8), 0.055)
			shake.tween_property(door_visual, "rotation:y", deg_to_rad(-1.5), 0.075)
			shake.tween_property(door_visual, "rotation:y", 0.0, 0.06)
			shake.finished.connect(_finish_door_rattle)
		player.show_hint("Заперто. Нужно вскрыть скважину отмычкой.")
		return
	if blocking_shape == null:
		return
	door_open = not door_open
	door_animating = true
	blocking_shape.set_deferred("disabled", false)
	if door_visual != null:
		var target_rotation := Vector3(0.0, deg_to_rad(door_open_angle) if door_open else 0.0, 0.0)
		var swing := create_tween()
		swing.set_trans(Tween.TRANS_CUBIC)
		swing.set_ease(Tween.EASE_IN_OUT)
		swing.tween_property(door_visual, "rotation", target_rotation, 0.72)
		swing.finished.connect(_finish_door_swing)
	else:
		_finish_door_swing()
	player.show_hint("Дверь открывается." if door_open else "Дверь закрывается.")

func _finish_door_rattle() -> void:
	door_animating = false

func _finish_door_swing() -> void:
	door_animating = false
	if game_manager != null and game_manager.has_method("refresh_stalker_navigation"):
		game_manager.refresh_stalker_navigation()
	if game_manager != null and game_manager.has_method("on_door_state_changed"):
		game_manager.on_door_state_changed(title, door_open)


func can_stalker_open() -> bool:
	if kind != "door" or door_open or door_animating:
		return false
	return required_item == "" or already_used

func open_for_stalker() -> bool:
	if not can_stalker_open():
		return false
	door_open = true
	door_animating = true
	if door_visual != null:
		var target_rotation := Vector3(0.0, deg_to_rad(door_open_angle), 0.0)
		var swing := create_tween()
		swing.set_trans(Tween.TRANS_CUBIC)
		swing.set_ease(Tween.EASE_IN_OUT)
		swing.tween_property(door_visual, "rotation", target_rotation, 0.72)
		swing.finished.connect(_finish_door_swing)
	else:
		_finish_door_swing()
	return true

func _required_item_label() -> String:
	match required_item:
		"key":
			return "ключ"
		"archive_pass":
			return "пропуск в архив"
		"archive_fuse":
			return "резервный предохранитель"
		_:
			return "предмет"

func _use_fusebox(player) -> void:
	if already_used:
		player.show_hint("Питание уже восстановлено.")
		return
	if not player.has_item("fuse"):
		player.show_hint("В щитке не хватает предохранителя.")
		return
	player.consume_item("fuse")
	already_used = true
	if game_manager != null:
		game_manager.restore_power()
	player.show_hint("Генератор запущен. Теперь можно открыть выход.")
