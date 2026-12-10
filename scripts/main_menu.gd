extends Control
const DIFFICULTIES := ["ghost", "easy", "normal", "hard", "extreme"]
const DIFFICULTY_LABELS := ["Призрак", "Лёгкая", "Нормальная", "Сложная", "Экстремальная"]
const MODIFIERS_INFO := [["no_hints","Без подсказок"],["dark_night","Почти полная темнота"],["one_life","Одна жизнь"],["fast_stalker","Ускоренное преследование"],["fewer_items","Меньше предметов"],["random_traps","Случайные ловушки"],["locked_hiding","Закрытые укрытия"],["time_limit","Ограниченное время"]]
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
var _camera: Camera3D
var _lamp: OmniLight3D
var _elapsed := 0.0
var _next_event := 55.0
var _event_time := 0.0
var _event_active := false
var _hover_cooldown := 0.0
var _audio_player: AudioStreamPlayer
var _audio_playback: AudioStreamGeneratorPlayback
var _audio_phase := 0.0
var _audio_impulse := 0.0
var _transitioning := false
var _title_label: Label
var _title_glitch_timer := 0.0
var _next_title_glitch := 11.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameState.load_settings()
	_build_background()
	_build_pages()
	_show_page(_home_page, false)
	_next_event = randf_range(40.0, 90.0)
	_start_procedural_audio()

func _build_background() -> void:
	var viewport := SubViewport.new()
	viewport.name = "CellAtmosphereViewport"
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.world_3d = World3D.new()
	var room := Node3D.new()
	viewport.add_child(room)
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#030605")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#28332d")
	environment.ambient_light_energy = 0.12
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("#29352e")
	environment.fog_density = 0.035
	world_environment.environment = environment
	room.add_child(world_environment)
	_add_room_box(room,"Floor",Vector3(0,-0.12,-1.5),Vector3(10,0.24,12),Color("#171b18"))
	_add_room_box(room,"Ceiling",Vector3(0,3.35,-1.5),Vector3(10,0.18,12),Color("#080c0a"))
	_add_room_box(room,"BackWall",Vector3(0,1.6,-7.45),Vector3(10,3.4,0.22),Color("#252b26"))
	_add_room_box(room,"LeftWall",Vector3(-5,1.6,-1.5),Vector3(0.22,3.4,12),Color("#202722"))
	_add_room_box(room,"RightWall",Vector3(5,1.6,-1.5),Vector3(0.22,3.4,12),Color("#1a211d"))
	_add_room_box(room,"Door",Vector3(0,1.25,-7.30),Vector3(1.45,2.5,0.08),Color("#171b18"))
	for x in [-0.72,-0.36,0.0,0.36,0.72]:
		_add_room_box(room,"DoorBar",Vector3(x,1.25,-7.20),Vector3(0.035,2.35,0.035),Color("#414a43"))
	for y in [0.18,2.32]:
		_add_room_box(room,"DoorBrace",Vector3(0,y,-7.19),Vector3(1.52,0.045,0.05),Color("#343d36"))
	_add_room_box(room,"WindowRecess",Vector3(-3.9,2.05,-7.30),Vector3(1.05,1.05,0.10),Color("#070b09"))
	for x in [-4.28,-4.0,-3.72,-3.44]:
		_add_room_box(room,"WindowBar",Vector3(x,2.05,-7.20),Vector3(0.035,1.05,0.035),Color("#39423b"))
	_add_room_box(room,"BedSilhouette",Vector3(3.15,0.48,-2.6),Vector3(2.6,0.18,1.0),Color("#111613"))
	_add_room_box(room,"SinkBasin",Vector3(-3.65,0.95,-3.3),Vector3(0.65,0.12,0.48),Color("#252e28"))
	_add_room_box(room,"SinkPedestal",Vector3(-3.65,0.45,-3.3),Vector3(0.14,0.9,0.14),Color("#171d19"))
	var bulb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.075
	sphere.height = 0.15
	bulb.mesh = sphere
	bulb.position = Vector3(0,3.02,-1.7)
	var bulb_material := StandardMaterial3D.new()
	bulb_material.albedo_color = Color("#c6b58a")
	bulb_material.emission_enabled = true
	bulb_material.emission = Color("#d6bd83")
	bulb_material.emission_energy_multiplier = 1.4
	bulb.material_override = bulb_material
	room.add_child(bulb)
	_lamp = OmniLight3D.new()
	_lamp.position = bulb.position
	_lamp.light_color = Color("#d7bd8c")
	_lamp.light_energy = 1.25
	_lamp.omni_range = 8.0
	_lamp.shadow_enabled = false
	room.add_child(_lamp)
	_camera = Camera3D.new()
	_camera.position = Vector3(0,1.62,3.25)
	_camera.rotation.x = deg_to_rad(-3.5)
	_camera.fov = 67.0
	_camera.current = true
	room.add_child(_camera)
	var view_container := SubViewportContainer.new()
	view_container.name = "AtmosphereBackground"
	view_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view_container.stretch = true
	view_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_container.add_child(viewport)
	add_child(view_container)
	var post := ColorRect.new()
	post.name = "FilmPostProcess"
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float grain_strength = 0.035;
void fragment() {
 vec2 uv = SCREEN_UV;
 float shift = 0.0012;
 vec3 c;
 c.r = texture(screen_tex, uv + vec2(shift,0.0)).r;
 c.g = texture(screen_tex, uv).g;
 c.b = texture(screen_tex, uv - vec2(shift,0.0)).b;
 float lum = dot(c,vec3(0.299,0.587,0.114));
 c = mix(vec3(lum),c,0.48);
 float d = distance(uv,vec2(0.5));
 c *= 1.0 - smoothstep(0.18,0.78,d)*0.76;
 float n = fract(sin(dot(floor(uv*vec2(900.0,500.0))+TIME*17.0,vec2(12.9898,78.233)))*43758.5453)-0.5;
 c += n*grain_strength;
 COLOR = vec4(c,1.0);
}
"""
	var post_material := ShaderMaterial.new()
	post_material.shader = shader
	post.material = post_material
	add_child(post)
	_page_host = Control.new()
	_page_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_page_host)

func _add_room_box(parent: Node3D, node_name: String, pos: Vector3, dimensions: Vector3, tint: Color) -> void:
	var node := MeshInstance3D.new()
	node.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	node.mesh = mesh
	node.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.98
	node.material_override = material
	parent.add_child(node)

func _start_procedural_audio() -> void:
	_audio_player = AudioStreamPlayer.new()
	_audio_player.name = "ProceduralCellAmbience"
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 22050.0
	generator.buffer_length = 0.5
	_audio_player.stream = generator
	_audio_player.volume_db = -12.0
	add_child(_audio_player)
	_audio_player.play()
	_audio_playback = _audio_player.get_stream_playback() as AudioStreamGeneratorPlayback

func _process(delta: float) -> void:
	if _transitioning:
		return
	_elapsed += delta
	_hover_cooldown = maxf(0.0,_hover_cooldown-delta)
	_title_glitch_timer += delta
	if _title_glitch_timer >= _next_title_glitch:
		_title_glitch_timer = 0.0
		_next_title_glitch = randf_range(8.0, 18.0)
		if is_instance_valid(_title_label):
			_title_label.position.x = randf_range(-2.0, 2.0)
			_title_label.modulate = Color("#e7e8df")
			var glitch_tween := create_tween()
			glitch_tween.tween_interval(0.065)
			glitch_tween.tween_callback(func() -> void:
				if is_instance_valid(_title_label):
					_title_label.position.x = 0.0
					_title_label.modulate = Color.WHITE
			)
	if is_instance_valid(_camera):
		_camera.position.y = 1.62 + sin(_elapsed*0.72)*0.012 + sin(_elapsed*2.7)*0.003
		_camera.rotation.z = sin(_elapsed*0.43)*0.0018
	if is_instance_valid(_lamp):
		var flicker := 1.0 + sin(_elapsed*3.1)*0.045 + sin(_elapsed*13.7)*0.025
		if _event_active:
			flicker *= 0.025
			_event_time -= delta
			if _event_time <= 0.0:
				_event_active = false
		elif randf() < delta*0.025:
			flicker *= 0.12
		_lamp.light_energy = 1.25*flicker
	if _elapsed >= _next_event and not _event_active:
		_trigger_ambient_event()
		_next_event = _elapsed + randf_range(40.0,90.0)
	_fill_ambience()

func _trigger_ambient_event() -> void:
	_event_active = true
	_event_time = randf_range(0.45,1.15)
	_audio_impulse = 1.0

func _fill_ambience() -> void:
	if not is_instance_valid(_audio_playback):
		return
	for i in range(_audio_playback.get_frames_available()):
		var t := _audio_phase
		_audio_phase += 1.0/22050.0
		var sample := sin(TAU*47.0*t)*0.018 + sin(TAU*52.5*t)*0.009 + sin(TAU*0.31*t)*0.006 + randf_range(-0.004,0.004) + sin(TAU*72.0*t)*_audio_impulse*0.045
		_audio_impulse = move_toward(_audio_impulse,0.0,0.00016)
		_audio_playback.push_frame(Vector2(sample,sample))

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
	margins.add_theme_constant_override("margin_left",76)
	margins.add_theme_constant_override("margin_top",54)
	margins.add_theme_constant_override("margin_right",76)
	margins.add_theme_constant_override("margin_bottom",42)
	page.add_child(margins)
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation",52)
	margins.add_child(layout)
	var hero := VBoxContainer.new()
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_theme_constant_override("separation",14)
	layout.add_child(hero)
	var eyebrow := _make_label("ЗАПИСЬ № 01     /     ЗАКРЫТОЕ ПОМЕЩЕНИЕ",10,Color("#9a9b8b"))
	eyebrow.add_theme_constant_override("font_spacing",2)
	hero.add_child(eyebrow)
	_title_label = _make_label("WHERE HE\nKEEPS YOU",58,Color("#d9ddd4"))
	_title_label.add_theme_constant_override("font_spacing",3)
	_title_label.add_theme_constant_override("line_spacing",-8)
	var title_font := load("res://assets/fonts/SpecialElite-Regular.ttf") as Font
	if title_font != null:
		_title_label.add_theme_font_override("font", title_font)
		_title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
		_title_label.add_theme_constant_override("shadow_offset_x", 2)
		_title_label.add_theme_constant_override("shadow_offset_y", 2)
	hero.add_child(_title_label)
	hero.add_child(_make_label("НЕ ВСЕ ДВЕРИ ВЕДУТ НАРУЖУ.",13,Color("#a0a496")))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.add_child(spacer)
	hero.add_child(_make_label("ПРИСЛУШАЙСЯ. ЗДЕСЬ ЧТО-ТО НЕ ТАК.",9,Color("#73796f")))
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(350,0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",_make_panel_style())
	layout.add_child(panel)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation",9)
	panel.add_child(menu)
	menu.add_child(_make_label("ОСТАВЛЕННАЯ ЗАПИСЬ",10,Color("#999d8e")))
	menu.add_child(_make_rule(Color("#858a78",0.5)))
	var play := _make_action_button("›   НАЧАТЬ ИГРУ",true)
	play.pressed.connect(_start_game)
	play.mouse_entered.connect(_on_menu_hover)
	menu.add_child(play)
	var settings := _make_action_button("›   НАСТРОЙКИ",false)
	settings.pressed.connect(func() -> void: _show_page(_settings_page))
	settings.mouse_entered.connect(_on_menu_hover)
	menu.add_child(settings)
	var coop := _make_action_button("›   КООПЕРАТИВ — СЛЕДУЮЩИЙ ЭТАП",false)
	coop.disabled = true
	menu.add_child(coop)
	var quit_button := _make_action_button("›   ВЫХОД",false)
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	quit_button.mouse_entered.connect(_on_menu_hover)
	menu.add_child(quit_button)
	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(grow)
	menu.add_child(_make_label("НЕ ОТВЕЧАЙ НА СТУК.",10,Color("#7d8175")))
	menu.add_child(_make_label("W H K Y     /     01",8,Color("#62695f")))
	return page

func _on_menu_hover() -> void:
	if _hover_cooldown > 0.0:
		return
	_hover_cooldown = 0.22
	if _lamp != null:
		var tween := create_tween()
		tween.tween_property(_lamp,"light_energy",1.85,0.07)
		tween.tween_property(_lamp,"light_energy",1.05,0.32)
	_audio_impulse = maxf(_audio_impulse,0.7)

func _build_settings_page() -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(660,600)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",_make_panel_style())
	center.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",12)
	panel.add_child(outer)
	var header := HBoxContainer.new()
	outer.add_child(header)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	heading.add_child(_make_label("ПАРАМЕТРЫ СЕАНСА",10,Color("#a0a594")))
	heading.add_child(_make_label("НАСТРОЙКИ",26,Color("#d9ddd4")))
	var back_top := _make_action_button("НАЗАД",false)
	back_top.custom_minimum_size = Vector2(112,42)
	back_top.pressed.connect(func() -> void: _show_page(_home_page))
	header.add_child(back_top)
	outer.add_child(_make_rule(Color("#858a78",0.5)))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",9)
	scroll.add_child(content)
	_add_section_title(content,"РЕЖИМ")
	content.add_child(_make_label("ОДИНОЧНАЯ ИГРА",14,Color("#c2c7bc")))
	content.add_child(_make_label("Кооперативный режим появится позже.",10,Color("#858a7e")))
	_add_section_title(content,"СЛОЖНОСТЬ")
	difficulty_option = OptionButton.new()
	for label in DIFFICULTY_LABELS: difficulty_option.add_item(label)
	var difficulty_index := DIFFICULTIES.find(GameState.difficulty)
	difficulty_option.select(difficulty_index if difficulty_index >= 0 else 2)
	_add_option_row(content,"Уровень",difficulty_option)
	_add_section_title(content,"ДОПОЛНИТЕЛЬНЫЕ УСЛОЖНЕНИЯ")
	var modifier_grid := GridContainer.new()
	modifier_grid.columns = 2
	modifier_grid.add_theme_constant_override("h_separation",18)
	content.add_child(modifier_grid)
	modifier_checks.clear()
	for entry in MODIFIERS_INFO:
		var check := CheckButton.new()
		check.text = entry[1]
		check.button_pressed = bool(GameState.modifiers.get(entry[0],false))
		check.add_theme_font_size_override("font_size",12)
		check.add_theme_color_override("font_color",Color("#c2c7bc"))
		modifier_checks[entry[0]] = check
		modifier_grid.add_child(check)
	_add_section_title(content,"ИЗОБРАЖЕНИЕ")
	quality_option = OptionButton.new()
	quality_option.add_item("Низкое — для слабых ПК")
	quality_option.add_item("Среднее")
	quality_option.add_item("Высокое")
	quality_option.select({"low":0,"medium":1,"high":2}.get(str(GameState.graphics.get("quality","low")),0))
	_add_option_row(content,"Качество",quality_option)
	resolution_option = OptionButton.new()
	resolution_option.add_item("1280 × 720")
	resolution_option.add_item("1600 × 900")
	resolution_option.add_item("1920 × 1080")
	resolution_option.select({"1280x720":0,"1600x900":1,"1920x1080":2}.get(str(GameState.graphics.get("resolution","1280x720")),0))
	_add_option_row(content,"Разрешение",resolution_option)
	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "Полноэкранный режим"
	fullscreen_check.button_pressed = bool(GameState.graphics.get("fullscreen",false))
	content.add_child(fullscreen_check)
	vsync_check = CheckButton.new()
	vsync_check.text = "Вертикальная синхронизация"
	vsync_check.button_pressed = bool(GameState.graphics.get("vsync",true))
	content.add_child(vsync_check)
	outer.add_child(_make_rule(Color("#858a78",0.5)))
	settings_status = _make_label("ИЗМЕНЕНИЯ ПРИМЕНЯЮТСЯ ПОСЛЕ СОХРАНЕНИЯ",9,Color("#858a7e"))
	outer.add_child(settings_status)
	var actions := HBoxContainer.new()
	outer.add_child(actions)
	var save_button := _make_action_button("СОХРАНИТЬ",true)
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(_save_menu_settings)
	actions.add_child(save_button)
	var back_button := _make_action_button("К МЕНЮ",false)
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.pressed.connect(func() -> void: _show_page(_home_page))
	actions.add_child(back_button)
	return page

func _make_label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

func _make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012,0.018,0.015,0.91)
	style.border_color = Color(0.45,0.48,0.39,0.45)
	style.set_border_width_all(1)
	style.set_corner_radius_all(0)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 26
	style.content_margin_bottom = 22
	return style

func _make_rule(color: Color) -> ColorRect:
	var rule := ColorRect.new()
	rule.color = color
	rule.custom_minimum_size = Vector2(0,1)
	return rule

func _make_action_button(value: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = value
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0,48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",12)
	button.add_theme_color_override("font_color",Color("#c2c7bc"))
	button.add_theme_color_override("font_hover_color",Color("#f0f1e9"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.035,0.045,0.037,0.24) if not primary else Color(0.12,0.15,0.11,0.55)
	normal.border_color = Color(0.44,0.48,0.39,0.48)
	normal.border_width_bottom = 1
	normal.border_width_left = 2 if primary else 1
	normal.content_margin_left = 16
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.15,0.18,0.13,0.86)
	hover.border_color = Color("#a3a68e")
	hover.border_width_left = 3
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("pressed",hover)
	button.add_theme_stylebox_override("focus",normal)
	return button

func _add_section_title(parent: VBoxContainer, value: String) -> void:
	var label := _make_label(value,10,Color("#a0a594"))
	label.add_theme_constant_override("font_spacing",2)
	parent.add_child(label)

func _add_option_row(parent: VBoxContainer, label_text: String, option: OptionButton) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	parent.add_child(row)
	var label := _make_label(label_text,12,Color("#b0b5a8"))
	label.custom_minimum_size.x = 112
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.custom_minimum_size.y = 36
	row.add_child(option)

func _show_page(target: Control, animate: bool = true) -> void:
	if _active_page == target: return
	if _active_page != null: _active_page.hide()
	_active_page = target
	target.show()
	target.modulate = Color.WHITE
	if animate:
		target.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(target,"modulate:a",1.0,0.24)

func _apply_ui_settings() -> void:
	GameState.difficulty = DIFFICULTIES[difficulty_option.selected]
	GameState.game_mode = "single"
	for key in modifier_checks.keys():
		GameState.modifiers[key] = modifier_checks[key].button_pressed
	GameState.graphics["quality"] = ["low","medium","high"][quality_option.selected]
	GameState.graphics["resolution"] = ["1280x720","1600x900","1920x1080"][resolution_option.selected]
	GameState.graphics["fullscreen"] = fullscreen_check.button_pressed
	GameState.graphics["vsync"] = vsync_check.button_pressed

func _save_menu_settings() -> void:
	_apply_ui_settings()
	GameState.save_settings()
	GameState.apply_display_settings()
	settings_status.text = "НАСТРОЙКИ СОХРАНЕНЫ"

func _start_game() -> void:
	if _transitioning: return
	_transitioning = true
	if difficulty_option != null: _apply_ui_settings()
	GameState.game_mode = "single"
	GameState.save_settings()
	if _audio_player != null:
		var audio_fade := create_tween()
		audio_fade.tween_property(_audio_player,"volume_db",-60.0,0.65)
	if _lamp != null:
		var lamp_fade := create_tween()
		lamp_fade.tween_property(_lamp,"light_energy",0.0,0.8)
	var fade := ColorRect.new()
	fade.color = Color(0,0,0,0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fade)
	var tween := create_tween()
	tween.tween_property(fade,"color:a",1.0,1.15)
	await tween.finished
	GameState.apply_display_settings()
	var result := get_tree().change_scene_to_file("res://scenes/game.tscn")
	if result != OK:
		push_error("Не удалось открыть игровую сцену: %s" % result)
		_transitioning = false
