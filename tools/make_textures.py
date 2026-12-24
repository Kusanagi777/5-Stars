"""Shrinks the surface textures in use to 512 px and greys them.

Run with the three unpacked texture packs from Jacob's Assets folder:

    python3 tools/make_textures.py <painterly dir> <tiled surfaces dir> <bricks dir>

Each texture is partly drained of colour and brought to mid grey on average,
so that the shaders can multiply it over the game's own colours and only
gain detail.
"""
import sys

from PIL import Image, ImageEnhance, ImageStat

OUT = "assets/textures"


def main(painterly: str, tiled: str, bricks: str) -> None:
    def flat(name: str) -> str:
        return f"{painterly}/{name}.png"

    def tile(name: str) -> str:
        return f"{tiled}/{name}/{name}_BaseColor.png"

    def brick(name: str) -> str:
        return f"{bricks}/{name}/{name}_BaseColor.png"

    # name: (source, share of its colour kept)
    picks = {
        "wall_brick": (brick("BrickWall (4)"), 0.8),
        "wall_brick_red": (brick("BrickWall (7)"), 0.8),
        "wall_plaster": (flat("PlasterDamaged"), 0.25),
        "wall_concrete": (flat("GreyCement"), 0.2),
        "wall_tiles": (tile("WhiteMarbleTiles  (1)"), 0.3),
        "wall_stone": (tile("WallTiles (1)"), 0.3),
        "roof": (tile("TiledSurfaces (21)"), 0.3),
        "floor_wood": (tile("TiledSurfaces (22)"), 0.7),
        "floor_tiles": (tile("WhiteMarbleTiles  (3)"), 0.3),
        "floor_stone": (tile("WallTiles (2)"), 0.3),
        "floor_carpet": (flat("Woven Tribal Carpet Pattern"), 0.9),
        "grass": (flat("Patchy Grass Details"), 0.5),
        "rock": (flat("BrokenWallC"), 0.3),
        "paving": (tile("TiledSurfaces (19)"), 0.2),
    }
    for name, (source, colour) in picks.items():
        image = Image.open(source).convert("RGB").resize((512, 512), Image.LANCZOS)
        image = ImageEnhance.Color(image).enhance(colour)
        gain = 127.5 / max(sum(ImageStat.Stat(image).mean) / 3, 1.0)
        image = image.point(lambda value: min(255, int(value * gain)))
        image.save(f"{OUT}/{name}.png")


if __name__ == "__main__":
    main(*sys.argv[1:4])
