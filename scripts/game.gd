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
const MODEL_STALKER := "res://assets/models/blind_stalker.glb"
const MODEL_DESK := "res://assets/models/furniture_desk.glb"
const MODEL_BOOKCASE := "res://assets/models/furniture_bookcase.glb"
const MODEL_CHAIR := "res://assets/models/furniture_chair.glb"
const MODEL_BOX := "res://assets/models/furniture_box.glb"
const MODEL_RADIO := "res://assets/models/furniture_radio.glb"
const MODEL_WALL_LAMP := "res://assets/models/furniture_wall_lamp.glb"
const MODEL_BOOKS := "res://assets/models/furniture_books.glb"
const MODEL_KEYCARD := "res://assets/models/archive_keycard.glb"
const MODEL_BED := "res://assets/models/prison_bed.glb"
const MODEL_TOILET := "res://assets/models/prison_toilet.glb"
const MODEL_SINK := "res://assets/models/prison_sink.glb"
const MODEL_CELL_WALL := "res://assets/models/prison_cell_wall.glb"
const MODEL_CELL_DOOR := "res://assets/models/prison_cell_door.glb"
const MODEL_TOILET_SINK := "res://assets/models/prison_toilet_sink.glb"
const MODEL_WARDROBE := "res://assets/models/prison_wardrobe.glb"
const MODEL_OLD_WARDROBE := "res://assets/models/old_wardrobe.glb"
const MODEL_LOUVERED_DOOR := "res://assets/models/louvered_utility_door.glb"
const MODEL_DRAWER_CHEST := "res://assets/models/prison_drawer_chest.glb"
const MODEL_HAUNTED_PORTRAIT := "res://assets/models/haunted_portrait.glb"

var player
var stalker
var exit_powered := false
var archive_access_unlocked := false
var archive_vault_open := false
var objective_label: Label
var inventory_label: Label
var prompt_label: Label
var interaction_prompt_panel: PanelContainer
var crosshair_dot: Panel
var crosshair_ring: Panel
var lockpick_ring: CircularProgressControl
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
	_create_materials()
	_build_environment()
	_build_level()
	_spawn_player()
	_spawn_stalker()
	_build_hud()
	_update_objective()
	_show_hint("Найди отмычку в одном из четырёх ящиков. Вскрой дверь через скважину.", 6.0)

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

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-58), deg_to_rad(-28), 0)
	sun.light_color = Color("#68736a")
	sun.light_energy = 0.015
	sun.shadow_enabled = false
	add_child(sun)


func _build_level() -> void:
	# This development slice contains exactly one playable prison cell.
	_build_materials_from_textures()
	_build_prison_cell()

func _build_prison_cell() -> void:
	_add_static_box("CellFloor", Vector3(0.0, -0.2, 0.0), Vector3(10.0, 0.4, 9.0), mat_floor)
	_add_static_box("CellCeiling", Vector3(0.0, 3.25, 0.0), Vector3(10.0, 0.25, 9.0), mat_ceiling)

	# Physical walls. Their visible faces are supplied by imported wall and external CC0 textures.
	_add_collision_only("CellWestWall", Vector3(-5.0, 1.5, 0.0), Vector3(0.25, 3.0, 9.0))
	_add_collision_only("CellEastWall", Vector3(5.0, 1.5, 0.0), Vector3(0.25, 3.0, 9.0))
	_add_collision_only("CellSouthWall", Vector3(0.0, 1.5, 4.5), Vector3(10.0, 3.0, 0.25))
	_add_collision_only("CellNorthWallLeft", Vector3(-3.0, 1.5, -4.5), Vector3(4.0, 3.0, 0.25))
	_add_collision_only("CellNorthWallRight", Vector3(3.0, 1.5, -4.5), Vector3(4.0, 3.0, 0.25))
	_add_collision_only("CellDoorLintel", Vector3(0.0, 2.8, -4.5), Vector3(2.0, 0.4, 0.25))
	_add_collision_only("CellDoorJambLeft", Vector3(-0.88, 1.4, -4.5), Vector3(0.24, 2.8, 0.25))
	_add_collision_only("CellDoorJambRight", Vector3(0.88, 1.4, -4.5), Vector3(0.24, 2.8, 0.25))

	_create_imported_cell_walls()
	_create_cell_lockpick_door()

	# Kenney bed is already near real-world scale. Derive the collider from every actual mesh,
	# including the mattress and pillow, so the shape cannot drift away from the visible model.
	var bed := _add_visual_model(self, MODEL_BED, Vector3(-2.8, 0.0, -1.6), 1.0, Vector3.ZERO, PI * 0.5)
	if bed != null:
		bed.name = "ImportedCellBed"
		var bed_bounds := _combined_mesh_bounds(bed, self)
		var bed_body := _add_collision_only("BedCollision", bed_bounds.get_center(), bed_bounds.size + Vector3(0.025, 0.025, 0.025))
		bed_body.set_meta("source_model", MODEL_BED)
		bed_body.set_meta("model_bounds_size", bed_bounds.size)
		bed_body.set_meta("model_bounds_center", bed_bounds.get_center())

	# Toilet and sink are separate imported Kenney models. They are placed on different
	# sections of the east wall, with a visible gap and independent fitted colliders.
	var toilet_center := Vector3(4.51, 0.475, -3.2)
	var toilet := _add_visual_model(self, MODEL_TOILET, toilet_center, 1.0, Vector3(0.5023, 0.4747, -0.329), PI * 0.5)
	if toilet != null:
		toilet.name = "ToiletVisual"
		var toilet_body := StaticBody3D.new()
		toilet_body.name = "ToiletCollisionBody"
		toilet_body.position = toilet_center
		toilet_body.rotation.y = PI * 0.5
		toilet_body.collision_layer = 1
		toilet_body.collision_mask = 1
		toilet_body.add_to_group("world_solid")
		add_child(toilet_body)
		_add_collision_shape(toilet_body, Vector3.ZERO, Vector3(1.02, 0.98, 0.69))

	var sink_center := Vector3(4.66, 0.28, -2.0)
	var sink := _add_visual_model(self, MODEL_SINK, sink_center, 1.0, Vector3(0.17, -0.12, -0.145), PI * 0.5)
	if sink != null:
		sink.name = "SinkVisual"
		var sink_body := StaticBody3D.new()
		sink_body.name = "SinkCollisionBody"
		sink_body.position = sink_center
		sink_body.rotation.y = PI * 0.5
		sink_body.collision_layer = 1
		sink_body.collision_mask = 1
		sink_body.add_to_group("world_solid")
		add_child(sink_body)
		_add_collision_shape(sink_body, Vector3.ZERO, Vector3(0.34, 0.58, 0.31))

	_create_prison_wardrobe(Vector3(4.47, 0.0, 0.45))
	_create_prison_drawers(Vector3(-4.62, 0.0, 2.72))

	# Darkened externally sourced blood decal and an imported disturbing portrait.
	_add_blood_decal("CellBloodDecal", Vector3(-1.0, 0.012, 2.15), Vector2(1.15, 1.0))
	_add_visual_model(self, MODEL_HAUNTED_PORTRAIT, Vector3(4.79, 1.75, 0.15), 1.0, Vector3.ZERO, -PI * 0.5)

	_add_wall_light(Vector3(-4.72, 2.65, -2.5), 0.045)
	_add_wall_light(Vector3(4.72, 2.65, 2.6), 0.035)
	_create_cell_ceiling_light()
	_create_cell_patrol_markers()

func _create_imported_cell_walls() -> void:
	# Exactly one barred window: the imported prison wall segment is used only opposite the entrance.
	var barred_window_wall := _add_visual_model(self, MODEL_CELL_WALL, Vector3(0.0, 0.0, 4.36), 1.0, Vector3.ZERO, PI)
	if barred_window_wall != null:
		barred_window_wall.name = "CellWindowWallOppositeDoor"
		barred_window_wall.add_to_group("single_barred_window_wall")

	# The other visible wall sections use externally sourced ambientCG plaster/concrete maps.
	for wall_name in ["CellWestPlaster", "CellEastPlaster"]:
		var x := -4.84 if wall_name == "CellWestPlaster" else 4.84
		_add_textured_wall_panel(wall_name, Vector3(x, 1.5, 0.0), Vector3(0.22, 3.0, 9.0), "plaster_color.jpg")

	_add_textured_wall_panel("CellSouthPlasterLeft", Vector3(-3.25, 1.5, 4.36), Vector3(3.5, 3.0, 0.25), "plaster_color.jpg")
	_add_textured_wall_panel("CellSouthPlasterRight", Vector3(3.25, 1.5, 4.36), Vector3(3.5, 3.0, 0.25), "plaster_color.jpg")

	# Both panels meet the imported door-frame outer edges; there is no visible slit around the frame.
	_add_textured_wall_panel("CellNorthPlasterLeft", Vector3(-2.83, 1.5, -4.36), Vector3(4.34, 3.0, 0.25), "plaster_color.jpg")
	_add_textured_wall_panel("CellNorthPlasterRight", Vector3(2.83, 1.5, -4.36), Vector3(4.34, 3.0, 0.25), "plaster_color.jpg")
	_add_textured_wall_panel("CellNorthDoorLintelVisual", Vector3(0.0, 2.66, -4.36), Vector3(1.44, 0.68, 0.25), "concrete_color.jpg")

func _add_textured_wall_panel(panel_name: String, panel_position: Vector3, panel_size: Vector3, texture_name: String) -> void:
	var wall_mesh := MeshInstance3D.new()
	wall_mesh.name = panel_name
	var box_mesh := BoxMesh.new()
	box_mesh.size = panel_size
	wall_mesh.mesh = box_mesh
	wall_mesh.position = panel_position
	var wall_material := StandardMaterial3D.new()
	wall_material.albedo_texture = load("res://assets/textures/%s" % texture_name) as Texture2D
	wall_material.albedo_color = Color("#514a40")
	wall_material.roughness = 0.98
	wall_material.uv1_triplanar = true
	wall_material.uv1_scale = Vector3(1.1, 1.1, 1.1)
	wall_mesh.material_override = wall_material
	add_child(wall_mesh)


func _create_cell_lockpick_door() -> void:
	var body := AnimatableBody3D.new()
	body.name = "PrisonCellDoor"
	body.position = Vector3(-0.72, 0.0, -4.5)
	body.collision_layer = 1
	body.collision_mask = 1
	body.sync_to_physics = true
	body.add_to_group("door_blocker")
	add_child(body)

	var packed_door := load(MODEL_CELL_DOOR) as PackedScene
	var imported_door := packed_door.instantiate() as Node3D if packed_door != null else null
	if imported_door != null:
		imported_door.scale = Vector3.ONE * 1.25
		imported_door.position = Vector3(0.72, 0.0, 0.0)
		body.add_child(imported_door)

	var blocker := CollisionShape3D.new()
	var blocker_shape := BoxShape3D.new()
	blocker_shape.size = Vector3(1.48, 2.9, 0.28)
	blocker.shape = blocker_shape
	blocker.position = Vector3(0.72, 1.45, 0.0)
	body.add_child(blocker)

	# The keyhole and the broad door panel are separate targets. Aim at the keyhole for picking;
	# aim anywhere else on the leaf to get the locked-door prompt and rattle interaction.
	var door_area := Area3D.new()
	door_area.set_script(INTERACTABLE_SCRIPT)
	door_area.name = "PrisonDoorInteraction"
	door_area.add_to_group("stalker_door")
	door_area.set_meta("door_title", "Тюремная дверь")
	door_area.position = Vector3(0.72, 1.43, 0.18)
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
	var door_target_box := BoxShape3D.new()
	door_target_box.size = Vector3(1.38, 2.55, 0.15)
	door_target.shape = door_target_box
	door_area.add_child(door_target)

	var keyhole_area := Area3D.new()
	keyhole_area.set_script(INTERACTABLE_SCRIPT)
	keyhole_area.name = "ExactKeyholeInteraction"
	keyhole_area.position = Vector3(1.05, 1.25, 0.24)
	keyhole_area.collision_layer = 2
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
	var keyhole_box := BoxShape3D.new()
	keyhole_box.size = Vector3(0.18, 0.24, 0.13)
	keyhole_target.shape = keyhole_box
	keyhole_area.add_child(keyhole_target)

	set_meta("cell_door_area", keyhole_area)
	set_meta("cell_door_interaction", door_area)

func _create_prison_wardrobe(position: Vector3) -> void:
	var wardrobe_root := Node3D.new()
	wardrobe_root.name = "PrisonWardrobe"
	wardrobe_root.position = position
	wardrobe_root.rotation.y = -PI * 0.5
	wardrobe_root.add_to_group("hiding_wardrobe")
	add_child(wardrobe_root)

	var packed_wardrobe := load(MODEL_OLD_WARDROBE) as PackedScene
	if packed_wardrobe == null:
		push_error("Missing imported CC0 old wardrobe model.")
		return
	var wardrobe_model := packed_wardrobe.instantiate() as Node3D
	wardrobe_model.name = "ImportedOldWardrobe"
	wardrobe_root.add_child(wardrobe_model)

	var model_parts := wardrobe_model.find_child("old-wardrobe", true, false) as Node3D
	if model_parts == null:
		model_parts = wardrobe_model

	# The antique wardrobe's original frame remains intact. Only the two original leaves move.
	var left_leaf := model_parts.find_child("old-wardrobe_door_left", true, false) as MeshInstance3D
	var right_leaf := model_parts.find_child("old-wardrobe_door_right", true, false) as MeshInstance3D
	var wardrobe_doors: Array[Node3D] = []
	var closed_angles: Array[float] = [deg_to_rad(2.5), deg_to_rad(-2.5)]
	var open_angles: Array[float] = [deg_to_rad(-88.0), deg_to_rad(88.0)]

	for leaf_index in range(2):
		var source_leaf: MeshInstance3D = left_leaf if leaf_index == 0 else right_leaf
		if source_leaf == null or source_leaf.mesh == null:
			continue
		var hinge_body := AnimatableBody3D.new()
		hinge_body.name = "WardrobeDoorLeftPhysics" if leaf_index == 0 else "WardrobeDoorRightPhysics"
		hinge_body.position = source_leaf.position
		hinge_body.rotation = source_leaf.rotation
		hinge_body.collision_layer = 1
		hinge_body.collision_mask = 1
		hinge_body.sync_to_physics = true
		hinge_body.add_to_group("world_solid")
		wardrobe_root.add_child(hinge_body)

		source_leaf.reparent(hinge_body, true)
		source_leaf.transform = Transform3D.IDENTITY

		var leaf_bounds: AABB = source_leaf.mesh.get_aabb()
		var leaf_shape := CollisionShape3D.new()
		leaf_shape.name = "WardrobeDoorSolidCollision"
		var leaf_box := BoxShape3D.new()
		leaf_box.size = leaf_bounds.size + Vector3(0.012, 0.012, 0.025)
		leaf_shape.shape = leaf_box
		leaf_shape.position = leaf_bounds.position + leaf_bounds.size * 0.5
		hinge_body.add_child(leaf_shape)
		wardrobe_doors.append(hinge_body)

	# Additional solid frame collision. The back is offset slightly away from the outer wall,
	# leaving enough interior depth for the player's crouched capsule.
	var shell_body := StaticBody3D.new()
	shell_body.name = "WardrobeShellCollision"
	shell_body.collision_layer = 1
	shell_body.collision_mask = 1
	shell_body.add_to_group("world_solid")
	wardrobe_root.add_child(shell_body)
	_add_collision_shape(shell_body, Vector3(-0.59, 1.03, -0.005), Vector3(0.055, 2.06, 0.70))
	_add_collision_shape(shell_body, Vector3(0.59, 1.03, -0.005), Vector3(0.055, 2.06, 0.70))
	_add_collision_shape(shell_body, Vector3(0.0, 1.03, -0.335), Vector3(1.18, 2.06, 0.055))
	_add_collision_shape(shell_body, Vector3(0.0, 2.04, -0.005), Vector3(1.18, 0.05, 0.70))
	_add_collision_shape(shell_body, Vector3(0.0, 0.025, -0.005), Vector3(1.18, 0.05, 0.70))

	# A narrow gap between the two solid doors stays at eye level when shut.
	var interactable := _create_interactable("wardrobe", wardrobe_root.to_global(Vector3(0.0, 1.12, 0.325)), Vector3(1.16, 1.48, 0.18), "Старый шкаф")
	interactable.name = "WardrobeDoorInteraction"
	interactable.rotation.y = -PI * 0.5
	interactable.add_to_group("hiding_wardrobe")
	interactable.set("wardrobe_door", wardrobe_doors[0] if not wardrobe_doors.is_empty() else null)
	interactable.set("wardrobe_doors", wardrobe_doors)
	interactable.set("wardrobe_closed_angles", closed_angles)
	interactable.set("wardrobe_open_angles", open_angles)
	interactable.set("wardrobe_body", wardrobe_root)
	interactable.set("hidden_position", wardrobe_root.to_global(Vector3(0.0, 0.03, -0.02)))
	interactable.set("exit_position", wardrobe_root.to_global(Vector3(0.0, 0.03, 0.48)))
	wardrobe_root.set_meta("wardrobe_interactable", interactable)
	wardrobe_root.set_meta("wardrobe_door_count", wardrobe_doors.size())

	# Witness detection uses the real entrance volume; doors and shell block sight and movement.
	var entry_trigger := Area3D.new()
	entry_trigger.name = "WardrobeEntryVisibilityTrigger"
	entry_trigger.collision_layer = 0
	entry_trigger.collision_mask = 1
	entry_trigger.monitoring = true
	entry_trigger.position = Vector3(0.0, 1.0, 0.27)
	wardrobe_root.add_child(entry_trigger)
	var trigger_shape := CollisionShape3D.new()
	var trigger_box := BoxShape3D.new()
	trigger_box.size = Vector3(0.95, 1.75, 0.22)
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
	_add_collision_shape(cabinet, Vector3(0.0, 0.68, 0.0), Vector3(0.72, 1.38, 0.47))

	var packed_chest := load(MODEL_DRAWER_CHEST) as PackedScene
	if packed_chest == null:
		return
	var chest_model := packed_chest.instantiate() as Node3D
	cabinet.add_child(chest_model)
	var chest_parts := chest_model.find_child("TIER 65", true, false) as Node3D
	if chest_parts == null:
		return

	var random_lockpick_drawer := randi_range(0, 3)
	var drawer_heights: Array[float] = [0.27, 0.493, 0.716, 0.939]
	var original_parts := chest_parts.get_children()
	for index in range(4):
		var pivot := AnimatableBody3D.new()
		pivot.name = "DrawerPhysicsBody%d" % index
		pivot.collision_layer = 1
		pivot.collision_mask = 1
		pivot.sync_to_physics = true
		chest_parts.add_child(pivot)
		var drawer_collision := CollisionShape3D.new()
		var drawer_collision_box := BoxShape3D.new()
		drawer_collision_box.size = Vector3(0.55, 0.19, 0.38)
		drawer_collision.shape = drawer_collision_box
		drawer_collision.position = Vector3(0.0, drawer_heights[index], 0.035)
		pivot.add_child(drawer_collision)
		var finger_hole_name := "Finger hole | dark drawer interior" + ("" if index == 0 else "_%03d" % index)
		for part in original_parts:
			var part_name := str(part.name)
			if part_name.begins_with("Drawer %d |" % index) or part_name == finger_hole_name:
				part.reparent(pivot, true)

		# The target is a child of the moving drawer pivot, so it follows the actual face as it opens.
		var area := Area3D.new()
		area.set_script(INTERACTABLE_SCRIPT)
		area.name = "DrawerInteraction%d" % index
		area.position = Vector3(0.0, drawer_heights[index], 0.239)
		area.collision_layer = 2
		area.collision_mask = 0
		area.set("kind", "drawer")
		area.set("title", "Ящик %d" % (index + 1))
		area.set("drawer_visual", pivot)
		area.set("drawer_closed_position", pivot.position)
		area.set("drawer_contains_lockpick", index == random_lockpick_drawer)
		area.set("game_manager", self)
		area.add_to_group("prison_drawer")
		pivot.add_child(area)
		var drawer_target := CollisionShape3D.new()
		var drawer_target_box := BoxShape3D.new()
		drawer_target_box.size = Vector3(0.56, 0.14, 0.12)
		drawer_target.shape = drawer_target_box
		area.add_child(drawer_target)

	# The downloaded chest has five complete drawers; the fifth is intentionally omitted from this four-drawer puzzle.
	for part in original_parts:
		if str(part.name).begins_with("Drawer 4 |") or str(part.name) == "Finger hole | dark drawer interior_004":
			part.queue_free()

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

func _create_cell_ceiling_light() -> void:
	_add_visual_model(self, MODEL_WALL_LAMP, Vector3(0.0, 2.92, 0.0), 1.25, Vector3.ZERO, PI)
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.78, 0.0)
	light.light_color = Color("#8e856c")
	light.light_energy = 0.24
	light.omni_range = 4.4
	light.shadow_enabled = true
	add_child(light)
	world_lights.append(light)


func _create_cell_patrol_markers() -> void:
	pass

func brass_material() -> StandardMaterial3D:
	var result := _material(Color("#8c7146"),0.32)
	result.metallic = 0.68
	return result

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
		mat_wall.albedo_color = Color(0.66, 0.70, 0.64)
		mat_wall.normal_texture = wall_normal
		mat_wall.normal_enabled = wall_normal != null
		mat_wall.uv1_triplanar = true
		mat_wall.uv1_scale = Vector3(0.72, 0.72, 0.72)
		mat_ceiling.albedo_texture = wall_tex
		mat_ceiling.albedo_color = Color(0.34, 0.39, 0.35)
		mat_ceiling.normal_texture = wall_normal
		mat_ceiling.normal_enabled = wall_normal != null
		mat_ceiling.uv1_triplanar = true
		mat_ceiling.uv1_scale = Vector3(0.9, 0.9, 0.9)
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
	for mesh_node in model_root.find_children("*", "MeshInstance3D", true, false):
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
	# The only collectible in this slice is spawned when its randomized drawer opens.
	pass

func spawn_lockpick(drawer_position: Vector3) -> void:
	_create_item(to_local(drawer_position + Vector3(0.36, 0.08, 0.0)), "lockpick", "Отмычка", Color("#bca06b"))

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
	stalker.position = Vector3(0.0, 0.02, -1.6)
	stalker.set("patrol_points", [Vector3(-1.0, 0.0, -1.1), Vector3(1.0, 0.0, -1.1), Vector3(0.0, 0.0, 1.2)])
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
	lockpick_ring.visible = player.lockpick_target != null and not player.is_hidden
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
