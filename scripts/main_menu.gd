extends Control

var difficulty_option: OptionButton
var quality_option: OptionButton
var resolution_option: OptionButton
var fullscreen_check: CheckButton
var vsync_check: CheckButton
var modifier_checks: Dictionary = {}
var status_label: Label

const DIFFICULTIES := ["ghost", "easy", "normal", "hard", "extreme"]

func _ready() -> void:
	GameState.load_settings()
	_build_menu()

func _build_menu() -> void:
	var background := ColorRect.new()
	background.color = Color("#07110f")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var glow := ColorRect.new()
	glow.color = Color(0.10, 0.22, 0.17, 0.18)
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.offset_left = 0
	glow.offset_top = 0
	glow.offset_right = 0
	glow.offset_bottom = 0
	background.add_child(glow)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 650)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#0b1915")
	panel_style.border_color = Color("#29483a")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 30
	panel_style.content_margin_right = 30
	panel_style.content_margin_top = 24
	panel_style.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	var title := Label.new()
	title.text = "WHERE HE KEEPS YOU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#e2eee6"))
	content.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "ЗДЕСЬ ТИШИНА НЕ ОЗНАЧАЕТ, ЧТО ТЫ ОДИН"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color("#83a896"))
	content.add_child(subtitle)

	_add_separator(content)
	_add_section_title(content, "НОВАЯ ИГРА")

	var mode := OptionButton.new()
	mode.add_item("Одиночная игра")
	mode.add_item("Кооператив на двоих — следующий этап")
	mode.set_item_disabled(1, true)
	_add_option_row(content, "Режим", mode)

	difficulty_option = OptionButton.new()
	for label in ["Призрак", "Лёгкая", "Нормальная", "Сложная", "Экстремальная"]:
		difficulty_option.add_item(label)
	difficulty_option.select(DIFFICULTIES.find(GameState.difficulty) if DIFFICULTIES.has(GameState.difficulty) else 2)
	_add_option_row(content, "Сложность", difficulty_option)

	_add_section_title(content, "ДОПОЛНИТЕЛЬНЫЕ УСЛОЖНЕНИЯ")
	var modifier_grid := GridContainer.new()
	modifier_grid.columns = 2
	modifier_grid.add_theme_constant_override("h_separation", 20)
	modifier_grid.add_theme_constant_override("v_separation", 1)
	content.add_child(modifier_grid)
	var modifiers_info := [
		["no_hints", "Без подсказок"],
		["dark_night", "Почти полная темнота"],
		["one_life", "Одна жизнь"],
		["fast_stalker", "Быстрый Смотритель"],
		["fewer_items", "Меньше предметов"],
		["random_traps", "Случайные ловушки"],
		["locked_hiding", "Закрытые укрытия"],
		["time_limit", "Ограниченное время"]
	]
	for entry in modifiers_info:
		var check := CheckButton.new()
		check.text = entry[1]
		check.button_pressed = bool(GameState.modifiers.get(entry[0], false))
		modifier_checks[entry[0]] = check
		modifier_grid.add_child(check)

	_add_separator(content)
	_add_section_title(content, "ГРАФИКА")
	quality_option = OptionButton.new()
	quality_option.add_item("Низкое — для слабых ПК")
	quality_option.add_item("Среднее")
	quality_option.add_item("Высокое")
	quality_option.select({"low": 0, "medium": 1, "high": 2}.get(GameState.graphics.get("quality", "low"), 0))
	_add_option_row(content, "Качество", quality_option)

	resolution_option = OptionButton.new()
	resolution_option.add_item("1280 × 720")
	resolution_option.add_item("1600 × 900")
	resolution_option.add_item("1920 × 1080")
	resolution_option.select({"1280x720": 0, "1600x900": 1, "1920x1080": 2}.get(GameState.graphics.get("resolution", "1280x720"), 0))
	_add_option_row(content, "Разрешение", resolution_option)

	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "Полноэкранный режим"
	fullscreen_check.button_pressed = bool(GameState.graphics.get("fullscreen", false))
	content.add_child(fullscreen_check)
	vsync_check = CheckButton.new()
	vsync_check.text = "Вертикальная синхронизация"
	vsync_check.button_pressed = bool(GameState.graphics.get("vsync", true))
	content.add_child(vsync_check)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
	var start_button := Button.new()
	start_button.text = "НАЧАТЬ"
	start_button.custom_minimum_size = Vector2(0, 48)
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.pressed.connect(_start_game)
	buttons.add_child(start_button)
	var save_button := Button.new()
	save_button.text = "СОХРАНИТЬ НАСТРОЙКИ"
	save_button.custom_minimum_size = Vector2(0, 48)
	save_button.pressed.connect(_save_menu_settings)
	buttons.add_child(save_button)
	var quit_button := Button.new()
	quit_button.text = "ВЫХОД"
	quit_button.custom_minimum_size = Vector2(0, 48)
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	buttons.add_child(quit_button)

	status_label = Label.new()
	status_label.text = "Первый игровой эпизод · одиночный режим"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_color_override("font_color", Color("#83a896"))
	content.add_child(status_label)

func _add_section_title(parent: VBoxContainer, title_text: String) -> void:
	var label := Label.new()
	label.text = title_text
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color("#8ec9a6"))
	parent.add_child(label)

func _add_separator(parent: VBoxContainer) -> void:
	var line := HSeparator.new()
	line.add_theme_color_override("separator", Color("#29483a"))
	parent.add_child(line)

func _add_option_row(parent: VBoxContainer, label_text: String, option: OptionButton) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = 135
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(option)

func _save_menu_settings() -> void:
	_read_graphics_settings()
	for key in modifier_checks.keys():
		GameState.modifiers[key] = modifier_checks[key].button_pressed
	GameState.save_settings()
	GameState.apply_display_settings()
	status_label.text = "Настройки сохранены"

func _read_graphics_settings() -> void:
	GameState.graphics["quality"] = ["low", "medium", "high"][quality_option.selected]
	GameState.graphics["resolution"] = ["1280x720", "1600x900", "1920x1080"][resolution_option.selected]
	GameState.graphics["fullscreen"] = fullscreen_check.button_pressed
	GameState.graphics["vsync"] = vsync_check.button_pressed

func _start_game() -> void:
	_read_graphics_settings()
	GameState.difficulty = DIFFICULTIES[difficulty_option.selected]
	GameState.game_mode = "single"
	for key in modifier_checks.keys():
		GameState.modifiers[key] = modifier_checks[key].button_pressed
	GameState.save_settings()
	GameState.apply_display_settings()
	get_tree().change_scene_to_file("res://scenes/game.tscn")
