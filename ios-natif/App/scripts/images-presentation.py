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
    "guide-anneaux": ("repas", 16, 214, 142, 142, 104), "guide-hector": ("repas", 26, 388, 56, 66, 56), "guide-pas": ("repas", 58, 494, 62, 90, 62),
    "guide-repas": ("repas", 44, 684, 78, 102, 78), "guide-corps": ("seance", 155, 486, 126, 176, 84), "guide-video": ("encours", 66, 222, 300, 280, 112),
    "guide-charge": ("encours", 14, 716, 206, 96, 112), "guide-chemin": ("progres-route", 216, 124, 216, 146, 112), "guide-ligne": ("progres-route", 120, 403, 190, 24, 112),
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
