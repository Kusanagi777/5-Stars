"""Builds the clothes masks for the character bodies in assets/people.

The Universal Base Characters come undressed. Each vertex is weighted to the
bones that move it, so the bones say which part of the body a patch of skin
texture belongs to. This paints that into a mask the same shape as the skin
texture: red for the shirt (torso and upper arms), green for trousers, blue
for shoes, alpha for forearms (long sleeves). The character shader colours
the skin texture through the mask.

Run from the project folder:  python3 tools/make_clothes_masks.py
Needs numpy and Pillow.
"""
import base64, json, os, struct, sys
import numpy as np
from PIL import Image, ImageFilter

FOLDER = "assets/people"
SIZE = 512
GROUPS = {
    0: ("spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r"),
    1: ("pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r"),
    2: ("foot_l", "foot_r", "ball_l", "ball_r", "ball_leaf_l", "ball_leaf_r"),
    3: ("lowerarm_l", "lowerarm_r"),
}
TYPES = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
COUNTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def accessor(gltf, buffers, index):
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    kind, count = TYPES[acc["componentType"]], COUNTS[acc["type"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride") or struct.calcsize(kind) * count
    data = buffers[view["buffer"]]
    out = np.zeros((acc["count"], count), dtype=np.float64)
    for row in range(acc["count"]):
        out[row] = struct.unpack_from("<%d%s" % (count, kind), data, start + row * stride)
    if acc.get("normalized"):
        out /= {"B": 255.0, "H": 65535.0}[kind]
    return out


def build(name, body_material):
    gltf = json.load(open(os.path.join(FOLDER, name + ".gltf")))
    buffers = [open(os.path.join(FOLDER, b["uri"]), "rb").read() for b in gltf["buffers"]]
    joints = [gltf["nodes"][j]["name"] for j in gltf["skins"][0]["joints"]]
    mask = np.zeros((SIZE, SIZE, 4), dtype=np.float32)
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            if gltf["materials"][prim["material"]]["name"] != body_material:
                continue
            attrs = prim["attributes"]
            uv = accessor(gltf, buffers, attrs["TEXCOORD_0"]) * SIZE
            bones = accessor(gltf, buffers, attrs["JOINTS_0"]).astype(int)
            weights = accessor(gltf, buffers, attrs["WEIGHTS_0"])
            value = np.zeros((len(uv), 4))
            for channel, names in GROUPS.items():
                wanted = np.isin(np.array(joints)[bones], names)
                value[:, channel] = (weights * wanted).sum(axis=1)
            faces = accessor(gltf, buffers, prim["indices"]).astype(int).reshape(-1, 3)
            for a, b, c in faces:
                pa, pb, pc = uv[a], uv[b], uv[c]
                x0, x1 = int(max(min(pa[0], pb[0], pc[0]) - 1, 0)), int(min(max(pa[0], pb[0], pc[0]) + 2, SIZE))
                y0, y1 = int(max(min(pa[1], pb[1], pc[1]) - 1, 0)), int(min(max(pa[1], pb[1], pc[1]) + 2, SIZE))
                if x1 <= x0 or y1 <= y0:
                    continue
                xs, ys = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
                area = (pb[0] - pa[0]) * (pc[1] - pa[1]) - (pb[1] - pa[1]) * (pc[0] - pa[0])
                if abs(area) < 1e-9:
                    continue
                w1 = ((xs - pa[0]) * (pc[1] - pa[1]) - (ys - pa[1]) * (pc[0] - pa[0])) / area
                w2 = ((pb[0] - pa[0]) * (ys - pa[1]) - (pb[1] - pa[1]) * (xs - pa[0])) / area
                w0 = 1.0 - w1 - w2
                # A pixel of slack round each triangle keeps texture seams covered.
                slack = 1.5 / max(abs(area) ** 0.5, 1e-6)
                inside = (w0 >= -slack) & (w1 >= -slack) & (w2 >= -slack)
                pixel = (np.clip(w0, 0, 1)[..., None] * value[a] + np.clip(w1, 0, 1)[..., None] * value[b]
                         + np.clip(w2, 0, 1)[..., None] * value[c])
                region = mask[y0:y1, x0:x1]
                region[inside] = np.maximum(region[inside], pixel[inside].astype(np.float32))
    image = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8), "RGBA")
    image.save(os.path.join(FOLDER, name.replace("_FullBody", "") + "_Clothes.png"))
    print(name, "done")


if __name__ == "__main__":
    build("Superhero_Male_FullBody", "MI_Superhero_Male")
    build("Superhero_Female_FullBody", "MI_Superhero_Female")
