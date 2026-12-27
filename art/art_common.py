"""Shared drawing helpers for Catacombs Arena art. Everything is drawn at
S x resolution and downsampled with LANCZOS so line weight stays even."""
import math
from PIL import Image, ImageDraw, ImageFilter

S = 4

INK = (36, 30, 46, 255)
INK_SOFT = (58, 50, 72, 255)
PAPER = (244, 241, 232, 255)
PAPER_SHADE = (201, 194, 180, 255)
BONE = (232, 226, 210, 255)


def canvas(w, h):
    return Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))


def down(img):
    return img.resize((img.width // S, img.height // S), Image.LANCZOS)


def sp(v):
    return v * S


def P(p):
    return (p[0] * S, p[1] * S)


def capsule(d, p1, p2, r, fill, ink=INK, lw=2.0):
    """A limb: rounded capsule with an even ink outline."""
    a, b = P(p1), P(p2)
    r, lw = sp(r), sp(lw)
    d.line([a, b], fill=ink, width=int(round(2 * r + 2 * lw)), joint="curve")
    for p in (a, b):
        d.ellipse([p[0] - r - lw, p[1] - r - lw, p[0] + r + lw, p[1] + r + lw], fill=ink)
    d.line([a, b], fill=fill, width=int(round(2 * r)), joint="curve")
    for p in (a, b):
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=fill)


def disc(d, c, r, fill, ink=INK, lw=2.0):
    x, y = P(c)
    r, lw = sp(r), sp(lw)
    d.ellipse([x - r - lw, y - r - lw, x + r + lw, y + r + lw], fill=ink)
    d.ellipse([x - r, y - r, x + r, y + r], fill=fill)


def highlight(img, p1, p2, r, color=(255, 255, 255, 90), frac=0.55):
    """Soft inner highlight along a limb, blended on its own layer."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    dx, dy = p2[0] - p1[0], p2[1] - p1[1]
    L = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / L, dx / L
    o = r * 0.42
    a = (p1[0] + nx * o + dx * 0.12, p1[1] + ny * o + dy * 0.12)
    b = (p1[0] + nx * o + dx * 0.75, p1[1] + ny * o + dy * 0.75)
    d.line([P(a), P(b)], fill=color, width=int(sp(r * frac)), joint="curve")
    for p in (P(a), P(b)):
        rr = sp(r * frac) / 2
        d.ellipse([p[0] - rr, p[1] - rr, p[0] + rr, p[1] + rr], fill=color)
    img.alpha_composite(layer)


def glow(img, center, radius, color=(255, 210, 120), strength=200):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    x, y = P(center)
    r = sp(radius)
    steps = 14
    for i in range(steps, 0, -1):
        f = i / steps
        rr = r * f
        a = int(strength * (1 - f) ** 1.6)
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=color + (a,))
    layer = layer.filter(ImageFilter.GaussianBlur(sp(2)))
    img.alpha_composite(layer)


def outline_mask(img, color=INK, width=2):
    """Adds an outline around the opaque pixels of an image (used on icons)."""
    a = img.split()[3]
    grow = a.filter(ImageFilter.MaxFilter(width * 2 + 1))
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    solid = Image.new("RGBA", img.size, color)
    out.paste(solid, (0, 0), grow)
    out.alpha_composite(img)
    return out


def save(img, path):
    d = down(img)
    d.save(path)
    return d


def rot(p, ang, origin=(0, 0)):
    c, s = math.cos(ang), math.sin(ang)
    x, y = p[0] - origin[0], p[1] - origin[1]
    return (origin[0] + x * c - y * s, origin[1] + x * s + y * c)
