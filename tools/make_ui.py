"""What the screens are made of: letters, the contour lines of the open land, the outlines of the guns, a sheet of paper.
    python3 tools/make_ui.py <folder with the unpacked npm packages @ibm/plex-sans-arabic, plex-sans-condensed, plex-serif> [heights.raw]
heights.raw: LandData.heights as 32-bit floats, 1025 x 1025 (without it the contours stay as they are)."""
import glob, os, sys
import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
UI = os.path.join(ROOT, "ui")
SRC = sys.argv[1]
for name in ["IBMPlexSansArabic-Regular", "IBMPlexSansArabic-Medium", "IBMPlexSansArabic-SemiBold", "IBMPlexSansArabic-Bold",
             "IBMPlexSansCondensed-Medium", "IBMPlexSansCondensed-SemiBold", "IBMPlexSansCondensed-Bold", "IBMPlexSerif-Italic"]:
    src = glob.glob(f"{SRC}/**/complete/woff/{name}.woff", recursive=True)[0]
    f = TTFont(src)
    f.flavor = None
    f.save(f"{UI}/fonts/{name}.ttf")

if len(sys.argv) > 2:
    from scipy.ndimage import gaussian_filter
    from skimage.measure import find_contours
    h = gaussian_filter(np.fromfile(sys.argv[2], np.float32).reshape(1025, 1025), 3.0)
    # A piece without levelled ground (towns make straight lines): 680 x 382 metres, as wide as a screen.
    x0, y0, k = 60, 300, 6.0
    im = Image.new("L", (4096, 2304), 0)
    d = ImageDraw.Draw(im)
    lo, hi = np.percentile(h, [0.5, 99.8])
    for i, level in enumerate(np.arange(np.floor(lo), hi, 1.5)):
        thick = i % 5 == 0
        for c in find_contours(h, level):
            if len(c) < 60:
                continue
            d.line([((p[1] - x0) * k, (p[0] - y0) * k) for p in c[::2]], fill=255 if thick else 140, width=7 if thick else 5, joint="curve")
    im = im.resize((2048, 1152), Image.LANCZOS)
    out = Image.new("LA", im.size, 255)
    out.putalpha(im)
    out.save(f"{UI}/contours.png")

# The guns as outlines, all to one scale.
for w in ["rifle", "smg", "lmg", "pistol", "scoped", "silent"]:
    a = Image.open(f"{UI}/items/{w}.png").convert("RGBA").getchannel("A").point(lambda v: min(255, int(v * 1.25)))
    a = a.crop(a.getbbox())
    a = a.resize((256, round(a.height * 256 / a.width)), Image.LANCZOS)
    o = Image.new("LA", a.size, 255)
    o.putalpha(a)
    o.save(f"{UI}/items/{w}_line.png")

# A letter that was folded twice and carried in a pocket.
r = np.random.default_rng(7)
W, H = 1040, 640
def cloud(s):
    n = np.asarray(Image.fromarray(r.random((max(H // s, 2), max(W // s, 2))).astype(np.float32)).resize((W, H), Image.BICUBIC))
    return n - n.mean()
t = 0.5 * cloud(260) + 0.3 * cloud(90) + 0.16 * cloud(8) + 0.10 * cloud(1)
yy, xx = np.mgrid[0:H, 0:W]
for x, s in [(W * 0.335, 1), (W * 0.668, -1)]:
    dx = xx - x - 3 * np.sin(yy / 90.0)
    t += -0.55 * np.exp(-(dx / 1.6) ** 2) + 0.12 * np.exp(-(dx / 26.0) ** 2) * np.sign(dx) * s
dy = yy - H * 0.5
t += -0.45 * np.exp(-(dy / 1.6) ** 2) + 0.10 * np.exp(-(dy / 26.0) ** 2) * np.sign(dy)
edge = np.minimum.reduce([xx, W - xx, yy, H - yy]) + 5 * cloud(60) + 2.5 * cloud(9)
t -= 0.35 * np.exp(-np.maximum(edge, 0) / 26.0)
rgb = np.array([222, 214, 196]) + t[..., None] * np.array([62, 66, 74])
a = np.clip((edge - 7) * 120, 0, 255)
Image.fromarray(np.dstack([rgb.clip(0, 255), a]).astype(np.uint8), "RGBA").save(f"{UI}/letter.png")
print("UI made")
