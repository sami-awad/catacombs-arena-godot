import math, json, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_common import *
from PIL import Image, ImageDraw

CELL = 96
COLS = 8
ROWS = 4
FEET = (48.0, 86.0)

PALETTES = {
    "team_blue": (59, 130, 246, 255),
    "team_red":  (239, 68, 68, 255),
    "ffa_1":     (34, 211, 238, 255),
    "ffa_2":     (245, 158, 11, 255),
    "ffa_3":     (167, 139, 250, 255),
    "ffa_4":     (52, 211, 153, 255),
}

# limb lengths
THIGH, SHIN = 13.0, 13.0
UPARM, FOREARM = 11.0, 11.0
PELVIS_Y = -22.0
TORSO = 21.0


def lim(origin, a1, l1, a2, l2):
    a1, a2 = math.radians(a1), math.radians(a2)
    j = (origin[0] + math.sin(a1) * l1, origin[1] + math.cos(a1) * l1)
    e = (j[0] + math.sin(a2) * l2, j[1] + math.cos(a2) * l2)
    return j, e


def draw_figure(accent, pose):
    img = canvas(CELL, CELL)
    d = ImageDraw.Draw(img)
    lean = math.radians(pose.get("lean", 0.0))
    rot = math.radians(pose.get("rot", 0.0))
    off = pose.get("off", (0.0, 0.0))

    def tf(p):
        # lean the upper body, then rotate the whole figure about the pelvis,
        # then place it in the cell.
        if p[1] <= PELVIS_Y:
            q = rot_local(p, lean)
        else:
            q = p
        q = rot_local(q, rot)
        return (FEET[0] + q[0] + off[0], FEET[1] + PELVIS_Y + q[1] - PELVIS_Y + off[1])

    pelvis = (0.0, PELVIS_Y)
    neck = (0.0, PELVIS_Y - TORSO)
    shoulder = (0.0, PELVIS_Y - TORSO + 2.0)
    head = (0.0, PELVIS_Y - TORSO - 9.0)

    armF = pose.get("arm_f", (95, 95))
    armB = pose.get("arm_b", (70, 80))
    legF = pose.get("leg_f", (6, 4))
    legB = pose.get("leg_b", (-6, -2))

    hipF = (2.5, PELVIS_Y + 1)
    hipB = (-2.5, PELVIS_Y + 1)
    shF = (1.5, shoulder[1] + 1)
    shB = (-1.5, shoulder[1] + 1)

    kF, fF = lim(hipF, legF[0], THIGH, legF[1], SHIN)
    kB, fB = lim(hipB, legB[0], THIGH, legB[1], SHIN)
    eF, hF = lim(shF, armF[0], UPARM, armF[1], FOREARM)
    eB, hB = lim(shB, armB[0], UPARM, armB[1], FOREARM)

    # back limbs
    capsule(d, tf(hipB), tf(kB), 3.2, PAPER_SHADE)
    capsule(d, tf(kB), tf(fB), 2.8, PAPER_SHADE)
    capsule(d, tf(shB), tf(eB), 2.9, PAPER_SHADE)
    capsule(d, tf(eB), tf(hB), 2.6, PAPER_SHADE)
    # jetpack canister on the back
    jp_a, jp_b = tf((-5.0, PELVIS_Y - 14)), tf((-5.0, PELVIS_Y + 4))
    capsule(d, jp_a, jp_b, 3.6, (120, 124, 138, 255), lw=2.0)
    capsule(d, tf((-5.0, PELVIS_Y - 9)), tf((-5.0, PELVIS_Y - 4)), 3.9, accent, lw=1.0)

    # torso
    capsule(d, tf(pelvis), tf(neck), 5.6, accent)
    # front leg + arm
    capsule(d, tf(hipF), tf(kF), 3.4, PAPER)
    capsule(d, tf(kF), tf(fF), 3.0, PAPER)
    # boot
    bx = tf(fF)
    capsule(d, (bx[0] - 1.5, bx[1] - 1), (bx[0] + 3.5, bx[1] - 1), 2.6, INK, lw=0.6)
    capsule(d, tf(shF), tf(eF), 3.1, accent)
    capsule(d, tf(eF), tf(hF), 2.7, PAPER)
    # head
    hp = tf(head)
    disc(d, hp, 8.4, PAPER)
    # headband
    band = [(hp[0] - 8.0, hp[1] - 2.6), (hp[0] + 8.0, hp[1] - 2.6)]
    capsule(d, band[0], band[1], 2.2, accent, lw=1.2)
    # scarf tail
    capsule(d, (hp[0] - 7.0, hp[1] - 2.0), (hp[0] - 13.0, hp[1] + 3.0), 1.8, accent, lw=1.2)

    highlight(img, tf(pelvis), tf(neck), 5.6)
    highlight(img, tf(hipF), tf(kF), 3.4)
    highlight(img, tf(shF), tf(eF), 3.1)
    return img


def rot_local(p, a):
    c, s = math.cos(a), math.sin(a)
    x, y = p[0], p[1] - PELVIS_Y
    return (x * c - y * s, PELVIS_Y + x * s + y * c)


def anims():
    a = {}
    a["idle"] = [dict(off=(0, 0.6 * math.sin(i / 4 * math.tau)),
                      arm_f=(92 + 3 * math.sin(i / 4 * math.tau), 92),
                      arm_b=(66, 78), leg_f=(7, 3), leg_b=(-7, -3)) for i in range(4)]
    run = []
    for i in range(8):
        t = i / 8 * math.tau
        run.append(dict(
            lean=10,
            leg_f=(28 * math.sin(t) + 6, 22 * math.sin(t) - 10),
            leg_b=(28 * math.sin(t + math.pi) + 6, 22 * math.sin(t + math.pi) - 10),
            arm_f=(90 + 14 * math.sin(t + math.pi), 90 + 6 * math.sin(t + math.pi)),
            arm_b=(60 + 18 * math.sin(t), 74 + 10 * math.sin(t)),
            off=(0, -1.6 * abs(math.sin(t)))))
    a["run"] = run
    a["jump"] = [dict(lean=6, leg_f=(46, 70), leg_b=(20, 40), arm_f=(120, 130), arm_b=(95, 110)),
                 dict(lean=8, leg_f=(40, 62), leg_b=(16, 34), arm_f=(115, 125), arm_b=(90, 105))]
    a["fall"] = [dict(lean=-4, leg_f=(20, 12), leg_b=(-14, -6), arm_f=(135, 150), arm_b=(110, 130)),
                 dict(lean=-2, leg_f=(14, 8), leg_b=(-18, -10), arm_f=(130, 145), arm_b=(105, 125))]
    a["jet"] = [dict(lean=14, leg_f=(38, 58), leg_b=(12, 30), arm_f=(96, 100), arm_b=(70, 84), off=(0, -1)),
                dict(lean=15, leg_f=(34, 54), leg_b=(8, 26), arm_f=(94, 98), arm_b=(68, 82), off=(0, 0.6))]
    a["hurt"] = [dict(lean=-16, leg_f=(18, 6), leg_b=(-18, -8), arm_f=(140, 158), arm_b=(120, 140))]
    death = []
    for i in range(8):
        t = i / 7
        death.append(dict(
            rot=-78 * (t ** 0.8),
            lean=-10 * t,
            leg_f=(20 + 26 * t, 10 + 40 * t),
            leg_b=(-8 - 18 * t, -4 - 30 * t),
            arm_f=(120 + 40 * t, 140 + 30 * t),
            arm_b=(100 + 30 * t, 120 + 30 * t),
            off=(6 * t, 16 * t)))
    a["death"] = death
    return a


def main(out_dir):
    A = anims()
    order = ["idle", "run", "jump", "fall", "jet", "hurt", "death"]
    manifest = {"cell": CELL, "cols": COLS, "rows": ROWS, "anims": {}}
    idx = 0
    frames = []
    for name in order:
        start = idx
        for pose in A[name]:
            frames.append((name, pose))
            idx += 1
        manifest["anims"][name] = {"start": start, "count": len(A[name]),
                                   "fps": {"idle": 8, "run": 14, "jump": 6, "fall": 6,
                                           "jet": 12, "hurt": 6, "death": 12}[name],
                                   "loop": name in ("idle", "run", "jet")}
    manifest["count"] = idx

    for pname, accent in PALETTES.items():
        sheet = Image.new("RGBA", (CELL * COLS * S, CELL * ROWS * S), (0, 0, 0, 0))
        for i, (name, pose) in enumerate(frames):
            f = draw_figure(accent, pose)
            cx, cy = (i % COLS) * CELL * S, (i // COLS) * CELL * S
            sheet.alpha_composite(f, (cx, cy))
        down(sheet).save(os.path.join(out_dir, f"player_{pname}.png"))
        print("wrote", f"player_{pname}.png", idx, "frames")
    with open(os.path.join(out_dir, "player_atlas.json"), "w") as fh:
        json.dump(manifest, fh, indent=1)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "assets/sprites")
