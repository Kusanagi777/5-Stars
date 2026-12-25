"""Builds the game's land and streets from real data for central Chongqing.

Land: Terrarium elevation tiles (Mapzen/AWS open data, SRTM-derived) for the
Yuzhong peninsula, smoothed to take out building noise, with the two rivers
flattened and a level pad for the hand-built city centre at Jiefangbei.

Streets: OpenStreetMap roads (tools/data/chongqing_streets.json.gz, via
Overture Maps). Every drivable road gets a height at each point: on the
ground it follows the land, smoothed; on a bridge it runs straight between
its ends, lifted over whatever it crosses; in a tunnel it runs straight
between its ends, sunk under whatever it crosses. The land is then cut and
filled to sit just under the ground roads. A tunnel with little land over it
becomes an open cutting; the rest is a bored tube. Footpaths and steps ride
on the land as it is.

Writes, in assets/chongqing/:
  height.png  height packed into red (high byte) and green (low byte), one
              pixel per terrain vertex; blue marks land holed for a tunnel mouth
  roads.png   where ground roads are, for colouring the land
  roads.bin   the road ribbons, grouped by terrain chunk
  buildings.bin  building outlines and heights, grouped by terrain chunk

Buildings: real footprints (tools/data/chongqing_buildings.json.gz, from
tools/fetch_chongqing_buildings.py), trimmed back from the roads. Few have a
recorded height, so the rest are guessed from footprint size and from how far
the elevation data stands above the smoothed land.

Run: python3 tools/make_chongqing.py
Needs numpy, scipy, shapely and Pillow. Elevation tiles are cached in /tmp.
"""
import gzip
import io
import json
import math
import os
import ssl
import struct
import urllib.request
from collections import defaultdict

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage, sparse
from scipy.sparse.linalg import cg
from scipy.sparse.linalg import spsolve

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "chongqing")

ZOOM = 13
WEST, EAST, NORTH, SOUTH = 106.4725, 106.6088, 29.5935, 29.5335
# The hand-built city centre sits where Jiefangbei is.
ORIGIN_LON, ORIGIN_LAT = 106.5770, 29.5590
UPSCALE = 2
WATER_BELOW = 173.0     # metres above sea level: anything lower is river
WATER_SURFACE = 168.0
RIVER_BED = 163.0
SMALLEST_ISLAND = 700   # source pixels; smaller land inside a river is noise
# The levelled pad for the hand-built map, in game metres around the origin,
# and how far it takes to blend back into the real slope.
PAD_MIN, PAD_MAX, PAD_BLEND = -140.0, 225.0, 180.0
PAD_HEIGHT = -0.05
# The hand-built map's own ground. Real roads stop at its edge.
SLAB_MIN, SLAB_MAX = -128.0, 212.0
# A ring road round the hand-built centre, on the level pad. The centre's
# own roads run out onto it, and every real street that used to stop short
# at the centre's edge now ends on it.
RING_MIN, RING_MAX = -134.0, 218.0
RING_CLASS = "secondary"
RING_CLEAR = 30.0
RING_BESIDE = 16.0      # streets this close to the ring are held level with it
RING_HEIGHT = 0.03      # just proud of the centre's own roads, which are at 0
HEIGHT_OFFSET, HEIGHT_SCALE = 200.0, 64.0

CHUNK_CELLS = 32
ROAD_STEP = 10.0        # metres between road points at most
# Full widths in metres: (two-way, one-way).
WIDTHS = {
    "motorway": (20.0, 12.0), "trunk": (18.0, 11.0), "primary": (16.0, 10.0),
    "secondary": (12.0, 8.0), "tertiary": (9.0, 7.0), "residential": (7.0, 6.0),
    "unclassified": (7.0, 6.0), "living_street": (6.0, 5.0), "service": (5.0, 4.5),
    "pedestrian": (5.0, 5.0), "footway": (2.6, 2.6), "path": (2.2, 2.2), "steps": (3.0, 3.0),
}
FOOT = ("pedestrian", "footway", "path", "steps")
FOOT_PULL = 0.4         # footpaths hug the land more closely than roads
TUBE_HEIGHT = 5.5       # inside height of a road tunnel
TUBE_COVER = 6.5        # a tunnel with less land than this over it is an open cutting
SHORTEST_TUBE = 3       # road points
CLASSES = list(WIDTHS)
LINK_WIDTH = 6.5
GROUND_PULL = 0.02      # how hard a ground road is held to the land; lower is smoother
CLEARANCE = 6.5         # metres a bridge keeps above a road it crosses
WATER_CLEARANCE = 9.0
CAUSEWAY = 2.5          # ground roads stay this far above the water
ROAD_BED = 0.35         # the land sits this far under a ground road
SHOULDER = 12.0         # level ground kept either side of a road's edge
UNDER_ROAD = 9.0       # the land is kept below a road this far past its edge
BANK = 22.0             # and the width of the slope back to the real land
FAR_CLASSES = ("motorway", "trunk", "primary")
SETTLE_NEAR = 60.0      # land this close to a road lies as a sheet between the roads
SETTLE_FAR = 260.0      # and beyond this it keeps the shape the elevation data gives it
SETTLE_HOLD = 0.05
SETTLE_CLEAR = 14.0     # bridges and bored tunnels keep their land this far to each side
ROAD_SETBACK = 2.5      # metres kept clear between a road's edge and a building
SMALLEST_BUILDING = 30.0
FAR_BUILDING = 30.0     # buildings this tall are drawn from any distance
BUILDING_SEED = 20261224


def tile_xy(lon: float, lat: float) -> tuple[float, float]:
    n = 2 ** ZOOM
    x = (lon + 180) / 360 * n
    y = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n
    return x, y


def fetch_elevation() -> tuple[np.ndarray, int, int]:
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
            cache = f"/tmp/terrarium_{ZOOM}_{x}_{y}.png"
            if not os.path.exists(cache):
                url = f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{ZOOM}/{x}/{y}.png"
                with open(cache, "wb") as file:
                    file.write(opener.open(url, timeout=40).read())
            pixels = np.asarray(Image.open(cache).convert("RGB"), np.float32)
            mosaic[j * 256:(j + 1) * 256, i * 256:(i + 1) * 256] = pixels[..., 0] * 256 + pixels[..., 1] + pixels[..., 2] / 256 - 32768
    return mosaic, xs[0], ys[0]


class Land:
    """The height grid and how game metres map onto it."""

    def __init__(self) -> None:
        mosaic, tile_x, tile_y = fetch_elevation()
        x0, y0 = tile_xy(WEST, NORTH)
        x1, y1 = tile_xy(EAST, SOUTH)
        left, top = round((x0 - tile_x) * 256), round((y0 - tile_y) * 256)
        right, bottom = round((x1 - tile_x) * 256), round((y1 - tile_y) * 256)
        raw = mosaic[top:bottom, left:right]

        # Rivers: low ground, with gaps closed and specks of land removed.
        water = ndimage.binary_closing(raw < WATER_BELOW, iterations=2)
        labels, count = ndimage.label(water)
        sizes = ndimage.sum(water, labels, range(1, count + 1))
        water = np.isin(labels, [i + 1 for i, size in enumerate(sizes) if size > 2000])
        labels, count = ndimage.label(~water)
        sizes = ndimage.sum(~water, labels, range(1, count + 1))
        water |= np.isin(labels, [i + 1 for i, size in enumerate(sizes) if size < SMALLEST_ISLAND])

        land = ndimage.gaussian_filter(ndimage.median_filter(raw, 5), 1.2)
        # What stands above the smoothed land is mostly buildings.
        self.above = np.where(water, 0.0, np.maximum(raw - land, 0.0))
        land = np.maximum(land, WATER_SURFACE + 2.0)
        # Banks slope into the river over a few pixels instead of dropping off.
        shore = np.clip(ndimage.distance_transform_edt(~water) / 3.0, 0, 1)
        height = np.where(water, RIVER_BED, WATER_SURFACE - 1.0 + (land - WATER_SURFACE + 1.0) * shore)
        height = ndimage.gaussian_filter(height, 0.7)
        height = ndimage.zoom(height, UPSCALE, order=3)

        self.cell = 156543.03392 * math.cos(math.radians(ORIGIN_LAT)) / 2 ** ZOOM / UPSCALE
        ox, oy = tile_xy(ORIGIN_LON, ORIGIN_LAT)
        self.origin_x = ((ox - tile_x) * 256 - left) * UPSCALE
        self.origin_y = ((oy - tile_y) * 256 - top) * UPSCALE
        # The centre's towers read as ground in the data, so take the level of
        # the streets around them rather than the height at the origin itself.
        reach = int((PAD_MAX - PAD_MIN + PAD_BLEND) / self.cell)
        around = height[int(self.origin_y) - reach:int(self.origin_y) + reach, int(self.origin_x) - reach:int(self.origin_x) + reach]
        self.sea_level = float(np.percentile(around[around > WATER_BELOW + 5], 40))
        height -= self.sea_level
        self.water_level = WATER_SURFACE - self.sea_level

        self.rows, self.columns = height.shape
        self.gx = (np.arange(self.columns) - self.origin_x) * self.cell
        self.gz = (np.arange(self.rows) - self.origin_y) * self.cell
        dx = np.maximum(np.maximum(PAD_MIN - self.gx, self.gx - PAD_MAX), 0)[None, :]
        dz = np.maximum(np.maximum(PAD_MIN - self.gz, self.gz - PAD_MAX), 0)[:, None]
        blend = np.clip(np.hypot(dx, dz) / PAD_BLEND, 0, 1)
        blend = blend * blend * (3 - 2 * blend)
        self.height = (PAD_HEIGHT + (height - PAD_HEIGHT) * blend).astype(np.float64)

    def at(self, x: np.ndarray, z: np.ndarray) -> np.ndarray:
        u = np.clip(x / self.cell + self.origin_x, 0, self.columns - 1.001)
        v = np.clip(z / self.cell + self.origin_y, 0, self.rows - 1.001)
        return ndimage.map_coordinates(self.height, [v, u], order=1)


    def standing(self, x: float, z: float) -> float:
        """How far the elevation data stands above the smoothed land here:
        a rough reading of how tall the buildings are."""
        column = int(np.clip((x / self.cell + self.origin_x) / UPSCALE, 0, self.above.shape[1] - 1))
        row = int(np.clip((z / self.cell + self.origin_y) / UPSCALE, 0, self.above.shape[0] - 1))
        return float(self.above[max(row - 1, 0):row + 2, max(column - 1, 0):column + 2].max())


def load_ways() -> list[dict]:
    with gzip.open(os.path.join(HERE, "data", "chongqing_streets.json.gz"), "rt") as file:
        data = json.load(file)
    ways = []
    for way in data["ways"]:
        if way["kind"] != "road" or way["class"] not in WIDTHS:
            continue
        if way.get("closed") or way.get("building") or way.get("indoor"):
            continue
        ways.append(way)
    return ways


class Network:
    """Every road point as a node, joined along the roads."""

    def __init__(self, ways: list[dict]) -> None:
        self.xz: list[tuple[float, float]] = []
        self.index: dict[tuple[float, float], int] = {}
        self.pieces: list[dict] = []    # class, width, bridge, level, nodes
        self.ring_joins: set[tuple[float, float]] = set()
        self.ring_nodes: set[int] = set()
        for way in ways:
            two_way, one_way = WIDTHS[way["class"]]
            width = one_way if way.get("oneway") else two_way
            if way.get("subclass") == "link":
                width = LINK_WIDTH
            run: list[int] = []
            previous = None
            # Streets on the ground join the ring where they cross it;
            # bridges and tunnels pass over or under and simply stop.
            joins = not way.get("bridge") and not way.get("tunnel")
            was_inside = False
            for point in way["points"]:
                # A bridge or tunnel is cut off well short, so its stub does
                # not hang over the ring or dip under it.
                clear = 0.0 if joins else RING_CLEAR
                inside = RING_MIN - clear < point[0] < RING_MAX + clear and RING_MIN - clear < point[1] < RING_MAX + clear
                if inside:
                    if previous is not None and joins:
                        run.append(self._ring_node(previous, point))
                    self._close(run, way, width)
                    run, previous = [], None
                    was_inside = point
                    continue
                if was_inside and joins:
                    run.append(self._ring_node(point, was_inside))
                was_inside = False
                if previous is not None:
                    steps = max(1, math.ceil(math.dist(previous, point) / ROAD_STEP))
                    for step in range(1, steps):
                        t = step / steps
                        run.append(self._node((previous[0] + (point[0] - previous[0]) * t, previous[1] + (point[1] - previous[1]) * t), False))
                run.append(self._node((point[0], point[1]), True))
                previous = point
            self._close(run, way, width)
        self._build_ring()
        self.on_ring = np.zeros(len(self.xz), bool)
        self.on_ring[list(self.ring_nodes)] = True
        self.xz_array = np.array(self.xz)

    def _ring_node(self, outside: tuple[float, float], inside: tuple[float, float]) -> int:
        """The node where a street from `outside` to `inside` meets the ring."""
        best = 1.0
        for axis in (0, 1):
            step = inside[axis] - outside[axis]
            for edge in (RING_MIN, RING_MAX):
                if step != 0.0:
                    t = (edge - outside[axis]) / step
                    other = outside[1 - axis] + (inside[1 - axis] - outside[1 - axis]) * t
                    if 0.0 <= t < best and RING_MIN - 1e-6 <= other <= RING_MAX + 1e-6:
                        best = t
        x = outside[0] + (inside[0] - outside[0]) * best
        z = outside[1] + (inside[1] - outside[1]) * best
        # Snapped onto the ring's own line, to the nearest half metre along it.
        on_x = min((RING_MIN, RING_MAX), key=lambda edge: abs(x - edge))
        on_z = min((RING_MIN, RING_MAX), key=lambda edge: abs(z - edge))
        if abs(x - on_x) <= abs(z - on_z):
            point = (on_x, min(max(round(z * 2) / 2, RING_MIN), RING_MAX))
        else:
            point = (min(max(round(x * 2) / 2, RING_MIN), RING_MAX), on_z)
        self.ring_joins.add(point)
        return self._node(point, True)

    def _build_ring(self) -> None:
        corners = [(RING_MIN, RING_MIN), (RING_MAX, RING_MIN), (RING_MAX, RING_MAX), (RING_MIN, RING_MAX)]
        two_way, _ = WIDTHS[RING_CLASS]
        for index, start in enumerate(corners):
            end = corners[(index + 1) % 4]
            axis = 0 if start[1] == end[1] else 1
            marks = {start[axis], end[axis]}
            marks.update(float(mark) for mark in np.arange(RING_MIN + ROAD_STEP, RING_MAX, ROAD_STEP))
            marks.update(point[axis] for point in self.ring_joins if point[1 - axis] == start[1 - axis])
            ordered = sorted(marks, reverse=start[axis] > end[axis])
            run = []
            for mark in ordered:
                point = (mark, start[1]) if axis == 0 else (start[0], mark)
                run.append(self._node(point, True))
            self.pieces.append({"class": RING_CLASS, "width": two_way, "bridge": False, "tunnel": False, "foot": False,
                "two_way": True, "level": 0, "nodes": run})
            self.ring_nodes.update(run)

    def _node(self, point: tuple[float, float], shared: bool) -> int:
        if shared and point in self.index:
            return self.index[point]
        self.xz.append(point)
        if shared:
            self.index[point] = len(self.xz) - 1
        return len(self.xz) - 1

    def _close(self, run: list[int], way: dict, width: float) -> None:
        if len(run) < 2:
            return
        foot = way["class"] in FOOT
        self.pieces.append({"class": way["class"], "width": width, "bridge": bool(way.get("bridge")),
            "tunnel": bool(way.get("tunnel")) and not foot and not way.get("bridge"), "foot": foot,
            "two_way": not way.get("oneway") and way.get("subclass") != "link",
            "level": max(way.get("level") or 0, 0), "nodes": run})


def solve_heights(net: Network, land: Land) -> np.ndarray:
    count = len(net.xz)
    ground = land.at(net.xz_array[:, 0], net.xz_array[:, 1])
    target = np.maximum(ground, land.water_level + CAUSEWAY)
    on_ground = np.zeros(count, bool)
    on_road = np.zeros(count, bool)
    in_tunnel = np.zeros(count, bool)
    rows, columns = [], []
    for piece in net.pieces:
        nodes = piece["nodes"]
        if piece["tunnel"]:
            in_tunnel[nodes] = True
        elif not piece["bridge"]:
            on_ground[nodes] = True
            if not piece["foot"]:
                on_road[nodes] = True
        rows += nodes[:-1]
        columns += nodes[1:]
    rows_a, columns_a = np.array(rows), np.array(columns)
    # Each link pulls its two ends level in proportion to how short it is,
    # so a road's slope changes evenly along it however its points are spaced.
    reach = np.linalg.norm(net.xz_array[rows_a] - net.xz_array[columns_a], axis=1)
    stiffness = ROAD_STEP / np.maximum(reach, 1.0)
    adjacency = sparse.coo_matrix((stiffness, (rows_a, columns_a)), shape=(count, count)).tocsr()
    adjacency = adjacency.maximum(adjacency.T).tocsr()
    laplacian = sparse.diags(np.asarray(adjacency.sum(axis=1)).ravel()) - adjacency

    crossings, unders = find_crossings(net)
    print(f"  {count} road points, {len(crossings)} bridges over roads, {len(unders)} tunnels under roads")
    in_air = ~on_ground & ~in_tunnel
    over_water = in_air & (ground < land.water_level)
    floor = np.where(in_air, np.where(over_water, land.water_level + WATER_CLEARANCE, ground + 0.5), -np.inf)
    pinned = np.full(count, np.nan)
    heights = target.copy()
    x, z = net.xz_array[:, 0], net.xz_array[:, 1]
    beyond = np.maximum(np.maximum(RING_MIN - x, x - RING_MAX), np.maximum(RING_MIN - z, z - RING_MAX))
    level_with_ring = net.on_ring | (on_ground & (beyond < RING_BESIDE))
    for round_number in range(8):
        pull = np.where(on_ground, np.where(on_road, GROUND_PULL, FOOT_PULL), 0.0)
        goal = target.copy()
        held = ~np.isnan(pinned)
        pull[held] = 2000.0
        goal[held] = pinned[held]
        # The ring stays dead level with the centre it runs round, and so
        # does any street that runs close alongside it.
        pull[level_with_ring] = 2000.0
        goal[level_with_ring] = RING_HEIGHT
        heights = spsolve((laplacian + sparse.diags(pull + 1e-9)).tocsc(), pull * goal + 1e-9 * target)
        need = floor.copy()
        for upper, lower in crossings:
            np.maximum.at(need, upper, heights[lower].max() + CLEARANCE)
        cap = np.full(count, np.inf)
        for lower, upper in unders:
            np.minimum.at(cap, lower, heights[upper].min() - CLEARANCE)
        cap[on_ground] = np.inf
        short = heights < need - 0.25
        tall = (heights > cap + 0.25) & ~short
        if not short.any() and not tall.any():
            break
        pinned[short] = np.fmax(pinned[short], need[short])
        pinned[tall] = np.fmin(pinned[tall], cap[tall])
        print(f"  round {round_number}: lifting {int(short.sum())} bridge points, sinking {int(tall.sum())} tunnel points")
    net.under_tunnel = np.zeros(count, bool)
    for lower, upper in unders:
        net.under_tunnel[upper] = True
    return heights


def find_crossings(net: Network) -> tuple[list, list]:
    """Two lists of (first segment's nodes, second segment's nodes): where a
    bridge passes over another road without joining it (bridge first), and
    where a tunnel passes under one (tunnel first)."""
    xz = net.xz_array
    grid = defaultdict(list)
    segments = []
    for piece_index, piece in enumerate(net.pieces):
        nodes = piece["nodes"]
        for a, b in zip(nodes[:-1], nodes[1:]):
            segments.append((a, b, piece_index))
            mid = (xz[a] + xz[b]) / 2
            grid[(int(mid[0] // 30), int(mid[1] // 30))].append(len(segments) - 1)

    def crosses(p, q, r, s) -> bool:
        def side(a, b, c):
            return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        return side(p, q, r) * side(p, q, s) < 0 and side(r, s, p) * side(r, s, q) < 0

    found = []
    unders = []
    for index, (a, b, piece_index) in enumerate(segments):
        piece = net.pieces[piece_index]
        if not piece["bridge"] and not piece["tunnel"]:
            continue
        mid = (xz[a] + xz[b]) / 2
        cx, cz = int(mid[0] // 30), int(mid[1] // 30)
        for gx in range(cx - 1, cx + 2):
            for gz in range(cz - 1, cz + 2):
                for other_index in grid.get((gx, gz), ()):
                    c, d, other_piece_index = segments[other_index]
                    if other_piece_index == piece_index or len({a, b, c, d}) < 4:
                        continue
                    other = net.pieces[other_piece_index]
                    if piece["tunnel"]:
                        if not other["tunnel"] and not other["bridge"] and crosses(xz[a], xz[b], xz[c], xz[d]):
                            unders.append(([a, b], [c, d]))
                        continue
                    if other["level"] > piece["level"] or (other["level"] == piece["level"] and other["bridge"]):
                        continue
                    if crosses(xz[a], xz[b], xz[c], xz[d]):
                        found.append(([a, b], [c, d]))
    return found, unders


def find_tubes(net: Network, heights: np.ndarray, land: Land) -> None:
    """Marks which points of each tunnel are bored through the hill. The rest
    of a tunnel, where there is too little land over it, is an open cutting."""
    natural = land.at(net.xz_array[:, 0], net.xz_array[:, 1])
    bored = 0.0
    for piece in net.pieces:
        nodes = np.array(piece["nodes"])
        tube = np.zeros(len(nodes), bool)
        if piece["tunnel"]:
            tube = natural[nodes] - heights[nodes] >= TUBE_COVER
            tube[0] = tube[-1] = False
            labels, count = ndimage.label(tube)
            for label in range(1, count + 1):
                if (labels == label).sum() < SHORTEST_TUBE:
                    tube[labels == label] = False
            if tube.any():
                steps = np.linalg.norm(np.diff(net.xz_array[nodes], axis=0), axis=1)
                bored += steps[tube[:-1] & tube[1:]].sum()
        piece["tube"] = tube
    print(f"  {bored / 1000:.1f} km of tunnel bored through hills")


def grade(net: Network, heights: np.ndarray, land: Land) -> None:
    """Cuts and fills the land so it lies just under every ground road."""
    nearest = np.full(land.height.shape, np.inf)
    bed = np.zeros(land.height.shape)
    flat = np.zeros(land.height.shape)
    # The lowest road bed over each cell: where roads at different heights
    # run side by side the land takes the lower, and the higher one stands
    # on its retaining wall.
    lowest = np.full(land.height.shape, np.inf)
    xz = net.xz_array
    for piece in net.pieces:
        if piece["bridge"] or piece["foot"]:
            continue
        cover = piece["width"] / 2 + UNDER_ROAD
        level = piece["width"] / 2 + SHOULDER
        reach = level + BANK
        nodes = piece["nodes"]
        for index, (a, b) in enumerate(zip(nodes[:-1], nodes[1:])):
            if piece["tube"][index] or piece["tube"][index + 1]:
                continue
            ax, az = xz[a]
            bx, bz = xz[b]
            c0 = max(int((min(ax, bx) - reach) / land.cell + land.origin_x), 0)
            c1 = min(int((max(ax, bx) + reach) / land.cell + land.origin_x) + 2, land.columns)
            r0 = max(int((min(az, bz) - reach) / land.cell + land.origin_y), 0)
            r1 = min(int((max(az, bz) + reach) / land.cell + land.origin_y) + 2, land.rows)
            if c0 >= c1 or r0 >= r1:
                continue
            px = land.gx[None, c0:c1] - ax
            pz = land.gz[r0:r1, None] - az
            dx, dz = bx - ax, bz - az
            raw_along = (px * dx + pz * dz) / max(dx * dx + dz * dz, 1e-6)
            beside = (raw_along > -0.02) & (raw_along < 1.02)
            along = np.clip(raw_along, 0, 1)
            distance = np.hypot(px - along * dx, pz - along * dz)
            window = (slice(r0, r1), slice(c0, c1))
            closer = distance - level < nearest[window] - flat[window]
            closer &= distance < reach
            nearest[window] = np.where(closer, distance, nearest[window])
            flat[window] = np.where(closer, level, flat[window])
            under = heights[a] + (heights[b] - heights[a]) * along - ROAD_BED
            bed[window] = np.where(closer, under, bed[window])
            lowest[window] = np.minimum(lowest[window], np.where(beside & (distance < cover), under, np.inf))
    blend = np.clip((nearest - flat) / BANK, 0, 1)
    blend = blend * blend * (3 - 2 * blend)
    touched = np.isfinite(nearest)
    land.height = np.where(touched, bed + (land.height - bed) * blend, land.height)
    land.height = np.minimum(land.height, lowest)
    settle(net, heights, land, touched & (nearest <= flat))
    land.height = np.minimum(land.height, lowest)

    # Just inside a tunnel mouth the cutting's slope would lie across the
    # tube. The land is holed there, and the tube gets a wide roof to stand on.
    land.holes = np.zeros(land.height.shape, bool)
    graded = land.at(xz[:, 0], xz[:, 1])
    for piece in net.pieces:
        nodes = np.array(piece["nodes"])
        piece["roofed"] = piece["tube"] & (graded[nodes] < heights[nodes] + TUBE_HEIGHT + 1.5)
        reach = piece["width"] / 2 + 3.0
        for node in nodes[piece["roofed"]]:
            x, z = xz[node]
            c0 = max(int((x - reach) / land.cell + land.origin_x), 0)
            c1 = min(int((x + reach) / land.cell + land.origin_x) + 2, land.columns)
            r0 = max(int((z - reach) / land.cell + land.origin_y), 0)
            r1 = min(int((z + reach) / land.cell + land.origin_y) + 2, land.rows)
            near = np.hypot(land.gx[None, c0:c1] - x, land.gz[r0:r1, None] - z) < reach
            land.holes[r0:r1, c0:c1] |= near


def settle(net: Network, heights: np.ndarray, land: Land, by_road: np.ndarray) -> None:
    """Lays the land between roads as a sheet stretched from one road to the
    next. The elevation data is lumpy in a built-up city (it reads towers as
    hills), which left streets in trenches and buildings half buried. Far
    from any road the land keeps its own shape."""
    rows, columns = land.height.shape
    before = land.height.copy()
    # Land that must stay as it is: beside a road, in or beside the rivers,
    # the old centre's pad, and over a bored tunnel, which needs its hill.
    fixed = by_road | (before < land.water_level + 1.0)
    dx = np.maximum(np.maximum(PAD_MIN - land.gx, land.gx - PAD_MAX), 0)[None, :]
    dz = np.maximum(np.maximum(PAD_MIN - land.gz, land.gz - PAD_MAX), 0)[:, None]
    fixed |= np.hypot(dx, dz) < PAD_BLEND
    # Under a bridge the land may be cut down but never filled in.
    no_fill = np.zeros(fixed.shape, bool)
    xz = net.xz_array
    for piece in net.pieces:
        nodes = np.array(piece["nodes"])
        if piece["bridge"]:
            marks, reach, target = nodes, piece["width"] / 2 + SETTLE_CLEAR, no_fill
        else:
            marks, reach, target = nodes[piece["tube"]], piece["width"] / 2 + SETTLE_CLEAR, fixed
        for node in marks:
            x, z = xz[node]
            c0 = max(int((x - reach) / land.cell + land.origin_x), 0)
            c1 = min(int((x + reach) / land.cell + land.origin_x) + 2, columns)
            r0 = max(int((z - reach) / land.cell + land.origin_y), 0)
            r1 = min(int((z + reach) / land.cell + land.origin_y) + 2, rows)
            target[r0:r1, c0:c1] |= np.hypot(land.gx[None, c0:c1] - x, land.gz[r0:r1, None] - z) < reach
    away = ndimage.distance_transform_edt(~by_road) * land.cell
    keep = np.clip((away - SETTLE_NEAR) / (SETTLE_FAR - SETTLE_NEAR), 0, 1) ** 2 * SETTLE_HOLD + 1e-4
    keep[fixed] = 1e4
    index = np.arange(rows * columns).reshape(rows, columns)
    pairs = [(index[:, :-1].ravel(), index[:, 1:].ravel()), (index[:-1, :].ravel(), index[1:, :].ravel())]
    a = np.concatenate([p[0] for p in pairs])
    b = np.concatenate([p[1] for p in pairs])
    links = sparse.coo_matrix((np.ones(a.size), (a, b)), shape=(rows * columns,) * 2).tocsr()
    links = links + links.T
    system = (sparse.diags(np.asarray(links.sum(axis=1)).ravel() + keep.ravel()) - links).tocsr()
    preconditioner = sparse.diags(1.0 / system.diagonal())
    sheet, _ = cg(system, keep.ravel() * before.ravel(), x0=before.ravel(), M=preconditioner, rtol=1e-6, maxiter=4000)
    sheet = sheet.reshape(rows, columns)
    land.height = np.where(fixed, before, np.where(no_fill, np.minimum(sheet, before), sheet))
    moved = np.abs(land.height - before)
    print(f"  land settled between roads: {(moved > 1).mean() * 100:.0f}% of it moved over 1 m, "
        f"{(moved > 5).mean() * 100:.0f}% over 5 m, most {moved.max():.0f} m")


GRAPH_CELL = 64.0       # metres: road points are filed by square for quick lookup


def write_graph(net: Network, heights: np.ndarray) -> None:
    """How the roads join, for traffic, police cars and people to follow.

    graph.bin: "CQG1", point count, arc count, square count, square size;
    then each point's x, y, z; each point's first arc (one more entry than
    points); each arc's far point; each arc's half width; each arc's flags
    (1 bridge, 2 tunnel, 4 two-way); then each square's column, row, first
    point and count. Points are sorted by square. A one-way street has arcs
    one way only.
    """
    arcs = defaultdict(list)
    for piece in net.pieces:
        if piece["foot"]:
            continue
        flags = (1 if piece["bridge"] else 0) | (2 if piece["tunnel"] else 0) | (4 if piece["two_way"] else 0)
        nodes = piece["nodes"]
        for a, b in zip(nodes[:-1], nodes[1:]):
            arcs[a].append((b, piece["width"] / 2, flags))
            if piece["two_way"]:
                arcs[b].append((a, piece["width"] / 2, flags))
            else:
                arcs.setdefault(b, arcs[b])
    used = np.array(sorted(arcs))
    xz = net.xz_array[used]
    cells = np.floor(xz / GRAPH_CELL).astype(int)
    order = np.lexsort((cells[:, 1], cells[:, 0]))
    used, xz, cells = used[order], xz[order], cells[order]
    renumber = {int(old): new for new, old in enumerate(used)}
    points = np.column_stack([xz[:, 0], heights[used], xz[:, 1]]).astype("<f4")
    first, far, widths, flag_bytes = [0], [], [], []
    for old in used:
        for target, half_width, flags in arcs[int(old)]:
            far.append(renumber[target])
            widths.append(half_width)
            flag_bytes.append(flags)
        first.append(len(far))
    squares = b""
    square_count = 0
    start = 0
    for index in range(1, len(cells) + 1):
        if index == len(cells) or (cells[index] != cells[start]).any():
            squares += struct.pack("<hhII", int(cells[start][0]), int(cells[start][1]), start, index - start)
            square_count += 1
            start = index
    with open(os.path.join(OUT, "graph.bin"), "wb") as file:
        file.write(b"CQG1" + struct.pack("<IIIf", len(used), len(far), square_count, GRAPH_CELL))
        file.write(points.tobytes())
        file.write(np.array(first, "<u4").tobytes())
        file.write(np.array(far, "<u4").tobytes())
        file.write(np.array(widths, "<f4").tobytes())
        file.write(np.array(flag_bytes, "u1").tobytes())
        file.write(squares)
    print(f"  graph.bin {len(used)} points, {len(far)} arcs, {square_count} squares")


def write_roads(net: Network, heights: np.ndarray, land: Land) -> None:
    xz = net.xz_array
    degree = np.zeros(len(net.xz), int)
    for piece in net.pieces:
        nodes = piece["nodes"]
        np.add.at(degree, nodes[1:-1], 2)
        np.add.at(degree, [nodes[0], nodes[-1]], 1)
    on_road = np.zeros(len(net.xz), bool)
    for piece in net.pieces:
        if not piece["foot"]:
            on_road[piece["nodes"]] = True
    chunks = defaultdict(list)
    far = []
    mask = Image.new("L", (land.columns * 2, land.rows * 2), 0)
    draw = ImageDraw.Draw(mask)
    for piece in net.pieces:
        nodes = np.array(piece["nodes"])
        points = xz[nodes]
        tangent = np.gradient(points, axis=0)
        tangent /= np.maximum(np.linalg.norm(tangent, axis=1, keepdims=True), 1e-6)
        across = np.column_stack([-tangent[:, 1], tangent[:, 0]])
        level = heights[nodes].copy()
        if piece["foot"] and not piece["bridge"]:
            # Footpaths are not graded into the land, so they ride on top of
            # it, except where they meet a road.
            edge = across * piece["width"] / 2
            top = np.maximum.reduce([land.at(points[:, 0], points[:, 1]),
                land.at(points[:, 0] + edge[:, 0], points[:, 1] + edge[:, 1]),
                land.at(points[:, 0] - edge[:, 0], points[:, 1] - edge[:, 1])]) + 0.05
            level = np.where(on_road[nodes], level, np.maximum(level, top))
        # Parapets, pavements and walls open up around junctions so joining
        # roads can get on, and where a tunnel passes underneath.
        joined = (degree[nodes] > 2) | net.under_tunnel[nodes]
        joined[0] |= degree[nodes[0]] > 1
        joined[-1] |= degree[nodes[-1]] > 1
        opened = ndimage.binary_dilation(joined, iterations=2 if piece["width"] < 12 else 3)
        marks = opened * 1.0 + piece["tube"] * 2.0 + piece["roofed"] * 4.0
        rows = np.column_stack([points[:, 0], level, points[:, 1], across[:, 0], across[:, 1], marks]).astype("<f4")
        flags = (1 if piece["bridge"] else 0) | (2 if piece["tunnel"] else 0) | (4 if piece["class"] == "steps" else 0) \
            | (8 if piece["foot"] else 0) | (16 if piece["two_way"] else 0)
        header = lambda count: struct.pack("<BBfH", CLASSES.index(piece["class"]), flags, piece["width"] / 2, count)
        if piece["bridge"] and piece["class"] in FAR_CLASSES and not piece["foot"]:
            thin = np.vstack([rows[:-1:3], rows[-1:]])
            far.append(header(len(thin)) + thin.tobytes())
        if not piece["bridge"] and not piece["tube"].any():
            pixels = [((x / land.cell + land.origin_x) * 2, (z / land.cell + land.origin_y) * 2) for x, z in points]
            draw.line(pixels, fill=255, width=max(2, round(piece["width"] / land.cell * 2)))
        mids = (points[:-1] + points[1:]) / 2
        keys = np.floor(np.column_stack([mids[:, 0] / land.cell + land.origin_x, mids[:, 1] / land.cell + land.origin_y]) / CHUNK_CELLS).astype(int)
        start = 0
        for index in range(1, len(keys) + 1):
            if index == len(keys) or (keys[index] != keys[start]).any():
                part = rows[start:index + 1]
                chunks[tuple(keys[start])].append(header(len(part)) + part.tobytes())
                start = index
    chunks[(32767, 32767)] = far
    table, body = b"", b""
    table_size = 8 + 12 * len(chunks)
    for (cx, cz), runs in sorted(chunks.items()):
        table += struct.pack("<hhII", cx, cz, table_size + len(body), len(runs))
        body += b"".join(runs)
    with open(os.path.join(OUT, "roads.bin"), "wb") as file:
        file.write(b"CQR1" + struct.pack("<I", len(chunks)) + table + body)
    mask.save(os.path.join(OUT, "roads.png"))
    print(f"  roads.bin {len(table) + len(body) + 8} bytes, {len(chunks) - 1} chunks with roads, {len(far)} far bridges")


def guess_height(area: float, standing: float, rng: np.random.Generator) -> float:
    """A height for a footprint with none recorded: by its size, the way
    Chongqing builds (small blocks low, mid-size footprints often towers),
    then corrected by what the elevation data shows standing there."""
    if area < 50:
        height = rng.uniform(4, 8)
    elif area < 200:
        height = rng.uniform(9, 21)
    elif area < 500:
        height = rng.uniform(18, 36) if rng.random() < 0.6 else rng.uniform(60, 110)
    elif area < 1500:
        height = rng.uniform(24, 45) if rng.random() < 0.5 else rng.uniform(80, 160)
    else:
        height = rng.uniform(15, 30) if rng.random() < 0.7 else rng.uniform(90, 200)
    if standing > 12:
        height = max(height, min(standing * 1.3, 250.0))
    elif standing < 4 and height > 40:
        height = rng.uniform(15, 30)
    return height


# Who occupies a building, in the order the game knows them by.
OCCUPANTS = ["flat", "corner_shop", "noodle_shop", "teahouse", "mahjong_parlour", "pawn_shop", "pharmacy",
    "net_cafe", "workshop", "office", "tower_lobby", "warehouse", "clinic", "bank"]
# Likely occupants by footprint: (largest area, [(occupant, weight), ...]).
OCCUPANTS_BY_SIZE = [
    (90, [("corner_shop", 4), ("noodle_shop", 4), ("flat", 5), ("pawn_shop", 1), ("mahjong_parlour", 2), ("teahouse", 1)]),
    (350, [("flat", 6), ("noodle_shop", 3), ("corner_shop", 3), ("teahouse", 2), ("mahjong_parlour", 2), ("pharmacy", 2),
        ("net_cafe", 2), ("workshop", 2), ("pawn_shop", 1), ("clinic", 1)]),
    (1200, [("flat", 4), ("office", 3), ("workshop", 2), ("net_cafe", 1), ("pharmacy", 1), ("clinic", 2), ("bank", 1), ("teahouse", 1)]),
    (1e9, [("warehouse", 4), ("office", 3), ("workshop", 2), ("bank", 1)]),
]
TOWER_FROM = 60.0
DOOR_WIDTH = 1.6
ROOM_INSET = 0.25
ROOM_DEPTHS = (10.0, 8.0, 6.5, 5.0)
WIDEST_ROOM = 12.0
HIGHEST_STEP = 0.45     # a room's floor may stand this far above the street outside
ENTERABLE_SHARE = 0.25


def pick_occupant(area: float, height: float, rng: np.random.Generator) -> str:
    if height >= TOWER_FROM:
        return "tower_lobby" if rng.random() < 0.7 else "office"
    for largest, choices in OCCUPANTS_BY_SIZE:
        if area < largest:
            names, weights = zip(*choices)
            return str(rng.choice(names, p=np.array(weights) / sum(weights)))
    return "flat"


def write_buildings(net: Network, heights: np.ndarray, land: Land) -> None:
    import shapely
    from shapely.geometry.polygon import orient
    from shapely.strtree import STRtree

    with gzip.open(os.path.join(HERE, "data", "chongqing_buildings.json.gz"), "rt") as file:
        footprints = json.load(file)
    roads = []
    for piece in net.pieces:
        # A bored tunnel is deep under the buildings; everything else clears them.
        labels, count = ndimage.label(~piece["tube"])
        for label in range(1, count + 1):
            where = np.flatnonzero(labels == label)
            where = np.arange(max(where[0] - 1, 0), min(where[-1] + 2, len(labels)))
            if len(where) < 2:
                continue
            line = shapely.LineString(net.xz_array[np.array(piece["nodes"])[where]])
            setback = 1.0 if piece["foot"] else ROAD_SETBACK
            roads.append(line.buffer(piece["width"] / 2 + setback, cap_style="flat", quad_segs=2))
    tree = STRtree(roads)
    slab = shapely.box(PAD_MIN, PAD_MIN, PAD_MAX, PAD_MAX)
    rng = np.random.default_rng(BUILDING_SEED)

    # First every building's outline and height, then, knowing its neighbours,
    # its door and whether there is a room behind it.
    built = []
    for known_height, floors, flat in footprints:
        shape = shapely.Polygon(np.array(flat).reshape(-1, 2))
        if not shape.is_valid:
            shape = shape.buffer(0)
        if shape.intersects(slab):
            continue
        near = tree.query(shape, predicate="intersects")
        if len(near):
            shape = shape.difference(shapely.union_all([roads[index] for index in near]))
        if shape.geom_type == "MultiPolygon":
            shape = max(shape.geoms, key=lambda part: part.area)
        if shape.is_empty or shape.geom_type != "Polygon" or shape.area < SMALLEST_BUILDING:
            continue
        shape = shapely.Polygon(shape.exterior).simplify(1.0)
        if shape.is_empty or shape.geom_type != "Polygon" or not shape.is_valid:
            continue
        shape = orient(shape, 1.0)
        ring = np.array(shape.exterior.coords[:-1])
        if len(ring) < 3 or len(ring) > 60:
            continue
        centre = shape.representative_point()
        if land.at(np.array([centre.x]), np.array([centre.y]))[0] < land.water_level + 1.0:
            continue
        height = known_height or floors * 3.2 or guess_height(shape.area, land.standing(centre.x, centre.y), rng)
        built.append({"shape": shape, "ring": ring, "centre": centre, "height": height})
    shapes = STRtree([entry["shape"] for entry in built])

    fits = 0
    for entry in built:
        shape, ring = entry["shape"], entry["ring"]
        entry["occupant"] = pick_occupant(shape.area, entry["height"], rng)
        entry["wealth"] = int(np.clip(rng.integers(0, 3) + (entry["height"] > 45) + (entry["occupant"] == "bank"), 0, 3))
        entry["tidy"] = bool(rng.random() < 0.35 + 0.15 * entry["wealth"])
        entry["door"] = 255
        entry["room"] = (0.0, 0.0, 0.0)
        # The door goes on the wall nearest a street, if it has room for one.
        best = None
        for edge in range(len(ring)):
            a, b = ring[edge], ring[(edge + 1) % len(ring)]
            length = float(np.linalg.norm(b - a))
            if length < 4.0:
                continue
            along = (b - a) / length
            out = np.array([along[1], -along[0]])
            middle = (a + b) / 2
            step = shapely.Point(middle + out * 1.5)
            if len(shapes.query(step, predicate="intersects")):
                continue
            to_street = roads[tree.nearest(step)].distance(step)
            if best is None or to_street < best[0]:
                best = (to_street, edge, length, along, out, middle)
        if best is None:
            continue
        to_street, edge, length, along, out, middle = best
        entry["door"] = edge
        outside = middle + out * 1.5
        street_level = land.at(np.array([outside[0]]), np.array([outside[1]]))[0]
        width = min(length - 1.0, WIDEST_ROOM)
        if width < 4.0 or to_street > 30.0:
            continue
        for depth in ROOM_DEPTHS:
            inward = -out
            corners = np.array([middle - along * width / 2 + inward * ROOM_INSET, middle + along * width / 2 + inward * ROOM_INSET,
                middle + along * width / 2 + inward * (depth + ROOM_INSET), middle - along * width / 2 + inward * (depth + ROOM_INSET)])
            if not shape.contains(shapely.Polygon(corners).buffer(0.2)):
                continue
            probes = np.vstack([corners, corners.mean(axis=0, keepdims=True), [outside]])
            floor = float(land.at(probes[:, 0], probes[:, 1]).max()) + 0.12
            if floor - street_level <= HIGHEST_STEP:
                entry["room"] = (width, depth, floor)
                fits += 1
            break

    chance = min(1.0, ENTERABLE_SHARE * len(built) / max(fits, 1))
    chunks = defaultdict(list)
    far = []
    opened = 0
    for entry in built:
        ring, centre, height = entry["ring"], entry["centre"], entry["height"]
        ground = land.at(ring[:, 0], ring[:, 1])
        base, top = ground.min() - 2.0, ground.max() + height
        look = int(rng.integers(0, 256))
        width, depth, floor = entry["room"]
        enterable = width > 0 and rng.random() < chance
        if enterable:
            top = max(top, floor + 4.5)
            opened += 1
        else:
            width = depth = floor = 0.0
        flags = (1 if enterable else 0) | entry["wealth"] << 1 | (8 if entry["tidy"] else 0)

        def record(points, door=entry["door"], width=width, depth=depth, floor=floor, flags=flags):
            return struct.pack("<ffBBBBBBfff", base, top, look, len(points), OCCUPANTS.index(entry["occupant"]), flags, door, 0,
                width, depth, floor) + points.astype("<f4").tobytes()

        key = (int((centre.x / land.cell + land.origin_x) // CHUNK_CELLS), int((centre.y / land.cell + land.origin_y) // CHUNK_CELLS))
        chunks[key].append(record(ring))
        if height >= FAR_BUILDING:
            box = np.array(orient(entry["shape"].minimum_rotated_rectangle, 1.0).exterior.coords[:-1])
            far.append(record(box, 255, 0.0, 0.0, 0.0, 0))
    chunks[(32767, 32767)] = far
    table, body = b"", b""
    table_size = 8 + 12 * len(chunks)
    for (cx, cz), records in sorted(chunks.items()):
        table += struct.pack("<hhII", cx, cz, table_size + len(body), len(records))
        body += b"".join(records)
    with open(os.path.join(OUT, "buildings.bin"), "wb") as file:
        file.write(b"CQB2" + struct.pack("<I", len(chunks)) + table + body)
    with_door = sum(entry["door"] != 255 for entry in built)
    print(f"  buildings.bin {len(table) + len(body) + 8} bytes, {len(built)} of {len(footprints)} buildings, {len(far)} in the far skyline")
    print(f"  {with_door} have a door, {fits} have room for an interior, {opened} can be entered ({opened / len(built):.0%})")


def write_height(land: Land) -> None:
    packed = np.clip(np.round((land.height + HEIGHT_OFFSET) * HEIGHT_SCALE), 0, 65535).astype(np.uint16)
    image = np.zeros((land.rows, land.columns, 3), np.uint8)
    image[..., 0] = packed >> 8
    image[..., 1] = packed & 255
    image[..., 2] = land.holes * 255
    Image.fromarray(image).save(os.path.join(OUT, "height.png"))


def main() -> None:
    land = Land()
    print(f"size {land.columns}x{land.rows}  metres_per_pixel {land.cell:.5f}")
    print(f"origin_pixel {land.origin_x:.2f} {land.origin_y:.2f}  sea_level_of_origin {land.sea_level:.1f}")
    print(f"water_level {land.water_level:.2f}")
    net = Network(load_ways())
    heights = solve_heights(net, land)
    steepest = 0.0
    lengths, grades = [], []
    for piece in net.pieces:
        nodes = np.array(piece["nodes"])
        run = np.linalg.norm(np.diff(net.xz_array[nodes], axis=0), axis=1)
        rise = np.abs(np.diff(heights[nodes]))
        keep = run > 2.0
        lengths.append(run[keep])
        grades.append(rise[keep] / run[keep])
    lengths, grades = np.concatenate(lengths), np.concatenate(grades)
    print(f"  {lengths.sum() / 1000:.0f} km of road; grade percentiles 50/90/99/max: "
        + " ".join(f"{np.percentile(grades, p) * 100:.0f}%" for p in (50, 90, 99, 100)))
    find_tubes(net, heights, land)
    grade(net, heights, land)
    write_roads(net, heights, land)
    write_graph(net, heights)
    write_height(land)
    write_buildings(net, heights, land)
    print(f"height range {land.height.min():.1f} {land.height.max():.1f}")
    preview = np.clip((land.height - land.height.min()) / (land.height.max() - land.height.min()), 0, 1)
    Image.fromarray((preview * 255).astype(np.uint8)).save("/tmp/chongqing_preview.png")


if __name__ == "__main__":
    main()

