"""Draws the three maps as survey sheets: ui/map.jpg, ui/map_mountain.jpg, and the open land twice: ui/map_land.jpg is what
everybody knows (hills, water, roads), ui/map_land_ink.jpg has everything on it and shows through where he has been (chart.gdshader).
    godot --headless -s tools/godot/dump_maps.gd && python3 tools/make_maps.py [valley|mountain|land]
The trees of the two chapters are kept in tools/land/trees.json (they were read once from a photograph from above)."""
import json, math, os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy.ndimage import gaussian_filter, label, center_of_mass, zoom
from skimage.measure import find_contours

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
PAPER, INK = (236, 231, 214), (43, 45, 48)
BROWN, GREEN, WATER, DEEP, ROAD = (158, 104, 66), (178, 192, 148), (132, 172, 188), (62, 104, 126), (222, 162, 84)
HOUSE = {"house_ruin_a": (3.9, 3.2), "house_ruin_b": (3.1, 2.9), "house_ruin_c": (4.4, 2.9), "house_a": (3.4, 2.9), "cell": (2.0, 1.8), "tower": (1.6, 1.6), "tent_a": (1.9, 2.6), "tent_b": (2.4, 3.3), "truck": (1.3, 3.5)}
B = json.load(open(f"{ROOT}/tools/land/buildings.json"))
TREES = f"{ROOT}/tools/land/trees.json"
kept = json.load(open(TREES)) if os.path.exists(TREES) else {}


def lines(path, names):
    src = open(f"{ROOT}/{path}").read()
    return {n: [tuple(map(float, a.split(","))) for a in re.findall(r"Vector2\(([^)]*)\)", re.search(rf"const {n} := \[(.*?)\]\n", src).group(1))] for n in names}


def smooth(p, n=12):
    """Catmull-Rom through the corners."""
    p = [p[0]] + list(p) + [p[-1]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = (np.array(q) for q in p[i - 1:i + 3])
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    out = np.array(out + [tuple(p[-2])])
    # Even steps of half a metre, so that broken lines are broken evenly.
    far = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(out, axis=0).T))])
    at = np.arange(0, far[-1], 0.5)
    return list(zip(np.interp(at, far, out[:, 0]), np.interp(at, far, out[:, 1])))


def draw(w, pale=False):
    d = json.load(open(f"/tmp/maps/{w}.json"))
    land = w == "land"
    W, D = d["size"]
    ox, oz = d["origin"]
    h = np.fromfile(f"/tmp/maps/{w}.raw", np.float32).reshape(D, W)
    k = 4.0 if land else 16.0            # dots to a metre while drawing
    S = (round((W - 1) * k), round((D - 1) * k)) if land else (round(W * k), round(D * k))
    out = (2048, 2048) if land else (W * 8, D * 8)
    im = Image.new("RGB", S, PAPER)
    P = lambda x, z: ((x - ox) * k, (z - oz) * k)
    u = 2.0 if land else 1.0             # how thick a line is, against the campaign sheets

    def tint(mask, colour, a):
        """mask: land-sized picture of 0..1."""
        m = Image.fromarray((np.clip(mask, 0, 1) * 255 * a).astype(np.uint8)).resize(S, Image.BICUBIC)
        im.paste(Image.new("RGB", S, colour), (0, 0), m)

    # Woods.
    if land:
        trees = [] if pale else d["trees"]
    else:
        if w not in kept:
            old = np.asarray(Image.open(f"{ROOT}/ui/{'map' if w == 'valley' else 'map_mountain'}.jpg").convert("RGB").resize((W * 4, D * 4))).astype(float) / 255
            lum = gaussian_filter(old @ [0.3, 0.59, 0.11], 2.2)
            dark = lum < gaussian_filter(lum, 26) * 0.80
            lab, n = label(dark)
            kept[w] = []
            for i, (cy, cx) in enumerate(center_of_mass(dark, lab, range(1, n + 1))):
                size = (lab[max(int(cy) - 14, 0):int(cy) + 14, max(int(cx) - 14, 0):int(cx) + 14] == i + 1).sum()
                if size > 40:
                    kept[w].append([round(cx / 4 + ox, 1), round(cy / 4 + oz, 1)])
        # What stands in a house or on the road was its shadow.
        full = [(t[1], t[2]) for t in d["things"] if re.sub(r"[\d_@]+$", "", t[0]) in HOUSE]
        trees = [q for q in kept[w] if all(math.hypot(q[0] - x, q[1] - z) > 5.0 for x, z in full)]
    t = np.zeros((D, W))
    for x, z in trees:
        i, j = int(z - oz), int(x - ox)
        if 0 <= i < D and 0 <= j < W:
            t[i, j] += 1
    t = gaussian_filter(t, 9 if land else 5)
    tint(np.clip((t / (0.010 if land else 0.022)) - 0.35, 0, 1), GREEN, 0.75)

    # What kind of land: a breath of colour, the way old sheets were washed by hand.
    if land:
        fit = lambda f: np.stack([np.asarray(q.resize((W, D))) for q in Image.open(f"{ROOT}/world/{f}_land.png").split()], 2).astype(float) / 255
        mix = fit("kinds")
        sp = fit("splat")
        tint(gaussian_filter(mix[..., 1], 16), (214, 158, 118), 0.42)
        tint(gaussian_filter(mix[..., 3] * (h > 0.1), 3), (240, 214, 150), 0.75)
        tint(gaussian_filter(np.clip(sp[..., 1] - 0.55, 0, 1) * 2.0, 6), (186, 204, 148), 0.55)

    # The light comes from the north-west, as on every map.
    s = gaussian_filter(h, 2.5 if land else 1.6)
    gz, gx = np.gradient(s)
    shade = np.clip((gx + gz) * (1.05 if land else 0.75), -1, 1)
    tint(np.clip(-(-shade), 0, 1), (92, 88, 92), 0.34 if pale else 0.52)
    tint(np.clip(-shade, 0, 1), (255, 252, 240), 0.55)

    dr = ImageDraw.Draw(im)

    def ln(pts, c, wide):
        q = [P(*p) for p in pts]
        dr.line(q, fill=c, width=max(round(wide), 1), joint="curve")
        if wide > 12:
            # Round joints: the wide lines of PIL leave gaps in a bend.
            r = wide * 0.5 - 0.5
            for a, b in q[1:-1]:
                dr.ellipse([a - r, b - r, a + r, b + r], fill=c)


    # Contours, every fifth one stronger.
    step = 4.0 if land else 1.5
    for i, level in enumerate(np.arange(math.floor(h.min() / step) * step, h.max(), step)):
        if land and level < 0.6:
            continue
        strong = round(level / step) % 5 == 0
        if pale and round(level / step) % 5 in (1, 3):
            continue
        a = (0.68 if strong else 0.45) * (0.55 if pale else 1.0)
        c = tuple(round(PAPER[q] * (1 - a) + BROWN[q] * a) for q in range(3))
        for q in find_contours(gaussian_filter(h, 2.0 if land else 1.2), level):
            if len(q) > (50 if land else 16):
                ln([(p[1] + ox, p[0] + oz) for p in q[::(2 if land else 1)]], c, (3.4 if strong else 2.0) * u * (0.9 if land else 1.0))

    # Water.
    if land:
        sea = zoom(h, 2, order=1)
        tint((h < 0.05).astype(float), WATER, 1.0)
        for q in find_contours(h, 0.05):
            if len(q) > 60:
                ln([(p[1] + ox, p[0] + oz) for p in q], DEEP, 5)
        for depth in (3, 8, 15):
            from scipy.ndimage import distance_transform_edt
            far = distance_transform_edt(h < 0.05)
            for q in find_contours(gaussian_filter(far, 2), depth * 1.6):
                if len(q) > 60:
                    ln([(p[1] + ox, p[0] + oz) for p in q], tuple(round(WATER[i] * .72 + DEEP[i] * .28) for i in range(3)), 2)
        riv = [(x, z) for x, z in d["river"] if z < 446]
        ln(riv, DEEP, 9.4 * k); ln(riv, WATER, 8.0 * k)
    elif w == "valley":
        f = lambda x: 47.5 + math.sin(x * .045) * 5 + math.sin(x * .017 + 1) * 4 - (math.sin(8 * .045) * 5 + math.sin(8 * .017 + 1) * 4)
        r = [(x, f(x)) for x in np.arange(ox, ox + W, 1.0)]
        # A bed that is almost dry: two broken banks and a thread of water.
        for side in (-4.6, 4.6):
            for i in range(0, len(r) - 4, 6):
                ln([(x, z + side) for x, z in r[i:i + 5]], (120, 128, 128), 3)
        ln(r, WATER, 5.6 * k * 0.55); ln(r, DEEP, 4)
    else:
        g = lambda x: GORGE(x)
        r = [(x, g(x)) for x in np.arange(ox, ox + W, 1.0)]
        ln(r, DEEP, 9.6 * k); ln(r, WATER, 8.6 * k)
        L = lines("tools/godot/bake_mountain.gd", ["WATER", "SPRING"])
        for n in L:
            q = smooth(L[n]); ln(q, DEEP, 2.6 * k); ln(q, WATER, 2.0 * k)
        # Rock faces of the gorge.
        for i, (x, z) in enumerate(r[::3]):
            for side in (-1, 1):
                ln([(x, z + side * 6.0), (x + 0.8, z + side * (8.2 + i % 3))], (96, 84, 74), 4)

    # Fields.
    if land:
        page = np.asarray(Image.open(f"{ROOT}/world/splat_land.png")) if False else None

    # Trees, one sign each.
    rng = np.random.default_rng(3)
    for x, z in trees:
        a, b = P(x, z)
        q = (1.5 if land else 1.25) * k * rng.uniform(0.8, 1.15)
        dr.ellipse([a - q * .72, b - q * .72, a + q, b + q], fill=(140, 152, 118))
        dr.ellipse([a - q, b - q, a + q * .8, b + q * .8], fill=(116, 138, 92), outline=(74, 92, 64), width=max(round(1.4 * u), 1))

    # Ways.
    if land:
        if not pale:
            # Footpaths, trodden and not built: broken lines.
            for q in json.load(open(f"{ROOT}/build/land/land.json"))["paths"]:
                q = smooth(q, 6)
                for i in range(0, len(q) - 4, 9):
                    ln(q[i:i + 6], (74, 66, 58), 0.62 * k)
        for n, pts in d["roads"].items():
            small = n in ("light", "coast")
            ln(pts, (128, 122, 112) if pale else INK, (4.6 if small else 7.4) * k * (.7 if pale else .85))
        for n, pts in d["roads"].items():
            small = n in ("light", "coast")
            ln(pts, (244, 239, 224) if small or pale else ROAD, (3.0 if small else 5.4) * k * (.7 if pale else .85))
        for x, z, *_ in json.loads(d["bridges"]):
            a, b = P(x, z)
            for s_ in (-1, 1):
                dr.line([(a - 8.5 * k, b + s_ * 3.6 * k), (a + 8.5 * k, b + s_ * 3.6 * k)], fill=INK, width=6)
    if land and not pale:
        a, b = P(130, -340); c, e = P(390, -320)
        dr.rectangle([a, b, c, e], fill=(214, 208, 192), outline=INK, width=6)
        for x in range(146, 380, 16):
            q = P(x, -330); dr.line([q, (q[0] + 8 * k, q[1])], fill=INK, width=5)
    if not land:
        way = lines("tools/godot/bake_world.gd", ["ROAD", "TRACK", "TRAIL", "TRAIL_CAVE"]) if w == "valley" else lines("tools/godot/bake_mountain.gd", ["MULE", "UPROAD", "FALLS", "LEDGE", "BEYOND"])
        for n, q in way.items():
            q = smooth(q)
            if n == "ROAD":
                ln(q, INK, 4.2 * k); ln(q, ROAD, 3.4 * k)
            elif n in ("TRACK", "MULE", "UPROAD"):
                ln(q, INK, 3.0 * k); ln(q, (250, 246, 232), 2.1 * k)
            else:
                for i in range(0, len(q) - 5, 9):
                    ln(q[i:i + 6], INK, 0.7 * k)

    # What people have built.
    def box(x, z, hw, hd, deg, fill, edge=INK, wide=4, a_is_deg=True):
        a = math.radians(deg) if a_is_deg else deg
        c, s_ = math.cos(a), math.sin(a)
        pts = [P(x + u_ * c + v * s_, z - u_ * s_ + v * c) for u_, v in ((-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd))]
        dr.polygon(pts, fill=fill)
        dr.line(pts + [pts[0], pts[1]], fill=edge, width=wide, joint="curve")

    if land and not pale:
        for n, x, _y, z, deg, zone in d["houses"]:
            box(x, z, B[n]["w"] / 2, B[n]["d"] / 2, deg, INK if zone not in ("town",) else (84, 48, 40), wide=5)
    for th in [] if pale else d["things"]:
        n = re.sub(r"[\d_@]+$", "", th[0]) if not land else th[0]
        x, z = th[1], th[2]
        if land and n in ("wall_a", "wall_b"):
            c, s_ = math.cos(math.radians(th[3])), math.sin(math.radians(th[3]))
            ln([(x - 2.0 * c, z + 2.0 * s_), (x + 2.0 * c, z - 2.0 * s_)], (128, 104, 84), 0.42 * k)
        elif n == "cliff_a":
            # A rock face: a strong edge, and strokes the way it falls.
            a = math.radians(th[3]); c, s_ = math.cos(a), math.sin(a)
            at_ = lambda u_, v: (x + u_ * c + v * s_, z - u_ * s_ + v * c)
            ln([at_(-3.6, -1.2), at_(0, -1.9), at_(3.6, -1.2)], (96, 72, 56), 0.8 * k)
            for u_ in (-2.8, -1.4, 0, 1.4, 2.8):
                ln([at_(u_, -1.5), at_(u_ * 1.05, 1.3 + 0.5 * (int(u_ * 10) % 2))], (110, 84, 66), 0.36 * k)
        elif n in ("wall_a", "wall_b"):
            c, s_ = math.cos(th[3]), math.sin(th[3])
            ln([(x - 2.1 * c, z + 2.1 * s_), (x + 2.1 * c, z - 2.1 * s_)], INK, 0.55 * k)
        elif n in ("bags_a",):
            c, s_ = math.cos(th[3]), math.sin(th[3])
            ln([(x - 1.5 * c, z + 1.5 * s_), (x + 1.5 * c, z - 1.5 * s_)], (150, 104, 58), 0.9 * k)
        elif n == "wire":
            c, s_ = math.cos(th[3]), math.sin(th[3])
            for i in (-1.4, 0, 1.4):
                a, b = P(x + i * c, z - i * s_)
                for q in (-1, 1):
                    dr.line([(a - 7, b - 7 * q), (a + 7, b + 7 * q)], fill=INK, width=3)
        elif n.startswith("house_ruin"):
            box(x, z, *HOUSE[n], th[3], None, wide=9, a_is_deg=False)
        elif n in ("house_a", "cell"):
            box(x, z, *HOUSE[n], th[3], INK, a_is_deg=False)
        elif n in ("tent_a", "tent_b"):
            box(x, z, *HOUSE[n], th[3], (112, 122, 92), a_is_deg=False)
        elif n == "tower":
            q = 1.9 if not land else 3.4
            box(x, z, q, q, 0, PAPER, wide=6); ln([(x - q, z - q), (x + q, z + q)], INK, 5); ln([(x - q, z + q), (x + q, z - q)], INK, 5)
        elif n == "fort_wall":
            c, s_ = math.cos(math.radians(th[3])), math.sin(math.radians(th[3]))
            ln([(x - 3.0 * c, z + 3.0 * s_), (x + 3.0 * c, z - 3.0 * s_)], INK, 1.5 * k)
        elif n in ("fort_tower", "kiln"):
            a, b = P(x, z); q = (2.6 if n == "fort_tower" else 1.7) * k; dr.ellipse([a - q, b - q, a + q, b + q], fill=INK if n == "fort_tower" else (142, 128, 112), outline=INK, width=4)
        elif n == "lighthouse":
            a, b = P(x, z); q = 3.4 * k; dr.ellipse([a - q, b - q, a + q, b + q], fill=PAPER, outline=INK, width=8); q = 1.3 * k; dr.ellipse([a - q, b - q, a + q, b + q], fill=INK)
        elif n == "well":
            a, b = P(x, z); q = 1.4 * k; dr.ellipse([a - q, b - q, a + q, b + q], fill=WATER, outline=INK, width=6)
        elif n in ("boulder_a", "boulder_b", "boulder_c", "boulder_d"):
            a, b = P(x, z); q = 0.8 * k; dr.polygon([(a - q, b + q * .7), (a - q * .3, b - q), (a + q, b + q * .7)], fill=(142, 128, 112))
        elif n == "pier":
            box(x, z, 2, 9, 0, (214, 208, 192), wide=4)

    if land:
        # The waterfall: strokes across the river.
        f = json.load(open(f"{ROOT}/build/land/land.json"))["fall"]
        for i in range(4):
            ln([(f[0] - 5.4, f[2] - 1.5 + i * 1.4), (f[0] + 5.4, f[2] - 1.5 + i * 1.4)], (250, 250, 246) if i % 2 else INK, 0.55 * k)

    # The net of the survey, and a rim.
    grid = 128 if land else 40
    over = Image.new("RGBA", S, (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    f = ImageFont.truetype(f"{ROOT}/ui/fonts/IBMPlexSansCondensed-SemiBold.ttf", 44 if land else 52)
    for i in range(1, 9):
        a = i * grid * k
        if a < S[0]: od.line([(a, 0), (a, S[1])], fill=(58, 92, 118, 92), width=3)
        if a < S[1]: od.line([(0, a), (S[0], a)], fill=(58, 92, 118, 92), width=3)
    for i in range(8):
        a = (i + 0.5) * grid * k
        if a < S[0]: od.text((a, 26), "ABCDEFGH"[i], font=f, fill=(40, 70, 94, 205), anchor="mt")
        if a < S[1]: od.text((30, a), str(i + 1), font=f, fill=(40, 70, 94, 205), anchor="lm")
    im.paste(over, (0, 0), over)
    # Paper is never quite even.
    n = gaussian_filter(rng.normal(size=(S[1] // 8, S[0] // 8)), 1.4)
    n2 = gaussian_filter(rng.normal(size=(S[1] // 8, S[0] // 8)), 26) * 20
    a = np.asarray(im.resize(out, Image.LANCZOS)).astype(np.float32)
    nn = np.asarray(Image.fromarray((n * 6 + n2 * 5).astype(np.float32)).resize(out, Image.BICUBIC))
    a = np.clip(a + nn[..., None], 0, 255)
    Image.fromarray(a.astype(np.uint8)).save(f"{ROOT}/ui/{ {'valley': 'map', 'mountain': 'map_mountain', 'land': 'map_land' if pale else 'map_land_ink'}[w] }.jpg", quality=90)
    print("MAP", w, out, "trees", len(trees))


src = open(f"{ROOT}/tools/godot/bake_mountain.gd").read()
expr = re.search(r"static func _gorge\(x: float\) -> float:\n\treturn (.*)\n", src).group(1)
GORGE = lambda x: eval(expr, {"sin": math.sin, "cos": math.cos, "absf": abs, "x": x, "smoothstep": lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(min(max((v - a) / (b - a), 0), 1))})
for w in sys.argv[1:] or ["valley", "mountain", "land"]:
    draw(w)
    if w == "land":
        draw(w, True)
json.dump(kept, open(TREES, "w"))
