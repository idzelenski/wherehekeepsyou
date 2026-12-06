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
var drawer_contains_lockpick := false
var wardrobe_door: Node3D
var wardrobe_body: Node3D
var hidden_position := Vector3.ZERO
var exit_position := Vector3.ZERO
var opened := false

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
			if required_item != "" and not already_used and not player.has_item(required_item):
				return "E — открыть: %s (нужен %s)" % [title, _required_item_label()]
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
			return "E — выдвинуть: %s" % title if not opened else "Ящик уже открыт"
		"wardrobe":
			return "E — закрыть шкаф и спрятаться" if not player.is_hidden else "E — выйти из шкафа"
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
			_use_door(player)
		"drawer":
			_open_drawer(player)
		"wardrobe":
			_toggle_wardrobe(player)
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

func _open_drawer(player) -> void:
	if opened:
		return
	opened = true
	if drawer_visual != null:
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(drawer_visual, "position:z", drawer_visual.position.z + 0.34, 0.38)
	if drawer_contains_lockpick and game_manager != null and game_manager.has_method("spawn_lockpick"):
		game_manager.spawn_lockpick(global_position)
		player.show_hint("В ящике что-то блеснуло. Отмычка!")
	else:
		player.show_hint("Пусто. Проверь остальные ящики.")

func open_wardrobe_for_stalker() -> void:
	if wardrobe_door != null:
		var stalker_tween := create_tween()
		stalker_tween.tween_property(wardrobe_door, "rotation:y", deg_to_rad(-92.0), 0.24)
	if wardrobe_body != null:
		wardrobe_body.set_meta("door_forced_open", true)

func _toggle_wardrobe(player) -> void:
	if player.is_hidden:
		player.leave_hiding_spot()
		if wardrobe_door != null:
			wardrobe_door.rotation.y = 0.0
		return
	if wardrobe_door != null:
		var open_tween := create_tween()
		open_tween.tween_property(wardrobe_door, "rotation:y", deg_to_rad(-78.0), 0.28)
	player.toggle_hiding_spot(self)
	if wardrobe_door != null:
		var close_tween := create_tween()
		close_tween.tween_property(wardrobe_door, "rotation:y", 0.0, 0.34)

func complete_lockpick(player) -> void:
	if already_used:
		return
	if not player.has_item("lockpick"):
		player.show_hint("Отмычки больше нет.")
		return
	already_used = true
	player.consume_item("lockpick")
	if blocking_shape != null:
		blocking_shape.set_deferred("disabled", true)
	if door_visual != null:
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(door_visual, "rotation:y", deg_to_rad(92.0), 0.85)
	player.show_hint("Щёлк! Замок поддался. Дверь открыта.")

func _use_door(player) -> void:
	if blocking_shape == null or door_animating:
		return
	if not door_open and required_item != "" and not already_used:
		if not player.has_item(required_item):
			player.show_hint("Дверь заперта. Нужен %s." % _required_item_label())
			return
		player.consume_item(required_item)
		already_used = true
		player.show_hint("%s использован. Дверь открыта." % _required_item_label().capitalize())
	if required_item != "" and not already_used:
		return

	door_open = not door_open
	door_animating = true
	# Keep the AnimatableBody3D collider enabled during the entire swing.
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
	if blocking_shape != null:
		blocking_shape.set_deferred("disabled", false)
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
