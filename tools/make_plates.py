"""Cuts and grades what tools/godot/draw_plates.tscn has photographed (/tmp/plate_*.png)."""
import os
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "plates")
# How far down the cut begins, as a part of the picture.
for n, top in {"one": 0.16, "two": 0.10, "land": 0.06}.items():
    im = Image.open(f"/tmp/plate_{n}.png").convert("RGB")
    h = round(im.width * 0.56)
    y = min(round(im.height * top), im.height - h)
    a = np.asarray(im.crop((0, y, im.width, y + h)).resize((1040, 582), Image.LANCZOS)).astype(np.float32) / 255
    grey = (a @ [0.3, 0.59, 0.11])[..., None]
    a = grey + (a - grey) * 0.82
    # Shadows lean to the blue of the screens.
    a = a + (1 - grey) ** 3 * np.array([0.0, 0.012, 0.03])
    a = np.clip((a - 0.02) * 1.06, 0, 1)
    Image.fromarray((a * 255).astype(np.uint8)).save(f"{OUT}/{n}.jpg", quality=90)
print("PLATES")
