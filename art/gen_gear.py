import math, json, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_common import *
from PIL import Image, ImageDraw

STEEL = (86, 92, 108, 255)
STEEL_L = (140, 148, 168, 255)
WOOD = (122, 82, 52, 255)
WOOD_L = (168, 120, 78, 255)
BRASS = (198, 158, 74, 255)


def rrect(d, box, r, fill, ink=INK, lw=2.0):
    x0, y0, x1, y1 = [sp(v) for v in box]
    rr, lw = sp(r), sp(lw)
    d.rounded_rectangle([x0, y0, x1, y1], radius=rr, fill=ink)
    d.rounded_rectangle([x0 + lw, y0 + lw, x1 - lw, y1 - lw], radius=max(rr - lw, 1), fill=fill)


def weapon(kind):
    W, H = 80, 40
    ox, oy = 20.0, 20.0     # grip origin inside the canvas
    img = canvas(W, H)
    d = ImageDraw.Draw(img)
    muzzle = (0, 0)
    if kind == "pistol":
        rrect(d, (ox - 2, oy - 7, ox + 22, oy + 2), 3.0, STEEL)
        rrect(d, (ox - 2, oy - 7, ox + 20, oy - 4), 1.4, STEEL_L, lw=1.0)
        rrect(d, (ox + 6, oy - 6, ox + 13, oy - 4), 0.8, (232, 236, 246, 255), lw=0.6)
        rrect(d, (ox - 4, oy - 2, ox + 6, oy + 13), 3.0, (52, 56, 70, 255))
        rrect(d, (ox + 1, oy + 2, ox + 4, oy + 11), 1.0, (78, 84, 100, 255), lw=0.8)
        rrect(d, (ox + 20, oy - 4, ox + 26, oy - 1), 1.2, (72, 76, 92, 255), lw=1.0)
        muzzle = (ox + 27, oy - 2.5)
    elif kind == "smg":
        rrect(d, (ox - 3, oy - 8, ox + 26, oy + 2), 3.0, STEEL)
        rrect(d, (ox - 3, oy - 8, ox + 24, oy - 5), 1.4, STEEL_L, lw=1.0)
        rrect(d, (ox + 8, oy - 7, ox + 18, oy - 5), 0.8, (232, 236, 246, 255), lw=0.6)
        rrect(d, (ox + 7, oy + 2, ox + 14, oy + 15), 2.4, (52, 56, 70, 255))
        rrect(d, (ox - 11, oy - 5, ox - 2, oy + 3), 2.6, STEEL_L)
        capsule(d, (ox + 26, oy - 3), (ox + 32, oy - 3), 1.8, (52, 56, 70, 255), lw=1.4)
        capsule(d, (ox + 2, oy - 4), (ox + 6, oy - 4), 1.0, (120, 126, 146, 255), lw=0.6)
        muzzle = (ox + 33, oy - 3)
    elif kind == "shotgun":
        capsule(d, (ox - 1, oy - 4.2), (ox + 26, oy - 4.2), 2.2, STEEL, lw=1.6)
        capsule(d, (ox - 1, oy - 0.6), (ox + 24, oy - 0.6), 2.0, STEEL, lw=1.6)
        capsule(d, (ox + 2, oy - 3.4), (ox + 22, oy - 3.4), 0.9, STEEL_L, lw=0.4)
        rrect(d, (ox - 10, oy - 4, ox - 1, oy + 2), 2.4, WOOD)
        rrect(d, (ox + 1, oy + 1, ox + 10, oy + 7), 2.0, WOOD_L)
        muzzle = (ox + 27, oy - 2.5)
    elif kind == "rocket":
        capsule(d, (ox - 2, oy - 3.6), (ox + 24, oy - 3.6), 3.6, STEEL, lw=1.8)
        capsule(d, (ox + 2, oy - 5.6), (ox + 20, oy - 5.6), 1.2, STEEL_L, lw=0.4)
        d.polygon([P((ox + 24, oy - 7.6)), P((ox + 32, oy - 3.6)), P((ox + 24, oy + 0.4))],
                  fill=(206, 92, 62, 255), outline=INK, width=int(sp(1.6)))
        rrect(d, (ox + 4, oy, ox + 10, oy + 10), 2.2, (58, 62, 74, 255))
        muzzle = (ox + 32, oy - 3.6)
    elif kind == "blade":
        rrect(d, (ox - 9, oy - 2.2, ox + 1, oy + 2.2), 2.0, WOOD)
        d.polygon([P((ox + 1, oy - 3.4)), P((ox + 17, oy - 1.4)), P((ox + 19, oy)),
                   P((ox + 17, oy + 1.4)), P((ox + 1, oy + 3.4))],
                  fill=(214, 222, 232, 255), outline=INK, width=int(sp(1.4)))
        capsule(d, (ox + 3, oy - 1.6), (ox + 16, oy - 0.9), 0.8, (255, 255, 255, 210), lw=0.2)
        muzzle = (ox + 17, oy)
    return down(img), (ox, oy), muzzle


def muzzle_flash():
    out = []
    for i, (r, col) in enumerate([(7, (255, 240, 190)), (10, (255, 200, 110)), (13, (255, 150, 60))]):
        img = canvas(40, 40)
        d = ImageDraw.Draw(img)
        c = (20, 20)
        pts = []
        for k in range(10):
            a = k / 10 * math.tau
            rr = r * (1.0 if k % 2 == 0 else 0.45)
            pts.append(P((c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr)))
        d.polygon(pts, fill=col + (255,))
        glow(img, c, r * 1.6, (255, 190, 90), 170)
        out.append(down(img))
    return out


def explosion():
    out = []
    for i in range(8):
        t = (i + 1) / 8
        img = canvas(96, 96)
        d = ImageDraw.Draw(img)
        c = (48, 48)
        R = 10 + 38 * t
        for k in range(9):
            a = k / 9 * math.tau + i * 0.4
            rr = R * (0.55 + 0.45 * ((k * 7) % 5) / 5)
            px = c[0] + math.cos(a) * R * 0.45
            py = c[1] + math.sin(a) * R * 0.45
            col = [(255, 245, 210), (255, 196, 92), (232, 120, 46), (120, 96, 84)][min(3, int(t * 3.4))]
            d.ellipse([P((px - rr * 0.6, py - rr * 0.6))[0], P((px - rr * 0.6, py - rr * 0.6))[1],
                       P((px + rr * 0.6, py + rr * 0.6))[0], P((px + rr * 0.6, py + rr * 0.6))[1]],
                      fill=col + (int(255 * (1 - t * 0.55)),))
        glow(img, c, R * 0.9, (255, 170, 80), int(210 * (1 - t)))
        out.append(down(img))
    return out


def bullet():
    img = canvas(46, 10)
    d = ImageDraw.Draw(img)
    capsule(d, (2, 5), (38, 5), 1.9, (255, 236, 168, 255), (255, 180, 80, 255), lw=1.2)
    glow(img, (40, 5), 6, (255, 220, 140), 200)
    return down(img)


def rocket_proj():
    img = canvas(40, 18)
    d = ImageDraw.Draw(img)
    capsule(d, (8, 9), (28, 9), 3.0, (206, 92, 62, 255))
    d.polygon([P((28, 4)), P((36, 9)), P((28, 14))], fill=(214, 222, 232, 255), outline=INK, width=int(sp(1.2)))
    capsule(d, (2, 9), (9, 9), 2.6, (255, 210, 120, 255), (255, 150, 60, 255), lw=1.0)
    glow(img, (4, 9), 7, (255, 170, 80), 200)
    return down(img)


def shell():
    img = canvas(10, 8)
    d = ImageDraw.Draw(img)
    capsule(d, (2, 4), (7, 4), 1.6, BRASS, INK, lw=1.0)
    return down(img)


def spark():
    out = []
    for r, col in [(2.2, (255, 230, 170)), (3.2, (255, 190, 110)), (4.0, (220, 140, 80))]:
        img = canvas(12, 12)
        d = ImageDraw.Draw(img)
        d.ellipse([P((6 - r, 6 - r))[0], P((6 - r, 6 - r))[1], P((6 + r, 6 + r))[0], P((6 + r, 6 + r))[1]],
                  fill=col + (255,))
        glow(img, (6, 6), r * 2, col, 150)
        out.append(down(img))
    return out


def blade_arc():
    out = []
    for i, span in enumerate([(300, 350), (315, 30), (345, 60)]):
        img = canvas(72, 72)
        d = ImageDraw.Draw(img)
        c = (18, 36)
        d.arc([P((c[0] - 40, c[1] - 40))[0], P((c[0] - 40, c[1] - 40))[1],
               P((c[0] + 40, c[1] + 40))[0], P((c[0] + 40, c[1] + 40))[1]],
              span[0], span[1], fill=(240, 248, 255, 220), width=int(sp(4)))
        out.append(down(img))
    return out


def pickup(kind):
    """A wooden crate sitting in the room, weapon stencilled on the lid."""
    img = canvas(60, 60)
    d = ImageDraw.Draw(img)
    glow(img, (30, 34), 24, (255, 196, 120), 70)
    rrect(d, (8, 12, 52, 52), 5, (118, 84, 54, 255), (30, 24, 20, 255), 2.6)
    for i in range(4):
        yy = 16 + i * 9
        d.line([P((10, yy)), P((50, yy))], fill=(86, 60, 38, 255), width=int(sp(1.6)))
        d.line([P((10, yy + 1.6)), P((50, yy + 1.6))], fill=(146, 108, 72, 255), width=int(sp(1.0)))
    d.line([P((10, 12)), P((50, 12))], fill=(176, 136, 92, 255), width=int(sp(3)))
    for cx, cy in [(10, 14), (50, 14), (10, 50), (50, 50)]:
        d.rectangle([P((cx - 2.6, cy - 2.6))[0], P((cx - 2.6, cy - 2.6))[1],
                     P((cx + 2.6, cy + 2.6))[0], P((cx + 2.6, cy + 2.6))[1]], fill=(72, 72, 84, 255))
    w, origin, _ = weapon(kind)
    sil = Image.new("RGBA", w.size, (0, 0, 0, 0))
    a = w.split()[3]
    white = Image.new("RGBA", w.size, (246, 240, 224, 235))
    sil.paste(white, (0, 0), a)
    sil = sil.crop((int(origin[0] - 20), 0, int(origin[0] + 24), w.height))
    sil = sil.resize((int(sil.width * 0.82), int(sil.height * 0.82)), Image.LANCZOS)
    img.alpha_composite(sil, (int(sp(30) - sil.width / 2), int(sp(31) - sil.height / 2)))
    return down(img)


def stick_base():
    img = canvas(180, 180)
    d = ImageDraw.Draw(img)
    c = (90, 90)
    d.ellipse([P((c[0] - 78, c[1] - 78))[0], P((c[0] - 78, c[1] - 78))[1],
               P((c[0] + 78, c[1] + 78))[0], P((c[0] + 78, c[1] + 78))[1]],
              fill=(18, 16, 24, 110), outline=(240, 240, 255, 90), width=int(sp(2)))
    d.ellipse([P((c[0] - 46, c[1] - 46))[0], P((c[0] - 46, c[1] - 46))[1],
               P((c[0] + 46, c[1] + 46))[0], P((c[0] + 46, c[1] + 46))[1]],
              outline=(240, 240, 255, 60), width=int(sp(1.5)))
    return down(img)


def stick_knob():
    img = canvas(88, 88)
    d = ImageDraw.Draw(img)
    disc(d, (44, 44), 30, (236, 240, 250, 235), INK, 2.4)
    disc(d, (44, 44), 12, (120, 200, 255, 200), (30, 40, 60, 255), 1.6)
    return down(img)


def button(icon):
    img = canvas(120, 120)
    d = ImageDraw.Draw(img)
    c = (60, 60)
    disc(d, c, 46, (28, 26, 38, 190), (236, 240, 250, 150), 2.4)
    if icon == "jet":
        d.polygon([P((60, 34)), P((76, 62)), P((66, 62)), P((70, 82)), P((52, 56)), P((62, 56))],
                  fill=(255, 196, 92, 240), outline=INK, width=int(sp(1.6)))
    elif icon == "jump":
        d.polygon([P((60, 32)), P((80, 58)), P((68, 58)), P((68, 84)), P((52, 84)), P((52, 58)), P((40, 58))],
                  fill=(150, 220, 255, 240), outline=INK, width=int(sp(1.6)))
    elif icon == "swap":
        d.arc([P((34, 34))[0], P((34, 34))[1], P((86, 86))[0], P((86, 86))[1]], 40, 220,
              fill=(240, 246, 255, 240), width=int(sp(7)))
        d.polygon([P((84, 30)), P((92, 48)), P((74, 46))], fill=(240, 246, 255, 240))
    return down(img)


def crosshair():
    img = canvas(40, 40)
    d = ImageDraw.Draw(img)
    c = (20, 20)
    for a, b in [((20, 4), (20, 13)), ((20, 27), (20, 36)), ((4, 20), (13, 20)), ((27, 20), (36, 20))]:
        capsule(d, a, b, 1.4, (255, 255, 255, 235), (20, 18, 26, 220), lw=1.0)
    d.ellipse([P((17, 17))[0], P((17, 17))[1], P((23, 23))[0], P((23, 23))[1]], fill=(255, 90, 90, 230))
    return down(img)


def vignette(w=640, h=360):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = w / 2, h / 2
    mx = math.hypot(cx, cy)
    for y in range(h):
        for x in range(w):
            dd = math.hypot(x - cx, y - cy) / mx
            a = int(max(0.0, (dd - 0.55) / 0.45) ** 1.7 * 150)
            px[x, y] = (8, 6, 12, a)
    return img




def shadow():
    img = canvas(96, 32)
    d = ImageDraw.Draw(img)
    for i in range(16, 0, -1):
        f = i / 16
        a = int(120 * (1 - f) ** 1.4)
        d.ellipse([P((48 - 40 * f, 16 - 13 * f))[0], P((48 - 40 * f, 16 - 13 * f))[1],
                   P((48 + 40 * f, 16 + 13 * f))[0], P((48 + 40 * f, 16 + 13 * f))[1]],
                  fill=(6, 5, 9, a))
    return down(img)


def flame_frames():
    out = []
    for i in range(3):
        img = canvas(28, 48)
        d = ImageDraw.Draw(img)
        w = 7 + i % 2
        h = 26 + (i * 3) % 8
        d.polygon([P((14, 46)), P((14 - w, 46 - h * 0.55)), P((14, 46 - h)),
                   P((14 + w, 46 - h * 0.55))], fill=(255, 150, 52, 255))
        d.polygon([P((14, 46)), P((14 - w * 0.55, 46 - h * 0.45)), P((14, 46 - h * 0.78)),
                   P((14 + w * 0.55, 46 - h * 0.45))], fill=(255, 214, 120, 255))
        d.ellipse([P((11, 38))[0], P((11, 38))[1], P((17, 46))[0], P((17, 46))[1]],
                  fill=(255, 248, 210, 235))
        glow(img, (14, 30), 12, (255, 170, 70), 120)
        out.append(down(img))
    return out


def dust():
    img = canvas(24, 24)
    d = ImageDraw.Draw(img)
    for r, a in [(11, 40), (8, 70), (5, 110)]:
        d.ellipse([P((12 - r, 12 - r))[0], P((12 - r, 12 - r))[1],
                   P((12 + r, 12 + r))[0], P((12 + r, 12 + r))[1]], fill=(196, 190, 178, a))
    return down(img)


def chip():
    img = canvas(14, 14)
    d = ImageDraw.Draw(img)
    d.polygon([P((3, 9)), P((7, 3)), P((11, 8)), P((6, 12))], fill=(118, 106, 136, 255),
              outline=(40, 34, 52, 255))
    return down(img)


def ring():
    img = canvas(128, 128)
    d = ImageDraw.Draw(img)
    for r, wd, a in [(54, 6, 210), (48, 3, 120)]:
        d.ellipse([P((64 - r, 64 - r))[0], P((64 - r, 64 - r))[1],
                   P((64 + r, 64 + r))[0], P((64 + r, 64 + r))[1]],
                  outline=(255, 226, 178, a), width=int(sp(wd)))
    return down(img)


def hitmark():
    img = canvas(40, 40)
    d = ImageDraw.Draw(img)
    for a, b in [((11, 11), (17, 17)), ((29, 11), (23, 17)), ((11, 29), (17, 23)), ((29, 29), (23, 23))]:
        capsule(d, a, b, 1.9, (255, 96, 96, 240), (30, 12, 16, 220), lw=1.0)
    return down(img)


def main(out):
    manifest = {}
    for kind in ["pistol", "smg", "shotgun", "rocket", "blade"]:
        img, origin, muzzle = weapon(kind)
        img.save(os.path.join(out, f"w_{kind}.png"))
        manifest[kind] = {"origin": origin, "muzzle": muzzle, "size": [img.width, img.height]}
    for i, f in enumerate(muzzle_flash()):
        f.save(os.path.join(out, f"flash_{i}.png"))
    for i, f in enumerate(explosion()):
        f.save(os.path.join(out, f"explosion_{i}.png"))
    bullet().save(os.path.join(out, "bullet.png"))
    rocket_proj().save(os.path.join(out, "rocket.png"))
    shell().save(os.path.join(out, "shell.png"))
    for i, s in enumerate(spark()):
        s.save(os.path.join(out, f"spark_{i}.png"))
    for i, s in enumerate(blade_arc()):
        s.save(os.path.join(out, f"arc_{i}.png"))
    for kind in ["pistol", "smg", "shotgun", "rocket", "blade"]:
        pickup(kind).save(os.path.join(out, f"pickup_{kind}.png"))
    with open(os.path.join(out, "weapons.json"), "w") as fh:
        json.dump(manifest, fh, indent=1)
    ui = os.path.join(os.path.dirname(out), "ui")
    stick_base().save(os.path.join(ui, "stick_base.png"))
    stick_knob().save(os.path.join(ui, "stick_knob.png"))
    for ic in ["jet", "jump", "swap"]:
        button(ic).save(os.path.join(ui, f"btn_{ic}.png"))
    crosshair().save(os.path.join(ui, "crosshair.png"))
    shadow().save(os.path.join(out, "shadow.png"))
    for i, f in enumerate(flame_frames()):
        f.save(os.path.join(out, "flame_%d.png" % i))
    dust().save(os.path.join(out, "dust.png"))
    chip().save(os.path.join(out, "chip.png"))
    hitmark().save(os.path.join(ui, "hitmark.png"))
    ring().save(os.path.join(out, "ring.png"))
    vignette().save(os.path.join(ui, "vignette.png"))
    print("gear ok")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "assets/sprites")
