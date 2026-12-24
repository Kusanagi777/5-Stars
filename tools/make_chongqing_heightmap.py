"""Builds the game's terrain from real elevation data for central Chongqing.

Downloads Terrarium elevation tiles (Mapzen/AWS open data, SRTM-derived) for
the Yuzhong peninsula, smooths out building noise, flattens the two rivers,
levels a pad for the hand-built city centre at Jiefangbei, and writes
assets/chongqing/height.png: height packed into red (high byte) and green
(low byte), one pixel per terrain vertex.

Run: python3 tools/make_chongqing_heightmap.py
Needs numpy, scipy and Pillow.
"""
import io
import math
import os
import ssl
import urllib.request

import numpy as np
from PIL import Image
from scipy import ndimage

ZOOM = 13
# Crop of the mosaic, in tile pixels: the peninsula and both far banks.
WEST, EAST, NORTH, SOUTH = 106.4725, 106.6088, 29.5935, 29.5335
# The hand-built city centre sits where Jiefangbei is.
ORIGIN_LON, ORIGIN_LAT = 106.5770, 29.5590
UPSCALE = 2
WATER_BELOW = 166.0     # metres above sea level: anything lower is river
RIVER_DEPTH = 5.0
# The hand-built map, in game metres around the origin, and how far the
# levelled pad takes to blend back into the real slope.
PAD_MIN, PAD_MAX, PAD_BLEND = -140.0, 225.0, 180.0
PAD_HEIGHT = -0.3
HEIGHT_OFFSET, HEIGHT_SCALE = 200.0, 64.0


def tile_xy(lon: float, lat: float) -> tuple[float, float]:
    n = 2 ** ZOOM
    x = (lon + 180) / 360 * n
    y = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n
    return x, y


def fetch() -> tuple[np.ndarray, int, int]:
    x0, y0 = tile_xy(WEST, NORTH)
    x1, y1 = tile_xy(EAST, SOUTH)
    xs = range(int(x0), int(x1) + 1)
    ys = range(int(y0), int(y1) + 1)
    bundle = os.path.expanduser("~/.ccr/ca-bundle.crt")
    context = ssl.create_default_context(cafile=bundle if os.path.exists(bundle) else None)
    opener = urllib.request.build_opener(urllib.request.HTTPSHandler(context=context))
    mosaic = np.zeros((len(ys) * 256, len(xs) * 256), np.float32)
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            url = f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{ZOOM}/{x}/{y}.png"
            pixels = np.asarray(Image.open(io.BytesIO(opener.open(url, timeout=40).read())).convert("RGB"), np.float32)
            mosaic[j * 256:(j + 1) * 256, i * 256:(i + 1) * 256] = pixels[..., 0] * 256 + pixels[..., 1] + pixels[..., 2] / 256 - 32768
    return mosaic, xs[0], ys[0]


def main() -> None:
    mosaic, tile_x, tile_y = fetch()
    x0, y0 = tile_xy(WEST, NORTH)
    x1, y1 = tile_xy(EAST, SOUTH)
    left, top = round((x0 - tile_x) * 256), round((y0 - tile_y) * 256)
    right, bottom = round((x1 - tile_x) * 256), round((y1 - tile_y) * 256)
    raw = mosaic[top:bottom, left:right]

    water = ndimage.binary_opening(raw < WATER_BELOW, iterations=1)
    labels, count = ndimage.label(water)
    sizes = ndimage.sum(water, labels, range(1, count + 1))
    water = np.isin(labels, [i + 1 for i, size in enumerate(sizes) if size > 400])

    land = ndimage.median_filter(raw, 5)
    land = ndimage.gaussian_filter(land, 1.2)
    land = np.maximum(land, WATER_BELOW + 1.0)
    # Banks slope into the river over a few pixels instead of dropping off.
    shore = np.clip(ndimage.distance_transform_edt(~water) / 3.0, 0, 1)
    height = np.where(water, WATER_BELOW - RIVER_DEPTH, WATER_BELOW - 1.0 + (land - WATER_BELOW + 1.0) * shore)
    height = ndimage.gaussian_filter(height, 0.7)
    height = ndimage.zoom(height, UPSCALE, order=3)

    metres_per_pixel = 156543.03392 * math.cos(math.radians(ORIGIN_LAT)) / 2 ** ZOOM / UPSCALE
    ox, oy = tile_xy(ORIGIN_LON, ORIGIN_LAT)
    origin_x = ((ox - tile_x) * 256 - left) * UPSCALE
    origin_y = ((oy - tile_y) * 256 - top) * UPSCALE
    # The centre's towers read as ground in the data, so take the level of
    # the streets around them rather than the height at the origin itself.
    reach = int((PAD_MAX - PAD_MIN + PAD_BLEND) / metres_per_pixel)
    around = height[int(origin_y) - reach:int(origin_y) + reach, int(origin_x) - reach:int(origin_x) + reach]
    base = float(np.percentile(around[around > WATER_BELOW + 5], 40))
    height -= base

    rows, columns = height.shape
    gx = (np.arange(columns) - origin_x) * metres_per_pixel
    gz = (np.arange(rows) - origin_y) * metres_per_pixel
    dx = np.maximum(np.maximum(PAD_MIN - gx, gx - PAD_MAX), 0)[None, :]
    dz = np.maximum(np.maximum(PAD_MIN - gz, gz - PAD_MAX), 0)[:, None]
    blend = np.clip(np.hypot(dx, dz) / PAD_BLEND, 0, 1)
    blend = blend * blend * (3 - 2 * blend)
    height = PAD_HEIGHT + (height - PAD_HEIGHT) * blend

    packed = np.clip(np.round((height + HEIGHT_OFFSET) * HEIGHT_SCALE), 0, 65535).astype(np.uint16)
    image = np.zeros((rows, columns, 3), np.uint8)
    image[..., 0] = packed >> 8
    image[..., 1] = packed & 255
    out = os.path.join(os.path.dirname(__file__), "..", "assets", "chongqing", "height.png")
    Image.fromarray(image).save(out)
    print(f"size {columns}x{rows}  metres_per_pixel {metres_per_pixel:.5f}")
    print(f"origin_pixel {origin_x:.2f} {origin_y:.2f}  sea_level_of_origin {base:.1f}")
    print(f"water_level {WATER_BELOW - 1.5 - base:.2f}  range {height.min():.1f} {height.max():.1f}")
    preview = np.clip((height - height.min()) / (height.max() - height.min()), 0, 1)
    Image.fromarray((preview * 255).astype(np.uint8)).save("/tmp/cq/preview.png")


if __name__ == "__main__":
    main()
