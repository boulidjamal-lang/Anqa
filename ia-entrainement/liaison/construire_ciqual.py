# La table CIQUAL 2020 de l'Anses (licence ouverte, CC BY 4.0) en JSON : celle du banc et celle de l'app.
# Source : https://zenodo.org/records/4770600 (« Table Ciqual 2020_FR_2020 07 07.xls »).
# Usage : python construire_ciqual.py ciqual2020_fr.xls [chemin du ciqual.json de l'app]
import json, os, re, sys
import xlrd

S = os.environ.get("BANC", "travail")  # le dossier de travail : banc/, gemma3e/, essai/run3/ (voir LISEZMOI)
feuille = xlrd.open_workbook(sys.argv[1]).sheet_by_index(0)
entete = feuille.row_values(0)
col = lambda debut: next(i for i, x in enumerate(entete) if x.startswith(debut))
ik, ij = col("Energie, Règlement UE N° 1169/2011 (kcal"), col("Energie, N x facteur Jones, avec fibres  (kcal")
ip, ic, il = col("Protéines, N x facteur de Jones"), col("Glucides (g"), col("Lipides (g")
ifib, ialc, ieau, icen = col("Fibres alimentaires"), col("Alcool"), col("Eau (g"), col("Cendres")


def nombre(v):
    """« 12,3 » → 12.3 ; « traces » → 0 ; « < 0,5 » → la moitié du seuil ; « - » ou vide → inconnu."""
    if isinstance(v, (int, float)):
        return float(v)
    v = str(v).strip().replace(",", ".")
    if v in ("", "-"):
        return None
    if v.lower() == "traces":
        return 0.0
    m = re.match(r"<\s*([\d.]+)", v)
    if m:
        return float(m.group(1)) / 2
    try:
        return float(v)
    except ValueError:
        return None


table, recalculees, deduites = [], 0, 0
for r in range(1, feuille.nrows):
    v = feuille.row_values(r)
    macros = [nombre(v[i]) for i in (ip, ic, il)]
    if macros.count(None) > 1:
        continue
    if None in macros:
        # Une macro inconnue se déduit par différence : 100 g moins l'eau, les deux autres, les fibres, l'alcool et les cendres. Comptée
        # à 0, elle donnait un melon à 5 kcal et un pecorino sans protéines. Sur les 2 702 aliments dont on connaît tout, cette
        # différence retrouve les glucides à 0,2 g près en médiane, et à moins de 4,5 g pour 99 % d'entre eux.
        eau = nombre(v[ieau])
        if eau is None:
            continue
        reste = 100 - eau - sum(x for x in macros if x is not None) - sum(nombre(v[i]) or 0 for i in (ifib, ialc, icen))
        macros[macros.index(None)] = round(max(reste, 0), 1)
        deduites += 1
    p, c, f = macros
    k = nombre(v[ik])
    k = k if k is not None else nombre(v[ij])
    if k is None:  # calories absentes : coefficients du règlement UE 1169/2011
        k = 4 * p + 4 * c + 9 * f + 2 * (nombre(v[ifib]) or 0) + 7 * (nombre(v[ialc]) or 0)
        recalculees += 1
    table.append({"code": int(v[6]), "nom": v[7].strip(), "grp": v[3], "ssgrp": v[4], "kcal": round(k, 1), "p": p, "c": c, "f": f})

os.makedirs(f"{S}/banc/ciqual", exist_ok=True)
json.dump(table, open(f"{S}/banc/ciqual/ciqual.json", "w"), ensure_ascii=False)
if len(sys.argv) > 2:  # l'app n'a besoin que du code, du nom et des valeurs pour 100 g
    compacte = [{k: e[k] for k in ("code", "nom", "kcal", "p", "c", "f")} for e in table]
    json.dump(compacte, open(sys.argv[2], "w"), ensure_ascii=False, separators=(",", ":"))
print(len(table), "aliments dont", recalculees, "aux calories recalculées d'après les nutriments et", deduites, "à la macro inconnue déduite")
