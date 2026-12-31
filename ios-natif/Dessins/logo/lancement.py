"""L'écran de lancement d'iOS : le fond de l'app et son logo, aux couleurs exactes de `Theme` (clair et sombre).

iOS affiche cet écran avant que l'app n'ait démarré : il ne sait montrer qu'une couleur et une image, prises dans le catalogue.
Le logo est celui de `FormeLogo` (LogoAskesis.swift), à la taille d'`EcranDeLancement` : rien ne bouge quand l'app prend la suite.

    python lancement.py <…/Ressources/Assets.xcassets>
"""
import json, os, sys
from PIL import Image, ImageDraw

LARGEUR, HAUTEUR = 64, 80  # points : `EcranDeLancement.logo`
ENCRE = {"clair": (0x21, 0x1A, 0x1D), "sombre": (0xF7, 0xEF, 0xE3)}
FOND = {"clair": (0xF2, 0xEA, 0xDB), "sombre": (0x13, 0x10, 0x0E)}
TRACE = [(0, 0), (42, 0), (50, 21), (58, 0), (100, 0), (100, 7.5), (61, 23), (61, 126), (39, 126), (39, 23), (0, 7.5)]
MARGE = 2.5
SOMBRE = [{"appearance": "luminosity", "value": "dark"}]


def logo(echelle, couleur):
    fin = 8
    l, h = LARGEUR * echelle * fin, HAUTEUR * echelle * fin
    k = min(l / (100 + 2 * MARGE), h / (126 + 2 * MARGE))
    ox, oy = l / 2 - (100 + 2 * MARGE) * k / 2 + MARGE * k, h / 2 - (126 + 2 * MARGE) * k / 2 + MARGE * k
    points = [(ox + x * k, oy + y * k) for x, y in TRACE]
    masque = Image.new("L", (l, h), 0)
    d = ImageDraw.Draw(masque)
    d.polygon(points, fill=255)
    r = MARGE * k
    for i, a in enumerate(points):
        d.line([a, points[(i + 1) % len(points)]], fill=255, width=round(2 * r))
        d.ellipse([a[0] - r, a[1] - r, a[0] + r, a[1] + r], fill=255)
    masque = masque.resize((LARGEUR * echelle, HAUTEUR * echelle), Image.LANCZOS)
    image = Image.new("RGBA", masque.size, couleur + (0,))
    image.putalpha(masque)
    return image


def ecrire(dossier, contenu):
    contenu["info"] = {"author": "xcode", "version": 1}
    with open(os.path.join(dossier, "Contents.json"), "w") as f:
        json.dump(contenu, f, indent=2)
        f.write("\n")


catalogue = sys.argv[1]
dossier = os.path.join(catalogue, "LogoLancement.imageset")
os.makedirs(dossier, exist_ok=True)
images = []
for theme in ("clair", "sombre"):
    for e in (2, 3):
        nom = f"logo-lancement-{theme}@{e}x.png"
        logo(e, ENCRE[theme]).save(os.path.join(dossier, nom), optimize=True)
        images.append({"filename": nom, "idiom": "universal", "scale": f"{e}x", **({"appearances": SOMBRE} if theme == "sombre" else {})})
ecrire(dossier, {"images": images})

dossier = os.path.join(catalogue, "FondLancement.colorset")
os.makedirs(dossier, exist_ok=True)
couleurs = []
for theme in ("clair", "sombre"):
    r, v, b = FOND[theme]
    couleurs.append({"color": {"color-space": "srgb", "components": {"alpha": "1.000", "red": f"0x{r:02X}", "green": f"0x{v:02X}", "blue": f"0x{b:02X}"}},
                     "idiom": "universal", **({"appearances": SOMBRE} if theme == "sombre" else {})})
ecrire(dossier, {"colors": couleurs})
