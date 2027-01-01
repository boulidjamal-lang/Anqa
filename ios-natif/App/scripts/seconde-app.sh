#!/usr/bin/env bash
# La même app, sous un second identifiant : deux comptes sur le même iPhone. Change project.yml avant « xcodegen generate ».
# Sans le groupe partagé : Apple ne l'a autorisé que pour la première app. Le widget « Ta journée » de celle-ci reste donc vide.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - <<'P'
import re
p = "project.yml"; t = open(p, encoding="utf-8").read()
def change(a, b):
    global t
    assert len(re.findall(a, t, re.M)) == 1, a
    t = re.sub(a, b, t, flags=re.M)
change(r"PRODUCT_BUNDLE_IDENTIFIER: com\.jambou\.askesis$", "PRODUCT_BUNDLE_IDENTIFIER: com.jambou.askesis.natif")
change(r"PRODUCT_BUNDLE_IDENTIFIER: com\.jambou\.askesis\.activite$", "PRODUCT_BUNDLE_IDENTIFIER: com.jambou.askesis.natif.activite")
change(r"CFBundleDisplayName: Askēsis$", "CFBundleDisplayName: Askēsis natif")
# L'extension n'a que ce droit-là : tout son bloc s'en va.
change(r"^    entitlements:\n      path: Activite\.entitlements\n      properties:\n        com\.apple\.security\.application-groups: .*\n", "")
change(r"^        com\.apple\.security\.application-groups: .*\n", "")
open(p, "w", encoding="utf-8").write(t)
P
