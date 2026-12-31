"""Every picture used in the 3D world must be packed for the graphics chip and carry smaller copies of itself
(mipmaps). Without that a phone reads the whole picture from slow memory for every dot: the game ran at 22 fps.
  python3 tools/fix_textures.py      then: godot --headless --import"""
import re, subprocess, sys
PLAIN = {"ui/icon.png": False, "world/splat.png": False, "world/splat_mountain.png": False, "world/splat_land.png": False, "world/kinds_land.png": False, "ui/map_mountain.jpg": False, "ui/map_land.jpg": False, "ui/map_land_ink.jpg": False, "world/blotch.png": True, "world/cloudy.png": True, "ui/map.jpg": False}   # not packed; with smaller copies or not
bad = 0
for f in subprocess.check_output(["git", "ls-files", "-co", "--exclude-standard", "*.import"], text=True).split():
    name = f[:-7]
    if not re.search(r"\.(png|jpg|webp|svg)$", name):
        continue
    s = old = open(f).read()
    if name.endswith(".svg") or name.endswith("_line.png"):
        PLAIN[name] = True
    elif name.startswith("ui/") and not name.startswith("ui/items/"):
        # Thin lines and paper: packing would smear them. Shown one at a time, at their own size.
        PLAIN.setdefault(name, False)
    normal = bool(re.search(r"_n\.jpg$|_nor_", name))
    want = {"compress/mode": "0" if name in PLAIN else "2", "mipmaps/generate": "true" if PLAIN.get(name, True) else "false",
            "compress/normal_map": "1" if normal else ("0" if name in PLAIN else "2"), "detect_3d/compress_to": "0"}
    for k, v in want.items():
        s = re.sub(rf"^{re.escape(k)}=.*$", f"{k}={v}", s, flags=re.M)
    if s != old:
        bad += 1
        if "--check" not in sys.argv:
            open(f, "w").write(s)
print(f"{bad} pictures {'need' if '--check' in sys.argv else 'got'} new settings")
