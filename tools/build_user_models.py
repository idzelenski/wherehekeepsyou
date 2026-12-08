#!/usr/bin/env python3
"""Prepare the user's supplied GLB assets for Where He Keeps You.

Only resizes/re-encodes textures already embedded in the supplied GLBs;
no textures or visual details are authored here. The antagonist receives a
simple humanoid skin and four animation clips because the source GLB has no rig.
"""
from __future__ import annotations

import argparse
import io
import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image

GLB_MAGIC = b"glTF"
JSON_CHUNK = 0x4E4F534A
BIN_CHUNK = 0x004E4942


def align4(data: bytearray) -> None:
    while len(data) % 4:
        data.append(0)


def parse_glb(path: Path):
    blob = path.read_bytes()
    if len(blob) < 20:
        raise ValueError(f"Too short to be a GLB: {path}")
    magic, version, total = struct.unpack_from("<4sII", blob, 0)
    if magic != GLB_MAGIC or version != 2 or total != len(blob):
        raise ValueError(f"Invalid GLB header: {path}")
    offset = 12
    document = None
    binary = None
    while offset < total:
        length, chunk_type = struct.unpack_from("<II", blob, offset)
        offset += 8
        chunk = blob[offset:offset + length]
        offset += length
        if chunk_type == JSON_CHUNK:
            document = json.loads(chunk.decode("utf-8").rstrip("\x00 "))
        elif chunk_type == BIN_CHUNK:
            binary = bytearray(chunk)
    if document is None or binary is None:
        raise ValueError(f"Missing JSON or BIN chunk: {path}")
    return document, binary


def encode_glb(document, binary: bytearray, path: Path) -> None:
    document.setdefault("buffers", [{}])[0]["byteLength"] = len(binary)
    json_bytes = json.dumps(document, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    while len(json_bytes) % 4:
        json_bytes += b" "
    align4(binary)
    total = 12 + 8 + len(json_bytes) + 8 + len(binary)
    output = bytearray(struct.pack("<4sII", GLB_MAGIC, 2, total))
    output.extend(struct.pack("<II", len(json_bytes), JSON_CHUNK))
    output.extend(json_bytes)
    output.extend(struct.pack("<II", len(binary), BIN_CHUNK))
    output.extend(binary)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(output)


def _encode_embedded_image(source: bytes, max_dimension: int, quality: int = 88) -> bytes:
    with Image.open(io.BytesIO(source)) as im:
        im.load()
        if max(im.size) > max_dimension:
            ratio = max_dimension / float(max(im.size))
            size = (max(1, round(im.width * ratio)), max(1, round(im.height * ratio)))
            im = im.resize(size, Image.Resampling.LANCZOS)
        if im.mode not in ("RGB", "L"):
            im = im.convert("RGB")
        target = io.BytesIO()
        im.save(target, format="JPEG", quality=quality, optimize=True, progressive=False, subsampling=0)
        return target.getvalue()


def _cluster_mesh(positions: np.ndarray, uvs: np.ndarray, normals: np.ndarray,
                  indices: np.ndarray, target_vertices: int):
    """Fast deterministic vertex clustering, retaining UV seams and texture coordinates."""
    vertex_count = len(positions)
    if vertex_count <= target_vertices:
        return positions, uvs, normals, indices.astype(np.uint32, copy=False)

    extent = np.max(positions, axis=0) - np.min(positions, axis=0)
    scale = float(np.max(extent))
    cell = max(scale / 240.0, scale / 1800.0)
    origin = np.min(positions, axis=0)
    while True:
        pos_keys = np.floor((positions - origin) / cell).astype(np.int64)
        pos_keys = np.clip(pos_keys, 0, 32767).astype(np.uint64)
        uv_keys = np.floor(np.clip(uvs, 0.0, 1.0) * 255.0).astype(np.uint64)
        packed = (pos_keys[:, 0] << 46) | (pos_keys[:, 1] << 31) | (pos_keys[:, 2] << 16) | (uv_keys[:, 0] << 8) | uv_keys[:, 1]
        unique_keys, inverse = np.unique(packed, return_inverse=True)
        if len(unique_keys) <= target_vertices * 1.08 or cell >= scale / 12.0:
            break
        cell *= 1.15

    groups = len(unique_keys)
    counts = np.bincount(inverse, minlength=groups).astype(np.float32)
    new_positions = np.empty((groups, 3), dtype=np.float32)
    new_uvs = np.empty((groups, 2), dtype=np.float32)
    new_normals = np.empty((groups, 3), dtype=np.float32)
    for component in range(3):
        new_positions[:, component] = np.bincount(inverse, weights=positions[:, component], minlength=groups) / counts
        new_normals[:, component] = np.bincount(inverse, weights=normals[:, component], minlength=groups) / counts
    for component in range(2):
        new_uvs[:, component] = np.bincount(inverse, weights=uvs[:, component], minlength=groups) / counts
    lengths = np.linalg.norm(new_normals, axis=1)
    new_normals /= np.maximum(lengths[:, None], 1e-8)

    mapped = inverse[indices.reshape(-1, 3)].astype(np.uint32)
    nondegenerate = (mapped[:, 0] != mapped[:, 1]) & (mapped[:, 1] != mapped[:, 2]) & (mapped[:, 2] != mapped[:, 0])
    mapped = mapped[nondegenerate]
    if len(mapped) == 0:
        raise ValueError("Mesh simplification removed all triangles")
    canonical = np.sort(mapped, axis=1)
    _, first = np.unique(canonical, axis=0, return_index=True)
    mapped = mapped[np.sort(first)]
    print(f"  geometry: {vertex_count:,} -> {groups:,} vertices; {len(indices)//3:,} -> {len(mapped):,} triangles")
    return new_positions, new_uvs, new_normals, mapped.reshape(-1).astype(np.uint32)


def optimise_geometry_and_textures(document, binary: bytearray, max_dimension: int,
                                   target_vertices: int | None = None) -> bytearray:
    primitive = document["meshes"][0]["primitives"][0]
    attrs = primitive["attributes"]
    accessor_ids = {
        "indices": int(primitive["indices"]),
        "POSITION": int(attrs["POSITION"]),
        "NORMAL": int(attrs["NORMAL"]),
        "TEXCOORD_0": int(attrs["TEXCOORD_0"]),
    }
    old_accessors = document["accessors"]
    positions = get_accessor_array(document, binary, accessor_ids["POSITION"], "<f4", 3).astype(np.float32)
    normals = get_accessor_array(document, binary, accessor_ids["NORMAL"], "<f4", 3).astype(np.float32)
    uvs = get_accessor_array(document, binary, accessor_ids["TEXCOORD_0"], "<f4", 2).astype(np.float32)
    indices_accessor = old_accessors[accessor_ids["indices"]]
    index_dtype = {5121: "u1", 5123: "<u2", 5125: "<u4"}[indices_accessor["componentType"]]
    indices = get_accessor_array(document, binary, accessor_ids["indices"], index_dtype, 1).reshape(-1).astype(np.uint32)

    if target_vertices:
        positions, uvs, normals, indices = _cluster_mesh(positions, uvs, normals, indices, target_vertices)
    else:
        # Hunyuan meshes contain many duplicated vertices at UV/material seams.
        # Snap their positions to a shared 0.1 mm grid without merging UVs or
        # deleting triangles; this removes hairline cracks while preserving
        # the original silhouette and texture islands.
        positions = (np.round(positions * 10000.0) / 10000.0).astype(np.float32)

    views = document.get("bufferViews", [])
    image_replacements: dict[int, bytes] = {}
    for image in document.get("images", []):
        if "bufferView" not in image:
            continue
        view_idx = int(image["bufferView"])
        view = views[view_idx]
        start = int(view.get("byteOffset", 0))
        end = start + int(view["byteLength"])
        image_replacements[view_idx] = _encode_embedded_image(bytes(binary[start:end]), max_dimension)
        image["mimeType"] = "image/jpeg"

    geometry_view_indices = {int(old_accessors[idx]["bufferView"]) for idx in accessor_ids.values()}
    new_binary = bytearray()
    view_map: dict[int, int] = {}
    new_views = []
    for old_idx, old_view in enumerate(views):
        if old_idx in geometry_view_indices:
            continue
        while len(new_binary) % 4:
            new_binary.append(0)
        start = int(old_view.get("byteOffset", 0))
        end = start + int(old_view["byteLength"])
        payload = image_replacements.get(old_idx, bytes(binary[start:end]))
        new_view = dict(old_view)
        new_view["byteOffset"] = len(new_binary)
        new_view["byteLength"] = len(payload)
        view_map[old_idx] = len(new_views)
        new_views.append(new_view)
        new_binary.extend(payload)
    for accessor in old_accessors:
        old_view = int(accessor["bufferView"])
        if old_view in view_map:
            accessor["bufferView"] = view_map[old_view]
    for image in document.get("images", []):
        if "bufferView" in image:
            image["bufferView"] = view_map[int(image["bufferView"])]
    document["bufferViews"] = new_views

    def set_geometry_accessor(accessor_id: int, payload: bytes, component_type: int, count: int,
                              accessor_type: str, minimum=None, maximum=None, target: int = 34962):
        while len(new_binary) % 4:
            new_binary.append(0)
        view_index = len(document["bufferViews"])
        document["bufferViews"].append({"buffer": 0, "byteOffset": len(new_binary),
                                         "byteLength": len(payload), "target": target})
        new_binary.extend(payload)
        accessor = old_accessors[accessor_id]
        accessor.clear()
        accessor.update({"bufferView": view_index, "byteOffset": 0, "componentType": component_type,
                         "count": int(count), "type": accessor_type})
        if minimum is not None:
            accessor["min"] = [float(v) for v in minimum]
        if maximum is not None:
            accessor["max"] = [float(v) for v in maximum]

    set_geometry_accessor(accessor_ids["POSITION"], positions.astype("<f4").tobytes(), 5126,
                          len(positions), "VEC3", positions.min(axis=0), positions.max(axis=0))
    set_geometry_accessor(accessor_ids["NORMAL"], normals.astype("<f4").tobytes(), 5126,
                          len(normals), "VEC3", normals.min(axis=0), normals.max(axis=0))
    set_geometry_accessor(accessor_ids["TEXCOORD_0"], uvs.astype("<f4").tobytes(), 5126,
                          len(uvs), "VEC2", uvs.min(axis=0), uvs.max(axis=0))
    set_geometry_accessor(accessor_ids["indices"], indices.astype("<u4").tobytes(), 5125,
                          len(indices), "SCALAR", [int(indices.min())], [int(indices.max())], 34963)
    return new_binary


def append_buffer_view(document, binary: bytearray, payload: bytes, target: int | None = None) -> int:
    align4(binary)
    index = len(document.setdefault("bufferViews", []))
    view = {"buffer": 0, "byteOffset": len(binary), "byteLength": len(payload)}
    if target is not None:
        view["target"] = target
    document["bufferViews"].append(view)
    binary.extend(payload)
    return index


def add_accessor(document, view_index: int, component_type: int, count: int, accessor_type: str,
                 minimum=None, maximum=None, normalized: bool = False) -> int:
    accessor = {
        "bufferView": view_index,
        "byteOffset": 0,
        "componentType": component_type,
        "count": count,
        "type": accessor_type,
    }
    if minimum is not None:
        accessor["min"] = [float(x) for x in minimum]
    if maximum is not None:
        accessor["max"] = [float(x) for x in maximum]
    if normalized:
        accessor["normalized"] = True
    accessors = document.setdefault("accessors", [])
    accessors.append(accessor)
    return len(accessors) - 1


def get_accessor_array(document, binary: bytearray, accessor_index: int, dtype, components: int) -> np.ndarray:
    accessor = document["accessors"][accessor_index]
    view = document["bufferViews"][accessor["bufferView"]]
    offset = int(view.get("byteOffset", 0)) + int(accessor.get("byteOffset", 0))
    dtype = np.dtype(dtype)
    stride = int(view.get("byteStride", components * dtype.itemsize))
    return np.ndarray((int(accessor["count"]), components), dtype=dtype, buffer=binary,
                      offset=offset, strides=(stride, dtype.itemsize)).copy()


def point_segment_distance_sq(points: np.ndarray, start: np.ndarray, end: np.ndarray) -> np.ndarray:
    segment = end - start
    denom = float(np.dot(segment, segment))
    if denom < 1e-10:
        return np.sum((points - start) ** 2, axis=1)
    t = np.clip(((points - start) @ segment) / denom, 0.0, 1.0)
    closest = start + t[:, None] * segment
    return np.sum((points - closest) ** 2, axis=1)


def quaternion(axis: tuple[float, float, float], angle: float) -> list[float]:
    vector = np.array(axis, dtype=np.float64)
    vector /= max(float(np.linalg.norm(vector)), 1e-9)
    s = math.sin(angle * 0.5)
    return [float(vector[0] * s), float(vector[1] * s), float(vector[2] * s), float(math.cos(angle * 0.5))]


def build_antagonist_rig(document, binary: bytearray) -> bytearray:
    primitive = document["meshes"][0]["primitives"][0]
    attrs = primitive["attributes"]
    position_accessor = int(attrs["POSITION"])
    positions = get_accessor_array(document, binary, position_accessor, "<f4", 3).astype(np.float32)
    vertex_count = positions.shape[0]
    joints = [
        ("Hips", None, (0.0, 0.50, 0.0)),
        ("Spine", 0, (0.0, 0.67, 0.0)),
        ("Chest", 1, (0.0, 0.84, 0.0)),
        ("Neck", 2, (0.0, 0.98, 0.0)),
        ("Head", 3, (0.0, 1.09, 0.045)),
        ("LeftUpperArm", 2, (-0.11, 0.78, 0.0)),
        ("LeftLowerArm", 5, (-0.17, 0.52, 0.005)),
        ("LeftHand", 6, (-0.16, 0.31, 0.02)),
        ("RightUpperArm", 2, (0.11, 0.78, 0.0)),
        ("RightLowerArm", 8, (0.17, 0.52, 0.005)),
        ("RightHand", 9, (0.16, 0.31, 0.02)),
        ("LeftUpperLeg", 0, (-0.07, 0.49, 0.0)),
        ("LeftLowerLeg", 11, (-0.07, 0.27, 0.0)),
        ("LeftFoot", 12, (-0.07, 0.075, 0.035)),
        ("RightUpperLeg", 0, (0.07, 0.49, 0.0)),
        ("RightLowerLeg", 14, (0.07, 0.27, 0.0)),
        ("RightFoot", 15, (0.07, 0.075, 0.035)),
    ]
    points = [np.array(j[2], dtype=np.float32) for j in joints]
    segments: list[tuple[int, np.ndarray, np.ndarray]] = []
    for idx, (_, parent, point) in enumerate(joints):
        if parent is not None:
            segments.append((parent, points[parent], points[idx]))
    segments.extend([
        (4, points[4], points[4] + np.array((0.0, 0.07, 0.0), dtype=np.float32)),
        (7, points[7], points[7] + np.array((0.0, -0.055, 0.015), dtype=np.float32)),
        (10, points[10], points[10] + np.array((0.0, -0.055, 0.015), dtype=np.float32)),
        (13, points[13], points[13] + np.array((0.0, -0.015, 0.13), dtype=np.float32)),
        (16, points[16], points[16] + np.array((0.0, -0.015, 0.13), dtype=np.float32)),
    ])
    distances = np.empty((vertex_count, len(segments)), dtype=np.float32)
    for index, (_, start, end) in enumerate(segments):
        distances[:, index] = point_segment_distance_sq(positions, start, end)
    nearest = np.argpartition(distances, kth=3, axis=1)[:, :4]
    nearest_distances = np.take_along_axis(distances, nearest, axis=1)
    raw_weights = 1.0 / np.maximum(nearest_distances + 0.0016, 0.0016)
    raw_weights /= np.sum(raw_weights, axis=1, keepdims=True)
    segment_joint_indices = np.asarray([s[0] for s in segments], dtype=np.uint8)
    joint_indices = segment_joint_indices[nearest].astype(np.uint8)
    weights = raw_weights.astype(np.float32)

    joints_view = append_buffer_view(document, binary, joint_indices.tobytes(order="C"), 34962)
    weights_view = append_buffer_view(document, binary, weights.tobytes(order="C"), 34962)
    attrs["JOINTS_0"] = add_accessor(document, joints_view, 5121, vertex_count, "VEC4")
    attrs["WEIGHTS_0"] = add_accessor(document, weights_view, 5126, vertex_count, "VEC4")

    nodes = document.setdefault("nodes", [])
    armature_index = len(nodes)
    joint_node_start = armature_index + 1
    nodes.append({"name": "AntagonistArmature", "children": [joint_node_start]})
    child_lists: dict[int, list[int]] = {i: [] for i in range(len(joints))}
    for idx, (_, parent, _) in enumerate(joints):
        if parent is not None:
            child_lists[parent].append(joint_node_start + idx)
    for idx, (name, parent, position) in enumerate(joints):
        local_position = np.asarray(position, dtype=np.float32)
        if parent is not None:
            local_position = local_position - points[parent]
        node = {"name": name, "translation": [float(v) for v in local_position]}
        if child_lists[idx]:
            node["children"] = child_lists[idx]
        nodes.append(node)
    document["scenes"][document.get("scene", 0)]["nodes"].append(armature_index)
    nodes[0]["skin"] = 0

    inverse_bind = []
    for _, _, joint_pos in joints:
        mat = np.eye(4, dtype=np.float32)
        mat[:3, 3] = -np.asarray(joint_pos, dtype=np.float32)
        inverse_bind.extend(mat.flatten(order="F").tolist())
    ibm_view = append_buffer_view(document, binary, np.asarray(inverse_bind, dtype="<f4").tobytes(), 34962)
    ibm_accessor = add_accessor(document, ibm_view, 5126, len(joints), "MAT4")
    document.setdefault("skins", []).append({
        "name": "AntagonistHumanoidSkin",
        "inverseBindMatrices": ibm_accessor,
        "skeleton": joint_node_start,
        "joints": [joint_node_start + i for i in range(len(joints))],
    })

    animation_specs = {
        "Idle": np.linspace(0.0, 2.0, 9, dtype=np.float32),
        "Walk": np.linspace(0.0, 1.08, 9, dtype=np.float32),
        "Run": np.linspace(0.0, 0.72, 9, dtype=np.float32),
        "Attack": np.array([0.0, 0.16, 0.32, 0.48, 0.64, 0.80, 0.96, 1.12, 1.28], dtype=np.float32),
    }
    animations = document.setdefault("animations", [])

    def add_track(animation, times, joint_idx: int, rotations=None, translations=None):
        output_values = np.asarray(rotations if rotations is not None else translations, dtype="<f4")
        out_view = append_buffer_view(document, binary, output_values.tobytes(), 34962)
        out_type = "VEC4" if rotations is not None else "VEC3"
        out_accessor = add_accessor(document, out_view, 5126, len(times), out_type)
        animation["samplers"].append({"input": animation["_time_accessor"], "output": out_accessor, "interpolation": "LINEAR"})
        animation["channels"].append({
            "sampler": len(animation["samplers"]) - 1,
            "target": {"node": joint_node_start + joint_idx, "path": "rotation" if rotations is not None else "translation"},
        })

    for clip_name, times in animation_specs.items():
        anim = {"name": clip_name, "samplers": [], "channels": []}
        time_view = append_buffer_view(document, binary, times.astype("<f4").tobytes(), 34962)
        time_accessor = add_accessor(document, time_view, 5126, len(times), "SCALAR", [float(times.min())], [float(times.max())])
        anim["_time_accessor"] = time_accessor
        phase = np.linspace(0.0, 2.0 * math.pi, len(times), endpoint=True)
        if clip_name == "Idle":
            for joint_idx, amplitude, axis in [(2, 0.025, (0, 0, 1)), (3, 0.018, (0, 0, 1)), (4, 0.025, (0, 1, 0)), (5, 0.018, (0, 0, 1)), (8, -0.018, (0, 0, 1))]:
                values = [quaternion(axis, amplitude * math.sin(p)) for p in phase]
                add_track(anim, times, joint_idx, rotations=values)
        elif clip_name in ("Walk", "Run"):
            # A grounded alternating gait: legs move in opposition, knees bend
            # only during swing, toes lift before heel contact, and arms counter-swing.
            stride = 0.34 if clip_name == "Walk" else 0.54
            knee_max = 0.46 if clip_name == "Walk" else 0.66
            arm_swing = 0.25 if clip_name == "Walk" else 0.40
            left_thigh = [stride * math.sin(p) for p in phase]
            right_thigh = [-stride * math.sin(p) for p in phase]
            left_knee = [knee_max * max(0.0, math.sin(p + math.pi * 0.5)) for p in phase]
            right_knee = [knee_max * max(0.0, math.sin(p + math.pi * 1.5)) for p in phase]
            left_foot = [-0.16 * max(0.0, math.sin(p + math.pi * 0.5)) + 0.06 * math.sin(p) for p in phase]
            right_foot = [-0.16 * max(0.0, math.sin(p + math.pi * 1.5)) - 0.06 * math.sin(p) for p in phase]
            tracks = [
                (11, left_thigh, (1, 0, 0)), (14, right_thigh, (1, 0, 0)),
                (12, left_knee, (1, 0, 0)), (15, right_knee, (1, 0, 0)),
                (13, left_foot, (1, 0, 0)), (16, right_foot, (1, 0, 0)),
                (5, [-arm_swing * math.sin(p) for p in phase], (1, 0, 0)),
                (8, [arm_swing * math.sin(p) for p in phase], (1, 0, 0)),
                (6, [0.18 + 0.08 * math.sin(p + 0.4) for p in phase], (1, 0, 0)),
                (9, [0.18 - 0.08 * math.sin(p + 0.4) for p in phase], (1, 0, 0)),
                (2, [0.035 * math.sin(2.0 * p) for p in phase], (1, 0, 0)),
            ]
            for joint_idx, angles, axis in tracks:
                add_track(anim, times, joint_idx, rotations=[quaternion(axis, a) for a in angles])
            bob = 0.012 if clip_name == "Walk" else 0.021
            translations = [[0.0, 0.17 + bob * (0.5 - 0.5 * math.cos(2.0 * p)), 0.0] for p in phase]
            add_track(anim, times, 1, translations=translations)
        else:
            chest_angles = [0.0, -0.08, -0.22, -0.40, -0.24, -0.06, 0.10, 0.02, 0.0]
            for joint_idx, angles, axis in [
                (2, chest_angles, (1, 0, 0)),
                (8, [0.0, -0.18, -0.48, -0.88, -1.12, -0.62, -0.22, -0.04, 0.0], (1, 0, 0)),
                (9, [0.0, 0.08, 0.24, 0.48, 0.70, 0.32, 0.10, 0.02, 0.0], (1, 0, 0)),
                (10, [0.0, 0.04, 0.10, 0.16, 0.25, 0.08, 0.02, 0.0, 0.0], (0, 0, 1)),
                (5, [0.0, -0.12, -0.22, -0.34, -0.18, 0.04, 0.02, 0.0, 0.0], (1, 0, 0)),
                (6, [0.0, 0.10, 0.24, 0.34, 0.18, 0.06, 0.02, 0.0, 0.0], (1, 0, 0)),
                (4, [0.0, -0.02, -0.05, -0.08, 0.04, 0.10, 0.02, 0.0, 0.0], (1, 0, 0)),
            ]:
                add_track(anim, times, joint_idx, rotations=[quaternion(axis, a) for a in angles])
        del anim["_time_accessor"]
        animations.append(anim)
    return binary


def convert_asset(source: Path, destination: Path, max_texture_size: int, target_vertices: int | None = None, rig_antagonist: bool = False) -> None:
    document, binary = parse_glb(source)
    binary = optimise_geometry_and_textures(document, binary, max_texture_size, target_vertices)
    if rig_antagonist:
        binary = build_antagonist_rig(document, binary)
    encode_glb(document, binary, destination)
    print(f"{destination.name}: {destination.stat().st_size / 1024 / 1024:.2f} MiB")


def find_one(root: Path, pattern: str) -> Path:
    found = sorted(root.glob(pattern))
    if not found:
        raise FileNotFoundError(f"No file matching {pattern} under {root}")
    return found[0]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    source = args.source_root
    out = args.output
    out.mkdir(parents=True, exist_ok=True)
    items = [
        ("antagonist", "**/antagonist.glb", "user_antagonist.glb", 2048, None, True),
        ("antagonist_machete", "**/antagonist_machete.glb", "antagonist_machete.glb", 1536, None, False),
        ("player_prison_door", "**/player_prison_door.glb", "user_prison_door.glb", 2048, None, False),
        ("drawer_cabinet", "**/cabinet_body.glb", "user_drawer_cabinet_body.glb", 2048, None, False),
        ("drawer_cabinet", "**/drawer_01.glb", "user_drawer.glb", 1536, None, False),
        ("lockpick", "**/lockpick.glb", "user_lockpick.glb", 1024, None, False),
        ("prison_bed", "**/prison_bed.glb", "user_prison_bed.glb", 2048, None, False),
        ("single_door_wardrobe", "**/wardrobe_body.glb", "user_wardrobe_body.glb", 2048, None, False),
        ("single_door_wardrobe", "**/wardrobe_door.glb", "user_wardrobe_door.glb", 2048, None, False),
        ("sink", "**/sink.glb", "user_sink.glb", 2048, None, False),
        ("toilet", "**/toilet.glb", "user_toilet.glb", 2048, None, False),
    ]
    for folder, pattern, filename, max_size, vertex_budget, rig in items:
        convert_asset(find_one(source / folder, pattern), out / filename, max_size, vertex_budget, rig)


if __name__ == "__main__":
    main()
