extends Node

const SETTINGS_PATH := "user://where_he_keeps_you.cfg"

var game_mode: String = "single"
var difficulty: String = "normal"
var modifiers: Dictionary = {
	"no_hints": false,
	"dark_night": false,
	"one_life": false,
	"fast_stalker": false,
	"fewer_items": false,
	"random_traps": false,
	"locked_hiding": false,
	"time_limit": false
}
var graphics: Dictionary = {
	"quality": "low",
	"resolution": "1280x720",
	"fullscreen": false,
	"vsync": true,
	"fps_limit": 60
}

func _ready() -> void:
	_ensure_input_actions()
	load_settings()

func _ensure_input_actions() -> void:
	var bindings := {
		"move_forward": KEY_W,
		"move_backward": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"sprint": KEY_SHIFT,
		"crouch": KEY_CTRL,
		"interact": KEY_E,
		"flashlight": KEY_F,
		"drop_item": KEY_Q,
		"pause": KEY_ESCAPE
	}
	for action_name in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var key_event := InputEventKey.new()
		key_event.physical_keycode = int(bindings[action_name])
		InputMap.action_add_event(action_name, key_event)

func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		graphics["quality"] = config.get_value("graphics", "quality", "low")
		graphics["resolution"] = config.get_value("graphics", "resolution", "1280x720")
		graphics["fullscreen"] = config.get_value("graphics", "fullscreen", false)
		graphics["vsync"] = config.get_value("graphics", "vsync", true)
		graphics["fps_limit"] = config.get_value("graphics", "fps_limit", 60)
	apply_display_settings()

func save_settings() -> void:
	var config := ConfigFile.new()
	for key in graphics.keys():
		config.set_value("graphics", key, graphics[key])
	var result := config.save(SETTINGS_PATH)
	if result != OK:
		push_warning("Не удалось сохранить настройки графики: %s" % result)

func apply_display_settings() -> void:
	var resolution_parts := str(graphics.get("resolution", "1280x720")).split("x")
	if resolution_parts.size() == 2:
		DisplayServer.window_set_size(Vector2i(int(resolution_parts[0]), int(resolution_parts[1])))
	var window_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(graphics.get("fullscreen", false)) else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(window_mode)
	var vsync_mode := DisplayServer.VSYNC_ENABLED if bool(graphics.get("vsync", true)) else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vsync_mode)
	Engine.max_fps = int(graphics.get("fps_limit", 60))
