"""Cuts the clips the game uses out of Universal Animation Library 2.

The second library shares its skeleton with the first, so its clips play on
every body in the game. The full file has 43 clips; this keeps the ones in
CLIPS, trims the slow lead-in off those that need it, joins being knocked down to getting
up again, and holds the root bone still where the game itself does the
moving. The result goes in assets/people/animations_2.glb.

Run from the project folder:
  python3 tools/pick_animations.py path/to/UAL2_Standard.glb
The library: https://opengameart.org/content/universal-animation-library-2
Needs numpy.
"""
import json
import struct
import sys

import numpy as np

OUT = "assets/people/animations_2.glb"
# Clip in the library: name in the game, seconds to cut from its start, and
# whether to hold the root bone where it starts.
CLIPS = {
    "ClimbUp_1m_RM": ("Climb_Up", 0.0, True),
    "Hit_Knockback": ("Knocked_Down", 0.0, False),
    "Idle_TalkingPhone_Loop": ("Phone_Loop", 0.0, False),
    "Melee_Hook": ("Punch_Hook", 0.1, False),
    "OverhandThrow": ("Throw", 0.17, False),
    "Slide_Loop": ("Slide_Loop", 0.0, False),
    "Walk_Carry_Loop": ("Carry_Loop", 0.0, False),
}
# Clip that another one runs on into, and how much faster than made.
THEN = {"Hit_Knockback": ("LayToIdle", 1.5)}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
KINDS = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}


def main(path):
    with open(path, "rb") as file:
        data = file.read()
    size = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20:20 + size])
    blob = data[28 + size:]
    old_accessors, old_views = gltf["accessors"], gltf["bufferViews"]
    accessors, views, out = [], [], bytearray()

    def read(index):
        accessor = old_accessors[index]
        view = old_views[accessor["bufferView"]]
        kind, width = np.dtype(KINDS[accessor["componentType"]]), WIDTHS[accessor["type"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        assert view.get("byteStride", kind.itemsize * width) == kind.itemsize * width, "interleaved data"
        return np.frombuffer(blob, kind, accessor["count"] * width, start).reshape(-1, width)

    def write(index, values, bounds=False):
        """Stores `values` as a copy of accessor `index`; returns its number."""
        accessor = {key: value for key, value in old_accessors[index].items() if key != "byteOffset"}
        view = {"buffer": 0, "byteOffset": len(out), "byteLength": values.nbytes}
        if "target" in old_views[old_accessors[index]["bufferView"]]:
            view["target"] = old_views[old_accessors[index]["bufferView"]]["target"]
        accessor.update(bufferView=len(views), count=len(values))
        if bounds:
            accessor.update(min=values.min(0).tolist(), max=values.max(0).tolist())
        out.extend(values.tobytes())
        out.extend(b"\0" * (-len(out) % 4))
        views.append(view)
        accessors.append(accessor)
        return len(accessors) - 1

    for mesh in gltf["meshes"]:
        for primitive in mesh["primitives"]:
            primitive["attributes"] = {name: write(i, read(i)) for name, i in primitive["attributes"].items()}
            primitive["indices"] = write(primitive["indices"], read(primitive["indices"]))
    for skin in gltf["skins"]:
        skin["inverseBindMatrices"] = write(skin["inverseBindMatrices"], read(skin["inverseBindMatrices"]))

    root = next(i for i, node in enumerate(gltf["nodes"]) if node.get("name") == "root")
    library = {clip["name"]: clip for clip in gltf["animations"]}
    kept = []
    for clip in gltf["animations"]:
        if clip["name"] not in CLIPS:
            continue
        name, lead, still = CLIPS[clip["name"]]
        held = {channel["sampler"] for channel in clip["channels"] if still and channel["target"]["node"] == root}
        after = {}
        if clip["name"] in THEN:
            other, pace = THEN[clip["name"]]
            for channel in library[other]["channels"]:
                sampler = library[other]["samplers"][channel["sampler"]]
                after[channel["target"]["node"], channel["target"]["path"]] = (
                    read(sampler["input"]) / np.float32(pace), read(sampler["output"]))
        targets = {channel["sampler"]: (channel["target"]["node"], channel["target"]["path"]) for channel in clip["channels"]}
        for number, sampler in enumerate(clip["samplers"]):
            times, values = read(sampler["input"]), read(sampler["output"])
            keep = times[:, 0] >= lead - 1e-4
            times, values = times[keep] - times[keep][0], values[keep]
            if after:
                more, poses = after[targets[number]]
                times = np.concatenate([times, times[-1] + np.float32(0.1) + more])
                values = np.concatenate([values, poses])
            if number in held:
                values = np.repeat(values[:1], len(values), 0)
            sampler["input"] = write(sampler["input"], times, True)
            sampler["output"] = write(sampler["output"], values)
        clip["name"] = name
        kept.append(clip)
    assert len(kept) == len(CLIPS), "the library is missing clips"

    gltf.update(animations=kept, accessors=accessors, bufferViews=views, buffers=[{"byteLength": len(out)}])
    text = json.dumps(gltf, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(OUT, "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out)))
        file.write(struct.pack("<I4s", len(text), b"JSON") + text)
        file.write(struct.pack("<I4s", len(out), b"BIN\0") + out)
    print(f"{OUT}: {len(kept)} clips, {(28 + len(text) + len(out)) // 1024} KB")


if __name__ == "__main__":
    main(sys.argv[1])
