"""Procedural pixel-art generator for Flora Magica.

Generates every sprite that was missing from the original MVP (Earth, Air and the
six fusion flowers, seed bags, magical creatures, the young mage, event critters,
icons and the greenhouse background). The hand-made Fire/Water sprites in
Sprites/ are kept untouched and reused by the game.

Usage:  python tools/gen_art.py   (run from the project root)
"""
import math
import os
import random

from PIL import Image, ImageDraw

OUT = os.path.join("assets", "sprites")
os.makedirs(OUT, exist_ok=True)


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (c[3],)


class Canvas:
    def __init__(self, w=64, h=64):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.w, self.h = w, h

    def px(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((x, y), c)

    def rect(self, x0, y0, x1, y1, c):
        self.d.rectangle([x0, y0, x1, y1], fill=c)

    def ell(self, cx, cy, rx, ry, c):
        self.d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=c)

    def poly(self, pts, c):
        self.d.polygon([(int(round(x)), int(round(y))) for x, y in pts], fill=c)

    def line(self, x0, y0, x1, y1, c, w=1):
        self.d.line([x0, y0, x1, y1], fill=c, width=w)

    def curve(self, p0, p1, p2, c, w=2, steps=40):
        pts = []
        for i in range(steps + 1):
            t = i / steps
            x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
            y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
            pts.append((x, y))
        for (x, y) in pts:
            for dx in range(w):
                self.px(x + dx - w // 2, y, c)
        return pts

    def leaf(self, x, y, ang, length, width, c, hi=None):
        """Pointy leaf starting at (x,y) pointing to angle (degrees)."""
        a = math.radians(ang)
        tipx, tipy = x + math.cos(a) * length, y + math.sin(a) * length
        nx, ny = -math.sin(a), math.cos(a)
        mx, my = x + math.cos(a) * length * 0.45, y + math.sin(a) * length * 0.45
        pts = [(x, y), (mx + nx * width, my + ny * width), (tipx, tipy), (mx - nx * width * 0.5, my - ny * width * 0.5)]
        self.poly(pts, c)
        if hi:
            self.line(x, y, (x + tipx) / 2, (y + tipy) / 2, hi)

    def outline(self, c, inner=None):
        src = self.im.copy()
        sp = src.load()
        for y in range(self.h):
            for x in range(self.w):
                if sp[x, y][3] == 0:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < self.w and 0 <= ny < self.h and sp[nx, ny][3] > 0 and sp[nx, ny] != c:
                            self.im.putpixel((x, y), c)
                            break

    def save(self, name, scale=1):
        im = self.im
        if scale != 1:
            im = im.resize((self.w * scale, self.h * scale), Image.NEAREST)
        im.save(os.path.join(OUT, name + ".png"))


# --------------------------------------------------------------------------------------
# FLOWERS
# --------------------------------------------------------------------------------------
BASE_Y = 46

PAL = {
    "earth": dict(stem="#3f6b2a", stem_hi="#6aa84f", leaf="#5c9e3f", leaf_hi="#9fd66b", base="#6b4a2f", base_hi="#8d6544",
                  a="#a0682c", b="#d99a3e", c="#ffe08a", out="#1f2a1a"),
    "air": dict(stem="#9fb7c9", stem_hi="#e6f1fa", leaf="#cfe3f1", leaf_hi="#ffffff", base="#dfeaf3", base_hi="#ffffff",
                a="#ff9900", b="#ffcc4d", c="#fff6d6", out="#3b4a5a"),
    "lava": dict(stem="#2b2224", stem_hi="#ff6a1a", leaf="#3a2c2c", leaf_hi="#ff8a2a", base="#2a2022", base_hi="#ff5a12",
                 a="#d1230f", b="#ff7a12", c="#ffd23a", out="#140c0c"),
    "vapor": dict(stem="#b98aa0", stem_hi="#f3dbe6", leaf="#d7aabf", leaf_hi="#f7e6ee", base="#e7cbd8", base_hi="#ffffff",
                  a="#e58fb7", b="#f6c4db", c="#ffffff", out="#5a3448"),
    "plasma": dict(stem="#5a4a8c", stem_hi="#a99ae0", leaf="#7c6bbf", leaf_hi="#c8bdf5", base="#4a3d7a", base_hi="#9d8cf0",
                   a="#8e7cc3", b="#c38cff", c="#f5e9ff", out="#1e173a"),
    "mud": dict(stem="#3b4a1e", stem_hi="#6b7f34", leaf="#38761d", leaf_hi="#6aa84f", base="#5a3e22", base_hi="#7b5a35",
                a="#6b4a2a", b="#8f6a3e", c="#c4a46a", out="#1c170e"),
    "sand": dict(stem="#6f8f3f", stem_hi="#a8c46b", leaf="#7fa64a", leaf_hi="#bcd98a", base="#e8c48f", base_hi="#fbe3b8",
                 a="#f28c5c", b="#f9cb9c", c="#fff1d6", out="#4d3420"),
    "ice": dict(stem="#4fb7d6", stem_hi="#c9f6ff", leaf="#7fdcf0", leaf_hi="#e8fdff", base="#bdf2fb", base_hi="#ffffff",
                a="#00c8e6", b="#7ff4ff", c="#ffffff", out="#14435a"),
}


def P(pal, k):
    return hexc(pal[k])


def draw_base(cv, kind, pal):
    b, bh = P(pal, "base"), P(pal, "base_hi")
    if kind == "air":
        for cx, r in ((26, 4), (32, 5), (38, 4)):
            cv.ell(cx, BASE_Y, r, 3, b)
        cv.line(25, BASE_Y - 2, 37, BASE_Y - 2, bh)
    elif kind == "sand":
        cv.poly([(20, BASE_Y + 2), (28, BASE_Y - 3), (36, BASE_Y - 3), (44, BASE_Y + 2)], b)
        cv.line(27, BASE_Y - 2, 35, BASE_Y - 2, bh)
        cv.px(24, BASE_Y, shade(b, 0.8)); cv.px(39, BASE_Y + 1, shade(b, 0.8))
    elif kind == "ice":
        cv.poly([(21, BASE_Y + 1), (26, BASE_Y - 3), (38, BASE_Y - 3), (43, BASE_Y + 1), (38, BASE_Y + 3), (26, BASE_Y + 3)], b)
        cv.line(26, BASE_Y - 2, 31, BASE_Y - 2, bh); cv.px(36, BASE_Y + 1, bh)
    elif kind == "lava":
        cv.ell(32, BASE_Y, 10, 3, b)
        cv.line(26, BASE_Y, 30, BASE_Y + 1, bh); cv.line(34, BASE_Y - 1, 38, BASE_Y, bh)
    else:
        cv.ell(32, BASE_Y, 9, 3, b)
        cv.line(27, BASE_Y - 2, 35, BASE_Y - 2, bh)
        if kind in ("earth", "mud"):
            cv.px(25, BASE_Y + 1, bh); cv.px(39, BASE_Y, shade(b, 0.75))


def draw_stem(cv, pal, top_y, sway, stage):
    stem, hi = P(pal, "stem"), P(pal, "stem_hi")
    pts = cv.curve((32, BASE_Y - 1), (32 - sway * 2, (BASE_Y + top_y) / 2), (32 + sway, top_y), stem, w=2)
    for (x, y) in pts[::7]:
        cv.px(x - 1, y, hi)
    return pts


def leaves(cv, pal, pts, n, size):
    leaf, hi = P(pal, "leaf"), P(pal, "leaf_hi")
    for i in range(n):
        idx = int(len(pts) * (0.3 + 0.45 * i / max(1, n - 1))) if n > 1 else len(pts) // 2
        x, y = pts[idx]
        side = 1 if i % 2 == 0 else -1
        ang = -30 if side > 0 else 210
        cv.leaf(x + side, y, ang, size, size * 0.38, leaf, hi)


def bud(cv, pal, x, y, r=3):
    cv.ell(x, y, r, r + 1, P(pal, "a"))
    cv.px(x - 1, y - 1, P(pal, "b"))


# ---- blooms -----------------------------------------------------------------------------
def bloom_earth(cv, pal, x, y):
    a, b, c = P(pal, "a"), P(pal, "b"), P(pal, "c")
    leaf, hi = P(pal, "leaf"), P(pal, "leaf_hi")
    for ang in range(0, 360, 45):
        cv.leaf(x, y, ang, 9, 3.4, leaf if ang % 90 else hexc("#4b8a33"), hi)
    cv.ell(x, y, 5, 5, a)
    cv.ell(x - 1, y - 1, 3, 3, b)
    cv.px(x - 2, y - 2, c); cv.px(x + 2, y + 1, shade(a, 0.7)); cv.px(x, y + 3, shade(a, 0.7))
    # little pebbles
    for (px_, py_) in ((x + 7, y + 8), (x - 8, y + 7)):
        cv.ell(px_, py_, 1, 1, hexc("#8a8a8a"))


def bloom_air(cv, pal, x, y):
    a, b, c = P(pal, "a"), P(pal, "b"), P(pal, "c")
    # dandelion puff
    for i in range(14):
        ang = math.radians(i * (360 / 14))
        ex, ey = x + math.cos(ang) * 8, y + math.sin(ang) * 7
        cv.line(x, y, ex, ey, hexc("#f2f2f2"))
        cv.ell(ex, ey, 1, 1, c)
    cv.ell(x, y, 3, 3, a)
    cv.px(x - 1, y - 1, b)
    # wind swirls
    w = hexc("#ffffff", 220)
    cv.curve((x - 18, y - 4), (x - 13, y - 9), (x - 9, y - 6), w, w=1)
    cv.curve((x + 11, y + 6), (x + 16, y + 2), (x + 19, y + 7), w, w=1)
    cv.px(x + 14, y - 10, b); cv.px(x - 14, y + 9, b)


def bloom_lava(cv, pal, x, y):
    a, b, c = P(pal, "a"), P(pal, "b"), P(pal, "c")
    rock = hexc("#3a2c2c")
    cv.ell(x, y + 1, 7, 6, rock)
    for ang in (-150, -110, -70, -30):
        cv.leaf(x, y, ang, 10, 3.5, a, b)
    cv.ell(x, y, 4, 4, b)
    cv.ell(x, y - 1, 2, 2, c)
    # cracks + drips
    cv.line(x - 5, y + 3, x - 2, y + 6, b); cv.line(x + 4, y + 3, x + 2, y + 6, b)
    cv.px(x + 7, y + 6, b); cv.px(x + 7, y + 8, a); cv.px(x - 8, y + 5, c)
    for (sx, sy) in ((x - 9, y - 12), (x + 8, y - 13), (x + 1, y - 16)):
        cv.px(sx, sy, c)


def bloom_vapor(cv, pal, x, y):
    a, b, c = P(pal, "a"), P(pal, "b"), P(pal, "c")
    for ang in range(-90, 270, 60):
        cv.leaf(x, y, ang, 8, 4, b, c)
    for ang in range(-60, 300, 60):
        cv.leaf(x, y, ang, 6, 3, a, None)
    cv.ell(x, y, 3, 3, hexc("#fff3c4"))
    # steam wisps
    st = hexc("#ffffff", 200)
    for i, ox in enumerate((-6, 0, 6)):
        cv.curve((x + ox, y - 9), (x + ox - 3, y - 13 - i), (x + ox + 1, y - 18 - i), st, w=1)


def bloom_plasma(cv, pal, x, y):
    a, b, c = P(pal, "a"), P(pal, "b"), P(pal, "c")
    for i in range(8):
        ang = i * 45
        L = 11 if i % 2 == 0 else 7
        cv.leaf(x, y, ang, L, 2.6, a if i % 2 else b, c)
    cv.ell(x, y, 4, 4, b)
    cv.ell(x, y, 2, 2, c)
    # electric sparks
    sp = hexc("#fff2a8")
    cv.line(x + 10, y - 8, x + 12, y - 11, sp); cv.line(x + 12, y - 11, x + 11, y - 13, sp)
    cv.line(x - 11, y + 7, x - 13, y + 9, sp); cv.px(x - 6, y - 13, sp); cv.px(x + 13, y + 5, sp)


def bloom_mud(cv, pal, x, y):
    a, b, c = P(pal, "a"), P(pal, "b"), P(pal, "c")
    leaf = P(pal, "leaf")
    # lotus/cattail: wide lily pad + brown cattail
    cv.leaf(x, y + 4, 200, 12, 4, leaf, P(pal, "leaf_hi"))
    cv.leaf(x, y + 4, -20, 12, 4, leaf, P(pal, "leaf_hi"))
    cv.ell(x, y - 3, 3, 8, a)
    cv.line(x - 1, y - 9, x - 1, y + 1, b)
    cv.px(x - 1, y - 9, c)
    cv.line(x, y - 12, x, y - 15, P(pal, "stem"))
    # drips
    for (dx, dy) in ((-3, 6), (3, 7)):
        cv.px(x + dx, y + dy, b); cv.px(x + dx, y + dy + 1, a)


def bloom_sand(cv, pal, x, y):
    a, b, c = P(pal, "a"), P(pal, "b"), P(pal, "c")
    # desert rose
    for ang in range(0, 360, 72):
        cv.leaf(x, y, ang - 90, 9, 4.2, b, c)
    for ang in range(36, 396, 72):
        cv.leaf(x, y, ang - 90, 6, 3, a, None)
    cv.ell(x, y, 2, 2, hexc("#c9733f"))
    # sand grains blowing
    g = hexc("#e8c48f")
    for (gx, gy) in ((x + 11, y - 3), (x + 13, y - 1), (x + 15, y - 4), (x - 12, y + 2), (x - 14, y)):
        cv.px(gx, gy, g)


def bloom_ice(cv, pal, x, y):
    a, b, c = P(pal, "a"), P(pal, "b"), P(pal, "c")
    for i in range(6):
        ang = math.radians(i * 60 - 90)
        ex, ey = x + math.cos(ang) * 10, y + math.sin(ang) * 10
        cv.line(x, y, ex, ey, b, w=2)
        # little branches
        mx, my = x + math.cos(ang) * 6, y + math.sin(ang) * 6
        for s in (-1, 1):
            a2 = ang + s * 0.8
            cv.line(mx, my, mx + math.cos(a2) * 3, my + math.sin(a2) * 3, c)
        cv.px(ex, ey, c)
    cv.ell(x, y, 3, 3, a)
    cv.px(x - 1, y - 1, c)


BLOOMS = dict(earth=bloom_earth, air=bloom_air, lava=bloom_lava, vapor=bloom_vapor, plasma=bloom_plasma,
              mud=bloom_mud, sand=bloom_sand, ice=bloom_ice)


def flower(kind, stage):
    pal = PAL[kind]
    cv = Canvas()
    draw_base(cv, kind, pal)
    rnd = random.Random(sum(map(ord, kind)))
    sway = rnd.choice([-3, -2, 2, 3])
    if stage == 1:
        pts = draw_stem(cv, pal, BASE_Y - 13, sway // 2, 1)
        x, y = pts[-1]
        cv.leaf(x, y + 2, -35, 6, 2.3, P(pal, "leaf"), P(pal, "leaf_hi"))
        cv.leaf(x, y + 2, 215, 6, 2.3, P(pal, "leaf"), P(pal, "leaf_hi"))
        bud(cv, pal, x, y - 2, 2)
    elif stage == 2:
        pts = draw_stem(cv, pal, BASE_Y - 23, sway, 2)
        leaves(cv, pal, pts, 2, 8)
        x, y = pts[-1]
        bud(cv, pal, x, y - 3, 3)
        cv.leaf(x, y - 1, -60, 5, 2, P(pal, "leaf"))
        cv.leaf(x, y - 1, 240, 5, 2, P(pal, "leaf"))
    else:
        pts = draw_stem(cv, pal, BASE_Y - 27, sway, 3)
        leaves(cv, pal, pts, 3, 10)
        x, y = pts[-1]
        BLOOMS[kind](cv, pal, x, y - 5)
    cv.outline(hexc(pal["out"]))
    cv.save(f"flower_{kind}_{stage}")


# --------------------------------------------------------------------------------------
# SEED BAGS  (re-uses the shape of the original fireseed bag, swapping the emblem)
# --------------------------------------------------------------------------------------
def seed_bag(kind, emblem):
    base = Image.open(os.path.join("Sprites", "fireseed.png")).convert("RGBA")
    px = base.load()
    bag, inner = (255, 202, 142, 255), (255, 217, 173, 255)
    for y in range(11, 25):
        for x in range(9, 24):
            if px[x, y][3] > 0 and px[x, y] not in (bag,):
                px[x, y] = inner
    em = Canvas(32, 32)
    emblem(em)
    base.alpha_composite(em.im, (0, -3))
    base.save(os.path.join(OUT, f"seed_{kind}.png"))


def em_earth(cv):
    cv.leaf(16, 25, -60, 7, 3, hexc("#5c9e3f"), hexc("#9fd66b"))
    cv.leaf(16, 25, 240, 7, 3, hexc("#4b8a33"), None)
    cv.ell(16, 24, 2, 1, hexc("#8d6544"))


def em_air(cv):
    w = hexc("#ff9900")
    cv.curve((11, 18), (17, 14), (21, 19), w, w=1)
    cv.curve((11, 22), (19, 19), (22, 23), hexc("#ffcc4d"), w=1)
    cv.curve((12, 26), (16, 24), (19, 26), w, w=1)


def em_fusion(c1, c2):
    def f(cv):
        cv.poly([(16, 15), (21, 21), (16, 27), (11, 21)], hexc(c1))
        cv.poly([(16, 15), (21, 21), (16, 21)], hexc(c2))
        cv.poly([(16, 27), (11, 21), (16, 21)], hexc(c2))
        cv.px(14, 19, hexc("#ffffff"))
    return f


# --------------------------------------------------------------------------------------
# CREATURES / MAGE / CRITTERS / ICONS
# --------------------------------------------------------------------------------------
def salamander():
    cv = Canvas(32, 32)
    body, belly, spot, out = hexc("#e2584a"), hexc("#ffb347"), hexc("#ffd23a"), hexc("#3a1410")
    cv.curve((4, 20), (10, 26), (14, 22), body, w=3)  # tail
    cv.ell(17, 21, 6, 3, body)
    cv.ell(24, 19, 4, 3, body)  # head
    cv.line(13, 23, 17, 23, belly)
    for lx in (13, 20):
        cv.line(lx, 23, lx - 2, 26, body, 2)
        cv.line(lx + 1, 23, lx + 3, 26, body, 2)
    cv.px(15, 19, spot); cv.px(19, 20, spot); cv.px(9, 24, spot)
    cv.px(25, 18, hexc("#000000")); cv.px(26, 18, hexc("#ffffff"))
    cv.px(27, 20, hexc("#ff8a8a"))
    # little flame on tail
    cv.px(3, 18, hexc("#ffd23a")); cv.px(3, 19, hexc("#ff7a12")); cv.px(4, 17, hexc("#ff7a12"))
    cv.outline(out); cv.save("creature_salamander")


def armadillo():
    cv = Canvas(32, 32)
    shell, band, skin, out = hexc("#9a8470"), hexc("#7a6552"), hexc("#d9b99b"), hexc("#2e241c")
    cv.ell(15, 20, 9, 6, shell)
    cv.rect(6, 20, 24, 23, shell)
    for bx in (10, 14, 18):
        cv.line(bx, 15, bx, 23, band)
    cv.ell(25, 21, 3, 2, skin)  # head
    cv.poly([(25, 18), (26, 15), (27, 18)], skin)  # ear
    cv.px(26, 20, hexc("#000000"))
    cv.px(28, 22, hexc("#a87a5a"))
    for lx in (9, 20):
        cv.rect(lx, 24, lx + 1, 25, skin)
    cv.line(5, 22, 3, 24, skin)  # tail
    cv.px(12, 16, hexc("#c4ad96")); cv.px(16, 15, hexc("#c4ad96"))
    cv.outline(out); cv.save("creature_armadillo")


def ray():
    cv = Canvas(32, 32)
    body, belly, out = hexc("#4a86e8"), hexc("#9cc3ff"), hexc("#122a55")
    cv.poly([(16, 9), (29, 17), (16, 22), (3, 17)], body)
    cv.poly([(16, 12), (24, 17), (16, 20), (8, 17)], belly)
    cv.curve((16, 21), (18, 26), (14, 30), body, w=1)
    cv.px(13, 14, hexc("#000000")); cv.px(19, 14, hexc("#000000"))
    cv.px(14, 17, hexc("#ff9cc0")); cv.px(18, 17, hexc("#ff9cc0"))
    cv.px(9, 15, hexc("#ffffff")); cv.px(23, 15, hexc("#ffffff"))
    cv.outline(out); cv.save("creature_ray")


def parakeet():
    cv = Canvas(32, 32)
    body, wing, head, beak, out = hexc("#7fc243"), hexc("#4f9a2a"), hexc("#ffd23a"), hexc("#ff9900"), hexc("#1f3312")
    cv.poly([(10, 27), (13, 21), (12, 30)], hexc("#4a86e8"))  # tail
    cv.ell(16, 19, 6, 7, body)
    cv.ell(17, 11, 5, 5, head)
    cv.leaf(13, 16, 110, 9, 3, wing, hexc("#9fd66b"))
    cv.poly([(21, 11), (24, 13), (21, 14)], beak)
    cv.px(19, 10, hexc("#000000")); cv.px(18, 9, hexc("#ffffff"))
    cv.px(16, 13, hexc("#ff7a7a"))
    cv.line(14, 26, 14, 28, beak); cv.line(18, 26, 18, 28, beak)
    cv.outline(out); cv.save("creature_parakeet")


def mage(frame):
    cv = Canvas(48, 64)
    robe, robe_d, skin, hair, hat, hat_b, star, out = (hexc("#7a5cc7"), hexc("#5a3f9e"), hexc("#ffd9b8"),
                                                       hexc("#ff8fb1"), hexc("#4b3a8c"), hexc("#ffcc4d"),
                                                       hexc("#fff6a8"), hexc("#1e1633"))
    bob = 1 if frame == 1 else 0
    # robe
    cv.poly([(24, 30 + bob), (34, 58), (14, 58)], robe)
    cv.poly([(24, 30 + bob), (24, 58), (14, 58)], robe_d)
    cv.rect(14, 57, 34, 58, robe_d)
    # boots
    cv.rect(17, 59, 21, 60, hexc("#6b4a2f")); cv.rect(27, 59, 31, 60, hexc("#6b4a2f"))
    # arms + watering can
    cv.line(17, 36 + bob, 11, 44, robe, 3)
    cv.line(31, 36 + bob, 36, 42 + bob, robe, 3)
    cv.ell(10, 45, 2, 2, skin); cv.ell(37, 43 + bob, 2, 2, skin)
    can = hexc("#7fb3c9")
    cv.rect(37, 42 + bob, 43, 48 + bob, can)
    cv.line(43, 44 + bob, 47, 40 + bob, can, 2)
    cv.line(38, 41 + bob, 42, 41 + bob, hexc("#c9ecf7"))
    # head + hair
    cv.ell(24, 26 + bob, 8, 7, hair)
    cv.ell(24, 27 + bob, 6, 6, skin)
    cv.rect(16, 26 + bob, 18, 36 + bob, hair); cv.rect(30, 26 + bob, 32, 36 + bob, hair)
    cv.px(21, 27 + bob, hexc("#000000")); cv.px(27, 27 + bob, hexc("#000000"))
    cv.px(20, 29 + bob, hexc("#ff9cc0")); cv.px(28, 29 + bob, hexc("#ff9cc0"))
    cv.line(23, 30 + bob, 25, 30 + bob, hexc("#c0605a"))
    # hat
    cv.ell(24, 21 + bob, 14, 3, hat)
    cv.poly([(16, 21 + bob), (32, 21 + bob), (29, 10 + bob), (34, 2 + bob), (22, 8 + bob)], hat)
    cv.rect(17, 18 + bob, 31, 19 + bob, hat_b)
    cv.px(26, 13 + bob, star); cv.px(25, 13 + bob, star); cv.px(26, 12 + bob, star)
    # robe trim + star
    cv.line(14, 56, 34, 56, hat_b)
    cv.px(24, 44, star); cv.px(23, 45, star); cv.px(25, 45, star); cv.px(24, 46, star)
    cv.outline(out)
    cv.save(f"mage_{frame}")


def pest():
    cv = Canvas(20, 20)
    body, shell, out = hexc("#6b2d8c"), hexc("#9b4dca"), hexc("#200a2c")
    for ly in (9, 12, 15):
        cv.line(3, ly, 17, ly + 1, hexc("#3a1a4a"))
    cv.ell(10, 12, 5, 5, shell)
    cv.ell(10, 6, 3, 3, body)
    cv.line(10, 8, 10, 16, body)
    cv.px(8, 5, hexc("#b6ff6a")); cv.px(12, 5, hexc("#b6ff6a"))
    cv.line(8, 3, 6, 1, body); cv.line(12, 3, 14, 1, body)
    cv.px(8, 11, hexc("#d9a3ff")); cv.px(12, 14, hexc("#d9a3ff"))
    cv.outline(out); cv.save("pest")


def ladybug():
    cv = Canvas(20, 20)
    gold, gold_d, out = hexc("#ffd23a"), hexc("#e0a400"), hexc("#3a2a00")
    for ly in (10, 13, 16):
        cv.line(4, ly, 16, ly, hexc("#3a2a00"))
    cv.ell(10, 12, 6, 6, gold)
    cv.ell(10, 5, 3, 2, hexc("#2b2b2b"))
    cv.line(10, 7, 10, 18, gold_d)
    for (sx, sy) in ((7, 10), (13, 10), (7, 15), (13, 15)):
        cv.px(sx, sy, hexc("#2b2b2b"))
    cv.px(8, 8, hexc("#fff6d6")); cv.px(9, 4, hexc("#ffffff"))
    cv.outline(out); cv.save("ladybug")


def mana_cloud():
    cv = Canvas(48, 32)
    c1, c2, c3, out = hexc("#6fa8ff"), hexc("#9cc3ff"), hexc("#d8e7ff"), hexc("#1d3a7a")
    for (cx, cy, r) in ((14, 17, 8), (24, 12, 10), (34, 17, 8), (24, 20, 9)):
        cv.ell(cx, cy, r, r * 0.8, c1)
    for (cx, cy, r) in ((22, 10, 5), (14, 15, 4)):
        cv.ell(cx, cy, r, r * 0.7, c2)
    cv.px(20, 8, c3); cv.px(21, 8, c3); cv.px(13, 13, c3)
    # sparkle
    sp = hexc("#fff6a8")
    for (sx, sy) in ((31, 12), (9, 20)):
        cv.px(sx, sy, sp); cv.px(sx - 1, sy, sp); cv.px(sx + 1, sy, sp); cv.px(sx, sy - 1, sp); cv.px(sx, sy + 1, sp)
    # face
    cv.px(20, 18, hexc("#1d3a7a")); cv.px(28, 18, hexc("#1d3a7a"))
    cv.line(23, 21, 25, 21, hexc("#1d3a7a"))
    cv.outline(out); cv.save("mana_cloud")


def rain_drop():
    cv = Canvas(8, 12)
    cv.poly([(4, 0), (7, 7), (4, 11), (1, 7)], hexc("#7fb7ff"))
    cv.px(3, 6, hexc("#e6f2ff"))
    cv.save("drop")


def coin():
    cv = Canvas(16, 16)
    cv.ell(8, 8, 6, 6, hexc("#e0a400"))
    cv.ell(8, 8, 4, 4, hexc("#ffd23a"))
    cv.line(8, 5, 8, 11, hexc("#e0a400"))
    cv.px(6, 5, hexc("#fff6d6"))
    cv.outline(hexc("#5a3a00")); cv.save("coin")


def scroll():
    cv = Canvas(16, 16)
    paper, roll, out = hexc("#f3e2b8"), hexc("#d3b27a"), hexc("#4a3214")
    cv.rect(4, 3, 12, 12, paper)
    cv.ell(4, 3, 2, 2, roll); cv.ell(12, 12, 2, 2, roll)
    cv.rect(3, 3, 3, 12, roll)
    for ly in (6, 8, 10):
        cv.line(6, ly, 10, ly, hexc("#a68a5a"))
    cv.px(10, 4, hexc("#8e7cc3"))
    cv.outline(out); cv.save("scroll")


def shovel():
    cv = Canvas(16, 16)
    cv.line(3, 3, 9, 9, hexc("#a0682c"), 2)
    cv.poly([(9, 8), (14, 11), (12, 14), (8, 10)], hexc("#b8c4cc"))
    cv.px(11, 11, hexc("#ffffff"))
    cv.outline(hexc("#2a2a2a")); cv.save("shovel")


def can_icon():
    cv = Canvas(16, 16)
    cv.rect(3, 6, 10, 13, hexc("#7fb3c9"))
    cv.line(10, 8, 14, 4, hexc("#7fb3c9"), 2)
    cv.line(4, 5, 8, 5, hexc("#c9ecf7"))
    cv.outline(hexc("#1d3a4a")); cv.save("can")


def sparkle():
    cv = Canvas(8, 8)
    c = hexc("#fff6a8")
    cv.line(4, 0, 4, 7, c); cv.line(0, 4, 7, 4, c)
    cv.px(4, 4, hexc("#ffffff"))
    cv.save("sparkle")


def vase_front():
    """Front lip of the original vase so flowers look planted *inside* the pot."""
    base = Image.open(os.path.join("Sprites", "emptyvasef1.png")).convert("RGBA")
    px = base.load()
    w, h = base.size
    # find the vase opening row (first row from top with content) and keep everything below the rim
    top = next(y for y in range(h) if any(px[x, y][3] for x in range(w)))
    cut = top + 4
    for y in range(cut):
        for x in range(w):
            px[x, y] = (0, 0, 0, 0)
    base.save(os.path.join(OUT, "vase_front.png"))
    soil = Image.open(os.path.join("Sprites", "emptyvasef1.png")).convert("RGBA")
    soil.save(os.path.join(OUT, "vase.png"))


# --------------------------------------------------------------------------------------
# BACKGROUND (cozy greenhouse / flower shop) 400x225 -> scaled x4 in engine
# --------------------------------------------------------------------------------------
def background():
    W, H = 400, 225
    cv = Canvas(W, H)
    rnd = random.Random(7)
    # sky gradient through the glass
    for y in range(H):
        t = y / H
        c = (int(255 - 60 * t), int(214 - 20 * t), int(196 + 30 * t), 255)
        cv.line(0, y, W, y, c)
    # distant hills
    for x in range(W):
        h1 = 120 + int(8 * math.sin(x / 23) + 6 * math.sin(x / 9.0))
        cv.line(x, h1, x, H, hexc("#a8d08d"))
        h2 = 135 + int(7 * math.sin(x / 31 + 2) + 4 * math.sin(x / 13.0))
        cv.line(x, h2, x, H, hexc("#86bb6c"))
    # clouds
    for (cx, cy) in ((60, 30), (190, 20), (320, 38)):
        for i in range(5):
            cv.ell(cx + i * 7 - 14, cy + (i % 2) * 3, 9, 5, hexc("#fff4ec"))
    # greenhouse frame
    frame, frame_d = hexc("#f3efe6"), hexc("#c9bfae")
    for x in range(0, W + 1, 50):
        cv.rect(x - 2, 0, x + 1, 150, frame)
        cv.line(x + 1, 0, x + 1, 150, frame_d)
    for y in (0, 48, 100):
        cv.rect(0, y, W, y + 3, frame)
        cv.line(0, y + 3, W, y + 3, frame_d)
    # glass shine
    for x in range(10, W, 50):
        cv.line(x, 60, x + 14, 46, hexc("#ffffff", 90))
        cv.line(x + 4, 62, x + 16, 50, hexc("#ffffff", 60))
    # hanging plants
    for x in (25, 125, 275, 375):
        cv.line(x, 4, x, 26, hexc("#8a6a4a"))
        cv.poly([(x - 7, 26), (x + 7, 26), (x + 5, 34), (x - 5, 34)], hexc("#c76b4a"))
        for i in range(6):
            cv.leaf(x - 4 + i * 2, 27, 90 + rnd.randint(-40, 40), rnd.randint(6, 14), 2.5, hexc("#5c9e3f"))
    # back counter / shelf with pots
    cv.rect(0, 150, W, 158, hexc("#b07a4f"))
    cv.line(0, 150, W, 150, hexc("#d49a6a"))
    cv.rect(0, 158, W, 162, hexc("#7a4f32"))
    for x in range(12, W, 34):
        col = rnd.choice(["#c76b4a", "#e0a080", "#8fb3c9", "#d9b36a"])
        cv.poly([(x - 6, 141), (x + 6, 141), (x + 4, 150), (x - 4, 150)], hexc(col))
        fl = rnd.choice(["#ff8fb1", "#ffd23a", "#9cc3ff", "#ff9900", "#c38cff", "#ffffff"])
        cv.line(x, 141, x, 134, hexc("#5c9e3f"))
        cv.ell(x, 132, 3, 3, hexc(fl))
        cv.px(x, 132, hexc("#fff6a8"))
    # wooden floor
    for y in range(162, H):
        cv.line(0, y, W, y, hexc("#9c6b47") if (y // 9) % 2 == 0 else hexc("#94653f"))
    for y in range(162, H, 9):
        cv.line(0, y, W, y, hexc("#7a4f32"))
        off = (y // 9) * 37 % 80
        for x in range(off, W, 80):
            cv.line(x, y, x, y + 8, hexc("#7a4f32"))
    # rug under the garden
    cv.ell(150, 205, 120, 18, hexc("#c25b6a"))
    cv.ell(150, 205, 112, 14, hexc("#e48a8a"))
    cv.ell(150, 205, 100, 10, hexc("#c25b6a"))
    cv.save("background", scale=4)


def grass_tile():
    cv = Canvas(32, 32)
    rnd = random.Random(3)
    cv.rect(0, 0, 31, 31, hexc("#7a5636"))
    for _ in range(70):
        x, y = rnd.randint(0, 31), rnd.randint(0, 31)
        cv.px(x, y, rnd.choice([hexc("#6b4a2f"), hexc("#8d6544"), hexc("#5e4029")]))
    cv.save("soil_tile", scale=2)


def main():
    for kind in PAL:
        for s in (1, 2, 3):
            flower(kind, s)
    # seeds
    for name, fn in (("earth", em_earth), ("air", em_air),
                     ("lava", em_fusion("#d1230f", "#6b4a2f")), ("vapor", em_fusion("#ead1dc", "#4a86e8")),
                     ("plasma", em_fusion("#8e7cc3", "#ff9900")), ("mud", em_fusion("#38761d", "#4a86e8")),
                     ("sand", em_fusion("#f9cb9c", "#a0682c")), ("ice", em_fusion("#00ffff", "#ffffff"))):
        seed_bag(name, fn)
    salamander(); armadillo(); ray(); parakeet()
    mage(0); mage(1)
    pest(); ladybug(); mana_cloud(); rain_drop(); coin(); scroll(); shovel(); can_icon(); sparkle()
    vase_front()
    background(); grass_tile()
    print("sprites written to", OUT)


if __name__ == "__main__":
    main()
