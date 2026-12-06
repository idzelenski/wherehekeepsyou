extends RefCounted
## Curated spawn points for the main puzzle and optional archive wing.
## Dependency chain: key -> storage -> fuse + pass -> archive -> archive fuse -> vault.

const KEY_SPAWNS: Array[Dictionary] = [
	{"id": "entry_console", "position": Vector3(0.0, 1.0, 18.0)},
	{"id": "foyer_corner", "position": Vector3(-0.9, 1.0, 15.5)},
	{"id": "main_hall_runner", "position": Vector3(0.9, 1.0, 9.0)}
]
const FUSE_SPAWNS: Array[Dictionary] = [
	{"id": "store_shelf", "position": Vector3(-16.0, 1.0, -9.0)},
	{"id": "store_crates", "position": Vector3(-6.0, 1.0, -9.5)},
	{"id": "store_back_corner", "position": Vector3(-17.0, 1.0, -5.5)}
]
const ARCHIVE_PASS_SPAWNS: Array[Dictionary] = [
	{"id": "store_desk", "position": Vector3(-7.0, 1.0, -10.0)},
	{"id": "store_back_shelf", "position": Vector3(-17.0, 1.0, -10.0)},
	{"id": "store_side_table", "position": Vector3(-6.0, 1.0, -5.5)}
]
const ARCHIVE_FUSE_SPAWNS: Array[Dictionary] = [
	{"id": "archive_front_desk", "position": Vector3(8.0, 1.0, -9.0)},
	{"id": "archive_front_corner", "position": Vector3(5.5, 1.0, -5.5)},
	{"id": "archive_shelf", "position": Vector3(12.0, 1.0, -10.5)}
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
