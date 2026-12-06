extends RefCounted
## Curated spawn points for the main puzzle and optional archive wing.
## Dependency chain: key -> storage -> fuse + pass -> archive -> archive fuse -> vault.

const KEY_SPAWNS: Array[Dictionary] = [
	{"id": "lobby_desk", "position": Vector3(1.0, 1.35, 6.0)},
	{"id": "lobby_corner", "position": Vector3(-1.35, 1.0, 3.8)},
	{"id": "central_corridor", "position": Vector3(1.45, 1.0, -1.5)}
]
const FUSE_SPAWNS: Array[Dictionary] = [
	{"id": "storage_center", "position": Vector3(-6.4, 1.0, -4.2)},
	{"id": "storage_crate_side", "position": Vector3(-4.15, 1.0, -5.0)},
	{"id": "storage_southwest", "position": Vector3(-7.1, 1.0, -3.2)}
]
const ARCHIVE_PASS_SPAWNS: Array[Dictionary] = [
	{"id": "storage_door_side", "position": Vector3(-4.2, 1.0, -3.2)},
	{"id": "storage_back_corner", "position": Vector3(-10.0, 1.0, -5.5)},
	{"id": "storage_west_south", "position": Vector3(-10.0, 1.0, -2.9)}
]
const ARCHIVE_FUSE_SPAWNS: Array[Dictionary] = [
	{"id": "archive_shelf_front", "position": Vector3(-8.7, 1.0, 1.4)},
	{"id": "archive_desk_side", "position": Vector3(-4.2, 1.0, 2.0)},
	{"id": "archive_center", "position": Vector3(-7.4, 1.0, 5.0)}
]

static func get_layouts() -> Array[Dictionary]:
	var layouts: Array[Dictionary] = []
	for key_spawn in KEY_SPAWNS:
		for fuse_spawn in FUSE_SPAWNS:
			for pass_spawn in ARCHIVE_PASS_SPAWNS:
				for archive_fuse_spawn in ARCHIVE_FUSE_SPAWNS:
					var layout_id := "%s__%s__%s__%s" % [str(key_spawn["id"]), str(fuse_spawn["id"]), str(pass_spawn["id"]), str(archive_fuse_spawn["id"])]
					layouts.append({
						"id": layout_id,
						"key_spawn_id": str(key_spawn["id"]),
						"key_position": key_spawn["position"],
						"key_zone": "starting_area",
						"fuse_spawn_id": str(fuse_spawn["id"]),
						"fuse_position": fuse_spawn["position"],
						"fuse_zone": "locked_storage",
						"pass_spawn_id": str(pass_spawn["id"]),
						"archive_pass_position": pass_spawn["position"],
						"pass_zone": "locked_storage",
						"archive_fuse_spawn_id": str(archive_fuse_spawn["id"]),
						"archive_fuse_position": archive_fuse_spawn["position"],
						"archive_fuse_zone": "archive_front_room",
						"key_door_required_item": "key",
						"archive_door_required_item": "archive_pass",
						"archive_vault_required_item": "archive_fuse"
					})
	return layouts

static func _has_spawn(spawns: Array[Dictionary], spawn_id: String, position: Vector3) -> bool:
	for spawn in spawns:
		if str(spawn.get("id", "")) == spawn_id and spawn.get("position", Vector3.ZERO) == position:
			return true
	return false

static func is_solvable(layout: Dictionary) -> bool:
	if str(layout.get("key_zone", "")) != "starting_area" or str(layout.get("fuse_zone", "")) != "locked_storage":
		return false
	if str(layout.get("pass_zone", "")) != "locked_storage" or str(layout.get("archive_fuse_zone", "")) != "archive_front_room":
		return false
	if str(layout.get("key_door_required_item", "")) != "key":
		return false
	if str(layout.get("archive_door_required_item", "")) != "archive_pass":
		return false
	if str(layout.get("archive_vault_required_item", "")) != "archive_fuse":
		return false

	var key_value: Variant = layout.get("key_position")
	var fuse_value: Variant = layout.get("fuse_position")
	var pass_value: Variant = layout.get("archive_pass_position")
	var archive_fuse_value: Variant = layout.get("archive_fuse_position")
	if typeof(key_value) != TYPE_VECTOR3 or typeof(fuse_value) != TYPE_VECTOR3:
		return false
	if typeof(pass_value) != TYPE_VECTOR3 or typeof(archive_fuse_value) != TYPE_VECTOR3:
		return false

	var key_position: Vector3 = key_value
	var fuse_position: Vector3 = fuse_value
	var pass_position: Vector3 = pass_value
	var archive_fuse_position: Vector3 = archive_fuse_value
	if not _has_spawn(KEY_SPAWNS, str(layout.get("key_spawn_id", "")), key_position):
		return false
	if not _has_spawn(FUSE_SPAWNS, str(layout.get("fuse_spawn_id", "")), fuse_position):
		return false
	if not _has_spawn(ARCHIVE_PASS_SPAWNS, str(layout.get("pass_spawn_id", "")), pass_position):
		return false
	if not _has_spawn(ARCHIVE_FUSE_SPAWNS, str(layout.get("archive_fuse_spawn_id", "")), archive_fuse_position):
		return false
	if key_position.distance_to(fuse_position) < 3.0 or pass_position.distance_to(fuse_position) < 1.2:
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
	return valid_layouts[rng.randi_range(0, valid_layouts.size() - 1)].duplicate(true)
