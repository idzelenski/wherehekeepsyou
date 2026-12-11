extends Node3D

class CircularProgressControl:
	extends Control
	var progress: float = 0.0

	func _draw() -> void:
		if progress <= 0.0:
			return
		var center := size * 0.5
		var end_angle := -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0)
		draw_arc(center, 22.0, -PI * 0.5, end_angle, 72, Color("#e9c987"), 3.2, true)

const PLAYER_SCRIPT := preload("res://scripts/player_controller.gd")
const INTERACTABLE_SCRIPT := preload("res://scripts/interactable.gd")
const STALKER_SCRIPT := preload("res://scripts/stalker.gd")
const MODEL_STALKER := "res://assets/models/user_antagonist.glb"
const MODEL_DESK := "res://assets/models/furniture_desk.glb"
const MODEL_BOOKCASE := "res://assets/models/furniture_bookcase.glb"
const MODEL_CHAIR := "res://assets/models/furniture_chair.glb"
const MODEL_BOX := "res://assets/models/furniture_box.glb"
const MODEL_RADIO := "res://assets/models/furniture_radio.glb"
const MODEL_WALL_LAMP := "res://assets/models/furniture_wall_lamp.glb"
const MODEL_BOOKS := "res://assets/models/furniture_books.glb"
const MODEL_KEYCARD := "res://assets/models/archive_keycard.glb"
const MODEL_BED := "res://assets/models/user_prison_bed.glb"
const MODEL_TOILET := "res://assets/models/user_toilet.glb"
const MODEL_SINK := "res://assets/models/user_sink.glb"
const MODEL_CELL_WALL := "res://assets/models/prison_cell_wall.glb"
const MODEL_STARTER_ROOM_WALLS := "res://assets/imported_models/starter_room_walls/starter_room_walls.glb"
const MODEL_CELL_DOOR := "res://assets/imported_models/player_prison_door_v3/player_prison_door_v3.glb"
const CELL_DOOR_CENTER_X := -1.475964
const CELL_DOOR_APERTURE_WIDTH := 1.74
const CELL_DOOR_LEAF_WIDTH := 1.738 # Physical collision keeps 1 mm clearance per side inside the 1.74 m aperture.
const CELL_DOOR_HEIGHT := 2.598 # Physical collision height.
const CELL_DOOR_VISUAL_WIDTH := 1.752 # The visible leaf overlaps each jamb by 6 mm to hide small gaps.
const CELL_DOOR_VISUAL_HEIGHT := 2.608 # The visible mesh overlaps the lintel by 8 mm.
const CELL_DOOR_CLOSED_Z := -4.485 # Move the leaf 1.5 cm toward the room (+Z) from the wall centre.
const CELL_DOOR_THICKNESS := 0.22
const CELL_WALL_COLLISION_THICKNESS := 0.40
const STARTER_WALLS_SCALE := Vector3(10.854938, 8.110111, 13.542193)
const STARTER_WALLS_POSITION := Vector3(0.423650, 0.0, -0.092215)
const MODEL_TOILET_SINK := "res://assets/models/prison_toilet_sink.glb"
const MODEL_WARDROBE := "res://assets/models/prison_wardrobe.glb"
const MODEL_USER_WARDROBE_BODY := "res://assets/models/user_wardrobe_body.glb"
const MODEL_WARDROBE_DOOR := "res://assets/models/user_wardrobe_door.glb"
const MODEL_LOUVERED_DOOR := "res://assets/models/louvered_utility_door.glb"
const MODEL_DRAWER_CHEST := "res://assets/models/user_drawer_cabinet_body.glb"
const MODEL_DRAWER := "res://assets/models/user_drawer.glb"
const MODEL_LOCKPICK := "res://assets/models/user_lockpick.glb"
const MODEL_MACHETE := "res://assets/models/antagonist_machete.glb"
const MODEL_HAUNTED_PORTRAIT := "res://assets/models/haunted_portrait.glb"

var player
var stalker
var stalker_machete: Node3D
var lockpick_spawned: bool = false
var exit_powered := false
var archive_access_unlocked := false
var archive_vault_open := false
var objective_label: Label
var inventory_label: Label
var prompt_label: Label
var interaction_prompt_panel: PanelContainer
var crosshair_dot: Panel
var crosshair_ring: Panel
var crosshair_canvas_layer: CanvasLayer
var lockpick_ring: CircularProgressControl
var hint_label: Label
var stamina_bar: ProgressBar
var overlay: Control
var overlay_title: Label
var overlay_message: Label
var resume_button: Button
var retry_button: Button
var hint_time_left := 0.0
var interaction_prompt_refresh_timer := 0.0
var cached_interaction_prompt := ""
var world_lights: Array[OmniLight3D] = []
var jumpscare_layer: CanvasLayer
var jumpscare_rect: ColorRect
var sink_water_mesh: Node3D
var toilet_water_mesh: Node3D
var loading_layer: CanvasLayer
var loading_stage_label: Label
var loading_percent_label: Label
var loading_progress_bar: ProgressBar
var loading_finished: bool = false

var mat_floor: StandardMaterial3D
var mat_wall: StandardMaterial3D
var mat_ceiling: StandardMaterial3D
var mat_door: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_item: StandardMaterial3D
var mat_dark: StandardMaterial3D
var mat_carpet: StandardMaterial3D
var mat_carpet_trim: StandardMaterial3D
var mat_blood: StandardMaterial3D
var mat_blood_dark: StandardMaterial3D
var mat_picture: StandardMaterial3D

func _ready() -> void:
	add_to_group("game_manager")
	_create_loading_screen()
	await get_tree().process_frame
	await _preload_game_resources()
	_set_loading_progress(48.0, "Подготовка материалов")
	_create_materials()
	_build_environment()
	await get_tree().process_frame
	_set_loading_progress(54.0, "Создание помещения")
	await _build_level()
	_set_loading_progress(90.0, "Подготовка персонажа")
	await get_tree().process_frame
	_spawn_player()
	_set_loading_progress(94.0, "Подготовка противника")
	await get_tree().process_frame
	_spawn_stalker()
	_set_loading_progress(97.0, "Создание интерфейса")
	await get_tree().process_frame
	_build_hud()
	_update_objective()
	_show_hint("Найди отмычку в одном из четырёх ящиков. Вскрой дверь через скважину.", 6.0)
	_set_loading_progress(100.0, "Готово")
	await get_tree().create_timer(0.18).timeout
	if is_instance_valid(loading_layer):
		loading_layer.queue_free()
	loading_finished = true

func _create_loading_screen() -> void:
	loading_layer = CanvasLayer.new()
	loading_layer.name = "GameplayLoadingScreen"
	loading_layer.layer = 100
	loading_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(loading_layer)
	var background := ColorRect.new()
	background.color = Color("#080b09")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading_layer.add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading_layer.add_child(center)
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(440.0, 112.0)
	content.add_theme_constant_override("separation", 12)
	center.add_child(content)
	var title := Label.new()
	title.text = "WHERE HE KEEPS YOU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#d2d4c9"))
	content.add_child(title)
	loading_stage_label = Label.new()
	loading_stage_label.text = "Подготовка..."
	loading_stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_stage_label.add_theme_font_size_override("font_size", 14)
	loading_stage_label.add_theme_color_override("font_color", Color("#a5aa9e"))
	content.add_child(loading_stage_label)
	loading_progress_bar = ProgressBar.new()
	loading_progress_bar.custom_minimum_size = Vector2(440.0, 12.0)
	loading_progress_bar.min_value = 0.0
	loading_progress_bar.max_value = 100.0
	loading_progress_bar.value = 0.0
	loading_progress_bar.show_percentage = false
	content.add_child(loading_progress_bar)
	loading_percent_label = Label.new()
	loading_percent_label.text = "0%"
	loading_percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_percent_label.add_theme_font_size_override("font_size", 13)
	loading_percent_label.add_theme_color_override("font_color", Color("#c7c9bd"))
	content.add_child(loading_percent_label)

func _set_loading_progress(value: float, stage: String) -> void:
	if not is_instance_valid(loading_layer):
		return
	var safe_value := clampf(value, 0.0, 100.0)
	loading_progress_bar.value = safe_value
	loading_stage_label.text = stage
	loading_percent_label.text = "%d%%" % roundi(safe_value)

func _preload_game_resources() -> void:
	# Imported models and textures load in the background while the progress UI continues to render.
	var resource_paths: Array[String] = [
		MODEL_STARTER_ROOM_WALLS, MODEL_CELL_DOOR, MODEL_BED, MODEL_TOILET,
		MODEL_SINK, MODEL_USER_WARDROBE_BODY, MODEL_WARDROBE_DOOR,
		MODEL_DRAWER_CHEST, MODEL_DRAWER, MODEL_HAUNTED_PORTRAIT,
		MODEL_STALKER, MODEL_MACHETE, "res://assets/imported_models/new_flashlight/new_flashlight.glb",
		"res://assets/textures/wood_floor_color.jpg",
		"res://assets/textures/wood_floor_normal.jpg",
		"res://assets/textures/concrete_color.jpg",
		"res://assets/textures/concrete_normal.jpg",
		"res://assets/textures/carpet_color.jpg",
		"res://assets/textures/plaster_color.jpg",
		"res://assets/textures/cell_floor_color.jpg",
		"res://assets/textures/cell_floor_normal.jpg",
		"res://assets/textures/blood_pool_decal.png"
	]
	var total := resource_paths.size()
	for index in range(total):
		var resource_path := resource_paths[index]
		var request_result := ResourceLoader.load_threaded_request(resource_path)
		if request_result != OK and request_result != ERR_BUSY:
			push_warning("Фоновая загрузка не запущена для ресурса: " + resource_path)
			continue
		var status := ResourceLoader.load_threaded_get_status(resource_path)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var load_progress: Array = []
			status = ResourceLoader.load_threaded_get_status(resource_path, load_progress)
			var fraction := float(load_progress[0]) if not load_progress.is_empty() else 0.0
			var overall := 4.0 + (float(index) + fraction) / float(total) * 42.0
			_set_loading_progress(overall, "Загрузка ресурсов %d/%d" % [index + 1, total])
			await get_tree().process_frame
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(resource_path)
		elif status == ResourceLoader.THREAD_LOAD_FAILED:
			push_warning("Не удалось загрузить ресурс в фоне: " + resource_path)
		_set_loading_progress(4.0 + float(index + 1) / float(total) * 42.0, "Загрузка ресурсов %d/%d" % [index + 1, total])
		await get_tree().process_frame

func _create_materials() -> void:
	mat_floor = _material(Color("#202a26"), 0.95)
	mat_wall = _material(Color("#39433d"), 0.92)
	mat_ceiling = _material(Color("#1a211e"), 1.0)
	mat_door = _material(Color("#302a24"), 0.9)
	mat_wood = _material(Color("#483a2d"), 0.9)
	mat_metal = _material(Color("#4a5550"), 0.68)
	mat_item = _material(Color("#bd9b55"), 0.48)
	mat_dark = _material(Color("#101512"), 0.95)
	mat_carpet = _material(Color("#29201b"), 1.0)
	mat_carpet_trim = _material(Color("#57402e"), 1.0)
	mat_blood = _material(Color("#260b0c"), 0.98)
	mat_blood_dark = _material(Color("#100607"), 0.98)
	mat_picture = _material(Color("#171311"), 1.0)

func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	return result

func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "PrisonWorldEnvironment"
	world_environment.add_to_group("prison_world_environment")
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#030504")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#485249")
	environment.ambient_light_energy = 0.07 if GameState.modifiers.get("dark_night", false) else 0.12
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("#0c120f")
	environment.fog_density = 0.018
	world_environment.environment = environment
	add_child(world_environment)

	# Keep a very subtle room fill: without the flashlight the room remains visible,
	# while the flashlight still provides the main beam and stronger contrast.
	var sun := DirectionalLight3D.new()
	sun.name = "SubtleAmbientFill"
	sun.rotation = Vector3(deg_to_rad(-58), deg_to_rad(-28), 0.0)
	sun.light_color = Color("#68736a")
	sun.light_energy = 0.015
	sun.shadow_enabled = false
	add_child(sun)



func _build_level() -> void:
	# This development slice contains exactly one playable prison cell.
	_build_materials_from_textures()
	await get_tree().process_frame
	await _build_prison_cell()

func _build_prison_cell() -> void:
	_add_static_box("CellFloor", Vector3(0.0, -0.2, 0.0), Vector3(10.0, 0.4, 9.0), mat_floor)
	_add_static_box("CellCeiling", Vector3(0.0, 3.25, 0.0), Vector3(10.0, 0.25, 9.0), mat_ceiling)
	# Walls overlap the ceiling slab by 12.5 cm; no light slit remains at the seams.
	# One collider is generated from the imported wall shell; no offset box layer.
	_set_loading_progress(58.0, "Загрузка стен и коллизий")
	await _create_imported_cell_walls()
	await get_tree().process_frame
	_create_cell_lockpick_door()
	_set_loading_progress(66.0, "Установка двери")
	await get_tree().process_frame

	# The supplied bed is enlarged non-uniformly to a real adult single-bed footprint.
	var bed := _add_scaled_visual_model(self, MODEL_BED, Vector3(-4.14, 0.0, -1.55), Vector3(2.35, 1.05, 1.90), Vector3.ZERO, PI * 0.5)
	if bed != null:
		bed.name = "ImportedCellBed"
		var bed_bounds := _combined_mesh_bounds(bed, self)
		var bed_body := _add_collision_only("BedCollision", bed_bounds.get_center(), bed_bounds.size + Vector3(0.025, 0.025, 0.025))
		bed_body.set_meta("source_model", MODEL_BED)
		bed_body.set_meta("model_bounds_size", bed_bounds.size)
		bed_body.set_meta("model_bounds_center", bed_bounds.get_center())
	_set_loading_progress(72.0, "Установка мебели")
	await get_tree().process_frame

	# Full-size sanitary fixtures face into the cell; their colliders fit the imported meshes.
	var toilet := _add_scaled_visual_model(self, MODEL_TOILET, Vector3(4.25, 0.0, -3.15), Vector3(0.90, 1.0, 0.90), Vector3.ZERO, -PI * 0.5)
	if toilet != null:
		toilet.name = "ToiletVisual"
		var toilet_bounds := _combined_mesh_bounds(toilet, self)
		_add_collision_only("ToiletCollisionBody", toilet_bounds.get_center(), toilet_bounds.size + Vector3(0.035, 0.025, 0.035))
		var toilet_interaction := _create_interactable("toilet", Vector3(4.25, 0.35, -3.15), Vector3(0.58, 0.72, 0.70), "Туалет")
		toilet_interaction.name = "ToiletInteraction"
		toilet_interaction.rotation.y = -PI * 0.5
		toilet_interaction.set("game_manager", self)
	_set_loading_progress(77.0, "Установка сантехники")
	await get_tree().process_frame
	var sink := _add_scaled_visual_model(self, MODEL_SINK, Vector3(4.35, 0.0, -1.65), Vector3(1.05, 1.0, 1.0), Vector3.ZERO, -PI * 0.5)
	if sink != null:
		sink.name = "SinkVisual"
		var sink_bounds := _combined_mesh_bounds(sink, self)
		_add_collision_only("SinkCollisionBody", sink_bounds.get_center(), sink_bounds.size + Vector3(0.035, 0.025, 0.035))
		var sink_interaction := _create_interactable("sink", Vector3(4.35, 0.48, -1.65), Vector3(0.72, 0.85, 0.76), "Раковина")
		sink_interaction.name = "SinkInteraction"
		sink_interaction.rotation.y = -PI * 0.5
		sink_interaction.set("game_manager", self)
	await get_tree().process_frame

	_create_prison_wardrobe(Vector3(4.34, 0.0, 0.55))
	_set_loading_progress(82.0, "Создание укрытия")
	await get_tree().process_frame
	_create_prison_drawers(Vector3(-4.45, 0.0, 2.65))
	_set_loading_progress(88.0, "Создание ящиков")
	await get_tree().process_frame
	_add_blood_decal("CellBloodDecal", Vector3(-1.0, 0.012, 2.15), Vector2(1.15, 1.0))
	_add_visual_model(self, MODEL_HAUNTED_PORTRAIT, Vector3(4.79, 1.75, 0.15), 1.0, Vector3.ZERO, -PI * 0.5)
	# No wall/ceiling fixtures or decorative lamps; only the subtle ambient fill and player flashlight remain.
	_create_cell_patrol_markers()

func _create_imported_cell_walls() -> void:
	# The supplied wall set is the visual source of truth. The door opening is measured
	# separately from the actual door leaf: 6 mm clearance remains on each side.
	var packed_walls := load(MODEL_STARTER_ROOM_WALLS) as PackedScene
	if packed_walls == null:
		push_error("The supplied starter-room walls model could not be loaded: " + MODEL_STARTER_ROOM_WALLS)
		return
	var walls := packed_walls.instantiate() as Node3D
	if walls == null:
		push_error("The supplied starter-room walls model has no Node3D root.")
		return
	walls.name = "StarterRoomWallsVisual"
	walls.scale = STARTER_WALLS_SCALE
	walls.rotation.y = PI
	walls.position = STARTER_WALLS_POSITION
	walls.add_to_group("starter_room_walls")
	walls.set_meta("door_aperture_center_x", CELL_DOOR_CENTER_X)
	walls.set_meta("door_aperture_width", CELL_DOOR_APERTURE_WIDTH)
	_apply_double_sided_surfaces(walls)
	add_child(walls)

	# Lightweight box colliders overlap at the room corners and extend 5 cm farther
	# into the wall shell than the previous boxes. This closes visual/physics seams
	# without reintroducing the expensive 43k-vertex imported trimesh.
	var door_left := CELL_DOOR_CENTER_X - CELL_DOOR_APERTURE_WIDTH * 0.5
	var door_right := CELL_DOOR_CENTER_X + CELL_DOOR_APERTURE_WIDTH * 0.5
	var wall_y := 1.625
	var wall_height := 3.25
	var wall_thickness := CELL_WALL_COLLISION_THICKNESS
	var wall_z := 4.5
	var lintel_height := wall_height - CELL_DOOR_HEIGHT
	var lintel_y := (wall_height + CELL_DOOR_HEIGHT) * 0.5
	_add_collision_only("CellNorthWallLeftCollision", Vector3((-5.0 + door_left) * 0.5, wall_y, -wall_z), Vector3(door_left + 5.0, wall_height, wall_thickness))
	_add_collision_only("CellNorthWallRightCollision", Vector3((door_right + 5.0) * 0.5, wall_y, -wall_z), Vector3(5.0 - door_right, wall_height, wall_thickness))
	_add_collision_only("CellNorthDoorLintelCollision", Vector3(CELL_DOOR_CENTER_X, lintel_y, -wall_z), Vector3(CELL_DOOR_APERTURE_WIDTH, lintel_height, wall_thickness))
	_add_collision_only("CellSouthWallCollision", Vector3(0.0, wall_y, wall_z), Vector3(10.10, wall_height, wall_thickness))
	_add_collision_only("CellWestWallCollision", Vector3(-5.0, wall_y, 0.0), Vector3(wall_thickness, wall_height, 9.10))
	_add_collision_only("CellEastWallCollision", Vector3(5.0, wall_y, 0.0), Vector3(wall_thickness, wall_height, 9.10))

func _make_plaster_material(texture_name: String) -> StandardMaterial3D:
	var wall_material := StandardMaterial3D.new()
	# Restore visible plaster colour detail, but keep the normal map disabled and
	# use a slow triplanar scale so the texture does not crawl/shimmer at distance.
	wall_material.albedo_texture = load("res://assets/textures/%s" % texture_name) as Texture2D
	wall_material.albedo_color = Color("#a49b8b")
	wall_material.roughness = 0.99
	wall_material.metallic = 0.0
	wall_material.normal_texture = null
	wall_material.normal_enabled = false
	wall_material.uv1_triplanar = true
	wall_material.uv1_scale = Vector3(0.18, 0.18, 0.18)
	wall_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return wall_material

func _add_textured_wall_panel(panel_name: String, panel_position: Vector3, panel_size: Vector3, texture_name: String) -> void:
	var wall_mesh := MeshInstance3D.new()
	wall_mesh.name = panel_name
	var box_mesh := BoxMesh.new()
	box_mesh.size = panel_size
	wall_mesh.mesh = box_mesh
	wall_mesh.position = panel_position
	wall_mesh.material_override = _make_plaster_material(texture_name)
	add_child(wall_mesh)



func _create_cell_lockpick_door() -> void:
	# The supplied v3 prison door is one flat, hinge-free door asset.
	# Keep the pivot at its left edge and fit its visible bounds exactly to the opening.
	var door_width := CELL_DOOR_LEAF_WIDTH
	var door_height := CELL_DOOR_HEIGHT
	var aperture_left := CELL_DOOR_CENTER_X - CELL_DOOR_APERTURE_WIDTH * 0.5
	var side_clearance := (CELL_DOOR_APERTURE_WIDTH - door_width) * 0.5
	var body := AnimatableBody3D.new()
	body.name = "PrisonCellDoor"
	body.position = Vector3(aperture_left + side_clearance, 0.0, CELL_DOOR_CLOSED_Z)
	body.collision_layer = 1
	body.collision_mask = 1
	body.sync_to_physics = true
	body.add_to_group("door_blocker")
	add_child(body)

	var packed_door := load(MODEL_CELL_DOOR) as PackedScene
	var imported_door := packed_door.instantiate() as Node3D if packed_door != null else null
	var fitted_scale := Vector3.ONE
	if imported_door != null:
		imported_door.name = "UserPrisonDoorLeaf"
		body.add_child(imported_door)
		# Fit the complete supplied door mesh bounds to the exact aperture, including
		# the upper barred inspection opening and the handle hardware.
		var door_bounds := _combined_mesh_bounds(imported_door, imported_door)
		if door_bounds.size.x <= 0.001 or door_bounds.size.y <= 0.001 or door_bounds.size.z <= 0.001:
			push_error("The supplied prison door model has invalid mesh bounds; adding a visible safety leaf.")
			imported_door.queue_free()
			_create_prison_door_safety_visual(body, door_width, door_height)
		else:
			var visual_overhang_x := (CELL_DOOR_VISUAL_WIDTH - door_width) * 0.5
			fitted_scale = Vector3(CELL_DOOR_VISUAL_WIDTH / door_bounds.size.x, CELL_DOOR_VISUAL_HEIGHT / door_bounds.size.y, CELL_DOOR_THICKNESS / door_bounds.size.z)
			imported_door.scale = fitted_scale
			# Keep the collision leaf fitted to the clear opening; only the visible mesh
			# overlaps the jambs slightly so thin daylight gaps are hidden.
			imported_door.position = Vector3(-door_bounds.position.x * fitted_scale.x - visual_overhang_x, -door_bounds.position.y * fitted_scale.y, 0.0)
			_apply_prison_door_materials(imported_door)
	else:
		push_error("The prison door model could not be loaded: " + MODEL_CELL_DOOR + "; adding a visible safety leaf.")
		_create_prison_door_safety_visual(body, door_width, door_height)

	var blocker := CollisionShape3D.new()
	blocker.name = "PrisonDoorSolidCollision"
	var blocker_shape := BoxShape3D.new()
	blocker_shape.size = Vector3(door_width, door_height, CELL_DOOR_THICKNESS)
	blocker.shape = blocker_shape
	blocker.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	body.add_child(blocker)

	var door_area := Area3D.new()
	door_area.set_script(INTERACTABLE_SCRIPT)
	door_area.name = "PrisonDoorInteraction"
	door_area.add_to_group("stalker_door")
	door_area.set_meta("door_title", "Тюремная дверь")
	door_area.position = Vector3(door_width * 0.5, door_height * 0.5, CELL_DOOR_THICKNESS * 0.5 + 0.005)
	door_area.collision_layer = 2
	door_area.collision_mask = 0
	door_area.set("kind", "door")
	door_area.set("title", "Тюремная дверь")
	door_area.set("required_item", "lockpick")
	door_area.set("blocking_shape", blocker)
	door_area.set("door_visual", body)
	door_area.set("door_open_angle", 92.0)
	door_area.set("game_manager", self)
	body.add_child(door_area)
	var door_target := CollisionShape3D.new()
	# A vertical cylinder is invariant to yaw, so the main door remains selectable
	# from the front, back and sides throughout its opening animation.
	var door_target_volume := CylinderShape3D.new()
	door_target_volume.radius = door_width * 0.56
	door_target_volume.height = door_height * 0.96
	door_target.shape = door_target_volume
	door_area.add_child(door_target)

	# The keyhole sits on a dedicated physics layer so it is selected before the broad
	# door interaction volume, from either face and from oblique approaches.
	var keyhole_area := Area3D.new()
	keyhole_area.set_script(INTERACTABLE_SCRIPT)
	keyhole_area.name = "ExactKeyholeInteraction"
	keyhole_area.position = Vector3(CELL_DOOR_VISUAL_WIDTH * 0.90, 1.20, CELL_DOOR_THICKNESS * 0.5 + 0.01)
	keyhole_area.collision_layer = 4
	keyhole_area.collision_mask = 0
	keyhole_area.set("kind", "lockpick")
	keyhole_area.set("title", "Скважина тюремной двери")
	keyhole_area.set("blocking_shape", blocker)
	keyhole_area.set("door_visual", body)
	keyhole_area.set("door_open_angle", 92.0)
	keyhole_area.set("door_interaction", door_area)
	keyhole_area.set("game_manager", self)
	body.add_child(keyhole_area)
	var keyhole_target := CollisionShape3D.new()
	var keyhole_sphere := SphereShape3D.new()
	keyhole_sphere.radius = 0.07
	keyhole_target.shape = keyhole_sphere
	keyhole_area.add_child(keyhole_target)

	set_meta("cell_door_center_x", CELL_DOOR_CENTER_X)
	set_meta("cell_door_aperture_width", CELL_DOOR_APERTURE_WIDTH)
	set_meta("cell_door_leaf_width", CELL_DOOR_LEAF_WIDTH)
	set_meta("cell_door_height", CELL_DOOR_HEIGHT)
	set_meta("cell_door_visual_width", CELL_DOOR_VISUAL_WIDTH)
	set_meta("cell_door_visual_height", CELL_DOOR_VISUAL_HEIGHT)
	set_meta("cell_door_position_z", CELL_DOOR_CLOSED_Z)
	set_meta("cell_door_thickness", CELL_DOOR_THICKNESS)
	set_meta("cell_keyhole_local_position", keyhole_area.position)
	set_meta("cell_wall_collision_thickness", CELL_WALL_COLLISION_THICKNESS)
	set_meta("cell_door_pivot_side", "left")
	set_meta("cell_door_area", keyhole_area)
	set_meta("cell_door_interaction", door_area)

func _create_prison_door_safety_visual(body: AnimatableBody3D, door_width: float, door_height: float) -> void:
	# Last-resort visual only: the real first_room_door.glb is preferred above.
	# This prevents a missing/failed import from ever leaving an empty black doorway.
	var leaf := MeshInstance3D.new()
	leaf.name = "PrisonDoorSafetyVisual"
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(door_width, door_height, 0.10)
	leaf.mesh = leaf_mesh
	var material := StandardMaterial3D.new()
	# The supplied GLB contains its own rust textures, so this fallback remains self-contained.
	material.albedo_color = Color(0.46, 0.26, 0.16)
	material.roughness = 1.0
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.emission_enabled = true
	material.emission = Color(0.13, 0.075, 0.035)
	material.emission_energy_multiplier = 1.2
	leaf.material_override = material
	leaf.position = Vector3(-door_width * 0.5, door_height * 0.5, 0.0)
	body.add_child(leaf)
	leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _create_prison_wardrobe(position: Vector3) -> void:
	var wardrobe_root := Node3D.new()
	wardrobe_root.name = "PrisonWardrobe"
	wardrobe_root.position = position
	wardrobe_root.rotation.y = -PI * 0.5
	wardrobe_root.add_to_group("hiding_wardrobe")
	add_child(wardrobe_root)

	var packed_wardrobe := load(MODEL_USER_WARDROBE_BODY) as PackedScene
	if packed_wardrobe == null:
		push_error("Missing user-supplied wardrobe body model.")
		return
	var wardrobe_model := packed_wardrobe.instantiate() as Node3D
	wardrobe_model.name = "UserWardrobeBody"
	wardrobe_model.scale = Vector3(2.0, 2.05, 2.1)
	_apply_double_sided_surfaces(wardrobe_model)
	wardrobe_root.add_child(wardrobe_model)

	# The supplied shell is hollow. Side, back, top and bottom collisions leave the front open.
	var body_width := 0.607 * 2.0
	var body_height := 0.955 * 2.05
	var body_depth := 0.416 * 2.1
	var shell_body := StaticBody3D.new()
	shell_body.name = "WardrobeShellCollision"
	shell_body.collision_layer = 1
	shell_body.collision_mask = 1
	shell_body.add_to_group("world_solid")
	wardrobe_root.add_child(shell_body)
	var wall_thickness := 0.075
	_add_collision_shape(shell_body, Vector3(-body_width * 0.5 + wall_thickness * 0.5, body_height * 0.5, 0.06), Vector3(wall_thickness, body_height, body_depth - 0.06))
	_add_collision_shape(shell_body, Vector3(body_width * 0.5 - wall_thickness * 0.5, body_height * 0.5, 0.06), Vector3(wall_thickness, body_height, body_depth - 0.06))
	_add_collision_shape(shell_body, Vector3(0.0, body_height * 0.5, -body_depth * 0.5 + wall_thickness * 0.5), Vector3(body_width - wall_thickness * 2.0, body_height, wall_thickness))
	# Keep the head clearance open: the old thick top collider hung below the actual carcass ceiling.
	var top_panel_thickness := 0.025
	_add_collision_shape(shell_body, Vector3(0.0, body_height - top_panel_thickness * 0.5, 0.06), Vector3(body_width, top_panel_thickness, body_depth))
	# The floor already provides the bottom collision; keep the cabinet base collider below floor level.
	var bottom_panel_thickness := 0.04
	var interior_floor := _add_collision_shape(
		shell_body,
		Vector3(0.0, 0.015, 0.06),
		Vector3(body_width - wall_thickness * 2.0, bottom_panel_thickness, body_depth - wall_thickness)
	)
	interior_floor.name = "WardrobeInteriorFloorCollision"

	# One separate hinged door keeps the three horizontal sight slits from the supplied model.
	var packed_door := load(MODEL_WARDROBE_DOOR) as PackedScene
	if packed_door == null:
		push_error("Missing separate user-supplied wardrobe door model.")
		return
	var door_scale := Vector3(2.16, 1.82, 2.1)
	var door_width := 0.525 * door_scale.x
	var door_height := 1.079 * door_scale.y
	var door_front_z := 0.238 * 2.1
	var hinge_body := AnimatableBody3D.new()
	hinge_body.name = "WardrobeSingleDoorPhysics"
	hinge_body.position = Vector3(-door_width * 0.5, 0.0, door_front_z)
	hinge_body.collision_layer = 1
	hinge_body.collision_mask = 1
	hinge_body.sync_to_physics = true
	hinge_body.add_to_group("world_solid")
	wardrobe_root.add_child(hinge_body)
	var door_model := packed_door.instantiate() as Node3D
	door_model.name = "UserWardrobeDoorWithThreeSlits"
	door_model.scale = door_scale
	door_model.position.x = door_width * 0.5
	_apply_double_sided_surfaces(door_model)
	hinge_body.add_child(door_model)
	var door_collision := CollisionShape3D.new()
	var door_box := BoxShape3D.new()
	door_box.size = Vector3(door_width, door_height, 0.09)
	door_collision.shape = door_box
	door_collision.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	hinge_body.add_child(door_collision)

	var wardrobe_doors: Array[Node3D] = [hinge_body]
	var closed_angles: Array[float] = [0.0]
	var open_angles: Array[float] = [deg_to_rad(-90.0)]
	# The aim target is a child of the physical door, so it follows the leaf as it swings.
	# This prevents the empty doorway from being treated as the door.
	var interactable := Area3D.new()
	interactable.set_script(INTERACTABLE_SCRIPT)
	interactable.name = "WardrobeDoorInteraction"
	interactable.position = Vector3(door_width * 0.5, door_height * 0.5, 0.065)
	interactable.collision_layer = 2
	interactable.collision_mask = 0
	interactable.set("kind", "wardrobe")
	interactable.set("title", "Шкаф")
	hinge_body.add_child(interactable)
	var door_aim_shape := CollisionShape3D.new()
	var door_aim_box := BoxShape3D.new()
	# Keep the box tightly over the visible door panel, not the surrounding frame.
	door_aim_box.size = Vector3(door_width * 0.96, door_height * 0.96, 0.075)
	door_aim_shape.shape = door_aim_box
	interactable.add_child(door_aim_shape)
	interactable.add_to_group("hiding_wardrobe")
	interactable.set("wardrobe_door", hinge_body)
	interactable.set("wardrobe_doors", wardrobe_doors)
	interactable.set("wardrobe_closed_angles", closed_angles)
	interactable.set("wardrobe_open_angles", open_angles)
	interactable.set("wardrobe_body", wardrobe_root)
	interactable.set("hidden_position", wardrobe_root.to_global(Vector3(0.0, 0.03, 0.04)))
	interactable.set("exit_position", wardrobe_root.to_global(Vector3(0.0, 0.03, 0.68)))
	wardrobe_root.set_meta("wardrobe_interactable", interactable)
	wardrobe_root.set_meta("wardrobe_door_count", 1)

	var entry_trigger := Area3D.new()
	entry_trigger.name = "WardrobeEntryVisibilityTrigger"
	entry_trigger.collision_layer = 0
	entry_trigger.collision_mask = 1
	entry_trigger.monitoring = true
	entry_trigger.position = Vector3(0.0, 0.98, door_front_z - 0.04)
	wardrobe_root.add_child(entry_trigger)
	var trigger_shape := CollisionShape3D.new()
	var trigger_box := BoxShape3D.new()
	trigger_box.size = Vector3(body_width - 0.16, 1.78, 0.24)
	trigger_shape.shape = trigger_box
	entry_trigger.add_child(trigger_shape)
	entry_trigger.body_entered.connect(_on_wardrobe_entry_body_entered.bind(interactable))

func _on_wardrobe_entry_body_entered(body: Node3D, interactable: Area3D) -> void:
	if body != player or interactable.get_meta("entry_was_seen", false):
		return
	if is_instance_valid(stalker):
		interactable.set_meta("entry_was_seen", bool(stalker.call("_can_see_target")))

func _add_collision_shape(parent: Node3D, position: Vector3, size: Vector3) -> CollisionShape3D:
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	shape_node.position = position
	parent.add_child(shape_node)
	return shape_node

func _create_prison_drawers(position: Vector3) -> void:
	var cabinet := StaticBody3D.new()
	cabinet.name = "FourRandomizedDrawers"
	cabinet.position = position
	cabinet.rotation.y = PI * 0.5
	cabinet.collision_layer = 1
	cabinet.collision_mask = 1
	cabinet.add_to_group("world_solid")
	add_child(cabinet)

	var cabinet_scale := Vector3(1.1, 2.6, 1.5)
	var cabinet_height := 0.46 * cabinet_scale.y
	var cabinet_width := 1.055 * cabinet_scale.x
	var cabinet_depth := 0.36 * cabinet_scale.z
	var packed_cabinet := load(MODEL_DRAWER_CHEST) as PackedScene
	if packed_cabinet == null:
		push_error("Missing user-supplied cabinet body model.")
		return
	var cabinet_visual := packed_cabinet.instantiate() as Node3D
	cabinet_visual.name = "UserDrawerCabinetBody"
	cabinet_visual.scale = cabinet_scale
	_apply_double_sided_surfaces(cabinet_visual)
	cabinet.add_child(cabinet_visual)
	# The carcass stays solid at the sides, back, top and base; drawer fronts remain free.
	var side_thickness := 0.055
	_add_collision_shape(cabinet, Vector3(-cabinet_width * 0.5 + side_thickness * 0.5, cabinet_height * 0.5, 0.0), Vector3(side_thickness, cabinet_height, cabinet_depth))
	_add_collision_shape(cabinet, Vector3(cabinet_width * 0.5 - side_thickness * 0.5, cabinet_height * 0.5, 0.0), Vector3(side_thickness, cabinet_height, cabinet_depth))
	_add_collision_shape(cabinet, Vector3(0.0, cabinet_height * 0.5, -cabinet_depth * 0.5 + side_thickness * 0.5), Vector3(cabinet_width - side_thickness * 2.0, cabinet_height, side_thickness))
	_add_collision_shape(cabinet, Vector3(0.0, cabinet_height - side_thickness * 0.5, 0.0), Vector3(cabinet_width, side_thickness, cabinet_depth))
	_add_collision_shape(cabinet, Vector3(0.0, side_thickness * 0.5, 0.0), Vector3(cabinet_width, side_thickness, cabinet_depth))

	var packed_drawer := load(MODEL_DRAWER) as PackedScene
	if packed_drawer == null:
		push_error("Missing user-supplied independent drawer model.")
		return
	var drawer_count := 4
	var reward_rng := RandomNumberGenerator.new()
	# Seed with wall-clock and monotonic time so fresh runs do not appear fixed to one drawer.
	reward_rng.seed = int(Time.get_unix_time_from_system() * 1000000.0) ^ int(Time.get_ticks_usec()) ^ int(get_instance_id())
	var lockpick_drawer_index := reward_rng.randi_range(0, drawer_count - 1)
	# Avoid repeating the same slot on consecutive scene restarts in this session.
	var previous_lockpick_index := int(GameState.get_meta("last_lockpick_drawer_index", -1))
	if lockpick_drawer_index == previous_lockpick_index:
		lockpick_drawer_index = (lockpick_drawer_index + reward_rng.randi_range(1, drawer_count - 1)) % drawer_count
	GameState.set_meta("last_lockpick_drawer_index", lockpick_drawer_index)
	print("LOCKPICK_DRAWER_SLOT=", lockpick_drawer_index + 1)
	# Exactly one drawer is selected per fresh run, independently of opening order.
	# Slightly widen the four real drawer meshes so the right/left carcass edges are filled.
	var drawer_scale := Vector3(1.26, 0.68, 0.44)
	var drawer_height := 0.356 * drawer_scale.y
	var drawer_step := cabinet_height / float(drawer_count)
	var drawer_front_z := 0.195 * cabinet_scale.z
	var drawer_model_front := 0.396 * drawer_scale.z
	var drawer_closed_z := drawer_front_z - drawer_model_front

	for index in range(drawer_count):
		var pivot := AnimatableBody3D.new()
		pivot.name = "DrawerPhysicsBody%d" % (index + 1)
		pivot.collision_layer = 1
		pivot.collision_mask = 1
		pivot.sync_to_physics = true
		pivot.add_to_group("world_solid")
		pivot.position = Vector3(0.0, 0.006 + float(index) * drawer_step, drawer_closed_z)
		cabinet.add_child(pivot)
		var drawer_model := packed_drawer.instantiate() as Node3D
		drawer_model.name = "IndependentDrawerModel%d" % (index + 1)
		drawer_model.scale = drawer_scale
		_apply_double_sided_surfaces(drawer_model)
		# The imported mesh origin is 2.5 cm left of its visual centre. Correct that offset.
		drawer_model.position.x = 0.032
		pivot.add_child(drawer_model)
		# Hollow tray collision: the floor and four thin walls leave the top open,
		# allowing dropped items to fall into the tray instead of sitting on a solid block.
		var drawer_side_height := drawer_height * 0.72
		_add_collision_shape(pivot, Vector3(0.0, 0.0175, -0.012), Vector3(1.055, 0.035, 0.34))
		_add_collision_shape(pivot, Vector3(-0.535, 0.035 + drawer_side_height * 0.5, -0.012), Vector3(0.035, drawer_side_height, 0.34))
		_add_collision_shape(pivot, Vector3(0.535, 0.035 + drawer_side_height * 0.5, -0.012), Vector3(0.035, drawer_side_height, 0.34))
		_add_collision_shape(pivot, Vector3(0.0, 0.035 + drawer_side_height * 0.5, -0.177), Vector3(1.055, drawer_side_height, 0.035))
		_add_collision_shape(pivot, Vector3(0.0, 0.035 + drawer_side_height * 0.5, 0.155), Vector3(1.055, drawer_side_height, 0.045))

		var area := Area3D.new()
		area.set_script(INTERACTABLE_SCRIPT)
		area.name = "DrawerInteraction%d" % (index + 1)
		# One 3D target spans the drawer from front to back and left to right.
		# Its lower edge stays above the tray so it never masks the lockpick inside.
		area.position = Vector3(0.0, drawer_height * 0.5, -0.012)
		area.collision_layer = 2
		area.collision_mask = 0
		area.set("kind", "drawer")
		area.set("title", "Ящик %d" % (index + 1))
		area.set("drawer_visual", pivot)
		area.set("drawer_closed_position", pivot.position)
		area.set("drawer_contains_lockpick", index == lockpick_drawer_index)
		area.set("game_manager", self)
		area.add_to_group("prison_drawer")
		pivot.add_child(area)
		var drawer_target := CollisionShape3D.new()
		drawer_target.name = "FullDrawerReachTarget%d" % (index + 1)
		var drawer_target_box := BoxShape3D.new()
		# Keep the reach box centred on the drawer face but above the open tray,
		# so side aiming works without masking the contents or stored lockpick.
		drawer_target_box.size = Vector3(1.10, 0.12, 0.38)
		drawer_target.shape = drawer_target_box
		area.add_child(drawer_target)

		# Items that land in the tray settle and become children of the moving drawer.
		# This prevents the moving AnimatableBody from repeatedly pushing a tiny
		# rigid body and ejecting it behind the cabinet.
		var storage_zone := Area3D.new()
		storage_zone.name = "DrawerStorageZone%d" % (index + 1)
		storage_zone.collision_layer = 0
		storage_zone.collision_mask = 1
		storage_zone.monitoring = true
		storage_zone.position = Vector3(0.0, 0.075, -0.012)
		var storage_shape := CollisionShape3D.new()
		var storage_box := BoxShape3D.new()
		storage_box.size = Vector3(0.90, 0.14, 0.23)
		storage_shape.shape = storage_box
		storage_zone.add_child(storage_shape)
		storage_zone.body_entered.connect(_on_drawer_item_entered.bind(storage_zone, pivot))
		pivot.add_child(storage_zone)


func _on_drawer_item_entered(body: Node3D, storage_zone: Area3D, drawer_pivot: Node3D) -> void:
	if not body is RigidBody3D or body.name != "DroppedItemPhysics":
		return
	if body.get_meta("drawer_stabilizing", false) or body.get_meta("stored_in_drawer", false):
		return
	body.set_meta("drawer_stabilizing", true)
	call_deferred("_settle_dropped_item_in_drawer", body, storage_zone, drawer_pivot)


func _settle_dropped_item_in_drawer(body: Node3D, storage_zone: Area3D, drawer_pivot: Node3D) -> void:
	var rigid_body := body as RigidBody3D
	var stable_frames := 0
	for frame_index in range(120):
		if not is_instance_valid(rigid_body) or not is_instance_valid(storage_zone) or not is_instance_valid(drawer_pivot):
			return
		if rigid_body.linear_velocity.length() < 0.20 and rigid_body.angular_velocity.length() < 1.25:
			stable_frames += 1
		else:
			stable_frames = 0
		if stable_frames >= 4:
			break
		await get_tree().physics_frame
	if not is_instance_valid(rigid_body):
		return
	if stable_frames < 4 or not storage_zone.overlaps_body(rigid_body):
		rigid_body.set_meta("drawer_stabilizing", false)
		return
	var settled_transform := rigid_body.global_transform
	rigid_body.linear_velocity = Vector3.ZERO
	rigid_body.angular_velocity = Vector3.ZERO
	rigid_body.sleeping = true
	rigid_body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	rigid_body.freeze = true
	rigid_body.collision_layer = 0
	rigid_body.collision_mask = 0
	rigid_body.set_meta("stored_in_drawer", true)
	rigid_body.reparent(drawer_pivot, true)
	rigid_body.global_transform = settled_transform


func _add_blood_decal(decal_name: String, center: Vector3, decal_size: Vector2) -> void:
	var texture := load("res://assets/textures/blood_pool_decal.png") as Texture2D
	if texture == null:
		return
	var decal := MeshInstance3D.new()
	decal.name = decal_name
	var quad := QuadMesh.new()
	quad.size = decal_size
	decal.mesh = quad
	decal.position = center
	decal.rotation.x = -PI * 0.5
	var decal_material := StandardMaterial3D.new()
	decal_material.albedo_texture = texture
	decal_material.albedo_color = Color("#1b0306")
	decal_material.roughness = 1.0
	decal_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	decal_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	decal.material_override = decal_material
	add_child(decal)

func _make_murky_water_material(round_surface: bool = false) -> StandardMaterial3D:
	# Simple opaque stagnant water. No animated ripples, glossy reflections or
	# procedural surface pattern: keep it dark, cloudy and visually unobtrusive.
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#171d18") if round_surface else Color("#20251e")
	material.roughness = 0.96
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

func _create_sink_water(sink_model: Node3D) -> void:
	var water := MeshInstance3D.new()
	water.name = "DirtySinkWater"
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.38, 0.26)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	water.mesh = plane
	water.material_override = _make_murky_water_material(false)
	water.position = Vector3(0.0, 0.735, 0.035)
	water.visible = false
	sink_model.add_child(water)
	sink_water_mesh = water

	# A narrow, continuously animated stream falls from the faucet into the basin.
	var stream := MeshInstance3D.new()
	stream.name = "RunningTapWaterStream"
	var stream_mesh := CylinderMesh.new()
	stream_mesh.top_radius = 0.006
	stream_mesh.bottom_radius = 0.009
	stream_mesh.height = 0.30
	stream_mesh.radial_segments = 12
	stream.mesh = stream_mesh
	var stream_material := StandardMaterial3D.new()
	stream_material.albedo_color = Color(0.22, 0.25, 0.21, 0.58)
	stream_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stream_material.roughness = 0.42
	stream_material.metallic = 0.0
	stream.material_override = stream_material
	stream.position = Vector3(0.0, 0.86, -0.13)
	stream.visible = false
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sink_model.add_child(stream)
	sink_model.set_meta("running_water_stream", stream)

func _create_toilet_water(toilet_model: Node3D) -> void:
	var water := MeshInstance3D.new()
	water.name = "DirtyToiletWater"
	var liquid := PlaneMesh.new()
	liquid.size = Vector2(0.30, 0.30)
	liquid.subdivide_width = 8
	liquid.subdivide_depth = 8
	water.mesh = liquid
	water.material_override = _make_murky_water_material(true)
	# Dark, opaque stagnant water sits inside the bowl; the surface is subtly alive.
	water.position = Vector3(0.02, 0.285, 0.17)
	toilet_model.add_child(water)
	toilet_water_mesh = water

func _create_cell_ceiling_light() -> void:
	# Intentionally empty: the player's flashlight is the only light source.
	return


func _create_cell_patrol_markers() -> void:
	pass

func brass_material() -> StandardMaterial3D:
	var result := _material(Color("#8c7146"),0.32)
	result.metallic = 0.68
	return result

func _build_materials_from_textures() -> void:
	var floor_tex := load("res://assets/textures/wood_floor_color.jpg") as Texture2D
	var floor_normal := load("res://assets/textures/wood_floor_normal.jpg") as Texture2D
	var concrete_tex := load("res://assets/textures/concrete_color.jpg") as Texture2D
	var concrete_normal := load("res://assets/textures/concrete_normal.jpg") as Texture2D
	var carpet_tex := load("res://assets/textures/carpet_color.jpg") as Texture2D
	# Restore plaster albedo detail at low spatial frequency. No normal map or
	# flashlight shadow map is used on these broad surfaces, avoiding shimmer.
	mat_wall.albedo_texture = load("res://assets/textures/plaster_color.jpg") as Texture2D
	mat_wall.albedo_color = Color("#a49b8b")
	mat_wall.normal_texture = null
	mat_wall.normal_enabled = false
	mat_wall.uv1_triplanar = true
	mat_wall.uv1_scale = Vector3(0.18, 0.18, 0.18)
	mat_wall.roughness = 0.99
	mat_wall.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat_ceiling.albedo_texture = load("res://assets/textures/plaster_color.jpg") as Texture2D
	mat_ceiling.albedo_color = Color("#8f9388")
	mat_ceiling.uv1_triplanar = true
	mat_ceiling.uv1_scale = Vector3(0.18, 0.18, 0.18)
	mat_ceiling.normal_texture = null
	mat_ceiling.normal_enabled = false
	mat_ceiling.uv1_triplanar = true
	mat_ceiling.roughness = 0.98
	var cell_floor_tex := load("res://assets/textures/cell_floor_color.jpg") as Texture2D
	var cell_floor_normal := load("res://assets/textures/cell_floor_normal.jpg") as Texture2D
	if cell_floor_tex != null:
		mat_floor.albedo_texture = cell_floor_tex
		mat_floor.albedo_color = Color(0.62, 0.63, 0.58)
		mat_floor.normal_texture = cell_floor_normal
		mat_floor.normal_enabled = cell_floor_normal != null
	elif concrete_tex != null:
		mat_floor.albedo_texture = concrete_tex
		mat_floor.normal_texture = concrete_normal
		mat_floor.normal_enabled = concrete_normal != null
	if floor_tex != null:
		mat_floor.uv1_triplanar = true
		mat_floor.uv1_scale = Vector3(0.62, 0.62, 0.62)
		mat_wood.albedo_texture = floor_tex
		mat_wood.albedo_color = Color(0.58, 0.47, 0.35)
		mat_wood.normal_texture = floor_normal
		mat_wood.normal_enabled = floor_normal != null
		mat_wood.uv1_triplanar = true
		mat_wood.uv1_scale = Vector3(0.8, 0.8, 0.8)
		mat_door.albedo_texture = floor_tex
		mat_door.albedo_color = Color(0.35, 0.27, 0.20)
		mat_door.normal_texture = floor_normal
		mat_door.normal_enabled = floor_normal != null
		mat_door.uv1_triplanar = true
		mat_door.uv1_scale = Vector3(0.9, 0.9, 0.9)
	if concrete_tex != null:
		mat_metal.albedo_texture = concrete_tex
		mat_metal.normal_texture = concrete_normal
		mat_metal.normal_enabled = concrete_normal != null
		mat_metal.uv1_triplanar = true
		mat_metal.uv1_scale = Vector3(0.9, 0.9, 0.9)
	if carpet_tex != null:
		mat_carpet.albedo_texture = carpet_tex
		mat_carpet.albedo_color = Color(0.72, 0.70, 0.68)
		mat_carpet.uv1_triplanar = true
		mat_carpet.uv1_scale = Vector3(0.9, 0.9, 0.9)

func _add_blood_pool(pool_name: String, center: Vector3, pool_size: Vector2) -> void:
	var pool_root := Node3D.new()
	pool_root.name = pool_name
	pool_root.position = Vector3(center.x, 0.0, center.z)
	add_child(pool_root)
	var patches: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-0.22, 0.0, 0.12),
		Vector3(0.2, 0.0, -0.1),
		Vector3(0.34, 0.0, 0.1)
	]
	for i in range(patches.size()):
		var stain := MeshInstance3D.new()
		var stain_mesh := SphereMesh.new()
		stain_mesh.radius = 1.0
		stain_mesh.height = 2.0
		stain.mesh = stain_mesh
		stain.scale = Vector3(pool_size.x * (0.46 if i == 0 else 0.22), 0.008, pool_size.y * (0.42 if i == 0 else 0.18))
		stain.position = Vector3(patches[i].x * pool_size.x, 0.012 + float(i) * 0.0005, patches[i].z * pool_size.y)
		stain.material_override = mat_blood if i % 2 == 0 else mat_blood_dark
		pool_root.add_child(stain)

func _add_horror_painting(painting_name: String, wall_position: Vector3, facing_rotation: float, frame_size: Vector2) -> void:
	var painting_root := Node3D.new()
	painting_root.name = painting_name
	painting_root.position = wall_position
	painting_root.rotation.y = facing_rotation
	add_child(painting_root)

	var frame := MeshInstance3D.new()
	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(frame_size.x, frame_size.y, 0.11)
	frame.mesh = frame_mesh
	frame.material_override = mat_wood
	painting_root.add_child(frame)

	var canvas := MeshInstance3D.new()
	var canvas_mesh := BoxMesh.new()
	canvas_mesh.size = Vector3(frame_size.x - 0.13, frame_size.y - 0.13, 0.025)
	canvas.mesh = canvas_mesh
	canvas.position.z = 0.068
	canvas.material_override = mat_picture
	painting_root.add_child(canvas)

	var portrait_head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 1.0
	head_mesh.height = 2.0
	portrait_head.mesh = head_mesh
	portrait_head.scale = Vector3(frame_size.x * 0.16, frame_size.y * 0.23, 0.045)
	portrait_head.position = Vector3(-frame_size.x * 0.04, frame_size.y * 0.09, 0.094)
	portrait_head.material_override = mat_dark
	painting_root.add_child(portrait_head)

	var shoulders := MeshInstance3D.new()
	var shoulders_mesh := BoxMesh.new()
	shoulders_mesh.size = Vector3(frame_size.x * 0.62, frame_size.y * 0.27, 0.035)
	shoulders.mesh = shoulders_mesh
	shoulders.position = Vector3(0.0, -frame_size.y * 0.29, 0.092)
	shoulders.material_override = mat_dark
	painting_root.add_child(shoulders)

	var eye_material := mat_blood_dark
	for eye_side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 1.0
		eye_mesh.height = 2.0
		eye.mesh = eye_mesh
		eye.scale = Vector3(frame_size.x * 0.025, frame_size.y * 0.018, 0.012)
		eye.position = Vector3(eye_side * frame_size.x * 0.055, frame_size.y * 0.12, 0.138)
		eye.material_override = eye_material
		painting_root.add_child(eye)

	var crack := MeshInstance3D.new()
	var crack_mesh := BoxMesh.new()
	crack_mesh.size = Vector3(0.018, frame_size.y * 0.65, 0.018)
	crack.mesh = crack_mesh
	crack.position = Vector3(frame_size.x * 0.25, 0.0, 0.105)
	crack.rotation.z = -0.24
	crack.material_override = mat_metal
	painting_root.add_child(crack)



func _add_collision_only(body_name: String, position: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = position
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group("world_solid")
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body

func _add_static_box(box_name: String, position: Vector3, size: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = box_name
	body.position = position
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group("world_solid")
	add_child(body)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	mesh.material_override = material
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size + Vector3(0.04, 0.04, 0.04)
	shape.shape = box_shape
	body.add_child(shape)
	return body

func _add_model_box(box_name: String, position: Vector3, size: Vector3, model_path: String, model_scale: float, model_center: Vector3, rotation_y: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = box_name
	body.position = position
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group("world_solid")
	add_child(body)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size + Vector3(0.04, 0.04, 0.04)
	shape.shape = box_shape
	shape.position.y = size.y * 0.5
	body.add_child(shape)

	var packed_scene := load(model_path) as PackedScene
	if packed_scene != null:
		var model := packed_scene.instantiate() as Node3D
		if model != null:
			model.scale = Vector3.ONE * model_scale
			var center_offset: Vector3 = (Vector3(model_center.x, 0.0, model_center.z) * model_scale).rotated(Vector3.UP, rotation_y)
			model.position = -center_offset
			model.rotation.y = rotation_y
			body.add_child(model)
	else:
		push_warning("Could not load furniture model: " + model_path)
	return body

func _combined_mesh_bounds(model_root: Node3D, relative_to: Node3D) -> AABB:
	var combined := AABB()
	var has_bounds := false
	var relative_inverse := relative_to.global_transform.affine_inverse()
	var mesh_nodes: Array[Node] = model_root.find_children("*", "MeshInstance3D", true, false)
	if model_root is MeshInstance3D:
		mesh_nodes.append(model_root)
	for mesh_node in mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var mesh_transform := relative_inverse * mesh_instance.global_transform
		var transformed_bounds: AABB = mesh_transform * mesh_instance.get_aabb()
		if not has_bounds:
			combined = transformed_bounds
			has_bounds = true
		else:
			combined = combined.merge(transformed_bounds)
	return combined

func _apply_double_sided_surfaces(model: Node3D) -> void:
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for mesh_node in meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index)
			if source_material is BaseMaterial3D:
				var two_sided := (source_material as BaseMaterial3D).duplicate() as BaseMaterial3D
				two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
				mesh_instance.set_surface_override_material(surface_index, two_sided)

func _apply_prison_door_materials(model: Node3D) -> void:
	# Preserve the replacement GLB's embedded rust albedo and normal detail.
	# Override only the fully metallic response that can turn the door black in GL Compatibility.
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	if meshes.is_empty():
		push_error("The supplied first-room door contains no MeshInstance3D surfaces.")
		return
	for mesh_node in meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as StandardMaterial3D
			var readable_material := StandardMaterial3D.new()
			if source_material != null:
				readable_material.albedo_texture = source_material.albedo_texture
				readable_material.normal_texture = source_material.normal_texture
				readable_material.normal_enabled = source_material.normal_enabled and source_material.normal_texture != null
				readable_material.normal_scale = source_material.normal_scale
				readable_material.roughness_texture = source_material.roughness_texture
				readable_material.roughness_texture_channel = source_material.roughness_texture_channel
			if readable_material.albedo_texture == null:
				push_error("The first-room door GLB did not import its embedded base-colour texture.")
				readable_material.albedo_color = Color(0.46, 0.26, 0.16)
			else:
				readable_material.albedo_color = Color.WHITE
			readable_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			readable_material.cull_mode = BaseMaterial3D.CULL_DISABLED
			readable_material.metallic = 0.0
			readable_material.roughness = 1.0
			readable_material.ao_enabled = false
			readable_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			readable_material.emission_enabled = true
			readable_material.emission_texture = readable_material.albedo_texture
			readable_material.emission = Color(0.22, 0.14, 0.08)
			readable_material.emission_energy_multiplier = 0.28
			mesh_instance.set_surface_override_material(surface_index, readable_material)
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _add_visual_model(parent: Node3D, model_path: String, position: Vector3, model_scale: float, model_center: Vector3, rotation_y: float = 0.0) -> Node3D:
	var packed_scene := load(model_path) as PackedScene
	if packed_scene == null:
		return null
	var model := packed_scene.instantiate() as Node3D
	if model == null:
		return null
	model.scale = Vector3.ONE * model_scale
	var center_offset: Vector3 = (Vector3(model_center.x, model_center.y, model_center.z) * model_scale).rotated(Vector3.UP, rotation_y)
	model.position = position - center_offset
	model.rotation.y = rotation_y
	if model_path.begins_with("res://assets/models/user_"):
		_apply_double_sided_surfaces(model)
	parent.add_child(model)
	return model

func _add_scaled_visual_model(parent: Node3D, model_path: String, position: Vector3, model_scale: Vector3, model_center: Vector3, rotation_y: float = 0.0) -> Node3D:
	var packed_scene := load(model_path) as PackedScene
	if packed_scene == null:
		push_error("Could not load imported model: " + model_path)
		return null
	var model := packed_scene.instantiate() as Node3D
	if model == null:
		return null
	model.scale = model_scale
	var center_offset := Vector3(model_center.x * model_scale.x, model_center.y * model_scale.y, model_center.z * model_scale.z).rotated(Vector3.UP, rotation_y)
	model.position = position - center_offset
	model.rotation.y = rotation_y
	if model_path.begins_with("res://assets/models/user_"):
		_apply_double_sided_surfaces(model)
	parent.add_child(model)
	return model

func _spawn_collectibles_after_physics() -> void:
	await get_tree().physics_frame
	# The single lockpick is created when the randomly selected drawer is opened.
	pass

func spawn_lockpick(drawer_interaction: Area3D) -> void:
	if lockpick_spawned or not is_instance_valid(drawer_interaction):
		return
	var drawer_pivot := drawer_interaction.get("drawer_visual") as Node3D
	if not is_instance_valid(drawer_pivot):
		return
	var item_area := Area3D.new()
	item_area.name = "LockpickRestingInsideDrawer"
	item_area.set_script(INTERACTABLE_SCRIPT)
	item_area.collision_layer = 2
	item_area.collision_mask = 0
	item_area.set("kind", "item")
	item_area.set("item_id", "lockpick")
	item_area.set("title", "Отмычка")
	item_area.set("game_manager", self)
	item_area.add_to_group("world_item")
	# Keep it on the tray and enlarge it: the former 11 cm model sat almost
	# flush with the tray floor and was difficult to see in the dark cell.
	item_area.position = Vector3(0.0, 0.065, 0.045)
	drawer_pivot.add_child(item_area)
	var item_shape := CollisionShape3D.new()
	# A sphere gives the small lockpick a consistent selectable volume from every side and elevation.
	var item_target := SphereShape3D.new()
	item_target.radius = 0.095
	item_shape.shape = item_target
	item_area.add_child(item_shape)
	_add_visual_model(item_area, MODEL_LOCKPICK, Vector3.ZERO, 0.38, Vector3(-0.2045, 0.081, 0.0), deg_to_rad(4.0))
	_disable_cast_shadows_recursive(item_area)
	var pick_light := OmniLight3D.new()
	pick_light.name = "LockpickSubtleHighlight"
	pick_light.light_color = Color("#d9b978")
	pick_light.light_energy = 0.48
	pick_light.omni_range = 0.72
	pick_light.shadow_enabled = false
	pick_light.position = Vector3(0.0, 0.025, 0.0)
	item_area.add_child(pick_light)
	lockpick_spawned = true

func _create_door(position: Vector3, size: Vector3, kind: String, required_item: String, door_title: String) -> void:
	var spans_z: bool = size.z > size.x
	var hinge_position := position
	var body_offset := Vector3.ZERO
	var open_angle := -90.0
	if spans_z:
		hinge_position.z -= size.z * 0.5
		body_offset.z = size.z * 0.5
		open_angle = 90.0 if position.x < 0.0 else -90.0
		if door_title == "Изолятор" or door_title.begins_with("Камера") or door_title == "Кабинет":
			open_angle = 90.0
	else:
		hinge_position.x -= size.x * 0.5
		body_offset.x = size.x * 0.5
		open_angle = -90.0

	# The hinge itself is the AnimatableBody3D. Rotating this physics body
	# updates its collision transform; a Node3D parent did not reliably do so.
	var body := AnimatableBody3D.new()
	body.name = "%s_DoorPhysicsBody" % door_title.replace(" ", "")
	body.position = hinge_position
	body.collision_layer = 1
	body.collision_mask = 1
	body.sync_to_physics = true
	body.add_to_group("door_blocker")
	body.set_meta("door_title", door_title)
	add_child(body)

	var mesh := MeshInstance3D.new()
	var door_mesh := BoxMesh.new()
	door_mesh.size = size
	mesh.mesh = door_mesh
	mesh.material_override = mat_door
	mesh.position = body_offset
	body.add_child(mesh)

	var shape := CollisionShape3D.new()
	shape.name = "DoorBlockerShape"
	shape.position = body_offset
	var box_shape := BoxShape3D.new()
	if spans_z:
		box_shape.size = Vector3(maxf(size.x, 0.38), size.y + 0.14, size.z + 0.28)
	else:
		box_shape.size = Vector3(size.x + 0.28, size.y + 0.14, maxf(size.z, 0.38))
	shape.shape = box_shape
	body.add_child(shape)

	var area := Area3D.new()
	area.set_script(INTERACTABLE_SCRIPT)
	area.name = "%s_Interaction" % door_title.replace(" ", "")
	area.position = body_offset
	area.collision_layer = 2
	area.collision_mask = 0
	area.add_to_group("interactable_door")
	area.add_to_group("stalker_door")
	area.set_meta("door_title", door_title)
	area.set("kind", kind)
	area.set("title", door_title)
	body.add_child(area)
	var area_shape := CollisionShape3D.new()
	var area_box := BoxShape3D.new()
	area_box.size = Vector3(size.x + 0.12, size.y + 0.08, size.z + 0.12)
	area_shape.shape = area_box
	area.add_child(area_shape)
	area.set("required_item", required_item)
	area.set("blocking_shape", shape)
	area.set("door_visual", body)
	area.set("door_open_angle", open_angle)
	area.set("game_manager", self)

func spawn_dropped_item(item_id: String, item_title: String, world_position: Vector3, throw_origin: Vector3 = Vector3.ZERO) -> Vector3:
	var hidden_drop: bool = is_instance_valid(player) and player.get("is_hidden") == true
	if hidden_drop:
		# Drop straight down inside the wardrobe, not through its back wall.
		world_position = player.global_position + Vector3(0.0, 0.20, 0.0)
		# Start well clear of the cabinet base; zero horizontal impulse lets it settle
		# visibly on the cell floor inside the wardrobe.
		throw_origin = player.global_position + Vector3(0.0, 0.52, 0.0)
	var animate_throw := throw_origin != Vector3.ZERO
	return _create_item(to_local(world_position), item_id, item_title, _item_glow_color(item_id), throw_origin, animate_throw, hidden_drop)

func _item_glow_color(item_id: String) -> Color:
	match item_id:
		"key":
			return Color("#d8ae5b")
		"archive_pass":
			return Color("#91b8bd")
		"archive_file":
			return Color("#c7c1a8")
		"fuse", "archive_fuse":
			return Color("#9dbb9a")
		_:
			return Color("#bd9b55")

func _create_item(position: Vector3, item_id: String, item_title: String, glow_color: Color, throw_origin: Vector3 = Vector3.ZERO, animate_throw: bool = false, gentle_drop: bool = false) -> Vector3:
	var key_item: bool = item_id == "key"
	var archive_pass_item: bool = item_id == "archive_pass"
	var archive_file_item: bool = item_id == "archive_file"
	var lockpick_item: bool = item_id == "lockpick"
	var visible_size := Vector3(0.28, 0.12, 0.38) if key_item else (Vector3(0.15, 0.32, 0.05) if archive_pass_item else (Vector3(0.3, 0.21, 0.19) if archive_file_item else (Vector3(0.14, 0.018, 0.032) if lockpick_item else Vector3(0.13, 0.29, 0.13))))
	var hitbox_size := Vector3(0.38, 0.28, 0.48) if key_item else (Vector3(0.22, 0.38, 0.12) if archive_pass_item else (Vector3(0.36, 0.28, 0.26) if archive_file_item else (Vector3(0.26, 0.16, 0.12) if lockpick_item else Vector3(0.32, 0.58, 0.32))))
	var requested_world_position := to_global(position)
	var resolved_world_position := _resolve_item_surface_position(requested_world_position, visible_size.y)
	var spawn_world_position := throw_origin if animate_throw else resolved_world_position
	var area := _create_interactable("item", to_local(spawn_world_position), hitbox_size, item_title)
	area.add_to_group("world_item")
	area.set("item_id", item_id)

	var visual_root := Node3D.new()
	visual_root.name = "ItemVisual"
	area.add_child(visual_root)
	if archive_pass_item:
		_add_visual_model(visual_root, MODEL_KEYCARD, Vector3.ZERO, 0.68, Vector3(0.001, 0.087, 0.0))
	elif archive_file_item:
		_add_visual_model(visual_root, MODEL_BOOKS, Vector3.ZERO, 2.0, Vector3(0.075, 0.052, -0.04725))
	elif lockpick_item:
		_add_visual_model(visual_root, MODEL_LOCKPICK, Vector3.ZERO, 0.17, Vector3(-0.2045, 0.081, 0.0))
	elif key_item:
		var metal_material := _material(glow_color, 0.28)
		metal_material.metallic = 0.72
		metal_material.emission_enabled = true
		metal_material.emission = glow_color * 0.18
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.035
		ring_mesh.outer_radius = 0.055
		ring_mesh.ring_segments = 8
		ring_mesh.rings = 12
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.rotation.x = 0.0
		ring.position = Vector3(-0.09, 0.0, 0.0)
		ring.material_override = metal_material
		visual_root.add_child(ring)
		var shaft_mesh := CylinderMesh.new()
		shaft_mesh.top_radius = 0.012
		shaft_mesh.bottom_radius = 0.012
		shaft_mesh.height = 0.2
		var shaft := MeshInstance3D.new()
		shaft.mesh = shaft_mesh
		shaft.rotation.z = PI * 0.5
		shaft.position = Vector3(0.035, 0.0, 0.0)
		shaft.material_override = metal_material
		visual_root.add_child(shaft)
		var tooth := MeshInstance3D.new()
		var tooth_mesh := BoxMesh.new()
		tooth_mesh.size = Vector3(0.045, 0.018, 0.04)
		tooth.mesh = tooth_mesh
		tooth.position = Vector3(0.105, 0.0, -0.045)
		tooth.material_override = metal_material
		visual_root.add_child(tooth)
	else:
		var main_mesh := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.055
		cylinder.bottom_radius = 0.055
		cylinder.height = 0.3
		main_mesh.mesh = cylinder
		main_mesh.position.y = -0.01375
		main_mesh.material_override = _material(glow_color, 0.36)
		visual_root.add_child(main_mesh)
		var cap := MeshInstance3D.new()
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.062
		cap_mesh.bottom_radius = 0.062
		cap_mesh.height = 0.035
		cap.mesh = cap_mesh
		cap.position.y = 0.14625
		cap.material_override = _material(Color("#737f7a"), 0.25)
		visual_root.add_child(cap)
	_disable_cast_shadows_recursive(visual_root)
	if animate_throw:
		_animate_thrown_item(area, visual_root, throw_origin, resolved_world_position, gentle_drop)
	return resolved_world_position


func _animate_thrown_item(area: Area3D, visual_root: Node3D, start_position: Vector3, end_position: Vector3, gentle_drop: bool = false) -> void:
	# Ordinary drops begin at the hand and fall under gravity. The rigid body is
	# configured before entering the scene tree, preserving its spawn transform.
	var body := RigidBody3D.new()
	body.name = "DroppedItemPhysics"
	body.add_to_group("dropped_item_physics")
	body.set_meta("dropped_item_title", str(area.get("title")))
	body.set_meta("drop_target_position", end_position)
	body.set_meta("drop_instance_id", body.get_instance_id())
	body.collision_layer = 1
	body.collision_mask = 1
	match str(area.get("item_id")):
		"lockpick":
			body.mass = 0.025
		"key":
			body.mass = 0.075
		"archive_pass":
			body.mass = 0.045
		"archive_file":
			body.mass = 0.34
		_:
			body.mass = 0.18
	body.linear_damp = 8.0 if gentle_drop else 2.8
	body.angular_damp = 20.0 if gentle_drop else 14.0
	body.lock_rotation = true
	body.collision_priority = 2.0
	body.continuous_cd = true
	body.can_sleep = true
	body.contact_monitor = true
	body.max_contacts_reported = 8
	body.gravity_scale = 1.0
	body.body_entered.connect(_on_dropped_item_impact.bind(body))
	if player != null and is_instance_valid(player):
		body.add_collision_exception_with(player)
	if stalker != null and is_instance_valid(stalker):
		body.add_collision_exception_with(stalker)
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 1.0
	physics_material.bounce = 0.0
	body.physics_material_override = physics_material

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	match str(area.get("item_id")):
		"lockpick":
			box.size = Vector3(0.14, 0.05, 0.04)
		"key":
			box.size = Vector3(0.28, 0.12, 0.38)
		"archive_pass":
			box.size = Vector3(0.15, 0.32, 0.05)
		"archive_file":
			box.size = Vector3(0.30, 0.21, 0.19)
		_:
			box.size = Vector3(0.13, 0.29, 0.13)
	box.margin = 0.005
	shape.shape = box
	body.add_child(shape)

	var original_basis := area.global_basis
	var area_parent := area.get_parent()
	if area_parent != null:
		area_parent.remove_child(area)
	body.add_child(area)
	area.transform = Transform3D.IDENTITY
	area.basis = global_transform.basis.inverse() * original_basis

	# No precomputed target height and no forward/upward launch impulse.
	var safe_start := Vector3(
		clampf(start_position.x, -4.45, 4.45),
		maxf(start_position.y, box.size.y * 0.5 + 0.05),
		clampf(start_position.z, -3.95, 3.95)
	)
	body.position = to_local(safe_start)
	body.set_meta("drop_initial_position", safe_start)
	add_child(body)

	body.set_meta("item_half_height", box.size.y * 0.5)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false
	area.monitoring = true
	area.collision_layer = 2
	call_deferred("_settle_dropped_item_on_ground", body, end_position)
func _on_dropped_item_impact(_surface: Node, dropped_body: RigidBody3D) -> void:
	if not is_instance_valid(dropped_body) or bool(dropped_body.get_meta("impact_noise_emitted", false)):
		return
	dropped_body.set_meta("impact_noise_emitted", true)
	emit_world_noise(dropped_body.global_position, 8.0)


func _is_dropped_item_resting_on_surface(body: RigidBody3D) -> bool:
	if not is_instance_valid(body):
		return false
	var half_height := float(body.get_meta("item_half_height", 0.04))
	var current_position := body.global_position
	var current_bottom := current_position.y - half_height
	var excluded: Array[RID] = [body.get_rid()]
	if player != null and is_instance_valid(player):
		excluded.append(player.get_rid())
	if stalker != null and is_instance_valid(stalker):
		excluded.append(stalker.get_rid())
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(current_position.x, current_bottom + 0.04, current_position.z),
		Vector3(current_position.x, current_bottom - 0.06, current_position.z),
		1
	)
	query.exclude = excluded
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	# A pile of loose rigid bodies is not a stable landing surface. Only the real
	# room/furniture bodies may settle a dropped item.
	if not (collider is StaticBody3D or collider is AnimatableBody3D):
		return false
	if not body.get_colliding_bodies().has(collider):
		return false
	var surface_normal: Vector3 = hit.get("normal", Vector3.ZERO)
	var surface_position: Vector3 = hit.get("position", Vector3.ZERO)
	return surface_normal.y >= 0.65 and absf(current_bottom - surface_position.y) <= 0.045


func _settle_dropped_item_on_ground(body: RigidBody3D, _expected_surface_position: Vector3) -> void:
	# Keep the item under native gravity. Once a real static/animatable surface is
	# confirmed directly below it for several slow frames, put it to sleep without
	# freezing or teleporting its transform.
	await get_tree().physics_frame
	if not is_instance_valid(body):
		return
	body.can_sleep = true
	body.sleeping = false
	var stable_frames := 0
	for frame_index in range(240):
		if not is_instance_valid(body):
			return
		if bool(body.get_meta("stored_in_drawer", false)):
			return
		if (body.global_position.y < -0.10
				or absf(body.global_position.x) > 4.55
				or absf(body.global_position.z) > 4.05):
			_recover_dropped_item_to_surface(body)
			return
		if _is_dropped_item_resting_on_surface(body) and body.linear_velocity.length() < 0.075:
			stable_frames += 1
		else:
			stable_frames = 0
		if stable_frames >= 5:
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			body.sleeping = true
			body.set_meta("settled_on_surface", true)
			return
		await get_tree().physics_frame
	# If no solid support is present, leave the body simulated; never snap it
	# upwards to an estimated landing point.

func _recover_dropped_item_to_surface(body: RigidBody3D) -> void:
	if not is_instance_valid(body):
		return
	var half_height := float(body.get_meta("item_half_height", 0.04))
	var current_position := body.global_position
	var safe_x := clampf(current_position.x, -4.45, 4.45)
	var safe_z := clampf(current_position.z, -3.95, 3.95)
	# Recovery is only for a body that has fallen out of the room. Query from
	# immediately below its current bottom, never from above it: a raised bed or
	# table must not be allowed to pull the prop upward.
	var resolved_position := Vector3(safe_x, half_height + 0.015, safe_z)
	var world := get_world_3d()
	if world != null:
		var excluded: Array[RID] = [body.get_rid()]
		if player != null and is_instance_valid(player):
			excluded.append(player.get_rid())
		if stalker != null and is_instance_valid(stalker):
			excluded.append(stalker.get_rid())
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(safe_x, maxf(current_position.y - half_height + 0.05, 0.05), safe_z),
			Vector3(safe_x, -0.18, safe_z),
			1
		)
		query.exclude = excluded
		var hit := world.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var normal: Vector3 = hit.get("normal", Vector3.ZERO)
			var surface: Vector3 = hit.get("position", Vector3.ZERO)
			var current_bottom := current_position.y - half_height
			if normal.y >= 0.65 and surface.y <= current_bottom + 0.05 and surface.y >= -0.18:
				resolved_position.y = surface.y + half_height + 0.015
	body.global_position = resolved_position
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.can_sleep = true
	body.sleeping = true
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.freeze = true
	body.set_meta("settled_on_surface", true)

func _resolve_item_surface_position(requested_position: Vector3, item_height: float, allow_surface_above_request: bool = false, excluded_body_rid: RID = RID()) -> Vector3:
	var safe_position := Vector3(clampf(requested_position.x, -4.45, 4.45), requested_position.y, clampf(requested_position.z, -3.95, 3.95))
	var world := get_world_3d()
	if world == null:
		return Vector3(safe_position.x, item_height * 0.5, safe_position.z)
	var excluded: Array[RID] = []
	if player != null and is_instance_valid(player):
		excluded.append(player.get_rid())
	if stalker != null and is_instance_valid(stalker):
		excluded.append(stalker.get_rid())
	if excluded_body_rid.is_valid():
		excluded.append(excluded_body_rid)
	var space_state := world.direct_space_state
	# Always query the clamped room position first; never accept an in-bounds floor hit at an out-of-bounds X/Z.
	var candidates: Array[Vector3] = [safe_position]
	for candidate in candidates:
		var query_excluded := excluded.duplicate()
		var ray_from := Vector3(candidate.x, maxf(candidate.y + 2.5, 2.5), candidate.z)
		var ray_to := Vector3(candidate.x, -2.0, candidate.z)
		var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
		query.exclude = query_excluded
		for attempt in range(16):
			var hit: Dictionary = space_state.intersect_ray(query)
			if hit.is_empty():
				break
			var surface_normal: Vector3 = hit.get("normal", Vector3.UP)
			var surface_position: Vector3 = hit.get("position", Vector3.ZERO)
			var below_requested := surface_position.y <= candidate.y + 0.35
			if surface_normal.y >= 0.65 and surface_position.y >= -0.18 and (allow_surface_above_request or below_requested):
				return Vector3(candidate.x, surface_position.y + item_height * 0.5 + 0.015, candidate.z)
			var hit_rid: RID = hit.get("rid", RID())
			if not hit_rid.is_valid() or query_excluded.has(hit_rid):
				break
			query_excluded.append(hit_rid)
			query.exclude = query_excluded

	# The cell floor top is at y=0; the small offset keeps the body above it.
	return Vector3(safe_position.x, item_height * 0.5 + 0.015, safe_position.z)

func _create_fusebox(position: Vector3) -> void:
	var area := _create_interactable("fusebox", position, Vector3(0.68, 1.25, 0.9), "Электрощиток")
	area.rotation.y = -PI * 0.5
	area.set("game_manager", self)

	var mount := MeshInstance3D.new()
	var mount_mesh := BoxMesh.new()
	mount_mesh.size = Vector3(0.72, 0.98, 0.08)
	mount.mesh = mount_mesh
	mount.material_override = mat_dark
	mount.position.z = 0.045
	area.add_child(mount)

	var panel := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.65, 0.9, 0.16)
	panel.mesh = mesh
	panel.material_override = mat_metal
	panel.position.z = 0.14
	area.add_child(panel)

	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#b45f4d")
	lamp.light_energy = 0.28
	lamp.omni_range = 1.8
	lamp.shadow_enabled = false
	lamp.position = Vector3(0, 0.25, 0.24)
	area.add_child(lamp)

func _create_interactable(kind: String, position: Vector3, size: Vector3, title: String) -> Area3D:
	var area := Area3D.new()
	area.set_script(INTERACTABLE_SCRIPT)
	area.position = position
	area.collision_layer = 2
	area.collision_mask = 0
	area.set("kind", kind)
	area.set("title", title)
	add_child(area)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	area.add_child(shape)
	return area

func _add_wall_light(position: Vector3, energy: float) -> void:
	var quality := str(GameState.graphics.get("quality", "low"))
	var light_limit := 10 if quality == "low" else (12 if quality == "medium" else 14)
	if world_lights.size() >= light_limit:
		return
	# Visible lamp geometry is always the imported Kenney model; no procedural fallback mesh.
	_add_visual_model(self, MODEL_WALL_LAMP, position, 1.35, Vector3(0.0, 0.0, 0.13), PI)
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = Color("#b5c5a8")
	light.light_energy = energy if not GameState.modifiers.get("dark_night", false) else energy * 0.55
	light.omni_range = 6.0 if quality == "low" else (8.0 if quality == "medium" else 10.0)
	light.shadow_enabled = false
	add_child(light)
	world_lights.append(light)

func _disable_cast_shadows_recursive(root_node: Node) -> void:
	if root_node is GeometryInstance3D:
		(root_node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in root_node.get_children():
		_disable_cast_shadows_recursive(child)

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.position = Vector3(0.0, 0.03, 2.2)
	add_child(player)
	player.set("game_manager", self)
	player.connect("item_collected", _on_item_collected)
	player.connect("hint_requested", _on_hint_requested)

func _spawn_stalker() -> void:
	stalker = CharacterBody3D.new()
	stalker.name = "TheCaretaker"
	stalker.set_script(STALKER_SCRIPT)
	stalker.position = Vector3(0.0, 0.0, -1.6)
	stalker.set("patrol_points", [Vector3(-1.0, 0.0, -1.1), Vector3(1.0, 0.0, -1.1), Vector3(0.0, 0.0, 1.2)])
	add_child(stalker)
	# Player and Stalker must not physically push one another into nearby walls.
	# Capture is resolved by the Stalker's attack logic, not rigid-body pushing.
	stalker.add_collision_exception_with(player)
	player.add_collision_exception_with(stalker)
	stalker.set("target", player)
	stalker.set("game_manager", self)
	player.noise_emitted.connect(stalker.hear_noise)

	var capsule := CapsuleShape3D.new()
	# Match the navigation capsule and keep the whole visible Stalker outside wall planes.
	capsule.radius = 0.44
	capsule.height = 2.1
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 1.05
	stalker.add_child(collision)

	# Use the user's supplied textured character with its added skeleton and animation clips.
	var stalker_model := _add_visual_model(stalker, MODEL_STALKER, Vector3.ZERO, 1.60, Vector3.ZERO, PI)
	if stalker_model == null:
		push_error("Could not load the user-supplied animated antagonist model: " + MODEL_STALKER)
		return
	stalker_model.position.y = -0.025
	stalker.call("set_visual_model", stalker_model)
	_attach_machete_to_stalker(stalker_model)

func _attach_machete_to_stalker(model: Node3D) -> void:
	var skeleton_nodes := model.find_children("*", "Skeleton3D", true, false)
	if skeleton_nodes.is_empty():
		push_error("The antagonist's generated rig has no Skeleton3D for the machete attachment.")
		return
	var skeleton := skeleton_nodes[0] as Skeleton3D
	if skeleton.find_bone("RightHand") < 0:
		push_error("The antagonist rig is missing its RightHand bone.")
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = "AntagonistMacheteAttachment"
	attachment.bone_name = "RightHand"
	attachment.bone_idx = skeleton.find_bone("RightHand")
	skeleton.add_child(attachment)
	var machete_scene := load(MODEL_MACHETE) as PackedScene
	if machete_scene == null:
		push_error("The user's machete model is missing: " + MODEL_MACHETE)
		return
	var machete := machete_scene.instantiate() as Node3D
	machete.name = "AntagonistMachete"
	# The source mesh's grip is centred near (-0.40, 0.09, 0.0); +X points
	# from the grip into the blade. Seat that grip point in the palm, accounting
	# for both the machete's own scale and the antagonist model's 1.60 scale.
	# The source model faces +Z; after the model's 180-degree correction, local -Z
	# on this attachment points toward the player.
	var machete_scale := 0.32
	var grip_center := Vector3(-0.40, 0.092, 0.0)
	# Keep the grip at the actual right-palm height. The prior offset lowered
	# the whole weapon by roughly 14 cm, making it appear beside the legs.
	var palm_position := Vector3(0.012, 0.085, 0.045)
	# The blade must extend down from the fist, not upward through the fingers.
	# Keep the grip in the palm while the blade extends forward and slightly down.
	var weapon_axis := Vector3(0.16, -0.22, -0.96).normalized()
	var weapon_rotation := Quaternion(Vector3.RIGHT, weapon_axis)
	machete.scale = Vector3.ONE * machete_scale
	machete.quaternion = weapon_rotation
	machete.position = palm_position - weapon_rotation * (grip_center * machete_scale)
	_apply_double_sided_surfaces(machete)
	_disable_cast_shadows_recursive(machete)
	attachment.add_child(machete)
	stalker_machete = machete


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	objective_label = _hud_label(root, Vector2(24, 18), Vector2(920, 72), 18, Color("#e1e9df"))
	inventory_label = _hud_label(root, Vector2(24, 94), Vector2(760, 35), 14, Color("#9eb8a5"))

	# Keep the reticle above the rest of the gameplay HUD, prompts and scare overlays.
	crosshair_canvas_layer = CanvasLayer.new()
	crosshair_canvas_layer.name = "PermanentCrosshairLayer"
	crosshair_canvas_layer.layer = 127
	crosshair_canvas_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(crosshair_canvas_layer)
	var crosshair_root := Control.new()
	crosshair_root.name = "CrosshairRoot"
	crosshair_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crosshair_root.process_mode = Node.PROCESS_MODE_ALWAYS
	crosshair_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_canvas_layer.add_child(crosshair_root)

	crosshair_ring = Panel.new()
	crosshair_ring.name = "CrosshairTargetRing"
	crosshair_ring.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_ring.position = Vector2(-9, -9)
	crosshair_ring.size = Vector2(18, 18)
	crosshair_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_ring.visible = false
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0, 0, 0, 0)
	ring_style.border_color = Color("#65ff91")
	ring_style.set_border_width_all(2)
	ring_style.set_corner_radius_all(10)
	crosshair_ring.add_theme_stylebox_override("panel", ring_style)
	crosshair_root.add_child(crosshair_ring)

	var crosshair_outline := Panel.new()
	crosshair_outline.name = "CrosshairDotOutline"
	crosshair_outline.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_outline.position = Vector2(-4.0, -4.0)
	crosshair_outline.size = Vector2(8.0, 8.0)
	crosshair_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var outline_circle_style := StyleBoxFlat.new()
	outline_circle_style.bg_color = Color(0.0, 0.0, 0.0, 0.95)
	outline_circle_style.set_corner_radius_all(4)
	crosshair_outline.add_theme_stylebox_override("panel", outline_circle_style)
	crosshair_root.add_child(crosshair_outline)

	crosshair_dot = Panel.new()
	crosshair_dot.name = "CrosshairDot"
	crosshair_dot.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_dot.position = Vector2(-2.5, -2.5)
	crosshair_dot.size = Vector2(5.0, 5.0)
	crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_dot.z_index = 2
	crosshair_dot.visible = true
	var dot_circle_style := StyleBoxFlat.new()
	dot_circle_style.bg_color = Color.WHITE
	dot_circle_style.set_corner_radius_all(3)
	crosshair_dot.add_theme_stylebox_override("panel", dot_circle_style)
	crosshair_root.add_child(crosshair_dot)

	lockpick_ring = CircularProgressControl.new()
	lockpick_ring.name = "LockpickCircularProgress"
	lockpick_ring.set_anchors_preset(Control.PRESET_CENTER)
	lockpick_ring.position = Vector2(-28, -28)
	lockpick_ring.size = Vector2(56, 56)
	lockpick_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lockpick_ring.visible = false
	root.add_child(lockpick_ring)

	interaction_prompt_panel = PanelContainer.new()
	interaction_prompt_panel.name = "InteractionPrompt"
	interaction_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interaction_prompt_panel.position = Vector2(-210, -102)
	interaction_prompt_panel.size = Vector2(420, 42)
	interaction_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interaction_prompt_panel.visible = false
	var prompt_style := StyleBoxFlat.new()
	prompt_style.bg_color = Color(0.025, 0.045, 0.035, 0.88)
	prompt_style.border_color = Color("#526e5d")
	prompt_style.set_border_width_all(1)
	prompt_style.set_corner_radius_all(6)
	prompt_style.content_margin_left = 12
	prompt_style.content_margin_right = 12
	prompt_style.content_margin_top = 5
	prompt_style.content_margin_bottom = 5
	interaction_prompt_panel.add_theme_stylebox_override("panel", prompt_style)
	root.add_child(interaction_prompt_panel)

	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 15)
	prompt_label.add_theme_color_override("font_color", Color("#e6eee7"))
	interaction_prompt_panel.add_child(prompt_label)

	hint_label = _hud_label(root, Vector2(0, 0), Vector2(760, 36), 15, Color("#d4c49c"))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_label.position = Vector2(-380, -136)
	stamina_bar = ProgressBar.new()
	stamina_bar.position = Vector2(24, 116)
	stamina_bar.size = Vector2(180, 8)
	stamina_bar.min_value = 0
	stamina_bar.max_value = 100
	stamina_bar.show_percentage = false
	root.add_child(stamina_bar)
	var controls := _hud_label(root, Vector2(24, -34), Vector2(900, 24), 12, Color("#71877b"))
	controls.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls.text = "WASD — движение   Shift — бег   Ctrl — присесть   X — фонарь   F — спектатор   E — шкаф / ящики   ПКМ удерживать на скважине — отмычка   Esc — пауза"

	_build_overlay(layer)
	jumpscare_layer = CanvasLayer.new()
	jumpscare_layer.layer = 20
	jumpscare_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(jumpscare_layer)
	jumpscare_rect = ColorRect.new()
	jumpscare_rect.name = "MacheteJumpscareFade"
	jumpscare_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	jumpscare_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	jumpscare_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jumpscare_layer.add_child(jumpscare_rect)

func _hud_label(parent: Control, pos: Vector2, dimensions: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = dimensions
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(label)
	return label

func _build_overlay(layer: CanvasLayer) -> void:
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.025, 0.02, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(480, 300)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0b1915")
	style.border_color = Color("#385746")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 25
	style.content_margin_bottom = 25
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	overlay_title = Label.new()
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_title.add_theme_font_size_override("font_size", 26)
	box.add_child(overlay_title)
	overlay_message = Label.new()
	overlay_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(overlay_message)
	resume_button = Button.new()
	resume_button.text = "ПРОДОЛЖИТЬ"
	resume_button.pressed.connect(_resume_game)
	box.add_child(resume_button)
	retry_button = Button.new()
	retry_button.text = "НАЧАТЬ ЗАНОВО"
	retry_button.pressed.connect(_restart_game)
	box.add_child(retry_button)
	var menu_button := Button.new()
	menu_button.text = "В ГЛАВНОЕ МЕНЮ"
	menu_button.pressed.connect(_return_to_menu)
	box.add_child(menu_button)

func _process(delta: float) -> void:
	if player == null or overlay == null:
		return
	# Interaction targeting is only needed for the on-screen prompt, not every rendered frame.
	# Refresh it at 12.5 Hz; actual E/lockpick actions still re-query immediately.
	interaction_prompt_refresh_timer -= delta
	if player.is_hidden:
		# Keep the wardrobe target and prompt live immediately while hiding.
		interaction_prompt_refresh_timer = 0.0
	if interaction_prompt_refresh_timer <= 0.0:
		cached_interaction_prompt = player.get_interaction_prompt()
		interaction_prompt_refresh_timer = 0.08
	var prompt_text: String = cached_interaction_prompt
	var has_aim_target: bool = not prompt_text.is_empty()
	prompt_label.text = prompt_text
	interaction_prompt_panel.visible = has_aim_target
	# A small neutral aiming dot stays on screen at all times, including while hiding.
	crosshair_dot.visible = true
	crosshair_ring.visible = has_aim_target
	lockpick_ring.visible = player.lockpick_target != null
	lockpick_ring.progress = player.lockpick_progress
	lockpick_ring.queue_redraw()
	stamina_bar.value = player.stamina
	inventory_label.text = "В РУКЕ: %s   |   Q — выбросить" % player.get_held_item_title()
	if hint_time_left > 0.0:
		hint_time_left -= delta
	else:
		hint_label.text = ""

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not get_tree().paused:
		_show_pause()
		get_viewport().set_input_as_handled()

func _update_objective() -> void:
	if player == null or objective_label == null:
		return
	if player.has_item("lockpick"):
		objective_label.text = "ЦЕЛЬ: Найди скважину на двери и удерживай ПКМ с отмычкой."
	elif get_tree().get_nodes_in_group("world_item").size() > 0:
		objective_label.text = "ЦЕЛЬ: Обыщи четыре выдвижных ящика. В одном спрятана отмычка."
	else:
		objective_label.text = "ЦЕЛЬ: Найди отмычку в одном из четырёх ящиков."

func _on_item_collected(_item_id: String, item_title: String) -> void:
	_update_objective()
	_show_hint("Получено: %s" % item_title, 2.8)

func _on_hint_requested(message: String) -> void:
	_show_hint(message, 3.0)

func _show_hint(message: String, duration: float) -> void:
	if GameState.modifiers.get("no_hints", false):
		return
	if hint_label != null:
		hint_label.text = message
		hint_time_left = duration

func refresh_stalker_navigation() -> void:
	if stalker != null and stalker.has_method("refresh_navigation"):
		stalker.refresh_navigation()

func on_door_state_changed(door_title: String, is_open: bool) -> void:
	if door_title == "Архив" and is_open:
		archive_access_unlocked = true
	elif door_title == "Хранилище архива" and is_open:
		archive_vault_open = true
	_update_objective()

func restore_power() -> void:
	exit_powered = true
	_update_objective()
	for light in world_lights:
		light.light_energy = minf(light.light_energy + 0.12, 0.8)

func complete_escape() -> void:
	_show_end_screen(true)

func emit_world_noise(noise_position: Vector3, hearing_radius: float) -> void:
	if is_instance_valid(stalker) and stalker.has_method("hear_noise"):
		stalker.hear_noise(noise_position, hearing_radius)

func begin_jumpscare(caught_player: Node) -> void:
	if not is_instance_valid(caught_player):
		return
	var player_3d: Node3D = caught_player as Node3D
	if player_3d == null:
		return
	# Lock input and all interactions immediately; the capture owns the camera
	# and doors from this frame until the result screen appears.
	if player_3d.has_method("lock_for_capture"):
		player_3d.call("lock_for_capture")
	if player_3d.has_method("drop_held_item_for_capture"):
		player_3d.call("drop_held_item_for_capture")
	var attacker_3d: Node3D = stalker as Node3D
	if is_instance_valid(attacker_3d):
		var to_attacker: Vector3 = attacker_3d.global_position - player_3d.global_position
		to_attacker.y = 0.0
		if to_attacker.length_squared() < 0.001:
			to_attacker = -player_3d.global_transform.basis.z
		to_attacker = to_attacker.normalized()
		var target_yaw := atan2(-to_attacker.x, -to_attacker.z)
		var turn := create_tween()
		turn.set_trans(Tween.TRANS_SINE)
		turn.set_ease(Tween.EASE_OUT)
		turn.tween_property(player_3d, "rotation:y", target_yaw, 0.14)

		# Set up a face-to-face lunge without tilting the whole character.
		var front_position: Vector3 = player_3d.global_position + to_attacker * 0.92
		front_position.y = attacker_3d.global_position.y
		attacker_3d.global_position = front_position
		var lunge_position: Vector3 = player_3d.global_position + to_attacker * 0.48
		lunge_position.y = attacker_3d.global_position.y
		var lunge := create_tween()
		lunge.set_trans(Tween.TRANS_QUINT)
		lunge.set_ease(Tween.EASE_IN)
		lunge.tween_property(attacker_3d, "global_position", lunge_position, 0.30)
		var to_player: Vector3 = player_3d.global_position - attacker_3d.global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.001:
			var attacker_yaw := atan2(-to_player.x, -to_player.z)
			attacker_3d.global_rotation = Vector3(0.0, attacker_yaw, 0.0)

	# Animate the actual held machete as a clear two-stage attack: raise, then strike.
	# This supplements the imported arm clip so the weapon visibly crosses the frame.
	if is_instance_valid(stalker_machete):
		var raised_position := stalker_machete.position + Vector3(0.0, 0.18, -0.02)
		var raised_rotation := stalker_machete.rotation + Vector3(0.0, 0.0, 0.95)
		var windup := create_tween()
		windup.set_trans(Tween.TRANS_CUBIC)
		windup.set_ease(Tween.EASE_OUT)
		windup.set_parallel(true)
		windup.tween_property(stalker_machete, "position", raised_position, 0.24)
		windup.tween_property(stalker_machete, "rotation", raised_rotation, 0.24)
		windup.chain()
		windup.set_parallel(true)
		windup.set_trans(Tween.TRANS_QUINT)
		windup.set_ease(Tween.EASE_IN)
		windup.tween_property(stalker_machete, "position", raised_position + Vector3(0.0, -0.22, 0.30), 0.18)
		windup.tween_property(stalker_machete, "rotation", raised_rotation + Vector3(0.0, 0.0, -1.85), 0.18)
	# Keep the attacker visible through the wind-up and strike. The impact and
	# player fall are triggered by the Stalker's matching strike timer.
	if is_instance_valid(jumpscare_rect):
		jumpscare_rect.color = Color(0.0, 0.0, 0.0, 0.0)

func jumpscare_impact() -> void:
	if not is_instance_valid(jumpscare_rect):
		return
	jumpscare_rect.color = Color(0.24, 0.0, 0.0, 0.28)
	var impact_flash := create_tween()
	impact_flash.set_trans(Tween.TRANS_SINE)
	impact_flash.set_ease(Tween.EASE_OUT)
	impact_flash.tween_property(jumpscare_rect, "color", Color(0.0, 0.0, 0.0, 0.0), 0.20)

func on_player_caught() -> void:
	if get_tree().paused or overlay.visible:
		return
	_show_end_screen(false)

func _show_pause() -> void:
	if is_instance_valid(crosshair_canvas_layer):
		crosshair_canvas_layer.visible = false
	if is_instance_valid(lockpick_ring):
		lockpick_ring.visible = false
	overlay.visible = true
	overlay_title.text = "ПАУЗА"
	overlay_message.text = "Слушай внимательно. Смотритель всё ещё где-то рядом."
	resume_button.visible = true
	retry_button.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _show_end_screen(won: bool) -> void:
	if is_instance_valid(crosshair_canvas_layer):
		crosshair_canvas_layer.visible = false
	if is_instance_valid(lockpick_ring):
		lockpick_ring.visible = false
	if is_instance_valid(jumpscare_rect):
		jumpscare_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	overlay.visible = true
	overlay_title.text = "ТЫ ВЫБРАЛСЯ" if won else "ТЕБЯ НАШЛИ"
	overlay_message.text = "Ты покинул комплекс. Это только начало истории." if won else "Смотритель настиг тебя. Попробуй пройти этот участок иначе."
	resume_button.visible = false
	retry_button.visible = won or not GameState.modifiers.get("one_life", false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _resume_game() -> void:
	get_tree().paused = false
	if is_instance_valid(crosshair_canvas_layer):
		crosshair_canvas_layer.visible = true
	overlay.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _restart_game() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _return_to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
