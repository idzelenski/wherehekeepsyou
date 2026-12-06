extends RefCounted
## Curated item spawn points. Every combination keeps the key in the starting
## area and the fuse behind the key-locked storage door.

const KEY_SPAWNS := [
	{"id": "lobby_desk", "position": Vector3(1.0, 1.35, 6.0)},
	{"id": "lobby_corner", "position": Vector3(-1.35, 1.0, 3.8)},
	{"id": "central_corridor", "position": Vector3(1.45, 1.0, -1.5)}
]

const FUSE_SPAWNS := [
	{"id": "storage_center", "position": Vector3(-6.4, 1.0, -4.2)},
	{"id": "storage_crate_side", "position": Vector3(-4.15, 1.0, -5.0)},
	{"id": "storage_southwest", "position": Vector3(-7.1, 1.0, -3.2)}
]

static func get_layouts() -> Array[Dictionary]:
	var layouts: Array[Dictionary] = []
	for key_spawn_value in KEY_SPAWNS:
		var key_spawn: Dictionary = key_spawn_value
		for fuse_spawn_value in FUSE_SPAWNS:
			var fuse_spawn: Dictionary = fuse_spawn_value
			var layout_id := "%s__%s" % [str(key_spawn["id"]), str(fuse_spawn["id"])]
			layouts.append({
				"id": layout_id,
				"key_spawn_id": str(key_spawn["id"]),
				"key_position": key_spawn["position"],
				"key_zone": "starting_area",
				"fuse_spawn_id": str(fuse_spawn["id"]),
				"fuse_position": fuse_spawn["position"],
				"fuse_zone": "locked_storage",
				"key_door_required_item": "key",
				"fuse_requires_key": true
			})
	return layouts

static func _has_spawn(spawns: Array, spawn_id: String, position: Vector3) -> bool:
	for spawn_value in spawns:
		var spawn: Dictionary = spawn_value
		if str(spawn.get("id", "")) == spawn_id and spawn.get("position", Vector3.ZERO) == position:
			return true
	return false

static func is_solvable(layout: Dictionary) -> bool:
	if str(layout.get("key_zone", "")) != "starting_area":
		return false
	if str(layout.get("fuse_zone", "")) != "locked_storage":
		return false
	if str(layout.get("key_door_required_item", "")) != "key":
		return false
	if not bool(layout.get("fuse_requires_key", false)):
		return false

	var key_value: Variant = layout.get("key_position")
	var fuse_value: Variant = layout.get("fuse_position")
	if typeof(key_value) != TYPE_VECTOR3 or typeof(fuse_value) != TYPE_VECTOR3:
		return false
	var key_position: Vector3 = key_value
	var fuse_position: Vector3 = fuse_value

	if not _has_spawn(KEY_SPAWNS, str(layout.get("key_spawn_id", "")), key_position):
		return false
	if not _has_spawn(FUSE_SPAWNS, str(layout.get("fuse_spawn_id", "")), fuse_position):
		return false
	if key_position.distance_to(fuse_position) < 3.0:
		return false
	return true

static func choose_random_layout() -> Dictionary:
	var valid_layouts: Array[Dictionary] = []
	for layout in get_layouts():
		if is_solvable(layout):
			valid_layouts.append(layout)

	if valid_layouts.is_empty():
		return {}

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var selected_index: int = rng.randi_range(0, valid_layouts.size() - 1)
	return valid_layouts[selected_index].duplicate(true)
