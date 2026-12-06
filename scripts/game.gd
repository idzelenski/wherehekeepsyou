extends Node3D

const PLAYER_SCRIPT := preload("res://scripts/player_controller.gd")
const INTERACTABLE_SCRIPT := preload("res://scripts/interactable.gd")
const STALKER_SCRIPT := preload("res://scripts/stalker.gd")
const ITEM_LAYOUTS_SCRIPT := preload("res://scripts/item_layouts.gd")
const MODEL_STALKER := "res://assets/models/blind_stalker.glb"
const MODEL_DESK := "res://assets/models/furniture_desk.glb"
const MODEL_BOOKCASE := "res://assets/models/furniture_bookcase.glb"
const MODEL_CHAIR := "res://assets/models/furniture_chair.glb"
const MODEL_BOX := "res://assets/models/furniture_box.glb"
const MODEL_RADIO := "res://assets/models/furniture_radio.glb"
const MODEL_WALL_LAMP := "res://assets/models/furniture_wall_lamp.glb"
const MODEL_BOOKS := "res://assets/models/furniture_books.glb"
const MODEL_KEYCARD := "res://assets/models/archive_keycard.glb"

var player
var stalker
var active_item_layout: Dictionary = {}
var exit_powered := false
var archive_access_unlocked := false
var archive_vault_open := false
var objective_label: Label
var inventory_label: Label
var prompt_label: Label
var interaction_prompt_panel: PanelContainer
var crosshair_dot: Panel
var crosshair_ring: Panel
var hint_label: Label
var stamina_bar: ProgressBar
var overlay: Control
var overlay_title: Label
var overlay_message: Label
var resume_button: Button
var retry_button: Button
var hint_time_left := 0.0
var world_lights: Array[OmniLight3D] = []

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
	active_item_layout = ITEM_LAYOUTS_SCRIPT.choose_random_layout()
	if active_item_layout.is_empty() or not ITEM_LAYOUTS_SCRIPT.is_solvable(active_item_layout):
		push_error("Не удалось выбрать проверенную схему размещения предметов.")
		return
	_create_materials()
	_build_environment()
	_build_level()
	_spawn_player()
	_spawn_stalker()
	_build_hud()
	_update_objective()
	_show_hint("Найди ключ. Не шуми без необходимости.", 4.0)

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
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#050908")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#8b9b8e")
	environment.ambient_light_energy = 0.22 if GameState.modifiers.get("dark_night", false) else 0.38
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("#18231e")
	environment.fog_density = 0.012
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-58), deg_to_rad(-28), 0)
	sun.light_color = Color("#b9c9b8")
	sun.light_energy = 0.08
	sun.shadow_enabled = false
	add_child(sun)

func _build_level() -> void:
	# Entire previous greybox layout has been retired. This is one coherent
	# house footprint organized around two intersecting corridors and stair cores.
	_build_materials_from_textures()
	_build_ground_floor()
	_build_upper_floor()
	_build_basement()
	_build_attic()
	call_deferred("_spawn_collectibles_after_physics")

func _build_materials_from_textures() -> void:
	var wall_tex := load("res://assets/textures/plaster_color.jpg") as Texture2D
	var wall_normal := load("res://assets/textures/plaster_normal.jpg") as Texture2D
	var floor_tex := load("res://assets/textures/wood_floor_color.jpg") as Texture2D
	var floor_normal := load("res://assets/textures/wood_floor_normal.jpg") as Texture2D
	var concrete_tex := load("res://assets/textures/concrete_color.jpg") as Texture2D
	var concrete_normal := load("res://assets/textures/concrete_normal.jpg") as Texture2D
	var carpet_tex := load("res://assets/textures/carpet_color.jpg") as Texture2D
	if wall_tex != null:
		mat_wall.albedo_texture = wall_tex
		mat_wall.normal_texture = wall_normal
		mat_wall.normal_enabled = wall_normal != null
		mat_wall.uv1_triplanar = true
		mat_wall.uv1_scale = Vector3(0.72, 0.72, 0.72)
	if floor_tex != null:
		mat_floor.albedo_texture = floor_tex
		mat_floor.normal_texture = floor_normal
		mat_floor.normal_enabled = floor_normal != null
		mat_floor.uv1_triplanar = true
		mat_floor.uv1_scale = Vector3(0.62, 0.62, 0.62)
		mat_wood.albedo_texture = floor_tex
		mat_wood.normal_texture = floor_normal
		mat_wood.normal_enabled = floor_normal != null
		mat_wood.uv1_triplanar = true
		mat_wood.uv1_scale = Vector3(0.8, 0.8, 0.8)
	if concrete_tex != null:
		mat_metal.albedo_texture = concrete_tex
		mat_metal.normal_texture = concrete_normal
		mat_metal.normal_enabled = concrete_normal != null
		mat_metal.uv1_triplanar = true
		mat_metal.uv1_scale = Vector3(0.9, 0.9, 0.9)
	if carpet_tex != null:
		mat_carpet.albedo_texture = carpet_tex
		mat_carpet.uv1_triplanar = true
		mat_carpet.uv1_scale = Vector3(0.9, 0.9, 0.9)

func _build_ground_floor() -> void:
	# Full replacement floor plan: central north-south hall + a cross-corridor.
	_add_static_box("GroundFloorWest", Vector3(-10.8, -0.18, 5.0), Vector3(18.4, 0.36, 36.0), mat_floor)
	_add_static_box("GroundFloorEast", Vector3(10.8, -0.18, 5.0), Vector3(18.4, 0.36, 36.0), mat_floor)
	_add_static_box("GroundFloorNorthStairCap", Vector3(0.0, -0.18, -10.0), Vector3(3.2, 0.36, 6.0), mat_floor)
	_add_static_box("GroundFloorSouthHall", Vector3(0.0, -0.18, 10.0), Vector3(3.2, 0.36, 26.0), mat_floor)
	_add_static_box("GroundCeiling", Vector3(0.0, 3.2, 5.0), Vector3(40.0, 0.25, 36.0), mat_ceiling)
	_add_static_box("GroundWestOuterWall", Vector3(-20.0, 1.5, 5.0), Vector3(0.3, 3.0, 36.0), mat_wall)
	_add_static_box("GroundEastOuterWall", Vector3(20.0, 1.5, 5.0), Vector3(0.3, 3.0, 36.0), mat_wall)
	_add_static_box("GroundNorthOuterWallLeft", Vector3(-7.0, 1.5, -13.0), Vector3(26.0, 3.0, 0.3), mat_wall)
	_add_static_box("GroundNorthOuterWallRight", Vector3(17.0, 1.5, -13.0), Vector3(6.0, 3.0, 0.3), mat_wall)
	_add_static_box("GroundSouthOuterWall", Vector3(0.0, 1.5, 23.0), Vector3(40.0, 3.0, 0.3), mat_wall)

	# Main corridor walls leave the central cross-corridor completely open.
	_add_static_box("MainHallWestNorth", Vector3(-1.8, 1.5, -7.5), Vector3(0.25, 3.0, 11.0), mat_wall)
	_add_static_box("MainHallWestSouth", Vector3(-1.8, 1.5, 12.5), Vector3(0.25, 3.0, 21.0), mat_wall)
	_add_static_box("MainHallEastNorth", Vector3(1.8, 1.5, -7.5), Vector3(0.25, 3.0, 11.0), mat_wall)
	_add_static_box("MainHallEastSouth", Vector3(1.8, 1.5, 12.5), Vector3(0.25, 3.0, 21.0), mat_wall)
	_add_static_box("CrossHallNorthWest", Vector3(-11.0, 1.5, -1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("CrossHallNorthEast", Vector3(11.0, 1.5, -1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("CrossHallSouthWest", Vector3(-11.0, 1.5, 1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("CrossHallSouthEast", Vector3(11.0, 1.5, 1.8), Vector3(18.0, 3.0, 0.25), mat_wall)

	# Four separate rooms open directly onto the cross-corridor.
	_add_static_box("NWRoomSouthLeft", Vector3(-15.0, 1.5, -3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_add_static_box("NWRoomSouthRight", Vector3(-5.0, 1.5, -3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("NERoomSouthLeft", Vector3(5.0, 1.5, -3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("NERoomSouthRight", Vector3(15.0, 1.5, -3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_add_static_box("SWRoomNorthLeft", Vector3(-15.0, 1.5, 3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_add_static_box("SWRoomNorthRight", Vector3(-5.0, 1.5, 3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("SERoomNorthLeft", Vector3(5.0, 1.5, 3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("SERoomNorthRight", Vector3(15.0, 1.5, 3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_create_door(Vector3(-10.0, 1.1, -3.0), Vector3(1.6, 2.2, 0.18), "door", "key", "Кладовая")
	_create_door(Vector3(10.0, 1.1, -3.0), Vector3(1.6, 2.2, 0.18), "door", "archive_pass", "Архив")
	_create_door(Vector3(-10.0, 1.1, 3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Столовая")
	_create_door(Vector3(10.0, 1.1, 3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Гостиная")
	_create_door(Vector3(0.0, 1.1, 23.0), Vector3(2.4, 2.2, 0.18), "door", "", "Парадный вход")
	_create_door(Vector3(0.0, 1.1, -13.0), Vector3(2.4, 2.2, 0.18), "exit", "", "Главный выход")

	_add_model_box("StoreShelving", Vector3(-16.5, 0.0, -9.0), Vector3(0.75, 1.9, 0.85), MODEL_BOOKCASE, 2.0, Vector3(0.2, 0.0, -0.125))
	_add_model_box("StoreCrates", Vector3(-6.0, 0.0, -9.0), Vector3(0.85, 0.95, 0.85), MODEL_BOX, 3.2, Vector3(0.10625, 0.0, -0.10625))
	_add_model_box("ArchiveDesk", Vector3(14.5, 0.0, -9.0), Vector3(2.0, 1.0, 1.0), MODEL_DESK, 2.5, Vector3(0.355, 0.0, -0.185))
	_add_model_box("ArchiveCabinet", Vector3(18.0, 0.0, -6.0), Vector3(0.75, 1.8, 0.85), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_model_box("DiningTable", Vector3(-14.5, 0.0, 10.0), Vector3(2.1, 1.0, 1.15), MODEL_DESK, 2.6, Vector3(0.355, 0.0, -0.185))
	_add_model_box("DiningChairA", Vector3(-17.0, 0.0, 10.0), Vector3(0.55, 0.95, 0.55), MODEL_CHAIR, 1.8, Vector3(0.1, 0.0, -0.1))
	_add_model_box("DiningChairB", Vector3(-12.0, 0.0, 10.0), Vector3(0.55, 0.95, 0.55), MODEL_CHAIR, 1.8, Vector3(0.1, 0.0, -0.1))
	_add_model_box("LivingRoomDesk", Vector3(14.0, 0.0, 10.0), Vector3(2.0, 0.85, 1.0), MODEL_DESK, 2.2, Vector3(0.355, 0.0, -0.185))
	_add_model_box("LivingRoomCabinet", Vector3(18.0, 0.0, 15.0), Vector3(0.75, 1.8, 0.85), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_area_rug("MainHallRunner", Vector3(0.0, 0.0, 10.0), Vector2(1.4, 18.0))
	_add_area_rug("DiningRug", Vector3(-14.5, 0.0, 10.0), Vector2(4.0, 3.6))
	_add_area_rug("LivingRug", Vector3(14.5, 0.0, 10.0), Vector2(4.0, 3.6))
	_add_area_rug("ArchiveRug", Vector3(14.0, 0.0, -9.0), Vector2(4.0, 3.2))
	_add_horror_painting("HallPortrait", Vector3(0.0, 2.0, -10.0), PI, Vector2(0.9, 1.2))
	_add_horror_painting("DiningPortrait", Vector3(-14.5, 2.0, 3.16), 0.0, Vector2(0.9, 1.1))
	_add_horror_painting("LivingPortrait", Vector3(14.5, 2.0, 3.16), 0.0, Vector2(0.9, 1.1))
	_add_blood_pool("KitchenBlood", Vector3(-17.0, 0.0, 18.0), Vector2(0.7, 0.45))
	_add_static_box("ArchiveVaultDividerNorth", Vector3(14.0, 1.5, -10.5), Vector3(0.25, 3.0, 5.0), mat_wall)
	_add_static_box("ArchiveVaultDividerSouth", Vector3(14.0, 1.5, -4.5), Vector3(0.25, 3.0, 3.0), mat_wall)
	_create_door(Vector3(14.0, 1.1, -7.5), Vector3(0.18, 2.2, 1.6), "door", "archive_fuse", "Хранилище архива")
	_add_blood_pool("ArchiveBlood", Vector3(12.5, 0.0, -6.5), Vector2(0.9, 0.6))
	_create_fusebox(Vector3(18.8, 1.25, 10.0))
	_create_hide_spot(Vector3(17.5, 0.0, 16.0))
	_add_corridor_stairs("StairsToUpper", 0.0, 13.0, 0.0, 3.2, 12, -1.0)
	_add_corridor_stairs("StairsToBasement", 0.0, -4.0, 0.0, -3.2, 12, -1.0)
	_add_wall_light(Vector3(0.0, 2.55, 10.0), 0.48)
	_add_wall_light(Vector3(0.0, 2.55, -5.0), 0.36)
	_add_wall_light(Vector3(-14.5, 2.55, 10.0), 0.32)
	_add_wall_light(Vector3(14.5, 2.55, 10.0), 0.32)
	_add_wall_light(Vector3(14.5, 2.55, -9.0), 0.3)
	_add_wall_light(Vector3(-14.5, 2.55, -9.0), 0.3)

func _build_upper_floor() -> void:
	# Same corridor-first circulation, but bedrooms and family rooms replace the public rooms.
	_add_static_box("UpperFloorWest", Vector3(-10.8, 3.35, 5.0), Vector3(18.4, 0.35, 36.0), mat_wood)
	_add_static_box("UpperFloorEast", Vector3(10.8, 3.35, 5.0), Vector3(18.4, 0.35, 36.0), mat_wood)
	_add_static_box("UpperFloorNorthCore", Vector3(0.0, 3.35, -10.0), Vector3(3.2, 0.35, 6.0), mat_wood)
	_add_static_box("UpperFloorCenterCore", Vector3(0.0, 3.35, 2.0), Vector3(3.2, 0.35, 10.0), mat_wood)
	_add_static_box("UpperFloorSouthCore", Vector3(0.0, 3.35, 18.0), Vector3(3.2, 0.35, 10.0), mat_wood)
	_add_static_box("UpperCeiling", Vector3(0.0, 6.65, 5.0), Vector3(40.0, 0.25, 36.0), mat_ceiling)
	_add_static_box("UpperWestOuterWall", Vector3(-20.0, 4.9, 5.0), Vector3(0.3, 3.0, 36.0), mat_wall)
	_add_static_box("UpperEastOuterWall", Vector3(20.0, 4.9, 5.0), Vector3(0.3, 3.0, 36.0), mat_wall)
	_add_static_box("UpperNorthOuterWall", Vector3(0.0, 4.9, -13.0), Vector3(40.0, 3.0, 0.3), mat_wall)
	_add_static_box("UpperSouthOuterWall", Vector3(0.0, 4.9, 23.0), Vector3(40.0, 3.0, 0.3), mat_wall)
	_add_static_box("UpperHallWestNorth", Vector3(-1.8, 4.9, -7.5), Vector3(0.25, 3.0, 11.0), mat_wall)
	_add_static_box("UpperHallWestSouth", Vector3(-1.8, 4.9, 12.5), Vector3(0.25, 3.0, 21.0), mat_wall)
	_add_static_box("UpperHallEastNorth", Vector3(1.8, 4.9, -7.5), Vector3(0.25, 3.0, 11.0), mat_wall)
	_add_static_box("UpperHallEastSouth", Vector3(1.8, 4.9, 12.5), Vector3(0.25, 3.0, 21.0), mat_wall)
	_add_static_box("UpperCrossNorthWest", Vector3(-11.0, 4.9, -1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperCrossNorthEast", Vector3(11.0, 4.9, -1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperCrossSouthWest", Vector3(-11.0, 4.9, 1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperCrossSouthEast", Vector3(11.0, 4.9, 1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperNWRoomSouthLeft", Vector3(-15.0, 4.9, -3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperNWRoomSouthRight", Vector3(-5.0, 4.9, -3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperNERoomSouthLeft", Vector3(5.0, 4.9, -3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperNERoomSouthRight", Vector3(15.0, 4.9, -3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperSWRoomNorthLeft", Vector3(-15.0, 4.9, 3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperSWRoomNorthRight", Vector3(-5.0, 4.9, 3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperSERoomNorthLeft", Vector3(5.0, 4.9, 3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperSERoomNorthRight", Vector3(15.0, 4.9, 3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_create_door(Vector3(-10.0, 4.5, -3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Спальня хозяев")
	_create_door(Vector3(10.0, 4.5, -3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Детская")
	_create_door(Vector3(-10.0, 4.5, 3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Гостевая спальня")
	_create_door(Vector3(10.0, 4.5, 3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Ванная")
	_create_door(Vector3(0.0, 4.5, 23.0), Vector3(2.4, 2.2, 0.18), "door", "", "Балкон")
	_add_model_box("MasterBedroomWardrobe", Vector3(-16.0, 3.55, -9.0), Vector3(0.8, 1.8, 0.8), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_model_box("NurseryDesk", Vector3(15.0, 3.55, -9.0), Vector3(1.7, 0.9, 0.8), MODEL_DESK, 1.8, Vector3(0.355, 0.0, -0.185))
	_add_model_box("GuestBedroomCabinet", Vector3(-16.0, 3.55, 10.0), Vector3(0.8, 1.8, 0.8), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_area_rug("UpperLandingRunner", Vector3(0.0, 3.55, 5.0), Vector2(1.4, 18.0))
	_add_area_rug("MasterBedroomCarpet", Vector3(-14.0, 3.55, -9.0), Vector2(4.0, 3.6))
	_add_horror_painting("UpperLandingPortrait", Vector3(0.0, 5.3, -10.0), PI, Vector2(0.9, 1.2))
	_add_wall_light(Vector3(0.0, 5.95, -5.0), 0.3)
	_add_wall_light(Vector3(0.0, 5.95, 9.0), 0.3)
	_add_corridor_stairs("StairsToAttic", 0.0, -3.0, 3.2, 6.6, 12, -1.0)

func _build_basement() -> void:
	# Service basement follows a connected corridor network beneath the house.
	_add_static_box("BasementFloorSlab", Vector3(0.0, -3.55, 5.0), Vector3(40.0, 0.35, 36.0), mat_metal)
	_add_static_box("BasementCeilingWest", Vector3(-10.8, -0.35, 5.0), Vector3(18.4, 0.25, 36.0), mat_ceiling)
	_add_static_box("BasementCeilingEast", Vector3(10.8, -0.35, 5.0), Vector3(18.4, 0.25, 36.0), mat_ceiling)
	_add_static_box("BasementCeilingNorthCore", Vector3(0.0, -0.35, -10.0), Vector3(3.2, 0.25, 6.0), mat_ceiling)
	_add_static_box("BasementCeilingSouthCore", Vector3(0.0, -0.35, 10.0), Vector3(3.2, 0.25, 26.0), mat_ceiling)
	_add_static_box("BasementWestOuterWall", Vector3(-20.0, -2.0, 5.0), Vector3(0.3, 3.0, 36.0), mat_wall)
	_add_static_box("BasementEastOuterWall", Vector3(20.0, -2.0, 5.0), Vector3(0.3, 3.0, 36.0), mat_wall)
	_add_static_box("BasementNorthOuterWall", Vector3(0.0, -2.0, -13.0), Vector3(40.0, 3.0, 0.3), mat_wall)
	_add_static_box("BasementSouthOuterWall", Vector3(0.0, -2.0, 23.0), Vector3(40.0, 3.0, 0.3), mat_wall)
	_add_static_box("BasementHallWestNorth", Vector3(-1.8, -2.0, -7.5), Vector3(0.25, 3.0, 11.0), mat_wall)
	_add_static_box("BasementHallWestSouth", Vector3(-1.8, -2.0, 12.5), Vector3(0.25, 3.0, 21.0), mat_wall)
	_add_static_box("BasementHallEastNorth", Vector3(1.8, -2.0, -7.5), Vector3(0.25, 3.0, 11.0), mat_wall)
	_add_static_box("BasementHallEastSouth", Vector3(1.8, -2.0, 12.5), Vector3(0.25, 3.0, 21.0), mat_wall)
	_add_static_box("BasementCrossNorthWest", Vector3(-11.0, -2.0, -1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementCrossNorthEast", Vector3(11.0, -2.0, -1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementCrossSouthWest", Vector3(-11.0, -2.0, 1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementCrossSouthEast", Vector3(11.0, -2.0, 1.8), Vector3(18.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementNWRoomSouthLeft", Vector3(-15.0, -2.0, -3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementNWRoomSouthRight", Vector3(-5.0, -2.0, -3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementNERoomSouthLeft", Vector3(5.0, -2.0, -3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementNERoomSouthRight", Vector3(15.0, -2.0, -3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementSWRoomNorthLeft", Vector3(-15.0, -2.0, 3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementSWRoomNorthRight", Vector3(-5.0, -2.0, 3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementSERoomNorthLeft", Vector3(5.0, -2.0, 3.0), Vector3(6.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementSERoomNorthRight", Vector3(15.0, -2.0, 3.0), Vector3(10.0, 3.0, 0.25), mat_wall)
	_create_door(Vector3(-10.0, -2.4, -3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Старый погреб")
	_create_door(Vector3(10.0, -2.4, -3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Котельная")
	_create_door(Vector3(-10.0, -2.4, 3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Мастерская")
	_create_door(Vector3(10.0, -2.4, 3.0), Vector3(1.6, 2.2, 0.18), "door", "", "Подземный архив")
	_create_door(Vector3(0.0, -2.4, 23.0), Vector3(2.4, 2.2, 0.18), "door", "", "Тоннель во двор")
	_add_model_box("BasementWorkbench", Vector3(-15.0, -3.35, 9.0), Vector3(1.8, 0.9, 0.8), MODEL_DESK, 1.9, Vector3(0.355, 0.0, -0.185))
	_add_model_box("BasementShelves", Vector3(15.0, -3.35, -9.0), Vector3(0.8, 1.8, 0.8), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_area_rug("BasementRunner", Vector3(0.0, -3.35, 5.0), Vector2(1.4, 18.0))
	_add_blood_pool("BasementBlood", Vector3(12.0, -3.35, 10.0), Vector2(1.0, 0.7))
	_add_wall_light(Vector3(0.0, -0.65, -5.0), 0.28)
	_add_wall_light(Vector3(0.0, -0.65, 9.0), 0.28)

func _build_attic() -> void:
	# A compact attic suite sits above the north end of the upper corridor.
	_add_static_box("AtticFloorSlab", Vector3(0.0, 6.75, -7.0), Vector3(20.0, 0.35, 12.0), mat_wood)
	_add_static_box("AtticCeiling", Vector3(0.0, 9.8, -7.0), Vector3(20.0, 0.25, 12.0), mat_ceiling)
	_add_static_box("AtticWestWall", Vector3(-10.0, 8.2, -7.0), Vector3(0.25, 3.0, 12.0), mat_wall)
	_add_static_box("AtticEastWall", Vector3(10.0, 8.2, -7.0), Vector3(0.25, 3.0, 12.0), mat_wall)
	_add_static_box("AtticNorthWall", Vector3(0.0, 8.2, -13.0), Vector3(20.0, 3.0, 0.25), mat_wall)
	_add_static_box("AtticSouthWall", Vector3(0.0, 8.2, -1.0), Vector3(20.0, 3.0, 0.25), mat_wall)
	_create_door(Vector3(0.0, 7.9, -1.0), Vector3(1.8, 2.2, 0.18), "door", "", "Чердак")
	_add_model_box("AtticOldCabinet", Vector3(-7.0, 6.95, -9.0), Vector3(0.8, 1.8, 0.8), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_area_rug("AtticDustyRunner", Vector3(0.0, 6.95, -7.0), Vector2(2.0, 7.0))
	_add_horror_painting("AtticPortrait", Vector3(0.0, 8.5, -12.82), PI, Vector2(1.0, 1.25))

func _add_corridor_stairs(stair_name: String, x: float, z_start: float, y_start: float, y_end: float, count: int, direction: float) -> void:
	for index in range(count):
		var ratio := float(index + 1) / float(count)
		var tread := StaticBody3D.new()
		tread.name = "%s_%02d" % [stair_name, index]
		tread.position = Vector3(x, lerpf(y_start, y_end, ratio) - 0.1, z_start + direction * ratio * 5.0)
		tread.collision_layer = 1
		tread.collision_mask = 1
		tread.add_to_group("world_solid")
		add_child(tread)
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(2.4, 0.2, 0.48)
		mesh.mesh = box
		mesh.material_override = mat_wood
		tread.add_child(mesh)
		var shape := CollisionShape3D.new()
		var collider := BoxShape3D.new()
		collider.size = box.size
		shape.shape = collider
		tread.add_child(shape)

func _add_area_rug(rug_name: String, center: Vector3, rug_size: Vector2) -> void:
	var rug_root := Node3D.new()
	rug_root.name = rug_name
	rug_root.position = Vector3(center.x, 0.0, center.z)
	add_child(rug_root)
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(rug_size.x, 0.025, rug_size.y)
	base.mesh = base_mesh
	base.position.y = 0.018
	base.material_override = mat_carpet
	rug_root.add_child(base)
	for edge in range(2):
		var long_trim := MeshInstance3D.new()
		var trim_mesh := BoxMesh.new()
		trim_mesh.size = Vector3(rug_size.x - 0.12, 0.012, 0.055)
		long_trim.mesh = trim_mesh
		long_trim.position = Vector3(0.0, 0.034, (-1.0 if edge == 0 else 1.0) * (rug_size.y * 0.5 - 0.08))
		long_trim.material_override = mat_carpet_trim
		rug_root.add_child(long_trim)
	for stripe in range(5):
		var pattern := MeshInstance3D.new()
		var pattern_mesh := BoxMesh.new()
		pattern_mesh.size = Vector3(rug_size.x * 0.58, 0.008, 0.025)
		pattern.mesh = pattern_mesh
		pattern.position = Vector3(0.0, 0.035, -rug_size.y * 0.32 + float(stripe) * rug_size.y * 0.16)
		pattern.material_override = mat_carpet_trim
		rug_root.add_child(pattern)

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



func _build_isolation_wing() -> void:
	_add_static_box("IsolationBlockFloor", Vector3(16.4, -0.18, 0.2), Vector3(11.6, 0.36, 14.2), mat_floor)
	_add_static_box("IsolationBlockCeiling", Vector3(16.4, 3.2, 0.2), Vector3(11.6, 0.25, 14.2), mat_ceiling)
	_add_static_box("IsolationBlockEastWallNorth", Vector3(22.2, 1.5, -5.2), Vector3(0.35, 3.0, 3.8), mat_wall)
	_add_static_box("IsolationBlockEastWallSouth", Vector3(22.2, 1.5, 5.2), Vector3(0.35, 3.0, 3.8), mat_wall)
	_add_static_box("IsolationBlockNorthWall", Vector3(16.4, 1.5, -6.9), Vector3(11.6, 3.0, 0.25), mat_wall)
	_add_static_box("IsolationBlockSouthWall", Vector3(16.4, 1.5, 7.3), Vector3(11.6, 3.0, 0.25), mat_wall)

	_create_door(Vector3(10.6, 1.1, 0.2), Vector3(0.18, 2.2, 1.5), "door", "", "Изолятор")

	# A long dividing wall separates the service corridor from three cells.
	_add_static_box("IsolationCellsWestA", Vector3(15.2, 1.5, -5.925), Vector3(0.25, 3.0, 1.7), mat_wall)
	_add_static_box("IsolationCellsWestB", Vector3(15.2, 1.5, -2.15), Vector3(0.25, 3.0, 3.55), mat_wall)
	_add_static_box("IsolationCellsWestC", Vector3(15.2, 1.5, 2.55), Vector3(0.25, 3.0, 3.55), mat_wall)
	_add_static_box("IsolationCellsWestD", Vector3(15.2, 1.5, 6.325), Vector3(0.25, 3.0, 1.7), mat_wall)
	_add_static_box("IsolationCellDividerNorth", Vector3(18.7, 1.5, -2.15), Vector3(7.0, 3.0, 0.25), mat_wall)
	_add_static_box("IsolationCellDividerSouth", Vector3(18.7, 1.5, 2.55), Vector3(7.0, 3.0, 0.25), mat_wall)

	_create_door(Vector3(15.2, 1.1, -4.5), Vector3(0.18, 2.2, 1.15), "door", "", "Камера №1")
	_create_door(Vector3(15.2, 1.1, 0.2), Vector3(0.18, 2.2, 1.15), "door", "", "Камера №2")
	_create_door(Vector3(15.2, 1.1, 4.9), Vector3(0.18, 2.2, 1.15), "door", "", "Камера №3")

	# Reuse imported furniture so the new wing matches the existing rooms.
	_add_model_box("IsolationCellDesk1", Vector3(18.1, 0.0, -5.8), Vector3(1.35, 0.9, 0.72), MODEL_DESK, 1.8, Vector3(0.355, 0.0, -0.185))
	_add_model_box("IsolationCellCabinet1", Vector3(21.0, 0.0, -5.6), Vector3(0.62, 1.9, 0.85), MODEL_BOOKCASE, 2.1, Vector3(0.2, 0.0, -0.125))
	_add_model_box("IsolationCellDesk2", Vector3(18.1, 0.0, 0.2), Vector3(1.35, 0.9, 0.72), MODEL_DESK, 1.8, Vector3(0.355, 0.0, -0.185))
	_add_model_box("IsolationCellCabinet2", Vector3(21.0, 0.0, 0.2), Vector3(0.62, 1.9, 0.85), MODEL_BOOKCASE, 2.1, Vector3(0.2, 0.0, -0.125))
	_add_model_box("IsolationCellDesk3", Vector3(18.1, 0.0, 5.0), Vector3(1.35, 0.9, 0.72), MODEL_DESK, 1.8, Vector3(0.355, 0.0, -0.185))
	_add_model_box("IsolationCellCabinet3", Vector3(21.0, 0.0, 5.0), Vector3(0.62, 1.9, 0.85), MODEL_BOOKCASE, 2.1, Vector3(0.2, 0.0, -0.125))
	_add_horror_painting("IsolationCellPortrait", Vector3(18.4, 1.9, -6.74), 0.0, Vector2(0.72, 0.96))
	_add_blood_pool("IsolationCellBlood", Vector3(19.8, 0.0, 0.8), Vector2(0.72, 0.48))

	_add_wall_light(Vector3(18.4, 2.65, -6.65), 0.32)
	_add_wall_light(Vector3(18.4, 2.65, 0.2), 0.3)
	_add_wall_light(Vector3(18.4, 2.65, 7.05), 0.32)

func _build_multi_floor_extension() -> void:
	# Connected corridor wing: rooms branch off a proper circulation spine.
	# The extension links to the east side of the isolation block.
	# Ground slab is split around the two stairwells so the ramps are physically traversable.
	_add_static_box("EastWingGroundFloorWest", Vector3(32.3, -0.18, 0.0), Vector3(20.2, 0.36, 18.0), mat_floor)
	_add_static_box("EastWingGroundFloorEast", Vector3(48.3, -0.18, 0.0), Vector3(1.4, 0.36, 18.0), mat_floor)
	_add_static_box("EastWingGroundFloorMiddleNorth", Vector3(45.0, -0.18, -5.7), Vector3(5.2, 0.36, 6.6), mat_floor)
	_add_static_box("EastWingGroundFloorMiddleCenter", Vector3(45.0, -0.18, 0.0), Vector3(5.2, 0.36, 4.8), mat_floor)
	_add_static_box("EastWingNorthWall", Vector3(35.6, 1.5, -9.0), Vector3(26.8, 3.0, 0.25), mat_wall)
	_add_static_box("EastWingSouthWall", Vector3(35.6, 1.5, 9.0), Vector3(26.8, 3.0, 0.25), mat_wall)
	_add_static_box("EastWingEastWall", Vector3(49.0, 1.5, 0.0), Vector3(0.25, 3.0, 18.0), mat_wall)
	# Long main corridor with branches to rooms on both sides.
	_add_static_box("EastWingCorridorNorthWall", Vector3(35.6, 1.5, -2.0), Vector3(26.8, 3.0, 0.2), mat_wall)
	_add_static_box("EastWingCorridorSouthWall", Vector3(35.6, 1.5, 2.0), Vector3(26.8, 3.0, 0.2), mat_wall)
	_add_static_box("GroundNorthRoomDividerA", Vector3(29.0, 1.5, -5.5), Vector3(0.2, 3.0, 7.0), mat_wall)
	_add_static_box("GroundNorthRoomDividerB", Vector3(38.0, 1.5, -5.5), Vector3(0.2, 3.0, 7.0), mat_wall)
	_add_static_box("GroundSouthRoomDividerA", Vector3(33.0, 1.5, 5.5), Vector3(0.2, 3.0, 7.0), mat_wall)
	_add_static_box("GroundSouthRoomDividerB", Vector3(42.0, 1.5, 5.5), Vector3(0.2, 3.0, 7.0), mat_wall)
	# Open connection through the old isolation block east wall.
	_add_static_box("IsolationBlockEastWallNorthSegment", Vector3(22.2, 1.5, -5.2), Vector3(0.35, 3.0, 3.8), mat_wall)
	_add_static_box("IsolationBlockEastWallSouthSegment", Vector3(22.2, 1.5, 5.2), Vector3(0.35, 3.0, 3.8), mat_wall)
	_create_door(Vector3(22.2, 1.1, 0.0), Vector3(0.18, 2.2, 1.8), "door", "", "Восточный коридор")
	_create_door(Vector3(29.0, 1.1, -2.0), Vector3(1.6, 2.2, 0.18), "door", "", "Гостиная восточного крыла")
	_create_door(Vector3(38.0, 1.1, -2.0), Vector3(1.6, 2.2, 0.18), "door", "", "Комната охраны")
	_create_door(Vector3(33.0, 1.1, 2.0), Vector3(1.6, 2.2, 0.18), "door", "", "Прачечная")
	_create_door(Vector3(42.0, 1.1, 2.0), Vector3(1.6, 2.2, 0.18), "door", "", "Склад")
	_add_model_box("EastWingLoungeSofa", Vector3(26.0, 0.0, -6.0), Vector3(1.9, 0.9, 0.8), MODEL_DESK, 1.6, Vector3(0.355, 0.0, -0.185))
	_add_model_box("EastWingGuardDesk", Vector3(34.0, 0.0, -6.0), Vector3(1.8, 1.0, 0.9), MODEL_DESK, 2.2, Vector3(0.355, 0.0, -0.185))
	_add_model_box("EastWingLaundryShelf", Vector3(29.0, 0.0, 6.2), Vector3(0.7, 1.8, 0.8), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_model_box("EastWingStorageShelf", Vector3(44.0, 0.0, 6.2), Vector3(0.7, 1.8, 0.8), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_area_rug("EastWingCorridorRunner", Vector3(35.6, 0.0, 0.0), Vector2(18.0, 1.1))
	_add_wall_light(Vector3(27.0, 2.55, -1.65), 0.25)
	_add_wall_light(Vector3(36.0, 2.55, 1.65), 0.25)
	_add_wall_light(Vector3(45.0, 2.55, -1.65), 0.25)

	# Upper floor: rooms are reached from a wraparound corridor, not room-to-room.
	_add_static_box("UpperFloorSlabWest", Vector3(32.95, 3.35, 0.0), Vector3(18.9, 0.35, 17.0), mat_floor)
	_add_static_box("UpperFloorSlabEast", Vector3(48.0, 3.35, 0.0), Vector3(1.0, 0.35, 17.0), mat_floor)
	_add_static_box("UpperFloorSlabMiddleNorth", Vector3(45.0, 3.35, -5.7), Vector3(5.2, 0.35, 5.0), mat_floor)
	_add_static_box("UpperNorthWall", Vector3(36.0, 4.9, -8.5), Vector3(25.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperSouthWall", Vector3(36.0, 4.9, 8.5), Vector3(25.0, 3.0, 0.25), mat_wall)
	_add_static_box("UpperEastWall", Vector3(48.5, 4.9, 0.0), Vector3(0.25, 3.0, 17.0), mat_wall)
	_add_static_box("UpperWestWallNorth", Vector3(23.5, 4.9, -5.2), Vector3(0.25, 3.0, 6.6), mat_wall)
	_add_static_box("UpperWestWallSouth", Vector3(23.5, 4.9, 5.2), Vector3(0.25, 3.0, 6.6), mat_wall)
	_add_static_box("UpperCorridorNorth", Vector3(36.0, 4.9, -2.1), Vector3(25.0, 3.0, 0.2), mat_wall)
	_add_static_box("UpperCorridorSouth", Vector3(36.0, 4.9, 2.1), Vector3(25.0, 3.0, 0.2), mat_wall)
	_add_static_box("UpperDividerA", Vector3(31.0, 4.9, -5.3), Vector3(0.2, 3.0, 6.4), mat_wall)
	_add_static_box("UpperDividerB", Vector3(40.0, 4.9, 5.3), Vector3(0.2, 3.0, 6.4), mat_wall)
	_create_door(Vector3(31.0, 4.5, -2.1), Vector3(1.4, 2.2, 0.18), "door", "", "Спальня")
	_create_door(Vector3(40.0, 4.5, -2.1), Vector3(1.4, 2.2, 0.18), "door", "", "Детская")
	_create_door(Vector3(31.0, 4.5, 2.1), Vector3(1.4, 2.2, 0.18), "door", "", "Ванная")
	_create_door(Vector3(40.0, 4.5, 2.1), Vector3(1.4, 2.2, 0.18), "door", "", "Запертая спальня")
	_add_model_box("UpperBedroomWardrobe", Vector3(26.0, 3.55, -6.0), Vector3(0.8, 1.8, 0.8), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_model_box("UpperNurseryDesk", Vector3(35.0, 3.55, -6.0), Vector3(1.6, 0.9, 0.8), MODEL_DESK, 1.8, Vector3(0.355, 0.0, -0.185))
	_add_area_rug("UpperLandingCarpet", Vector3(36.0, 3.55, 0.0), Vector2(12.0, 1.1))

	# Basement level: a second corridor network with service rooms and a tunnel.
	_add_static_box("BasementFloor", Vector3(36.0, -3.55, 0.0), Vector3(25.0, 0.35, 17.0), mat_floor)
	_add_static_box("BasementNorthWall", Vector3(36.0, -2.0, -8.5), Vector3(25.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementSouthWall", Vector3(36.0, -2.0, 8.5), Vector3(25.0, 3.0, 0.25), mat_wall)
	_add_static_box("BasementEastWall", Vector3(48.5, -2.0, 0.0), Vector3(0.25, 3.0, 17.0), mat_wall)
	_add_static_box("BasementWestWallNorth", Vector3(23.5, -2.0, -5.2), Vector3(0.25, 3.0, 6.6), mat_wall)
	_add_static_box("BasementWestWallSouth", Vector3(23.5, -2.0, 5.2), Vector3(0.25, 3.0, 6.6), mat_wall)
	_add_static_box("BasementCorridorNorth", Vector3(36.0, -2.0, -2.1), Vector3(25.0, 3.0, 0.2), mat_wall)
	_add_static_box("BasementCorridorSouth", Vector3(36.0, -2.0, 2.1), Vector3(25.0, 3.0, 0.2), mat_wall)
	_add_static_box("BasementDividerA", Vector3(31.0, -2.0, -5.3), Vector3(0.2, 3.0, 6.4), mat_wall)
	_add_static_box("BasementDividerB", Vector3(40.0, -2.0, 5.3), Vector3(0.2, 3.0, 6.4), mat_wall)
	_create_door(Vector3(31.0, -2.4, -2.1), Vector3(1.4, 2.2, 0.18), "door", "", "Генераторная")
	_create_door(Vector3(40.0, -2.4, -2.1), Vector3(1.4, 2.2, 0.18), "door", "", "Котельная")
	_create_door(Vector3(31.0, -2.4, 2.1), Vector3(1.4, 2.2, 0.18), "door", "", "Мастерская")
	_create_door(Vector3(40.0, -2.4, 2.1), Vector3(1.4, 2.2, 0.18), "door", "", "Подземный архив")

	# Walkable stair ramps connect the three levels. Collision and visual treads
	# are separate; the ramps are intentionally broad enough for the player.
	_add_stair_ramp("StairsToUpper", Vector3(45.0, 1.65, 5.7), 5.2, 3.2, 0.22, atan(3.3 / 5.2))
	_add_stair_ramp("StairsToBasement", Vector3(45.0, -1.65, -5.7), 5.2, 3.2, 0.22, -atan(3.3 / 5.2))
	_add_stair_ramp("AtticStairs", Vector3(44.5, 5.0, 5.7), 4.0, 2.6, 0.2, atan(3.0 / 4.0))
	# Attic is a third level, connected from the upper landing.
	_add_static_box("AtticFloor", Vector3(44.0, 6.65, 5.7), Vector3(9.0, 0.35, 5.0), mat_floor)
	_add_static_box("AtticCeiling", Vector3(44.0, 9.7, 5.7), Vector3(9.0, 0.25, 5.0), mat_ceiling)
	_add_static_box("AtticNorthWall", Vector3(44.0, 8.15, 3.2), Vector3(9.0, 3.0, 0.2), mat_wall)
	_add_static_box("AtticSouthWall", Vector3(44.0, 8.15, 8.2), Vector3(9.0, 3.0, 0.2), mat_wall)
	_add_static_box("AtticWestWall", Vector3(39.5, 8.15, 5.7), Vector3(0.2, 3.0, 5.0), mat_wall)
	_add_static_box("AtticEastWall", Vector3(48.5, 8.15, 5.7), Vector3(0.2, 3.0, 5.0), mat_wall)
	_add_static_box("AtticDivider", Vector3(44.0, 8.15, 5.7), Vector3(8.8, 3.0, 0.2), mat_wall)
	_create_door(Vector3(44.0, 7.75, 5.7), Vector3(1.4, 2.2, 0.18), "door", "", "Чердак")
	_add_model_box("AtticStorage", Vector3(42.0, 6.85, 3.0), Vector3(0.8, 1.8, 0.8), MODEL_BOOKCASE, 1.9, Vector3(0.2, 0.0, -0.125))
	_add_model_box("BasementWorkbench", Vector3(35.0, -3.35, -6.0), Vector3(1.8, 0.9, 0.8), MODEL_DESK, 1.9, Vector3(0.355, 0.0, -0.185))

func _add_stair_ramp(ramp_name: String, center: Vector3, length_x: float, width_z: float, thickness: float, angle_z: float) -> void:
	var body := StaticBody3D.new()
	body.name = ramp_name
	body.position = center
	body.rotation.z = angle_z
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group("world_solid")
	add_child(body)
	var mesh := MeshInstance3D.new()
	var ramp_mesh := BoxMesh.new()
	ramp_mesh.size = Vector3(length_x, thickness, width_z)
	mesh.mesh = ramp_mesh
	mesh.material_override = mat_wood
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = Vector3(length_x, thickness, width_z)
	shape.shape = ramp_shape
	body.add_child(shape)
	for step in range(7):
		var tread := MeshInstance3D.new()
		var tread_mesh := BoxMesh.new()
		tread_mesh.size = Vector3(0.52, 0.08, width_z + 0.08)
		tread.mesh = tread_mesh
		tread.position = Vector3(-length_x * 0.5 + 0.35 + step * (length_x - 0.7) / 6.0, 0.0, 0.0)
		tread.material_override = mat_wood
		body.add_child(tread)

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
	parent.add_child(model)
	return model

func _spawn_collectibles_after_physics() -> void:
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	_create_item(active_item_layout["key_position"], "key", "Старый ключ", Color("#d8ae5b"))
	_create_item(active_item_layout["fuse_position"], "fuse", "Предохранитель", Color("#9dbb9a"))
	_create_item(active_item_layout["archive_pass_position"], "archive_pass", "Пропуск в архив", Color("#91b8bd"))
	_create_item(active_item_layout["archive_fuse_position"], "archive_fuse", "Резервный предохранитель", Color("#9dbb9a"))
	_create_item(Vector3(7.5, 1.1, -9.0), "archive_file", "Дело №17", Color("#c7c1a8"))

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
	var animate_throw := throw_origin != Vector3.ZERO
	return _create_item(to_local(world_position), item_id, item_title, _item_glow_color(item_id), throw_origin, animate_throw)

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

func _create_item(position: Vector3, item_id: String, item_title: String, glow_color: Color, throw_origin: Vector3 = Vector3.ZERO, animate_throw: bool = false) -> Vector3:
	var key_item: bool = item_id == "key"
	var archive_pass_item: bool = item_id == "archive_pass"
	var archive_file_item: bool = item_id == "archive_file"
	var visible_size := Vector3(0.28, 0.12, 0.38) if key_item else (Vector3(0.15, 0.32, 0.05) if archive_pass_item else (Vector3(0.3, 0.21, 0.19) if archive_file_item else Vector3(0.18, 0.328, 0.18)))
	var hitbox_size := Vector3(0.38, 0.28, 0.48) if key_item else (Vector3(0.22, 0.38, 0.12) if archive_pass_item else (Vector3(0.36, 0.28, 0.26) if archive_file_item else Vector3(0.32, 0.58, 0.32)))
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
	if animate_throw:
		_animate_thrown_item(area, visual_root, throw_origin, resolved_world_position)
	return resolved_world_position

func _animate_thrown_item(area: Area3D, visual_root: Node3D, start_position: Vector3, end_position: Vector3) -> void:
	# Dropped items become real rigid bodies. A wide, thin key collider makes
	# balancing on the key's tiny tip physically unstable, so it settles flat.
	var body := RigidBody3D.new()
	body.name = "DroppedItemPhysics"
	body.collision_layer = 1
	body.collision_mask = 1
	body.mass = 0.28 if area.get("item_id") == "key" else 0.42
	body.linear_damp = 0.72
	body.angular_damp = 12.0
	body.lock_rotation = true
	body.continuous_cd = true
	body.can_sleep = true
	body.contact_monitor = true
	body.max_contacts_reported = 4
	if player != null and is_instance_valid(player):
		body.add_collision_exception_with(player)
	if stalker != null and is_instance_valid(stalker):
		body.add_collision_exception_with(stalker)
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.92
	physics_material.bounce = 0.015
	body.physics_material_override = physics_material
	add_child(body)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	match str(area.get("item_id")):
		"key":
			box.size = Vector3(0.34, 0.045, 0.15)
		"archive_pass":
			box.size = Vector3(0.18, 0.025, 0.11)
		"archive_file":
			box.size = Vector3(0.3, 0.075, 0.22)
		_:
			box.size = Vector3(0.18, 0.34, 0.18)
	shape.shape = box
	body.add_child(shape)

	var original_basis := area.global_basis
	area.reparent(body)
	area.transform = Transform3D.IDENTITY
	area.global_basis = original_basis
	body.global_position = start_position

	var direction := end_position - start_position
	direction.y = 0.0
	if direction.length_squared() > 0.001:
		direction = direction.normalized()
	else:
		direction = Vector3.FORWARD
	body.linear_velocity = direction * 1.55 + Vector3.UP * 0.9
	# Only yaw spin is applied: it cannot balance a thin key upright on its tip.
	body.angular_velocity = Vector3.ZERO
	area.monitoring = true
	area.collision_layer = 2

func _resolve_item_surface_position(requested_position: Vector3, item_height: float) -> Vector3:
	var world := get_world_3d()
	if world == null:
		return Vector3(requested_position.x, item_height * 0.5, requested_position.z)
	var ray_from := Vector3(requested_position.x, maxf(requested_position.y + 2.5, 2.5), requested_position.z)
	var ray_to := Vector3(requested_position.x, -2.0, requested_position.z)
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
	var excluded: Array[RID] = []
	if player != null and is_instance_valid(player):
		excluded.append(player.get_rid())
	if stalker != null and is_instance_valid(stalker):
		excluded.append(stalker.get_rid())
	query.exclude = excluded
	var space_state := world.direct_space_state

	for attempt in range(12):
		var hit: Dictionary = space_state.intersect_ray(query)
		if hit.is_empty():
			break
		var surface_normal: Vector3 = hit.get("normal", Vector3.UP)
		var surface_position: Vector3 = hit.get("position", Vector3.ZERO)
		if surface_normal.y >= 0.65 and surface_position.y >= -0.18 and surface_position.y <= requested_position.y + 0.35:
			return Vector3(requested_position.x, surface_position.y + item_height * 0.5, requested_position.z)
		var hit_rid: RID = hit.get("rid", RID())
		if not hit_rid.is_valid() or excluded.has(hit_rid):
			break
		excluded.append(hit_rid)
		query.exclude = excluded

	# The generated room floor has its upper surface at y=0.0. Never preserve
	# the old layout Y coordinate as a fallback: it was the source of floating.
	return Vector3(requested_position.x, item_height * 0.5, requested_position.z)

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

func _create_hide_spot(position: Vector3) -> void:
	var area := _create_interactable("hide", position + Vector3(0, 0, -0.2), Vector3(1.18, 2.12, 0.94), "Шкаф")
	var locker := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.0, 2.0, 0.75)
	locker.mesh = mesh
	locker.material_override = mat_metal
	area.add_child(locker)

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
	var fixture := _add_visual_model(self, MODEL_WALL_LAMP, position, 1.35, Vector3(0.0, 0.0, 0.13), PI)
	if fixture == null:
		var fallback_fixture := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.12
		sphere.height = 0.24
		fallback_fixture.mesh = sphere
		var bulb_material := _material(Color("#b4c6a9"), 0.4)
		bulb_material.emission_enabled = true
		bulb_material.emission = Color("#9eac87") * 0.6
		fallback_fixture.material_override = bulb_material
		fallback_fixture.position = position
		add_child(fallback_fixture)
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = Color("#b5c5a8")
	light.light_energy = energy if not GameState.modifiers.get("dark_night", false) else energy * 0.55
	light.omni_range = 6.0 if quality == "low" else (8.0 if quality == "medium" else 10.0)
	light.shadow_enabled = false
	add_child(light)
	world_lights.append(light)

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.position = Vector3(0, 0.03, 18.5)
	add_child(player)
	player.set("game_manager", self)
	player.connect("item_collected", _on_item_collected)
	player.connect("hint_requested", _on_hint_requested)

func _spawn_stalker() -> void:
	stalker = CharacterBody3D.new()
	stalker.name = "TheCaretaker"
	stalker.set_script(STALKER_SCRIPT)
	stalker.position = Vector3(0, 0.02, -9.5)
	add_child(stalker)
	stalker.set("target", player)
	stalker.set("game_manager", self)
	player.noise_emitted.connect(stalker.hear_noise)

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 2.1
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 1.05
	stalker.add_child(collision)

	# Use the downloaded, authored character; do not generate a procedural substitute.
	var stalker_model := _add_visual_model(stalker, MODEL_STALKER, Vector3.ZERO, 1.15, Vector3.ZERO, PI)
	if stalker_model == null:
		push_error("Could not load the licensed Blind Stalker model: " + MODEL_STALKER)
		return
	stalker.call("set_visual_model", stalker_model)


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
	root.add_child(crosshair_ring)

	crosshair_dot = Panel.new()
	crosshair_dot.name = "CrosshairDot"
	crosshair_dot.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_dot.position = Vector2(-2.5, -2.5)
	crosshair_dot.size = Vector2(5, 5)
	crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color = Color("#f0f3ed")
	dot_style.border_color = Color("#101612")
	dot_style.set_border_width_all(1)
	dot_style.set_corner_radius_all(4)
	crosshair_dot.add_theme_stylebox_override("panel", dot_style)
	root.add_child(crosshair_dot)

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
	controls.text = "WASD — движение   Shift — бег   Ctrl — присесть   X — фонарь   F — спектатор   E — действие   Q — выбросить   Esc — пауза"

	_build_overlay(layer)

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
	var prompt_text: String = player.get_interaction_prompt()
	var has_aim_target: bool = not prompt_text.is_empty()
	prompt_label.text = prompt_text
	interaction_prompt_panel.visible = has_aim_target
	crosshair_dot.visible = not player.is_hidden
	crosshair_ring.visible = has_aim_target and not player.is_hidden
	crosshair_dot.size = Vector2(8, 8) if has_aim_target else Vector2(5, 5)
	crosshair_dot.position = Vector2(-4, -4) if has_aim_target else Vector2(-2.5, -2.5)
	crosshair_dot.modulate = Color("#65ff91") if has_aim_target else Color("#f0f3ed")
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
	if player == null:
		return
	var main_objective := ""
	if exit_powered:
		main_objective = "ЦЕЛЬ: Доберись до главного выхода."
	elif player.has_item("fuse"):
		main_objective = "ЦЕЛЬ: Установи предохранитель в щиток справа."
	elif player.has_item("key"):
		main_objective = "ЦЕЛЬ: Открой кладовую слева и найди предохранитель."
	else:
		main_objective = "ЦЕЛЬ: Найди старый ключ в начальной зоне комплекса."

	var archive_objective := ""
	if player.has_item("archive_file"):
		archive_objective = "АРХИВ: Дело №17 найдено."
	elif archive_vault_open:
		archive_objective = "АРХИВ: Забери документы из внутреннего хранилища."
	elif player.has_item("archive_fuse"):
		archive_objective = "АРХИВ: Открой дверь внутреннего хранилища."
	elif archive_access_unlocked:
		archive_objective = "АРХИВ: Найди резервный предохранитель в боковом крыле."
	elif player.has_item("archive_pass"):
		archive_objective = "АРХИВ: Пропуск найден. Открой боковую дверь в коридоре."
	else:
		archive_objective = "АРХИВ: Дополнительно — найди пропуск в кладовой."

	objective_label.text = main_objective + "\n" + archive_objective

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

func on_player_caught() -> void:
	if get_tree().paused or overlay.visible:
		return
	_show_end_screen(false)

func _show_pause() -> void:
	overlay.visible = true
	overlay_title.text = "ПАУЗА"
	overlay_message.text = "Слушай внимательно. Смотритель всё ещё где-то рядом."
	resume_button.visible = true
	retry_button.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _show_end_screen(won: bool) -> void:
	overlay.visible = true
	overlay_title.text = "ТЫ ВЫБРАЛСЯ" if won else "ТЕБЯ НАШЛИ"
	overlay_message.text = "Ты покинул комплекс. Это только начало истории." if won else "Смотритель настиг тебя. Попробуй пройти этот участок иначе."
	resume_button.visible = false
	retry_button.visible = won or not GameState.modifiers.get("one_life", false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _resume_game() -> void:
	get_tree().paused = false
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
