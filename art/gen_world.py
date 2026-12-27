import math, json, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_common import *
from PIL import Image, ImageDraw, ImageFilter

TILE = 64
MW, MH = 56, 30

SOLIDS = [
    (0, 0, 56, 2),      # ceiling
    (0, 0, 2, 30),      # left wall
    (54, 0, 2, 30),     # right wall
    (0, 27, 56, 3),     # floor
    (14, 0, 2, 24),     # left divider, doorway at rows 24-26
    (40, 0, 2, 24),     # right divider
    (2, 15, 8, 2),      # left ledge
    (46, 15, 8, 2),     # right ledge
    (20, 21, 16, 2),    # central stage
    (17, 24, 3, 1),     # stage step L
    (36, 24, 3, 1),     # stage step R
    (12, 11, 10, 1),    # upper walkway left
    (30, 11, 14, 1),    # upper walkway right
    (24, 12, 1, 8),     # pillar L
    (31, 12, 1, 8),     # pillar R
    (8, 20, 4, 1),      # float ledge L
    (44, 20, 4, 1),     # float ledge R
]

SPAWNS = [(5, 27), (50, 27), (24, 27), (31, 27), (28, 21), (6, 15), (49, 15), (16, 11),
          (39, 11), (20, 21), (35, 21), (46, 21)]
WEAPON_SPAWNS = [(9, 27), (46, 27), (22, 21), (33, 21), (5, 15), (50, 15),
                 (18, 11), (36, 11), (10, 20), (45, 20)]
TORCHES = [(4, 12), (12, 8), (20, 8), (28, 8), (36, 8), (44, 8), (51, 12),
           (3, 23), (52, 23), (24, 18), (31, 18), (16, 24), (39, 24)]

STONE_D = (58, 52, 74, 255)
STONE_M = (72, 64, 92, 255)
STONE_L = (94, 84, 118, 255)
EDGE = (128, 116, 152, 255)
EDGE_HI = (170, 158, 196, 255)
MORTAR = (34, 30, 46, 255)
MOSS = (104, 128, 92, 255)


def tile_fill(variant):
    """One 64px stone block tile: clean brick courses, bevelled top-left."""
    img = canvas(TILE, TILE)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, sp(TILE), sp(TILE)], fill=STONE_D)
    for row in range(4):
        y = row * 16
        off = 0 if (row + variant) % 2 == 0 else 16
        d.line([P((0, y)), P((TILE, y))], fill=MORTAR, width=int(sp(2.0)))
        for bx in range(-1, 5):
            x = bx * 32 + off
            d.line([P((x, y)), P((x, y + 16))], fill=MORTAR, width=int(sp(2.0)))
            # brick face + bevel
            bx0, by0, bx1, by1 = x + 3, y + 3, x + 29, y + 13
            if bx1 > 0 and bx0 < TILE:
                d.rectangle([P((bx0, by0))[0], P((by0,))[1] if False else P((bx0, by0))[1],
                             P((bx1, by1))[0], P((bx1, by1))[1]], fill=STONE_M)
                d.line([P((bx0, by0)), P((bx1, by0))], fill=STONE_L, width=int(sp(1.6)))
                d.line([P((bx0, by0)), P((bx0, by1))], fill=STONE_L, width=int(sp(1.2)))
    return img


def tile_top(variant):
    img = tile_fill(variant)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, sp(TILE), sp(9)], fill=EDGE)
    d.rectangle([0, sp(9), sp(TILE), sp(12)], fill=STONE_L)
    d.line([P((0, 1.5)), P((TILE, 1.5))], fill=EDGE_HI, width=int(sp(2.2)))
    d.line([P((0, 12)), P((TILE, 12))], fill=MORTAR, width=int(sp(1.6)))
    for k in range(3):
        x = 6 + ((variant * 19 + k * 23) % 48)
        d.line([P((x, 2)), P((x + 4, -4)), P((x + 9, -1))], fill=MOSS, width=int(sp(2.2)))
    return img


def far_layer():
    W = H = 1024
    img = Image.new("RGBA", (W, H), (16, 14, 22, 255))
    d = ImageDraw.Draw(img)
    for row in range(0, H, 32):
        for col in range(0, W, 32):
            v = ((col * 7 + row * 13) % 17)
            if v < 6:
                d.rectangle([col, row, col + 32, row + 32], fill=(19, 17, 26, 255))
        d.line([(0, row), (W, row)], fill=(13, 11, 18, 255), width=1)
    for ax in range(60, W, 220):
        d.arc([ax - 70, 430, ax + 70, 720], 180, 360, fill=(26, 23, 35, 255), width=14)
        d.line([(ax - 70, 560), (ax - 70, H)], fill=(26, 23, 35, 255), width=14)
        d.line([(ax + 70, 560), (ax + 70, H)], fill=(26, 23, 35, 255), width=14)
    return img.filter(ImageFilter.GaussianBlur(2.5))


def mid_layer():
    W = H = 1024
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for ax in range(120, W, 300):
        # arch with real thickness: outer stone band, inner shadow
        d.arc([ax - 110, 300, ax + 110, 560], 180, 360, fill=(46, 40, 58, 255), width=34)
        d.arc([ax - 110, 300, ax + 110, 560], 180, 360, fill=(30, 26, 40, 255), width=10)
        d.line([(ax - 110, 430), (ax - 110, H)], fill=(46, 40, 58, 255), width=34)
        d.line([(ax + 110, 430), (ax + 110, H)], fill=(46, 40, 58, 255), width=34)
        for yy in range(440, H, 26):
            d.line([(ax - 126, yy), (ax - 94, yy)], fill=(26, 23, 35, 255), width=3)
            d.line([(ax + 94, yy), (ax + 126, yy)], fill=(26, 23, 35, 255), width=3)
    return img.filter(ImageFilter.GaussianBlur(0.8))


def build_map():
    grid = [[0] * MW for _ in range(MH)]
    for (x, y, w, h) in SOLIDS:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                if 0 <= xx < MW and 0 <= yy < MH:
                    grid[yy][xx] = 1

    # background: dark stone with arches and brickwork
    W, H = MW * TILE, MH * TILE
    bg = Image.new("RGBA", (W, H), (26, 23, 34, 255))
    d = ImageDraw.Draw(bg)
    for row in range(0, MH * 4):
        for col in range(0, MW * 4):
            x, y = col * 16, row * 16
            if ((x * 7 + y * 13) % 11) < 5:
                d.rectangle([x, y, x + 16, y + 16], fill=(31, 27, 40, 255))
            d.line([(x, y), (x + 16, y)], fill=(22, 19, 29, 255), width=1)
    # arches along the back wall
    for i, ax in enumerate(range(120, W - 120, 300)):
        ay = H - 260
        d.arc([ax - 90, ay - 150, ax + 90, ay + 150], 180, 360, fill=(48, 42, 60, 255), width=10)
        d.line([(ax - 90, ay), (ax - 90, H)], fill=(48, 42, 60, 255), width=10)
        d.line([(ax + 90, ay), (ax + 90, H)], fill=(48, 42, 60, 255), width=10)
    bg = bg.filter(ImageFilter.GaussianBlur(1.2))

    map_img = bg.copy()
    tiles = {}
    for v in range(3):
        tiles[("fill", v)] = down(tile_fill(v))
        tiles[("top", v)] = down(tile_top(v))

    for y in range(MH):
        for x in range(MW):
            if not grid[y][x]:
                continue
            above = grid[y - 1][x] if y > 0 else 1
            v = (x * 3 + y) % 3
            key = ("top", v) if not above else ("fill", v)
            map_img.paste(tiles[key], (x * TILE, y * TILE))

    d = ImageDraw.Draw(map_img)
    # ink outline on every exposed face, plus shadow under ledges
    for y in range(MH):
        for x in range(MW):
            if not grid[y][x]:
                continue
            if y == 0 or not grid[y - 1][x]:
                d.line([(x * TILE, y * TILE), (x * TILE + TILE, y * TILE)], fill=(16, 14, 22, 255), width=4)
            if y == MH - 1 or not grid[y + 1][x]:
                d.line([(x * TILE, y * TILE + TILE - 2), (x * TILE + TILE, y * TILE + TILE - 2)],
                       fill=(14, 12, 19, 255), width=4)
                d.rectangle([x * TILE, y * TILE + TILE, x * TILE + TILE, y * TILE + TILE + 12],
                            fill=(27, 24, 35, 255))
            if x == 0 or not grid[y][x - 1]:
                d.line([(x * TILE + 2, y * TILE), (x * TILE + 2, y * TILE + TILE)], fill=(16, 14, 22, 255), width=4)
            if x == MW - 1 or not grid[y][x + 1]:
                d.line([(x * TILE + TILE - 2, y * TILE), (x * TILE + TILE - 2, y * TILE + TILE)],
                       fill=(16, 14, 22, 255), width=4)

    # torches: bracket + flame glow baked into the map
    for (tx, ty) in TORCHES:
        cx, cy = tx * TILE + TILE // 2, ty * TILE + TILE // 2
        d.rectangle([cx - 3, cy + 6, cx + 3, cy + 20], fill=(52, 42, 36, 255), outline=(16, 14, 22, 255))
        glow(map_img, (cx, cy), 62, (255, 158, 64), 235)
        d.ellipse([cx - 5, cy - 10, cx + 5, cy + 4], fill=(255, 196, 96, 255), outline=(120, 60, 24, 255))
        d.ellipse([cx - 2, cy - 6, cx + 2, cy + 2], fill=(255, 244, 200, 255))
    # cracks and moss on the stone faces
    for i in range(160):
        cx = (i * 733) % W
        cy = (i * 401) % H
        if grid[min(MH - 1, cy // TILE)][min(MW - 1, cx // TILE)] == 0:
            continue
        d.line([(cx, cy), (cx + 7, cy + 9), (cx + 4, cy + 17)], fill=(30, 26, 40, 255), width=2)
    for i in range(70):
        mx = (i * 1217) % W
        my = (i * 887) % H
        if grid[min(MH - 1, my // TILE)][min(MW - 1, mx // TILE)] == 0:
            continue
        d.ellipse([mx, my, mx + 12, my + 5], fill=(58, 78, 56, 200))
    # rubble and bones on the floor
    for i in range(90):
        rx = (i * 977) % W
        ry = (i * 613) % H
        if grid[min(MH - 1, ry // TILE)][min(MW - 1, rx // TILE)]:
            continue
        d.ellipse([rx, ry, rx + 5, ry + 3], fill=(58, 52, 68, 255))
    return map_img, grid


def light_soft(size=256):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = size / 2
    for i in range(40, 0, -1):
        f = i / 40
        a = int(200 * (1 - f) ** 2.2)
        r = c * f
        d.ellipse([c - r, c - r, c + r, c + r], fill=(255, 226, 180, a))
    return img.filter(ImageFilter.GaussianBlur(6))


def main(out_sprites, out_bg):
    img, grid = build_map()
    img.save(os.path.join(out_bg, "map_catacombs.png"))
    light_soft().save(os.path.join(out_sprites, "light_soft.png"))
    far_layer().save(os.path.join(out_bg, "bg_far.png"))
    mid_layer().save(os.path.join(out_bg, "bg_mid.png"))
    data = {
        "tile": TILE, "w": MW, "h": MH,
        "image": "res://assets/bg/map_catacombs.png",
        "solids": SOLIDS,
        "spawns": [[x * TILE + TILE // 2, y * TILE] for (x, y) in SPAWNS],
        "weapon_spawns": [[x * TILE + TILE // 2, y * TILE] for (x, y) in WEAPON_SPAWNS],
        "torches": [[x * TILE + TILE // 2, y * TILE + TILE // 2] for (x, y) in TORCHES],
        "bounds": [0, 0, MW * TILE, MH * TILE],
    }
    with open(os.path.join(out_bg, "map_catacombs.json"), "w") as fh:
        json.dump(data, fh, indent=1)
    print("map", img.size, "spawns", len(data["spawns"]), "weapons", len(data["weapon_spawns"]))


if __name__ == "__main__":
    main("assets/sprites", "assets/bg")
