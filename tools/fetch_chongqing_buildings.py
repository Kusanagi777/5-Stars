"""Downloads real building footprints for central Chongqing from Overture Maps
(open data on Amazon S3) and writes them, in game metres, to
tools/data/chongqing_buildings.json.gz for tools/make_chongqing.py.

Each entry is [height in metres or 0, floors or 0, [x, z, x, z, ...]].

Run: python3 tools/fetch_chongqing_buildings.py
Needs pyarrow and shapely.
"""
import gzip
import json
import math
import os

import pyarrow.compute as pc
import pyarrow.dataset as ds
import pyarrow.fs as fs
import shapely

RELEASE = "2026-12-16.0"
ZOOM, UPSCALE = 13, 2
WEST, EAST, NORTH, SOUTH = 106.4725, 106.6088, 29.5935, 29.5335
ORIGIN_LON, ORIGIN_LAT = 106.5770, 29.5590
CELL = 156543.03392 * math.cos(math.radians(ORIGIN_LAT)) / 2 ** ZOOM / UPSCALE
SMALLEST = 30.0     # square metres


def tile_xy(lon, lat):
    n = 2 ** ZOOM
    return (lon + 180) / 360 * n, (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n


def main() -> None:
    options = {"anonymous": True, "region": "us-west-2"}
    if "HTTPS_PROXY" in os.environ:
        options["proxy_options"] = os.environ["HTTPS_PROXY"]
    bundle = os.path.expanduser("~/.ccr/ca-bundle.crt")
    if os.path.exists(bundle):
        options["tls_ca_file_path"] = bundle
    data = ds.dataset(f"overturemaps-us-west-2/release/{RELEASE}/theme=buildings/type=building/",
        filesystem=fs.S3FileSystem(**options), format="parquet")
    box = lambda key: pc.field("bbox", key)
    table = data.to_table(columns=["geometry", "height", "num_floors"],
        filter=(box("xmin") < EAST) & (box("xmax") > WEST) & (box("ymin") < NORTH) & (box("ymax") > SOUTH))
    ox, oy = tile_xy(ORIGIN_LON, ORIGIN_LAT)
    scale = 256 * UPSCALE * CELL
    out = []
    for row in table.to_pylist():
        shape = shapely.from_wkb(row["geometry"])
        parts = list(shape.geoms) if shape.geom_type == "MultiPolygon" else [shape]
        for part in parts:
            ring = []
            for lon, lat in part.exterior.coords:
                tx, ty = tile_xy(lon, lat)
                ring.append(((tx - ox) * scale, (ty - oy) * scale))
            polygon = shapely.Polygon(ring).simplify(0.8)
            if polygon.is_empty or polygon.geom_type != "Polygon" or polygon.area < SMALLEST:
                continue
            flat = [round(value, 1) for point in polygon.exterior.coords[:-1] for value in point]
            out.append([round(row["height"] or 0, 1), row["num_floors"] or 0, flat])
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "chongqing_buildings.json.gz")
    with gzip.open(path, "wt", compresslevel=9) as file:
        json.dump(out, file, separators=(",", ":"))
    print(len(out), "buildings,", os.path.getsize(path), "bytes")


if __name__ == "__main__":
    main()
