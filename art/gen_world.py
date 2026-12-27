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
    """The back wall of the playfield: stone courses with arches and niches.
    This is what the eye sees behind the fighters, so it carries real texture."""
    W = H = 1024
    img = Image.new("RGBA", (W, H), (58, 52, 76, 255))
    d = ImageDraw.Draw(img)
    row = 0
    by = 0
    while by < H:
        bh = 52
        bx = -((row * 41) % 96)
        while bx < W:
            bw = 96 + ((bx * 7 + row * 19) % 28)
            tone = (66 + ((bx * 5 + row * 7) % 16), 58 + ((bx * 3 + row * 5) % 14), 84 + ((bx * 11 + row * 3) % 18), 255)
            d.rectangle([bx + 3, by + 3, bx + bw - 3, by + bh - 3], fill=tone)
            d.line([(bx + 3, by + 3), (bx + bw - 3, by + 3)], fill=(84, 75, 104, 255), width=2)
            d.line([(bx + 3, by + 3), (bx + 3, by + bh - 3)], fill=(72, 64, 90, 255), width=2)
            d.line([(bx + 3, by + bh - 3), (bx + bw - 3, by + bh - 3)], fill=(30, 26, 40, 255), width=3)
            bx += bw
        by += bh
        row += 1
    # a cornice band and pilasters give the wall structure between torches
    d.rectangle([0, 412, W, 448], fill=(78, 70, 100, 255))
    d.line([(0, 412), (W, 412)], fill=(122, 110, 150, 255), width=4)
    d.line([(0, 448), (W, 448)], fill=(26, 22, 36, 255), width=6)
    for px_ in range(0, W, 150):
        d.rectangle([px_ + 52, 448, px_ + 98, H], fill=(62, 55, 82, 255))
        d.line([(px_ + 52, 448), (px_ + 52, H)], fill=(104, 94, 130, 255), width=4)
        d.line([(px_ + 98, 448), (px_ + 98, H)], fill=(28, 24, 40, 255), width=5)
        d.rectangle([px_ + 52, 448, px_ + 98, 462], fill=(88, 79, 112, 255))
    # arches with thickness
    for ax in range(120, W, 300):
        d.arc([ax - 108, 300, ax + 108, 560], 180, 360, fill=(36, 31, 48, 255), width=40)
        d.arc([ax - 108, 300, ax + 108, 560], 180, 360, fill=(66, 58, 84, 255), width=14)
        d.line([(ax - 108, 430), (ax - 108, H)], fill=(36, 31, 48, 255), width=40)
        d.line([(ax + 108, 430), (ax + 108, H)], fill=(36, 31, 48, 255), width=40)
        d.line([(ax - 122, 430), (ax - 122, H)], fill=(72, 64, 92, 255), width=4)
        d.line([(ax + 122, 430), (ax + 122, H)], fill=(24, 21, 33, 255), width=5)
    return img.filter(ImageFilter.GaussianBlur(1.0))


def near_layer():
    """Foreground silhouettes that frame the shot: a broken arch overhead,
    chains and a hanging cage. Kept near black so gameplay stays readable."""
    W = H = 1024
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = (9, 8, 13, 235)
    # heavy broken arch across the top
    d.arc([-160, -420, 420, 200], 20, 150, fill=ink, width=54)
    d.arc([640, -380, 1180, 180], 30, 160, fill=ink, width=46)
    d.rectangle([0, 0, W, 34], fill=ink)
    # hanging chains
    for cx in (180, 470, 760, 980):
        for k in range(7):
            yy = 30 + k * 34
            d.ellipse([cx - 6, yy, cx + 6, yy + 26], outline=ink, width=6)
    # a hanging cage
    cx, cy = 300, 150
    d.arc([cx - 34, cy - 30, cx + 34, cy + 30], 200, 340, fill=ink, width=9)
    for k in range(4):
        d.line([(cx - 26 + k * 17, cy - 6), (cx - 20 + k * 15, cy + 74)], fill=ink, width=7)
    d.arc([cx - 30, cy + 52, cx + 30, cy + 96], 0, 180, fill=ink, width=9)
    # corner darkness
    for i in range(120):
        a = int(120 * (1 - i / 120) ** 2)
        d.line([(0, i), (W, i)], fill=(6, 5, 9, a), width=1)
    return img


def frame_layer(W=1280, H=720):
    """Screen-pinned frame: broken arches and chains at the top edge, dark
    corners at the bottom. Frames every shot without covering the play area."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = (8, 7, 12, 225)
    d.rectangle([0, 0, W, 22], fill=ink)
    d.arc([-180, -300, 360, 150], 15, 165, fill=ink, width=44)
    d.arc([880, -320, 1400, 140], 10, 160, fill=ink, width=40)
    d.arc([420, -420, 860, 60], 20, 160, fill=ink, width=34)
    for cx in (150, 300, 640, 1000, 1140):
        for k in range(6):
            yy = 22 + k * 30
            d.ellipse([cx - 5, yy, cx + 5, yy + 22], outline=(10, 9, 14, 190), width=5)
    cx, cy = 1000, 120
    d.arc([cx - 30, cy - 26, cx + 30, cy + 26], 200, 340, fill=(10, 9, 14, 210), width=8)
    for k in range(4):
        d.line([(cx - 22 + k * 15, cy - 4), (cx - 17 + k * 13, cy + 62)], fill=(10, 9, 14, 210), width=6)
    for i in range(90):
        a = int(110 * (i / 90) ** 1.7)
        d.line([(0, H - 90 + i), (W, H - 90 + i)], fill=(6, 5, 9, a), width=1)
    return img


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
    # stone is drawn as large irregular blocks over the whole solid region,
    # not as a repeated 64 px tile, so the eye reads courses rather than wallpaper
    md = ImageDraw.Draw(map_img)
    for y in range(MH):
        for x in range(MW):
            if grid[y][x]:
                md.rectangle([x * TILE, y * TILE, x * TILE + TILE, y * TILE + TILE], fill=STONE_D)
    rnd = 3
    by = 0
    row = 0
    while by < H:
        bh = 44 + ((row * 17) % 12)
        bx = -((row * 37) % 90)
        while bx < W:
            bw = 88 + ((bx * 13 + row * 29) % 34)
            cx = bx + bw // 2
            cy = by + bh // 2
            if 0 <= cx < W and 0 <= cy < H:
                gi = min(MH - 1, cy // TILE)
                gj = min(MW - 1, cx // TILE)
                if grid[gi][gj]:
                    tone = (68 + ((bx * 7 + row * 11) % 16), 61 + ((bx * 5 + row * 3) % 14), 84 + ((bx * 3 + row * 7) % 18), 255)
                    md.rectangle([bx + 3, by + 3, bx + bw - 3, by + bh - 3], fill=tone)
                    md.rectangle([bx + 3, by + 3, bx + bw - 3, by + 9], fill=EDGE)
                    md.line([(bx + 3, by + 3), (bx + bw - 3, by + 3)], fill=EDGE_HI, width=2)
                    md.line([(bx + 3, by + 3), (bx + 3, by + bh - 3)], fill=STONE_L, width=3)
                    for sp_i in range(3):
                        sx = bx + 12 + ((bx + sp_i * 37) % max(8, bw - 30))
                        sy = by + 14 + ((row * 11 + sp_i * 23) % max(8, bh - 24))
                        md.rectangle([sx, sy, sx + 9, sy + 4], fill=(int(tone[0] * 0.86), int(tone[1] * 0.86), int(tone[2] * 0.86), 255))
                    md.line([(bx + 3, by + bh - 3), (bx + bw - 3, by + bh - 3)], fill=MORTAR, width=3)
                    md.line([(bx + bw - 3, by + 3), (bx + bw - 3, by + bh - 3)], fill=MORTAR, width=3)
            bx += bw
        by += bh
        row += 1

    d = ImageDraw.Draw(map_img)
    # ink outline on every exposed face, plus shadow under ledges
    for y in range(MH):
        for x in range(MW):
            if not grid[y][x]:
                continue
            if y == 0 or not grid[y - 1][x]:
                d.rectangle([x * TILE, y * TILE, x * TILE + TILE, y * TILE + 20], fill=EDGE)
                d.line([(x * TILE, y * TILE + 1), (x * TILE + TILE, y * TILE + 1)], fill=(214, 202, 236, 255), width=3)
                d.line([(x * TILE, y * TILE + 20), (x * TILE + TILE, y * TILE + 20)], fill=(22, 19, 29, 255), width=4)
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
    # landmark 1: a collapsed arch in the left chamber wall
    ax, ay = 6 * TILE, 16 * TILE
    d.arc([ax - 90, ay - 60, ax + 90, ay + 120], 200, 340, fill=(52, 46, 66, 255), width=16)
    for i in range(6):
        px = ax - 70 + i * 30
        d.polygon([(px, ay + 60), (px + 22, ay + 52), (px + 30, ay + 74), (px + 6, ay + 82)],
                  fill=(48, 43, 62, 255), outline=(22, 19, 29, 255))
    # landmark 2: a burial niche with skulls in the right wall
    nx, ny = 50 * TILE, 12 * TILE
    d.arc([nx - 46, ny - 10, nx + 46, ny + 90], 180, 360, fill=(22, 19, 29, 255), width=8)
    d.rectangle([nx - 46, ny + 40, nx + 46, ny + 96], fill=(20, 17, 27, 255))
    for i, sx in enumerate([-26, 0, 26]):
        sy = ny + 62 + (i % 2) * 14
        d.ellipse([nx + sx - 9, sy - 9, nx + sx + 9, sy + 9], fill=(206, 198, 178, 255),
                  outline=(24, 21, 31, 255), width=2)
        d.ellipse([nx + sx - 4, sy - 3, nx + sx - 1, sy + 1], fill=(30, 26, 38, 255))
        d.ellipse([nx + sx + 2, sy - 3, nx + sx + 5, sy + 1], fill=(30, 26, 38, 255))

    # debris on every walkable surface so floors are not bare strips
    for y in range(MH):
        for x in range(MW):
            if grid[y][x] and (y == 0 or not grid[y - 1][x]):
                for k in range(2):
                    sx = x * TILE + 8 + ((x * 31 + y * 17 + k * 41) % (TILE - 20))
                    sy = y * TILE - 6 + ((x * 13 + k * 7) % 5)
                    sz = 4 + ((x + k * 5) % 5)
                    d.polygon([(sx, sy), (sx + sz, sy - sz // 2), (sx + sz * 2, sy)],
                              fill=(74, 67, 92, 255), outline=(26, 22, 34, 255))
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
    near_layer().save(os.path.join(out_bg, "bg_near.png"))
    frame_layer().save(os.path.join(out_bg, "bg_frame.png"))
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
