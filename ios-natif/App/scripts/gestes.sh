#!/usr/bin/env bash
# Les tests de gestes (dossier Gestes) dans un simulateur : ils touchent l'app de démonstration comme un doigt, et gardent
# le journal et les photos prises en route.
# Usage : scripts/gestes.sh <dossier de sortie> « gestes [fois:N] [journal] [iphone:Modèle] [parts:4] [vite] [profil] [tests…] » [part sur parts] :
#         « fois:N » rejoue ces tests sur une app fraîchement installée (les questions de l'iPhone sont reposées) ; « journal » garde
#         ce que l'iPhone a noté des notifications (gardé aussi quand un test échoue) ; « iphone:iPhone_17_Pro » les passe sur ce
#         modèle (sinon, le plus grand) ; « parts:4 » : la chaîne prend quatre Mac, chacun un test sur quatre ;
#         « lot:2 » : la chaîne le fait en plus d'une autre vérification en cours ; « vite » : le Swift compilé comme dans l'app envoyée,
#         pour mesurer des temps vrais ; « profil » : ce que l'app fait pendant un test qui l'ouvre avec « -mesurer » (`profil.txt`).
#         scripts/gestes.sh <dossier de sortie> « robot [écrans…] » [part sur parts] : chaque bouton de chaque écran.
set -uo pipefail
SORTIE="$1"
QUOI="${2:-gestes}"
# « gestes testUn|parts:4 » : la barre collée au dernier nom le faisait passer pour un test inconnu de Xcode, sauté sans rien dire.
QUOI="${QUOI//|/ }"
PART="${3:-1}"
PARTS="${4:-1}"
mkdir -p "$SORTIE"
FOIS=1
JOURNAL=
MODELE=
PROFIL=
REGLAGES=()
CHOISIS=()
SUITES=(-only-testing:AskesisGestes/GestesSeanceTests -only-testing:AskesisGestes/EnchainementsTests -only-testing:AskesisGestes/SaisiesTests -only-testing:AskesisGestes/FenetreAjoutTests -only-testing:AskesisGestes/GestesProgresTests -only-testing:AskesisGestes/NotificationsTests)
# « gestes testUn testDeux » : seulement ces tests-là, pour vérifier vite une correction.
if [[ "$QUOI" == "gestes "* ]]; then
  for t in ${QUOI#gestes }; do
    case "$t" in
      fois:*) FOIS="${t#fois:}"; continue ;;
      journal) JOURNAL=oui; continue ;;
      vite) REGLAGES=(SWIFT_OPTIMIZATION_LEVEL=-O SWIFT_COMPILATION_MODE=wholemodule); continue ;;
      profil) PROFIL=oui; continue ;;
      iphone:*) MODELE="${t#iphone:}"; continue ;;
      parts:*|lot:*|app:*) continue ;;
    esac
    f=$(grep -lE "func $t\(\)" Gestes/*.swift | head -1)
    [ -n "$f" ] || { echo "test inconnu : $t"; exit 1; }
    CHOISIS+=("-only-testing:AskesisGestes/$(basename "$f" .swift)/$t")
  done
  # Aucun test nommé (« gestes journal ») : tous ceux d'habitude.
  if [ ${#CHOISIS[@]} -gt 0 ]; then SUITES=("${CHOISIS[@]}"); fi
  # Partagés entre plusieurs Mac : un test sur tant, dans l'ordre des fichiers.
  if [ "$PARTS" -gt 1 ]; then
    if [ ${#CHOISIS[@]} -eq 0 ]; then
      for f in NotificationsTests EnchainementsTests SaisiesTests FenetreAjoutTests GestesProgresTests GestesSeanceTests; do
        for t in $(grep -oE "func test[A-Za-z0-9_]+\(\)" "Gestes/$f.swift" | sed -E 's/func (.*)\(\)/\1/'); do CHOISIS+=("-only-testing:AskesisGestes/$f/$t"); done
      done
    fi
    SUITES=()
    for i in "${!CHOISIS[@]}"; do if [ $((i % PARTS)) -eq $((PART - 1)) ]; then SUITES+=("${CHOISIS[$i]}"); fi; done
    echo "Part $PART sur $PARTS : ${#SUITES[@]} tests sur ${#CHOISIS[@]}"
  fi
fi
if [[ "$QUOI" == robot* ]]; then
  SUITES=(-only-testing:AskesisGestes/RobotBoutonsTests)
  ECRANS=$(tr ' ' '\n' <<< "${QUOI#robot}" | grep -v '^lot:' | tr '\n' ' ')
  ECRANS="${ECRANS# }"
  # Tous les écrans des captures, sans ceux qui ne sont que le bas d'un autre (le robot défile lui-même) ou qui n'ont pas d'autre bouton.
  if [ -z "$ECRANS" ]; then
    ECRANS=$(sed -n 's/^ECRANS_TOUS="\(.*\)"$/\1/p' scripts/captures.sh | tr ' ' '\n' | grep -vxE 'progres-(route|neuf|remonte|atteint|garder|masse)|profil-bas|courbe-7j|repas-liste|seance-corps|seance-femme|verrou' | tr '\n' ' ')
  fi
  ECRANS=$(echo $ECRANS | tr ' ' '\n' | awk -v p="$PART" -v n="$PARTS" 'NR % n == p % n' | tr '\n' ' ')
  echo "Écrans de cette part : $ECRANS"
  export TEST_RUNNER_ECRANS="$ECRANS" TEST_RUNNER_MINUTES=55
fi
UDID=$(xcrun simctl list devices available -j | python3 -c '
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
print(choix[-1][4])' "$MODELE")
[ -n "$UDID" ] || exit 1
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
# Une passe des tests ; la première compile, les suivantes repartent d'une app réinstallée.
passe() {
  xcodebuild -skipMacroValidation -skipPackagePluginValidation -project AskesisNatif.xcodeproj -scheme AskesisGestes -configuration Debug \
    -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath build -resultBundlePath "$SORTIE/gestes$2.xcresult" \
    "${SUITES[@]}" -parallel-testing-enabled NO -collect-test-diagnostics never CODE_SIGNING_ALLOWED=NO ${REGLAGES[@]+"${REGLAGES[@]}"} "$1" >> "$SORTIE/gestes.log" 2>&1
}
passe test ""
code=$?
for ((n = 2; n <= FOIS; n++)); do
  xcrun simctl uninstall "$UDID" com.jambou.askesis || true
  echo "Passe $n sur $FOIS" >> "$SORTIE/gestes.log"
  passe test-without-building "-$n" || code=1
  xcrun xcresulttool export attachments --path "$SORTIE/gestes-$n.xcresult" --output-path "$SORTIE/photos-$n" >/dev/null 2>&1 || true
  rm -rf "$SORTIE/gestes-$n.xcresult"
done
if [ -n "$JOURNAL" ] || [ $code -ne 0 ]; then
  xcrun simctl spawn "$UDID" log show --style compact --info --last 45m --predicate 'subsystem == "com.jambou.askesis" OR ((process == "usernotificationsd" OR process == "SpringBoard") AND eventMessage CONTAINS "com.jambou.askesis" AND (eventMessage CONTAINS[c] "notif" OR eventMessage CONTAINS[c] "bulletin" OR eventMessage CONTAINS[c] "request" OR eventMessage CONTAINS[c] "activit")) OR (process == "chronod" AND eventMessage CONTAINS "com.jambou.askesis") OR process == "AskesisActivite"' > "$SORTIE/notifications.log" 2>&1 || true
  grep -a "jambou.askesis:notifications\|programmée\|refusée\|retirées\|app ouverte" "$SORTIE/notifications.log" | cut -c1-220 | tail -40
fi
grep -E "error:|Test Case .*(passed|failed)|TEST (EXECUTE )?(SUCCEEDED|FAILED)|Executed|^Passe " "$SORTIE/gestes.log" | awk '!deja[$0]++' | cut -c1-400 | head -120
grep -aoE "ROBOT\|.*" "$SORTIE/gestes.log" > "$SORTIE/robot.txt" || true
wc -l "$SORTIE/robot.txt"
# Ce que l'app a noté d'elle-même (`Releve.swift`), quand un test l'ouvre avec « -mesurer ».
if [ -n "$PROFIL" ]; then
  cp /tmp/askesis-profil.txt "$SORTIE/profil.txt" 2>/dev/null || find "$HOME/Library/Developer/CoreSimulator/Devices/$UDID/data" -name askesis-profil.txt -exec cp {} "$SORTIE/profil.txt" \; 2>/dev/null
  wc -l "$SORTIE/profil.txt"
fi
xcrun xcresulttool export attachments --path "$SORTIE/gestes.xcresult" --output-path "$SORTIE/photos" >/dev/null 2>&1 || true
rm -rf "$SORTIE/gestes.xcresult"
if [ $code -ne 0 ]; then tail -40 "$SORTIE/gestes.log" | cut -c1-400; fi
exit $code
