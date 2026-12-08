#!/usr/bin/env bash
# Lance l'app (version « capture », voir preparer-www.mjs --capture) dans le
# plus grand simulateur iPhone disponible et photographie chaque écran, en
# clair puis en sombre. L'app reste 24 s sur chaque écran et l'annonce dans
# son journal (« CAPTURE:repas »…) : la capture se fait à l'annonce, ou au
# minutage si le journal reste muet. Quand l'app embarque l'atlas musculaire
# 3D, des écrans de plus : l'atlas sur une carte, sur un exercice animé, puis
# la fiche d'un exercice, qui doit montrer son mouvement d'elle-même (l'app
# vérifie que tout se monte et dessine ; sinon elle annonce une erreur).
# Usage : scripts/captures-simulateur.sh <App.app> <dossier de sortie>
set -euo pipefail
APP="$1"
SORTIE="$2"
BUNDLE="${BUNDLE_ID:-com.jambou.askesis}"
mkdir -p "$SORTIE"

# iOS le plus récent, et de préférence un « Pro Max » : le format des captures de l'App Store.
read -r UDID NOM < <(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
choix = []
for rt, appareils in json.load(sys.stdin)["devices"].items():
    if "iOS" not in rt:
        continue
    version = [int(x) for x in re.findall(r"\d+", rt.split("iOS")[-1])]
    for a in appareils:
        # Un seul écran : les modèles pliables (« Duo », « Fold ») en ont deux, et la capture ne sait pas lequel prendre.
        if a["name"].startswith("iPhone") and not re.search(r"Duo|Fold|Flip", a["name"]):
            choix.append((version, "Pro Max" in a["name"], a["name"], a["udid"]))
choix.sort()
print(choix[-1][3], choix[-1][2])')
echo "Simulateur : $NOM ($UDID)"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl install "$UDID" "$APP"

# Une capture ne bloque jamais la compilation : 45 s au plus (une appli qui
# s'emballe a déjà figé une capture un quart d'heure).
# Une image presque vide (page blanche pas encore peinte) pèse quelques Ko,
# un vrai écran plusieurs centaines : en dessous de 40 Ko, on réessaie une
# fois après 2 s, puis on le signale.
# Juste après le démarrage du simulateur, l'image rendue peut rester figée
# quelques secondes (la première passe, en clair, sortait quatre captures
# identiques) : une capture identique à la précédente est reprise, jusqu'à
# trois fois à 2 s d'intervalle, puis signalée.
# Les écrans, dans l'ordre où l'app les montre (capture-demo.js).
ECRANS="repas seance stats reglages feuille accessoire"
ATLAS=""
ECRANS_ATLAS=""
if [ -d "$APP/public/assets/atlas" ]; then
  ATLAS=oui; ECRANS_ATLAS="atlas atlas-exercice"
  # La fiche d'un exercice montre son mouvement d'elle-même quand l'appli web embarquée le fait : un écran de plus.
  if grep -q "monterMouvementFiche" "$APP/public/index.html" 2>/dev/null; then ECRANS_ATLAS="$ECRANS_ATLAS atlas-fiche"; fi
  ECRANS="$ECRANS $ECRANS_ATLAS"; echo "Atlas 3D embarqué : écrans de plus ($ECRANS_ATLAS)."
fi
DERNIER_ATLAS="${ECRANS_ATLAS##* }"
# Les miniatures animées des exercices : l'app les vérifie après le dernier écran (une boucle doit jouer dans la
# bibliothèque) et rend son verdict dans le journal.
MINIATURES=""
if [ -d "$APP/public/assets/atlas/vignettes" ] && grep -q "animationVignette3D" "$APP/public/index.html" 2>/dev/null; then
  MINIATURES=oui; echo "Miniatures animées embarquées : vérifiées après le dernier écran."
fi

# La feuille de connexion Withings (module natif) : l'app la vérifie après les miniatures, puis l'ouvre sur la vraie
# page Withings le temps d'une capture, et rend son verdict dans le journal.
CONNEXION_WEB=""
if grep -q "connexionWithingsNatif" "$APP/public/index.html" 2>/dev/null; then
  CONNEXION_WEB=oui; echo "Connexion Withings dans l'app : feuille vérifiée après les miniatures."
fi

DERNIERE_EMPREINTE=""
photographier() {
  for essai in 1 2 3; do
    perl -e 'alarm shift @ARGV; exec @ARGV' 45 xcrun simctl io "$UDID" screenshot "$1" \
      || { echo "::warning::$(basename "$1") : le simulateur n'a pas répondu à temps"; return; }
    taille=$(stat -f%z "$1" 2>/dev/null || echo 0)
    empreinte=$(md5 -q "$1" 2>/dev/null || echo "$taille")
    if [ "$taille" -ge 40000 ] && [ "$empreinte" != "$DERNIERE_EMPREINTE" ]; then DERNIERE_EMPREINTE="$empreinte"; return; fi
    [ "$essai" -lt 3 ] && sleep 2
  done
  if [ "$taille" -lt 40000 ]; then echo "::warning::$(basename "$1") : image presque vide ($taille octets), l'écran n'était sans doute pas peint"
  else echo "::warning::$(basename "$1") : image identique à la précédente, l'écran ne s'est pas redessiné"; fi
  DERNIERE_EMPREINTE="$empreinte"
}

# Premier lancement à vide : juste après le démarrage du simulateur, la page
# met plus longtemps à se peindre et l'image rendue peut rester blanche ou
# figée (la première passe sortait une page blanche et deux images
# identiques). On ouvre l'app une fois, on attend, on la ferme.
# Combien attendre ? Sur une machine rapide la page de ce premier lancement tourne au bout d'une minute et demie ;
# sur une machine qui cale elle n'avait toujours rien fait après cinq minutes, la passe en clair restait blanche
# jusqu'au bout et la vérification échouait sans que l'appli y soit pour rien (le lancement suivant, lui, partait en
# moins d'une minute). On attend donc la preuve que la page a tourné une fois en entier : elle annonce son premier
# écran dans le journal. Un lancement resté muet est refermé et relancé (150 s, 150 s, puis 300 s : dix minutes au
# plus). Sans preuve au bout du compte, les passes se font quand même, et ce sont leurs verdicts qui tranchent.
echauffement="$SORTIE/echauffement.txt"
: > "$echauffement"
debut_chauffe=$(date +%s)
essai_chauffe=0
for patience in 150 150 300; do
  essai_chauffe=$((essai_chauffe + 1))
  xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
  SIMCTL_CHILD_NSUnbufferedIO=YES xcrun simctl launch --console-pty "$UDID" "$BUNDLE" >> "$echauffement" 2>&1 &
  PID_CHAUFFE=$!
  limite=$(( $(date +%s) + patience ))
  while [ "$(date +%s)" -lt "$limite" ] && ! grep -q "CAPTURE:repas" "$echauffement"; do sleep 1; done
  kill "$PID_CHAUFFE" 2>/dev/null || true
  if grep -q "CAPTURE:repas" "$echauffement"; then break; fi
  echo "::notice::premier lancement : rien au bout de $patience s (essai $essai_chauffe), l'app est relancée"
done
if grep -q "CAPTURE:repas" "$echauffement"; then echo "Premier lancement : page prête en $(( $(date +%s) - debut_chauffe )) s (essai $essai_chauffe)."
else echo "::warning::premier lancement : la page n'a rien annoncé en $(( $(date +%s) - debut_chauffe )) s, les passes se font quand même"; fi
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
sleep 2

for apparence in light dark; do
  xcrun simctl ui "$UDID" appearance "$apparence"
  xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
  journal="$SORTIE/journal-$apparence.txt"
  # Pseudo-terminal et sortie sans tampon : le journal arrive ligne à ligne.
  debut=$(date +%s)
  SIMCTL_CHILD_NSUnbufferedIO=YES xcrun simctl launch --console-pty "$UDID" "$BUNDLE" > "$journal" 2>&1 &
  PID=$!
  sleep 4
  photographier "$SORTIE/$apparence-0-lancement.png"
  k=0
  for ecran in $ECRANS; do
    limite=$((debut + 26 + 24 * k))
    while [ "$(date +%s)" -lt "$limite" ] && ! grep -q "CAPTURE:$ecran" "$journal"; do sleep 1; done
    grep -q "CAPTURE:$ecran" "$journal" || echo "::notice::$apparence / $ecran : capture au minutage (journal muet)"
    photographier "$SORTIE/$apparence-$((k + 1))-$ecran.png"
    k=$((k + 1))
  done
  # L'atlas rend son verdict une fois dessiné : on le lui laisse rendre avant de fermer l'app. D'ordinaire il est déjà
  # là ; sur une machine qui cale, la mesure du mouvement est refaite (capture-demo.js, cadenceDuMouvement) et le
  # verdict peut venir bien après la dernière capture : 150 s au plus, sans attendre une seconde de trop s'il est là.
  if [ -n "$ATLAS" ]; then
    fin=$(( $(date +%s) + 150 ))
    while [ "$(date +%s)" -lt "$fin" ] && ! grep -Eq "CAPTURE:$DERNIER_ATLAS-(ok|sans-webgl2)|CAPTURE:erreur" "$journal"; do sleep 1; done
  fi
  # Puis le verdict des miniatures (l'app les vérifie 24 s au plus après la dernière capture, en 20 s au plus).
  if [ -n "$MINIATURES" ]; then
    fin=$(( $(date +%s) + 90 ))
    while [ "$(date +%s)" -lt "$fin" ] && ! grep -Eq "CAPTURE:miniatures-(ok|fixes|absentes)|CAPTURE:erreur" "$journal"; do sleep 1; done
  fi
  # Puis la feuille de connexion Withings : photographiée ouverte sur la page Withings (l'app la garde 15 s), et son verdict.
  # Elle s'ouvre au plus 75 s après le verdict des miniatures (premier essai refait, redirection lente) : 100 s ici.
  if [ -n "$CONNEXION_WEB" ]; then
    fin=$(( $(date +%s) + 100 ))
    while [ "$(date +%s)" -lt "$fin" ] && ! grep -Eq "CAPTURE:withings-feuille|CAPTURE:connexion-web|CAPTURE:erreur" "$journal"; do sleep 1; done
    if grep -q "CAPTURE:withings-feuille" "$journal"; then photographier "$SORTIE/$apparence-$((k + 1))-withings.png"; fi
    fin=$(( $(date +%s) + 40 ))
    while [ "$(date +%s)" -lt "$fin" ] && ! grep -Eq "CAPTURE:connexion-web-(ok|absente)|CAPTURE:erreur" "$journal"; do sleep 1; done
  fi
  sleep 3
  kill "$PID" 2>/dev/null || true
  xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
done

# Ce que l'app a constaté de l'atlas 3D (monté, images dessinées, mouvement, carte graphique).
grep -h "CAPTURE:atlas" "$SORTIE"/journal-*.txt || true
if grep -h "CAPTURE:erreur" "$SORTIE"/journal-*.txt; then
  echo "::error::l'appli a signalé une erreur pendant les captures (voir les journaux)"
  exit 1
fi
# Un atlas embarqué doit avoir rendu son verdict à chaque passe, sur la carte et sur l'exercice : sans verdict,
# rien ne prouve qu'il s'ouvre, et la compilation s'arrête là (rien n'est envoyé sur App Store Connect).
if [ -n "$ATLAS" ]; then
  for journal in "$SORTIE"/journal-*.txt; do
    for ecran in $ECRANS_ATLAS; do
      grep -Eq "CAPTURE:$ecran-(ok|sans-webgl2)" "$journal" || { echo "::error::$(basename "$journal") : l'atlas 3D n'a pas rendu son verdict ($ecran)"; exit 1; }
    done
  done
  if grep -q "sans-webgl2" "$SORTIE"/journal-*.txt; then echo "::warning::atlas 3D non vérifié : ce simulateur ne donne pas WebGL 2"; fi
fi
# Des miniatures animées embarquées doivent avoir rendu leur verdict à chaque passe : une boucle qui joue (ou, appareil
# réglé sur « réduire les animations », les images fixes affichées). Sinon la compilation s'arrête là.
if [ -n "$MINIATURES" ]; then
  grep -h "CAPTURE:miniatures" "$SORTIE"/journal-*.txt || true
  for journal in "$SORTIE"/journal-*.txt; do
    grep -Eq "CAPTURE:miniatures-(ok|fixes)" "$journal" || { echo "::error::$(basename "$journal") : les miniatures animées n'ont pas rendu leur verdict"; exit 1; }
  done
fi
# La feuille de connexion Withings doit avoir rendu l'adresse de retour et s'être refermée, à chaque passe.
if [ -n "$CONNEXION_WEB" ]; then
  grep -h "CAPTURE:connexion-web" "$SORTIE"/journal-*.txt || true
  for journal in "$SORTIE"/journal-*.txt; do
    grep -q "CAPTURE:connexion-web-ok" "$journal" || { echo "::error::$(basename "$journal") : la feuille de connexion Withings n'a pas rendu son verdict"; exit 1; }
  done
  if grep -q '"redirection":"hors ligne"' "$SORTIE"/journal-*.txt; then echo "::warning::feuille Withings : la redirection n'a pas été vérifiée (réseau du simulateur)"; fi
fi
# La barre native et la page ne doivent pas se renvoyer la balle : une
# vingtaine d'appels « selectionner » par passe, pas des centaines.
for journal in "$SORTIE"/journal-*.txt; do
  appels=$(grep -c "Onglets selectionner" "$journal" || true)
  if [ "${appels:-0}" -gt 100 ]; then
    echo "::error::$(basename "$journal") : $appels changements d'onglet, la barre et la page se renvoient la balle"
    exit 1
  fi
done
ls -1 "$SORTIE"
