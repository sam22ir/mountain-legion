"""Fetches CC0 surfaces from Poly Haven as small JPEGs: colour, and a normal map where it shows."""
import io
import json
import os
import sys
import urllib.request
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CACHE = os.environ.get("CACHE", "/home/claude/dl/ph")
OUT = os.path.join(ROOT, "art", "surfaces")
os.makedirs(OUT, exist_ok=True)

# poly haven id: (our name, side, with normal map)
SURFACES = {
    "leafy_grass": ("grass", 1024, True),
    "dry_ground_rocks": ("dirt", 1024, True),
    "rock_boulder_dry": ("cliff", 1024, True),
    "gravelly_sand": ("path", 1024, True),
    "burned_ground_01": ("burnt", 512, False),
    "yellow_stone_wall": ("stone_wall", 1024, True),
    "clay_plaster": ("clay", 512, True),
    "weathered_brown_planks": ("planks", 512, True),
    "knotted_pine_bark": ("bark", 512, True),
}


def get(url):
    path = os.path.join(CACHE, "tex", url.rsplit("/", 1)[1])
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        req = urllib.request.Request(url, headers={"User-Agent": "mountain-legion-build"})
        data = urllib.request.urlopen(req, timeout=120).read()
        open(path, "wb").write(data)
    return Image.open(path).convert("RGB")


def files(pid):
    req = urllib.request.Request("https://api.polyhaven.com/files/" + pid, headers={"User-Agent": "mountain-legion-build"})
    return json.load(urllib.request.urlopen(req, timeout=60))


if __name__ == "__main__":
    if sys.argv[1:2] == ["--sheet"]:
        ids = sys.argv[3:]
        sheet = Image.new("RGB", (6 * 256, (len(ids) + 5) // 6 * 256))
        for i, pid in enumerate(ids):
            f = files(pid)
            key = "Diffuse" if "Diffuse" in f else next(k for k in f if "diff" in k.lower() or "col" in k.lower())
            sheet.paste(get(f[key]["1k"]["jpg"]["url"]).resize((256, 256)), (i % 6 * 256, i // 6 * 256))
        sheet.save(sys.argv[2])
        sys.exit()
    for pid, (name, side, normal) in SURFACES.items():
        f = files(pid)
        key = "Diffuse" if "Diffuse" in f else next(k for k in f if "diff" in k.lower() or "col" in k.lower())
        get(f[key]["1k"]["jpg"]["url"]).resize((side, side), Image.LANCZOS).save(f"{OUT}/{name}.jpg", quality=88)
        if normal:
            get(f["nor_gl"]["1k"]["jpg"]["url"]).resize((side // 2, side // 2), Image.LANCZOS).save(f"{OUT}/{name}_n.jpg", quality=90)
        print("SURFACE", name)
