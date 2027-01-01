#!/usr/bin/env python3
"""Les images de la présentation et de « Comment marche cet écran » : de vrais écrans de l'app, clairs et sombres.

    python3 -I images-presentation.py <dossier des captures>

Le dossier contient light-<écran>.png et dark-<écran>.png (440 points de large, trois pixels par point : captures.sh, le plus grand
iPhone). Les cadres sont en points : à revoir quand un de ces écrans change de disposition."""
import json, pathlib, sys
from PIL import Image

CAPTURES = pathlib.Path(sys.argv[1])
CATALOGUE = pathlib.Path(__file__).resolve().parent.parent / "Ressources/Assets.xcassets"
# nom : (écran, x, y, largeur, hauteur, largeur affichée au plus)
IMAGES = {
    "vue-jour": ("repas", 0, 0, 440, 790, 224), "vue-encours": ("encours", 0, 0, 440, 790, 224), "vue-progres": ("progres-route", 0, 0, 440, 790, 224),
    "guide-anneaux": ("repas", 14, 204, 142, 142, 104), "guide-hector": ("repas", 26, 388, 52, 62, 56), "guide-pas": ("repas", 52, 490, 70, 92, 66),
    "guide-repas": ("repas", 44, 686, 78, 102, 78), "guide-corps": ("seance", 150, 260, 140, 140, 104), "guide-video": ("encours", 76, 236, 288, 216, 112),
    "guide-charge": ("encours", 24, 708, 196, 86, 112), "guide-chemin": ("progres-route", 14, 128, 412, 168, 112), "guide-ligne": ("progres-route", 14, 412, 412, 40, 112),
}
total = 0
for nom, (ecran, x, y, l, h, affichee) in IMAGES.items():
    dossier = CATALOGUE / f"{nom}.imageset"
    dossier.mkdir(exist_ok=True)
    images = []
    for theme in ("light", "dark"):
        capture = Image.open(CAPTURES / f"{theme}-{ecran}.png").convert("RGB")
        p = capture.width / 440
        im = capture.crop(tuple(round(v * p) for v in (x, y, x + l, y + h)))
        large = min(affichee * 3, im.width)
        im = im.resize((large, round(im.height * large / im.width)), Image.LANCZOS)
        fichier = f"{nom}-{'clair' if theme == 'light' else 'sombre'}.jpg"
        im.save(dossier / fichier, quality=82, optimize=True, progressive=False)
        total += (dossier / fichier).stat().st_size
        images.append({"filename": fichier, "idiom": "universal", "scale": "3x"}
                      | ({"appearances": [{"appearance": "luminosity", "value": "dark"}]} if theme == "dark" else {}))
    (dossier / "Contents.json").write_text(json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
print(f"{len(IMAGES)} images, {total // 1024} Ko")
