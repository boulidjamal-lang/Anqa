#!/usr/bin/env bash
# Lance l'app iPhone pure dans un simulateur, sur son compte de démonstration (sans réseau ni vrai compte), et
# photographie chaque écran, en clair puis en sombre. L'app annonce dans son journal que l'écran est dessiné
# (« CAPTURE:repas ») : la capture se fait à l'annonce. Un écran qui n'annonce rien fait échouer la vérification.
# Usage : scripts/captures.sh <Askesis.app> <dossier de sortie>
set -euo pipefail
APP="$1"
SORTIE="$2"
BUNDLE="com.jambou.askesis"
ECRANS_TOUS="connexion creation oubli accord repas defi palier-badges olive olive-ajout olive-ajouts journee suivi pesee pesees quantite ajout portion recherche trouve code manuel profil seance ajout-seance programme edition encours encours-repos encours-tout encours-geste exercices bilan passee correction seance-deja-faite fiche consignes consignes-geste perso cardio saisiecardio saisiecardio-fin resume progres-route progres-rien progres-neuf progres-vite progres-remonte progres-atteint progres-garder progres-masse progres-oubli progres-autre progres-enorme progres-mince progres-contraire progres-sansbut corps courbe-7j compo mensurations mesures ajout-mesure nutrition proteines macros aliments regularite nutrition2 muscu muscu2 records niveau progression muscu3 activite activite2 minutes allure recettes fiche-recette editeur-recette ingredients analyse-saisie analyse analyse-apple profil-ia ia-absente profil-bas seances-prevues verrou ia-serveur analyse-periode analyse-journee idees photos saison bilan-saison programme-progres reglages-zones reglages-seance maintenance programme-ia programme-ia-recap programme-ia-resultat seance-corps seance-femme presentation presentation1 presentation2 presentation3 bienvenue bienvenue-2 bienvenue-3 bienvenue-4 bienvenue-5 coach premiers-pas guide-jour guide-seance guide-progres guides gymbro gymbro-classement gymbro-amis gymbro-defi gymbro-fiche gymbro-direct encours-duo profil-modif salut repas-liste astuces astuces-encours astuces-progres recherche-code annonce admin admin-compte admin-tableau admin-signalements admin-erreurs admin-serveur admin-aliments admin-recettes admin-exercices admin-message admin-journal admin-maintenance notifications-coupees"
# Seulement certains écrans (vérification rapide) : la variable ECRANS_DEMANDES, noms séparés par des espaces. Parmi eux :
# - « iphone:iPhone_17_Pro » : sur ce modèle-là (sinon, le plus grand) ;
# - « texte:extra-extra-extra-large » : à cette taille de texte de l'iPhone (les noms de `simctl ui content_size`) ;
# - « seulement:light » (ou dark) : une seule apparence.
# « / » sépare plusieurs passages (un petit iPhone, puis de grands textes…) : les images des suivants commencent par « 2- », « 3- »…
if [[ "${ECRANS_DEMANDES:-}" == *" / "* ]]; then
  code=0 n=0 ligne=$'\n'
  while IFS= read -r passage; do
    n=$((n + 1))
    echo "=== Passage $n : $passage"
    ECRANS_DEMANDES="$passage" PASSAGE="$n" bash "$0" "$APP" "$SORTIE" < /dev/null || code=1
  done <<< "${ECRANS_DEMANDES// \/ /$ligne}"
  exit $code
fi
option() { tr ' ' '\n' <<< "${ECRANS_DEMANDES:-}" | sed -n "s/^$1://p" | head -1; }
MODELE=$(option iphone) TEXTE=$(option texte) SEULEMENT=$(option seulement)
PREFIXE=""; [ "${PASSAGE:-1}" -gt 1 ] && PREFIXE="${PASSAGE}-"
ECRANS=$(tr ' ' '\n' <<< "${ECRANS_DEMANDES:-}" | grep -Ev '^(iphone|texte|seulement|lot):' | tr '\n' ' ' || true)
[ -n "${ECRANS// /}" ] || ECRANS="$ECRANS_TOUS"
mkdir -p "$SORTIE"

# L'indexation Spotlight du Mac s'emballe quand le simulateur s'installe : elle ne sert à rien ici.
sudo -n mdutil -a -i off >/dev/null 2>&1 || true

# Un modèle demandé que ce Mac n'a pas encore (un petit iPhone) : créé, sur l'iOS le plus récent.
if [ -n "$MODELE" ] && ! xcrun simctl list devices available | grep -qF "${MODELE//_/ } ("; then
  xcrun simctl create "${MODELE//_/ }" "${MODELE//_/ }" || true
fi

# iOS le plus récent, un iPhone à un seul écran.
read -r UDID NOM < <(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
choix = []
voulu = sys.argv[1].replace("_", " ")
for rt, appareils in json.load(sys.stdin)["devices"].items():
    if "iOS" not in rt:
        continue
    version = [int(x) for x in re.findall(r"\d+", rt.split("iOS")[-1])]
    for a in appareils:
        if a["name"].startswith("iPhone") and not re.search(r"Duo|Fold|Flip", a["name"]):
            choix.append((a["name"] == voulu, version, "Pro Max" in a["name"], a["name"], a["udid"]))
choix.sort()
if voulu and not choix[-1][0]:
    sys.exit("pas de " + voulu + " ici : " + ", ".join(sorted({c[3] for c in choix})))
print(choix[-1][4], choix[-1][3])' "$MODELE")
echo "Simulateur : $NOM ($UDID)"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl ui "$UDID" content_size "${TEXTE:-large}" || true
xcrun simctl install "$UDID" "$APP"

# Une capture ne bloque jamais : 45 s au plus.
photographier() {
  local essai
  # Juste après son démarrage, le simulateur met parfois plus de 45 s à rendre une image : on redemande une fois.
  for essai in 1 2; do
    if perl -e 'alarm shift @ARGV; exec @ARGV' 45 xcrun simctl io "$UDID" screenshot "$1" >/dev/null 2>&1; then return 0; fi
    sleep 5
  done
  echo "::warning::$(basename "$1") : le simulateur n'a pas répondu à temps"
}

# Attend que le journal dise quelque chose ($1, grep -E) pendant $2 secondes au plus.
attendre() {
  local limite=$(( $(date +%s) + $2 ))
  while [ "$(date +%s)" -lt "$limite" ]; do
    if grep -Eq "$1" "$journal" 2>/dev/null; then return 0; fi
    sleep 1
  done
  return 1
}

# Un écran : l'app est lancée dessus, on attend son annonce, on photographie. Juste après le démarrage du simulateur,
# le premier lancement peut prendre plusieurs minutes (le simulateur s'installe encore) : un lancement muet est refait
# une fois.
ecran() {
  local apparence="$1" nom="$2" essai
  journal="$SORTIE/${PREFIXE}journal-$apparence-$nom.txt"
  for essai in 1 2; do
    xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
    SIMCTL_CHILD_NSUnbufferedIO=YES xcrun simctl launch --console-pty "$UDID" "$BUNDLE" -demo "$nom" > "$journal" 2>&1 &
    local pid=$!
    if attendre "CAPTURE:$nom" "$PATIENCE"; then
      sleep 1
      photographier "$SORTIE/$PREFIXE$apparence-$nom.png"
      kill "$pid" 2>/dev/null || true
      PATIENCE=120
      return 0
    fi
    echo "::warning::$apparence / $nom : rien d'annoncé en $PATIENCE s (lancement $essai)"
    photographier "$SORTIE/$PREFIXE$apparence-$nom-muet-$essai.png"
    kill "$pid" 2>/dev/null || true
  done
  return 1
}

PATIENCE=420
rates=""
for apparence in ${SEULEMENT:-light dark}; do
  xcrun simctl ui "$UDID" appearance "$apparence"
  sleep 2
  for nom in $ECRANS; do
    ecran "$apparence" "$nom" || rates="$rates $apparence/$nom"
  done
done
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
xcrun simctl shutdown "$UDID" 2>/dev/null || true
# La musique de la personne continue pendant qu'une vidéo d'exercice passe : l'app le dit à iOS, à chaque écran.
if grep -h "MUSIQUE:" "$SORTIE"/*journal-*.txt 2>/dev/null | grep -vq "CategoryAmbient"; then
  echo "::error::l'app couperait la musique : $(grep -h "MUSIQUE:" "$SORTIE"/*journal-*.txt | sort | uniq -c | tr '\n' ' ')"
  exit 1
fi

ls -la "$SORTIE"/*.png 2>/dev/null | awk '{ print $5, $9 }' || true
if [ -n "$rates" ]; then
  echo "::error::écrans jamais annoncés :$rates"
  exit 1
fi
echo "Tous les écrans ont été annoncés et photographiés."
