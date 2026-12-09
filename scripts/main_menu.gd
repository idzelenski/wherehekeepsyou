extends Control

const DIFFICULTIES := ["ghost", "easy", "normal", "hard", "extreme"]
const DIFFICULTY_LABELS := ["Призрак", "Лёгкая", "Нормальная", "Сложная", "Экстремальная"]
const MODIFIERS_INFO := [
	["no_hints", "Без подсказок"],
	["dark_night", "Почти полная темнота"],
	["one_life", "Одна жизнь"],
	["fast_stalker", "Быстрый Смотритель"],
	["fewer_items", "Меньше предметов"],
	["random_traps", "Случайные ловушки"],
	["locked_hiding", "Закрытые укрытия"],
	["time_limit", "Ограниченное время"]
]

var difficulty_option: OptionButton
var quality_option: OptionButton
var resolution_option: OptionButton
var fullscreen_check: CheckButton
var vsync_check: CheckButton
var modifier_checks: Dictionary = {}
var settings_status: Label
var _page_host: Control
var _home_page: Control
var _settings_page: Control
var _active_page: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameState.load_settings()
	_build_background()
	_build_pages()
	_show_page(_home_page, false)

func _build_background() -> void:
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

void fragment() {
	vec2 uv = UV;
	vec3 upper = vec3(0.018, 0.027, 0.025);
	vec3 lower = vec3(0.006, 0.010, 0.009);
	vec3 color = mix(lower, upper, smoothstep(0.0, 1.0, uv.y));

	float cold_light = exp(-pow((uv.x - 0.19) * 3.2, 2.0));
	cold_light *= exp(-pow((uv.y - 0.47) * 1.45, 2.0));
	color += vec3(0.025, 0.050, 0.039) * cold_light;

	float edge_distance = length((uv - vec2(0.5)) * vec2(1.0, 0.82));
	float vignette = 1.0 - smoothstep(0.24, 0.86, edge_distance);
	color *= mix(0.46, 1.0, vignette);

	float grain = fract(sin(dot(floor(uv * vec2(1280.0, 720.0)) + vec2(TIME * 13.0, TIME * 7.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	float scan = sin(uv.y * 720.0 * 3.14159) * 0.0015;
	float lamp_pulse = 0.986 + sin(TIME * 0.43) * 0.008 + sin(TIME * 1.71) * 0.003;
	color = color * lamp_pulse + grain * 0.006 + scan;

	COLOR = vec4(color, 1.0);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	background.material = material
	add_child(background)

	# Barely visible architectural divisions keep the background from feeling flat.
	var far_wall_line := ColorRect.new()
	far_wall_line.color = Color(0.55, 0.67, 0.59, 0.055)
	far_wall_line.position = Vector2(0, 0)
	far_wall_line.size = Vector2(1, 0)
	far_wall_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	far_wall_line.offset_top = 82
	far_wall_line.offset_bottom = 83
	far_wall_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(far_wall_line)

	_page_host = Control.new()
	_page_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_host.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_page_host)

func _build_pages() -> void:
	_home_page = _build_home_page()
	_settings_page = _build_settings_page()
	_page_host.add_child(_home_page)
	_page_host.add_child(_settings_page)
	_settings_page.hide()

func _build_home_page() -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.add_theme_constant_override("margin_left", 76)
	margins.add_theme_constant_override("margin_top", 54)
	margins.add_theme_constant_override("margin_right", 76)
	margins.add_theme_constant_override("margin_bottom", 42)
	page.add_child(margins)

	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 58)
	margins.add_child(layout)

	var hero := VBoxContainer.new()
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_theme_constant_override("separation", 18)
	layout.add_child(hero)

	var eyebrow := _make_label("ПСИХОЛОГИЧЕСКИЙ ХОРРОР     /     ОДИНОЧНЫЙ ЭПИЗОД", 11, Color("#819087"))
	eyebrow.add_theme_constant_override("font_spacing", 2)
	hero.add_child(eyebrow)

	var title := _make_label("WHERE HE\nKEEPS YOU", 58, Color("#e0e5df"))
	title.add_theme_constant_override("font_spacing", 3)
	title.add_theme_constant_override("line_spacing", -7)
	hero.add_child(title)

	var accent := ColorRect.new()
	accent.color = Color("#718a79")
	accent.custom_minimum_size = Vector2(68, 2)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hero.add_child(accent)

	var subtitle := _make_label("ЗДЕСЬ ТИШИНА НЕ ОЗНАЧАЕТ,\nЧТО ТЫ ОДИН.", 15, Color("#a0aaa1"))
	subtitle.add_theme_constant_override("font_spacing", 1)
	hero.add_child(subtitle)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.add_child(spacer)

	var footer := _make_label("НЕ СПЕШИ. ПРИСЛУШАЙСЯ.", 10, Color("#56645b"))
	footer.add_theme_constant_override("font_spacing", 2)
	hero.add_child(footer)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(390, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	layout.add_child(panel)

	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 10)
	panel.add_child(menu)

	var menu_kicker := _make_label("ГЛАВНОЕ МЕНЮ", 11, Color("#809083"))
	menu_kicker.add_theme_constant_override("font_spacing", 2)
	menu.add_child(menu_kicker)

	var menu_title := _make_label("ВЫБЕРИ СВОЙ ПУТЬ", 18, Color("#d3dbd3"))
	menu_title.add_theme_constant_override("font_spacing", 1)
	menu.add_child(menu_title)

	var rule := _make_rule(Color("#566b5d", 0.55))
	menu.add_child(rule)

	var start_button := _make_action_button("НАЧАТЬ ИГРУ", true)
	start_button.pressed.connect(_start_game)
	menu.add_child(start_button)

	var settings_button := _make_action_button("НАСТРОЙКИ", false)
	settings_button.pressed.connect(func() -> void: _show_page(_settings_page))
	menu.add_child(settings_button)

	var exit_button := _make_action_button("ВЫХОД", false)
	exit_button.pressed.connect(func() -> void: get_tree().quit())
	menu.add_child(exit_button)

	var spacer2 := Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(spacer2)

	var status := _make_label("СИГНАЛ СТАБИЛЕН", 10, Color("#59695f"))
	status.add_theme_constant_override("font_spacing", 2)
	menu.add_child(status)

	var bottom := _make_label("W H K Y    /    01", 9, Color("#46534a"))
	bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	menu.add_child(bottom)

	return page

func _build_settings_page() -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_theme_constant_override("margin_left", 28)
	center.add_theme_constant_override("margin_right", 28)
	page.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(660, 600)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	center.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	outer.add_child(header)

	var heading_box := VBoxContainer.new()
	heading_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_box.add_theme_constant_override("separation", 4)
	header.add_child(heading_box)

	var eyebrow := _make_label("ПАРАМЕТРЫ СЕАНСА", 10, Color("#849287"))
	eyebrow.add_theme_constant_override("font_spacing", 2)
	heading_box.add_child(eyebrow)

	var title := _make_label("НАСТРОЙКИ", 26, Color("#e0e5df"))
	title.add_theme_constant_override("font_spacing", 2)
	heading_box.add_child(title)

	var back_top := _make_action_button("НАЗАД", false)
	back_top.custom_minimum_size = Vector2(112, 42)
	back_top.pressed.connect(func() -> void: _show_page(_home_page))
	header.add_child(back_top)

	outer.add_child(_make_rule(Color("#566b5d", 0.55)))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	scroll.add_child(content)

	_add_section_title(content, "РЕЖИМ")
	var mode_label := _make_label("ОДИНОЧНАЯ ИГРА", 14, Color("#c2cbc2"))
	content.add_child(mode_label)
	var mode_hint := _make_label("Кооперативный режим появится позже.", 10, Color("#69766d"))
	content.add_child(mode_hint)

	_add_section_title(content, "СЛОЖНОСТЬ")
	difficulty_option = OptionButton.new()
	for label in DIFFICULTY_LABELS:
		difficulty_option.add_item(label)
	var difficulty_index := DIFFICULTIES.find(GameState.difficulty)
	if difficulty_index < 0:
		difficulty_index = 2
	difficulty_option.select(difficulty_index)
	_add_option_row(content, "Уровень", difficulty_option)

	_add_section_title(content, "ДОПОЛНИТЕЛЬНЫЕ УСЛОЖНЕНИЯ")
	var modifier_grid := GridContainer.new()
	modifier_grid.columns = 2
	modifier_grid.add_theme_constant_override("h_separation", 18)
	modifier_grid.add_theme_constant_override("v_separation", 1)
	content.add_child(modifier_grid)
	modifier_checks.clear()
	for entry in MODIFIERS_INFO:
		var check := CheckButton.new()
		check.text = entry[1]
		check.button_pressed = bool(GameState.modifiers.get(entry[0], false))
		check.add_theme_font_size_override("font_size", 12)
		check.add_theme_color_override("font_color", Color("#b2bdb3"))
		check.add_theme_color_override("font_hover_color", Color("#e0e5df"))
		modifier_checks[entry[0]] = check
		modifier_grid.add_child(check)

	_add_section_title(content, "ИЗОБРАЖЕНИЕ")
	quality_option = OptionButton.new()
	quality_option.add_item("Низкое — для слабых ПК")
	quality_option.add_item("Среднее")
	quality_option.add_item("Высокое")
	quality_option.select({"low": 0, "medium": 1, "high": 2}.get(str(GameState.graphics.get("quality", "low")), 0))
	_add_option_row(content, "Качество", quality_option)

	resolution_option = OptionButton.new()
	resolution_option.add_item("1280 × 720")
	resolution_option.add_item("1600 × 900")
	resolution_option.add_item("1920 × 1080")
	resolution_option.select({"1280x720": 0, "1600x900": 1, "1920x1080": 2}.get(str(GameState.graphics.get("resolution", "1280x720")), 0))
	_add_option_row(content, "Разрешение", resolution_option)

	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "Полноэкранный режим"
	fullscreen_check.button_pressed = bool(GameState.graphics.get("fullscreen", false))
	fullscreen_check.add_theme_color_override("font_color", Color("#b2bdb3"))
	content.add_child(fullscreen_check)

	vsync_check = CheckButton.new()
	vsync_check.text = "Вертикальная синхронизация"
	vsync_check.button_pressed = bool(GameState.graphics.get("vsync", true))
	vsync_check.add_theme_color_override("font_color", Color("#b2bdb3"))
	content.add_child(vsync_check)

	outer.add_child(_make_rule(Color("#566b5d", 0.55)))

	settings_status = _make_label("ИЗМЕНЕНИЯ ПРИМЕНЯЮТСЯ ПОСЛЕ СОХРАНЕНИЯ", 9, Color("#66736a"))
	outer.add_child(settings_status)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	outer.add_child(actions)

	var save_button := _make_action_button("СОХРАНИТЬ", true)
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(_save_menu_settings)
	actions.add_child(save_button)

	var back_button := _make_action_button("К МЕНЮ", false)
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.pressed.connect(func() -> void: _show_page(_home_page))
	actions.add_child(back_button)

	return page

func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

func _make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.021, 0.018, 0.91)
	style.border_color = Color(0.29, 0.38, 0.31, 0.48)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 28
	style.content_margin_bottom = 24
	return style

func _make_rule(color: Color) -> ColorRect:
	var rule := ColorRect.new()
	rule.color = color
	rule.custom_minimum_size = Vector2(0, 1)
	return rule

func _make_action_button(text_value: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text_value
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_constant_override("h_separation", 12)
	button.add_theme_color_override("font_color", Color("#c3cdc4"))
	button.add_theme_color_override("font_hover_color", Color("#f0f3ee"))
	button.add_theme_color_override("font_pressed_color", Color("#f0f3ee"))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.035, 0.052, 0.044, 0.42) if not primary else Color(0.10, 0.16, 0.12, 0.70)
	normal.border_color = Color(0.31, 0.40, 0.33, 0.55)
	normal.border_width_bottom = 1
	normal.border_width_left = 2 if primary else 1
	normal.content_margin_left = 18
	normal.content_margin_right = 14
	normal.content_margin_top = 12
	normal.content_margin_bottom = 12

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.13, 0.19, 0.14, 0.86)
	hover.border_color = Color("#829b85")
	hover.border_width_left = 3

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.08, 0.12, 0.09, 0.95)
	pressed.border_color = Color("#9bad94")

	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color("#9bad94")
	focus.set_border_width_all(1)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	return button

func _add_section_title(parent: VBoxContainer, title_text: String) -> void:
	var label := _make_label(title_text, 10, Color("#8ba18e"))
	label.add_theme_constant_override("font_spacing", 2)
	parent.add_child(label)

func _add_option_row(parent: VBoxContainer, label_text: String, option: OptionButton) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)

	var label := _make_label(label_text, 12, Color("#a4afa5"))
	label.custom_minimum_size.x = 112
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.custom_minimum_size.y = 36
	option.add_theme_font_size_override("font_size", 12)
	row.add_child(option)

func _show_page(target: Control, animate: bool = true) -> void:
	if _active_page == target:
		return
	if _active_page != null:
		_active_page.hide()
	_active_page = target
	target.show()
	target.modulate = Color(1, 1, 1, 1)
	if animate:
		target.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(target, "modulate:a", 1.0, 0.24)

func _apply_ui_settings() -> void:
	GameState.difficulty = DIFFICULTIES[difficulty_option.selected]
	GameState.game_mode = "single"
	for key in modifier_checks.keys():
		GameState.modifiers[key] = modifier_checks[key].button_pressed

	GameState.graphics["quality"] = ["low", "medium", "high"][quality_option.selected]
	GameState.graphics["resolution"] = ["1280x720", "1600x900", "1920x1080"][resolution_option.selected]
	GameState.graphics["fullscreen"] = fullscreen_check.button_pressed
	GameState.graphics["vsync"] = vsync_check.button_pressed

func _save_menu_settings() -> void:
	_apply_ui_settings()
	GameState.save_settings()
	GameState.apply_display_settings()
	settings_status.text = "НАСТРОЙКИ СОХРАНЕНЫ"

func _start_game() -> void:
	GameState.game_mode = "single"
	GameState.save_settings()
	GameState.apply_display_settings()
	var result := get_tree().change_scene_to_file("res://scenes/game.tscn")
	if result != OK:
		push_error("Не удалось открыть игровую сцену: %s" % result)
