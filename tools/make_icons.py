"""The pictures on the buttons. Most are Phosphor Icons (MIT, npm @iconify-json/ph); what a rebel needs and nobody drew is drawn here.
    python3 tools/make_icons.py <folder with icons.json>"""
import json
import os
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "icons")
os.makedirs(OUT, exist_ok=True)
PH = {"map": "map-trifold-fill", "pause": "pause-fill", "bandage": "bandaids-fill", "stay": "hand-palm-fill", "go": "person-simple-walk-bold", "knife": "knife-fill",
      "talk": "chat-circle-text-fill", "read": "envelope-open-fill", "free": "lock-key-open-fill", "hit": "crosshair-bold", "swap": "arrows-left-right-bold", "take": "hand-grabbing-fill",
      "sound_on": "speaker-high-fill", "sound_off": "speaker-slash-fill", "words": "translate-bold", "aim": "crosshair-simple-bold", "picture": "sun-horizon-fill", "speed": "gauge-fill",
      "hard": "skull-fill", "gear": "wrench-fill", "play": "play-fill", "engine": "cpu-fill", "tap": "hand-tap-fill",
      "bag": "backpack-fill", "phrase": "megaphone-simple-fill", "food": "fork-knife-fill", "drink": "drop-fill", "cold": "thermometer-cold-fill", "bleed": "drop-half-bottom-fill", "jeep": "jeep-fill", "motorbike": "motorcycle-fill",
      "truck": "truck-fill", "mule": "horse-fill", "fuel": "gas-pump-fill", "tent": "tent-fill", "flag": "flag-fill", "chest": "treasure-chest-fill", "sleep": "moon-stars-fill", "house": "house-line-fill", "out": "sign-out-bold", "eat": "bread-fill", "close": "x-bold", "wear": "coat-hanger-fill",
      "butt": "hand-fist-fill", "ask": "question-fill", "build": "hammer-fill", "job": "handshake-fill", "guard": "shield-fill", "rain": "cloud-rain-fill", "pinned": "arrow-fat-lines-down-fill", "camp": "campfire-fill",
      "back": "caret-left-bold", "forth": "caret-right-bold", "more": "plus-bold", "less": "minus-bold", "check": "check-bold", "roll": "person-simple-run-bold", "steps": "footprints-fill", "coat": "coat-hanger-fill",
      "shore": "waves-bold", "medic": "first-aid-kit-fill", "bad": "warning-fill", "star": "star-fill", "unseen": "eye-slash-fill",
      "pencil": "pencil-simple-fill", "rubber": "eraser-fill", "pin": "map-pin-fill", "layers": "stack-fill", "tasks": "list-checks-bold", "me": "gps-fix-bold", "eye": "eye-fill", "men": "users-three-fill",
      "clock": "clock-counter-clockwise-bold", "route": "path-bold", "camera": "binoculars-fill", "mast": "broadcast-fill", "plane": "airplane-tilt-fill", "axe": "tree-fill", "lock": "lock-simple-fill", "dig": "shovel-fill",
      "light": "lighthouse-fill", "fort": "castle-turret-fill", "cave": "mountains-fill", "mill": "windmill-fill", "quarry": "hammer-fill", "fall": "waves-fill", "unlock": "lock-key-open-fill", "fish": "fish-fill", "hare": "rabbit-fill", "bird": "bird-fill", "meat": "bone-fill", "cook": "cooking-pot-fill",
      "paw": "paw-print-fill", "boss": "crown-fill", "cover": "shield-plus-fill"}
ROUND = 'fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"'
OWN = {
    # A helmet, and nothing of the face under it.
    "guise": '<g fill="currentColor"><path d="M128 28c56 0 92 38 92 86v10H36v-10c0-48 36-86 92-86z"/><rect x="18" y="130" width="220" height="20" rx="10"/><path d="M70 162h116v10c0 36-24 58-58 58s-58-22-58-58z" fill-opacity=".55"/></g>',
    # A wire between two pegs, and what it does.
    "trap": '<path d="M30 218V130M226 218V130M30 158h196" ' + ROUND + ' stroke-width="18"/><path d="M128 24l14 36 36-16-16 36 36 14-36 14h-68l-36-14 36-14-16-36 36 16z" fill="currentColor"/>',
    # A round, leaning forward.
    "fire": '<g transform="rotate(38 128 128)" fill="currentColor"><path d="M128 14c20 22 32 48 32 78v4H96v-4c0-30 12-56 32-78z"/><rect x="96" y="108" width="64" height="96" rx="5"/><rect x="88" y="214" width="80" height="20" rx="7"/></g>',
    # Three rounds and the arrow of the bolt going round.
    "load": '<g fill="currentColor"><path d="M70 92c8 9 13 20 13 33v3H57v-3c0-13 5-24 13-33zM128 72c8 9 13 20 13 33v3h-26v-3c0-13 5-24 13-33zM186 92c8 9 13 20 13 33v3h-26v-3c0-13 5-24 13-33z"/><rect x="57" y="136" width="26" height="52" rx="4"/><rect x="115" y="116" width="26" height="72" rx="4"/><rect x="173" y="136" width="26" height="52" rx="4"/><rect x="44" y="198" width="168" height="16" rx="8"/></g>',
    "grenade": '<g fill="currentColor"><path d="M118 92c42 0 70 30 70 68s-30 70-70 70-70-32-70-70 28-68 70-68z"/><rect x="92" y="52" width="52" height="34" rx="8"/></g><path d="M146 58h30c18 0 30 12 30 30v44" ' + ROUND + ' stroke-width="16"/><circle cx="70" cy="50" r="18" ' + ROUND + ' stroke-width="12"/><path d="M118 104v112M64 160h108" stroke="#000" stroke-opacity=".28" stroke-width="10" fill="none"/>',
    # Down on one knee, drawn the way Phosphor draws its people.
    "low": '<circle cx="150" cy="58" r="26" fill="currentColor"/><path d="M142 100l-30 52h62l10 64" ' + ROUND + ' stroke-width="26"/><path d="M112 152l-22 64H52" ' + ROUND + ' stroke-width="26"/><path d="M142 104l26 26h38" ' + ROUND + ' stroke-width="20"/>',
    "charge": '<g fill="currentColor"><rect x="40" y="96" width="50" height="124" rx="10"/><rect x="100" y="96" width="50" height="124" rx="10"/><rect x="160" y="96" width="50" height="124" rx="10"/></g><path d="M34 150h182" stroke="#000" stroke-opacity=".35" stroke-width="16"/><path d="M125 92c0-34 18-48 48-48" ' + ROUND + ' stroke-width="12"/><path d="M190 22v14M210 30l-9 11M216 50h-14" ' + ROUND + ' stroke-width="10"/>',
    # A pebble and the sound it makes.
    "stone": '<path d="M60 150c4-34 34-54 66-52 36 2 64 24 66 54 2 34-28 52-68 52-38 0-68-18-64-54z" fill="currentColor"/><path d="M96 66a62 62 0 0 1 64 0M74 34a104 104 0 0 1 108 0" ' + ROUND + ' stroke-width="15"/>',
    # Somebody lying on the ground, and the way he is pulled.
    "drag": '<circle cx="58" cy="164" r="24" fill="currentColor"/><path d="M92 176h122" ' + ROUND + ' stroke-width="32"/><path d="M190 88H70M108 48L66 88l42 40" ' + ROUND + ' stroke-width="20"/>',
    # A phone that trembles.
    "shiver": '<rect x="92" y="44" width="72" height="168" rx="14" fill="currentColor"/><path d="M60 88v80M28 104v48M196 88v80M228 104v48" ' + ROUND + ' stroke-width="16"/>',
    "dark": '<path d="M150 34a96 96 0 1 0 74 122A78 78 0 0 1 150 34z" fill="currentColor"/>',
    "lit": '<path d="M40 128s34-58 88-58 88 58 88 58-34 58-88 58-88-58-88-58z" ' + ROUND + ' stroke-width="18"/><circle cx="128" cy="128" r="26" fill="currentColor"/>',
}
i = json.load(open(os.path.join(sys.argv[1], "icons.json")))["icons"]
for n, k in PH.items():
    OWN[n] = i[k]["body"]
for n, b in OWN.items():
    open(f"{OUT}/{n}.svg", "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 256 256">{b.replace("currentColor", "#fff")}</svg>\n')
print("ICONS", len(OWN))
