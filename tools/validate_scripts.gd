extends SceneTree

const ITEM_LAYOUTS_SCRIPT := preload("res://scripts/item_layouts.gd")

class PromptTestPlayer:
	extends RefCounted
	var items: Dictionary = {}

	func has_item(item_id: String) -> bool:
		return bool(items.get(item_id, false))

class PromptTestGameManager:
	extends RefCounted
	var exit_powered: bool = false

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

	if not _test_interaction_prompts():
		quit(1)
		return
	if not _test_item_layouts():
		quit(1)
		return
	if not _test_stalker_hearing():
		quit(1)
		return

	print("All GDScript files loaded; interaction, nine solvable item layouts and Stalker hearing tests passed.")
	quit(0)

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
	if str(door.call("get_prompt", test_player)) != "E — открыть: Кладовая (нужен ключ)":
		push_error("Locked door prompt test failed.")
		return false
	test_player.items["key"] = true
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

	return true

func _test_item_layouts() -> bool:
	var layouts: Array[Dictionary] = ITEM_LAYOUTS_SCRIPT.get_layouts()
	if layouts.size() != 9:
		push_error("Expected nine curated item layouts (3 key spots x 3 fuse spots).")
		return false

	var layout_ids: Dictionary = {}
	var key_spawn_ids: Dictionary = {}
	var fuse_spawn_ids: Dictionary = {}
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

	if key_spawn_ids.size() != 3 or fuse_spawn_ids.size() != 3:
		push_error("Item layout catalogue does not expose three distinct key and fuse locations.")
		return false

	for attempt in range(40):
		var selected: Dictionary = ITEM_LAYOUTS_SCRIPT.choose_random_layout()
		var selected_id := str(selected.get("id", ""))
		if selected.is_empty() or not layout_ids.has(selected_id) or not ITEM_LAYOUTS_SCRIPT.is_solvable(selected):
			push_error("Random item layout selection returned an invalid layout.")
			return false

	return true

func _test_stalker_hearing() -> bool:
	var stalker_script: Script = load("res://scripts/stalker.gd")
	var test_stalker: Node = stalker_script.new()
	test_stalker.set("target", PromptTestPlayer.new())
	test_stalker.set("base_speed", 3.0)
	test_stalker.call("hear_noise", Vector3(3.0, 0.0, 4.0), 8.0)
	if str(test_stalker.get("state")) != "search":
		push_error("Stalker did not enter search state after hearing a noise.")
		return false
	if test_stalker.get("last_known_position") != Vector3(3.0, 0.0, 4.0):
		push_error("Stalker did not store the noise position.")
		return false
	return true
