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
var already_used := false

func get_prompt(player) -> String:
	match kind:
		"item":
			return "E — взять: %s" % title
		"door":
			if door_open:
				return "E — закрыть: %s" % title
			if required_item != "" and not already_used and not player.has_item(required_item):
				return "E — открыть: %s (нужен ключ)" % title
			return "E — открыть: %s" % title
		"fusebox":
			if already_used:
				return "Питание восстановлено"
			if not player.has_item("fuse"):
				return "Нужен предохранитель — щиток"
			return "E — установить предохранитель"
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
	match kind:
		"item":
			if not already_used:
				already_used = true
				player.add_item(item_id, title)
				queue_free()
		"door":
			_use_door(player)
		"fusebox":
			_use_fusebox(player)
		"hide":
			player.toggle_hiding_spot(self)
		"exit":
			if game_manager != null and bool(game_manager.exit_powered):
				game_manager.complete_escape()
			else:
				player.show_hint("На выходе нет питания. Нужно запустить генератор.")

func _use_door(player) -> void:
	if blocking_shape == null:
		return
	if not door_open and required_item != "" and not already_used:
		if not player.has_item(required_item):
			player.show_hint("Дверь заперта. Нужен подходящий ключ.")
			return
		player.consume_item(required_item)
		already_used = true
		player.show_hint("Ключ подошёл. Дверь открыта.")
	if required_item != "" and not already_used:
		return
	door_open = not door_open
	blocking_shape.disabled = door_open
	if door_visual != null:
		door_visual.rotation.y = deg_to_rad(door_open_angle) if door_open else 0.0
	if game_manager != null and game_manager.has_method("refresh_stalker_navigation"):
		game_manager.refresh_stalker_navigation()
	player.show_hint("Дверь открыта." if door_open else "Дверь закрыта.")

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
