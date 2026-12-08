#!/usr/bin/env bash
# Lance l'app (version « capture », voir preparer-www.mjs --capture) dans le
# plus grand simulateur iPhone disponible et photographie chaque écran, en
# clair puis en sombre. L'app reste 24 s sur chaque écran et l'annonce dans
# son journal (« CAPTURE:repas »…) : la capture se fait à l'annonce (ou, si
# rien n'est annoncé à temps, quand même). Quand l'app embarque l'atlas musculaire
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

# L'indexation Spotlight du Mac s'emballe quand le simulateur s'installe (des dizaines de « mdworker » relevés
# pendant une passe restée muette) : sur une machine de compilation elle ne sert à rien, on l'arrête.
sudo -n mdutil -a -i off >/dev/null 2>&1 || true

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

# Premier lancement à vide. Pendant plusieurs minutes après son démarrage, le simulateur cale (il s'installe
# encore : index, modèles d'Apple Intelligence…). L'app y démarre en une minute et demie au lieu de quelques
# secondes, puis son écran ne se redessine que de loin en loin : un écran toutes les 70 s au lieu de 24. La passe en
# clair, faite dans cet état, sortait des images toutes identiques et n'arrivait pas au bout dans le temps prévu ; la
# vérification échouait sans que l'appli y soit pour rien, pendant que la passe suivante tournait, elle, à son rythme
# (mesuré : dix minutes de simulateur qui cale sur une machine lente, puis tout rentre dans l'ordre).
# On laisse donc tourner l'app à vide jusqu'à ce qu'elle tienne son rythme : deux écrans annoncés à moins de 32 s
# d'intervalle (24 s quand tout va bien). Une tournée finie, ou muette depuis 5 minutes, est relancée ; 12 minutes au
# plus en tout. Sans rythme au bout du compte, les passes se font quand même, et ce sont leurs verdicts qui tranchent.
echauffement="$SORTIE/echauffement.txt"
: > "$echauffement"
debut_chauffe=$(date +%s)
fin_chauffe=$((debut_chauffe + 720))
rythme=""
tournee=0
while [ -z "$rythme" ] && [ "$(date +%s)" -lt "$fin_chauffe" ]; do
  tournee=$((tournee + 1))
  xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
  deja=$(wc -l < "$echauffement" | tr -d ' ')
  SIMCTL_CHILD_NSUnbufferedIO=YES xcrun simctl launch --console-pty "$UDID" "$BUNDLE" >> "$echauffement" 2>&1 &
  PID_CHAUFFE=$!
  vus=0
  dernier=$(date +%s)
  while [ "$(date +%s)" -lt "$fin_chauffe" ]; do
    n=$(tail -n "+$((deja + 1))" "$echauffement" | grep -cE "CAPTURE:(repas|seance|stats|reglages|feuille|accessoire)[[:space:]]*$" || true)
    maintenant=$(date +%s)
    if [ "${n:-0}" -gt "$vus" ]; then
      ecart=$((maintenant - dernier))
      echo "Échauffement, tournée $tournee : écran $n annoncé à $((maintenant - debut_chauffe)) s"
      if [ "$vus" -ge 1 ] && [ "$ecart" -le 32 ]; then rythme=oui; break; fi
      vus=$n
      dernier=$maintenant
    fi
    # Tournée finie (dernier écran passé), ou muette depuis 5 minutes : on relance.
    if [ "$vus" -ge 6 ] || [ $((maintenant - dernier)) -ge 300 ]; then break; fi
    sleep 1
  done
  kill "$PID_CHAUFFE" 2>/dev/null || true
done
duree_chauffe=$(( $(date +%s) - debut_chauffe ))
if [ -n "$rythme" ]; then echo "Premier lancement : l'app tient son rythme au bout de $duree_chauffe s (tournée $tournee)."
else echo "::warning::premier lancement : l'app ne tient toujours pas son rythme après $duree_chauffe s, les passes se font quand même"; fi
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
sleep 2

# Chaque passe suit ce que l'app annonce, pas un minutage fixe : sur une machine lente l'app met une minute et demie à
# démarrer à CHAQUE lancement (mesuré : premier écran annoncé à 93 s), et le minutage d'avant — premier écran à 26 s,
# verdict attendu à 5 minutes du lancement — refermait l'app une vingtaine de secondes avant qu'elle ait fini sa
# tournée. L'app reste 24 s sur chaque écran après l'avoir annoncé : la capture prise à l'annonce tombe juste, quel que
# soit le retard pris au démarrage. Une passe dure 12 minutes au plus ; au-delà, ce sont les verdicts qui tranchent.
attendre() { # $1 : ce que le journal doit dire (grep -E) ; $2 : secondes au plus, sans dépasser la fin de la passe
  local limite=$(( $(date +%s) + $2 ))
  [ "$limite" -gt "$fin_passe" ] && limite=$fin_passe
  while [ "$(date +%s)" -lt "$limite" ]; do
    if grep -Eq "$1" "$journal"; then return 0; fi
    sleep 1
  done
  grep -Eq "$1" "$journal"
}

# Un lancement qui ne donne pas signe de vie. Vu trois fois de suite : l'app relancée juste après le lancement à vide
# écrit « Loading app at capacitor://localhost » puis plus rien pendant neuf minutes — sa page ne démarre jamais (pas
# un seul appel au pont) — alors que le lancement d'avant et celui d'après tournent normalement. Pour savoir ce qui se
# passe à ce moment-là, on relève ce qui occupe la machine, où en sont l'app et son moteur web, et ce que dit le
# journal du simulateur ; puis l'app est refermée et relancée une fois (deux lancements au plus par passe).
diagnostic() { # $1 : étiquette
  echo "::group::Diagnostic — $1"
  echo "--- processus les plus occupés"
  perl -e 'alarm shift @ARGV; exec @ARGV' 20 ps -Aco pid,pcpu,pmem,etime,comm -r 2>/dev/null | head -22 || true
  echo "--- app : $(pgrep -f "/App.app/App" | head -1 || true) ; moteurs web : $(pgrep -f "com.apple.WebKit.WebContent" | wc -l | tr -d ' ')"
  # Les messages du journal du simulateur ne sont pas lisibles sur ces machines (« compose failure ») : on compte donc
  # qui y écrit, et dans quelle rubrique, pendant les 3 dernières minutes — c'est ce qui occupe le simulateur.
  echo "--- journal du simulateur, 3 dernières minutes : qui écrit le plus (processus, puis rubriques de l'app)"
  perl -e 'alarm shift @ARGV; exec @ARGV' 90 xcrun simctl spawn "$UDID" log show --last 3m --style compact 2>/dev/null > "$SORTIE/journal-simulateur.tmp" || true
  awk 'NR > 1 { p = $4; sub(/\[.*/, "", p); n[p]++ } END { for (p in n) print n[p], p }' "$SORTIE/journal-simulateur.tmp" 2>/dev/null | sort -rn | head -14 || true
  grep " App\[" "$SORTIE/journal-simulateur.tmp" 2>/dev/null | awk '{ print $5 }' | sort | uniq -c | sort -rn | head -14 || true
  echo "--- l'app dans ce journal : première et dernière ligne"
  grep " App\[" "$SORTIE/journal-simulateur.tmp" 2>/dev/null | sed -n '1p;$p' | cut -c1-200 || true
  : > "$SORTIE/journal-simulateur.tmp"
  echo "::endgroup::"
}

passe() {
  apparence="$1"
  # L'apparence change pour de bon avant chaque passe, même la claire (le simulateur y est déjà) : sur six
  # vérifications, la passe lancée après un vrai changement d'apparence (la sombre) est toujours partie en trente
  # secondes, celle lancée sans (la claire) a toujours traîné ou n'a pas démarré.
  if [ "$apparence" = light ]; then xcrun simctl ui "$UDID" appearance dark; sleep 3; fi
  xcrun simctl ui "$UDID" appearance "$apparence"
  sleep 3
  journal="$SORTIE/journal-$apparence.txt"
  for lancement in 1 2; do
    xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
    # Pseudo-terminal et sortie sans tampon : le journal arrive ligne à ligne.
    debut=$(date +%s)
    fin_passe=$((debut + 720))
    SIMCTL_CHILD_NSUnbufferedIO=YES xcrun simctl launch --console-pty "$UDID" "$BUNDLE" > "$journal" 2>&1 &
    PID=$!
    sleep 4
    photographier "$SORTIE/$apparence-0-lancement.png"
    # Signe de vie : le premier appel de la page au pont natif (dès ses premières lignes).
    if attendre "To Native" 150; then break; fi
    echo "::warning::passe $apparence : l'app ne donne pas signe de vie $(( $(date +%s) - debut )) s après son lancement (lancement $lancement)"
    diagnostic "passe $apparence, lancement $lancement sans signe de vie"
    cp "$journal" "$SORTIE/muet-$apparence-$lancement.txt"
    kill "$PID" 2>/dev/null || true
    xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
    [ "$lancement" -lt 2 ] && sleep 20
  done
  k=0
  # Le premier écran : le temps que l'app démarre (mesuré jusqu'à 342 s sur une machine lente). Les suivants : 24 s
  # d'écart quand tout va bien, jusqu'à 90 s quand l'atlas refait sa mesure.
  patience=360
  for ecran in $ECRANS; do
    if attendre "CAPTURE:$ecran" "$patience"; then
      [ "$k" -eq 0 ] && echo "Passe $apparence : premier écran annoncé $(( $(date +%s) - debut )) s après le lancement."
    else
      echo "::notice::$apparence / $ecran : pas annoncé à temps, capture quand même"
    fi
    photographier "$SORTIE/$apparence-$((k + 1))-$ecran.png"
    k=$((k + 1))
    patience=120
  done
  # L'atlas rend son verdict une fois dessiné : on le lui laisse rendre avant de fermer l'app. D'ordinaire il est déjà
  # là ; sur une machine qui cale, la mesure du mouvement est refaite (capture-demo.js, cadenceDuMouvement) et le
  # verdict peut venir bien après la dernière capture : 150 s au plus, sans attendre une seconde de trop s'il est là.
  if [ -n "$ATLAS" ]; then
    attendre "CAPTURE:$DERNIER_ATLAS-(ok|sans-webgl2)|CAPTURE:erreur" 150 || true
  fi
  # Puis le verdict des miniatures (l'app les vérifie 24 s au plus après la dernière capture, en 20 s au plus).
  if [ -n "$MINIATURES" ]; then
    attendre "CAPTURE:miniatures-(ok|fixes|absentes)|CAPTURE:erreur" 120 || true
  fi
  # Puis la feuille de connexion Withings : photographiée ouverte sur la page Withings (l'app la garde 15 s), et son verdict.
  # Elle s'ouvre au plus 75 s après le verdict des miniatures (premier essai refait, redirection lente), lui-même 24 s
  # après le dernier écran.
  if [ -n "$CONNEXION_WEB" ]; then
    attendre "CAPTURE:withings-feuille|CAPTURE:connexion-web|CAPTURE:erreur" 180 || true
    if grep -q "CAPTURE:withings-feuille" "$journal"; then photographier "$SORTIE/$apparence-$((k + 1))-withings.png"; fi
    attendre "CAPTURE:connexion-web-(ok|absente)|CAPTURE:erreur" 90 || true
  fi
  echo "Passe $apparence : $(( $(date +%s) - debut )) s."
  sleep 3
  kill "$PID" 2>/dev/null || true
  xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
}
for apparence in light dark; do passe "$apparence"; done

# Une passe restée muette — l'app n'y a annoncé AUCUN écran : le simulateur calait encore, l'appli n'y est pour rien
# (vu : la passe claire muette pendant 12 minutes, la capture d'écran elle-même sans réponse, puis la passe sombre
# partie en 25 s et allée au bout) — est rejouée une fois, après les autres. Les verdicts ne changent pas : la passe
# rejouée doit les rendre tous, et une passe qui a annoncé ne serait-ce qu'un écran n'est jamais rejouée.
annonces="CAPTURE:($(echo "$ECRANS" | tr ' ' '|'))"
for apparence in light dark; do
  if ! grep -qE "$annonces" "$SORTIE/journal-$apparence.txt" 2>/dev/null; then
    echo "::warning::passe $apparence restée muette (aucun écran annoncé) : rejouée après les autres"
    cp "$SORTIE/journal-$apparence.txt" "$SORTIE/muette-$apparence.txt" 2>/dev/null || true
    passe "$apparence"
  fi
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
