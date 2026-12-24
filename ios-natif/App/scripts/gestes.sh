#!/usr/bin/env bash
# Les tests de gestes (dossier Gestes) dans un simulateur : ils touchent l'app de démonstration comme un doigt, et gardent
# le journal et les photos prises en route.
# Usage : scripts/gestes.sh <dossier de sortie> « gestes [tests…] »
#         scripts/gestes.sh <dossier de sortie> « robot [écrans…] » [part sur parts] : chaque bouton de chaque écran.
set -uo pipefail
SORTIE="$1"
QUOI="${2:-gestes}"
PART="${3:-1}"
PARTS="${4:-1}"
mkdir -p "$SORTIE"
SUITES=(-only-testing:AskesisGestes/GestesSeanceTests -only-testing:AskesisGestes/EnchainementsTests -only-testing:AskesisGestes/NotificationsTests)
# « gestes testUn testDeux » : seulement ces tests-là, pour vérifier vite une correction.
if [[ "$QUOI" == "gestes "* ]]; then
  SUITES=()
  for t in ${QUOI#gestes }; do
    f=$(grep -lE "func $t\(\)" Gestes/*.swift | head -1)
    [ -n "$f" ] || { echo "test inconnu : $t"; exit 1; }
    SUITES+=("-only-testing:AskesisGestes/$(basename "$f" .swift)/$t")
  done
fi
if [[ "$QUOI" == robot* ]]; then
  SUITES=(-only-testing:AskesisGestes/RobotBoutonsTests)
  ECRANS="${QUOI#robot}"
  ECRANS="${ECRANS# }"
  # Tous les écrans des captures, sans ceux qui ne sont que le bas d'un autre (le robot défile lui-même).
  if [ -z "$ECRANS" ]; then
    ECRANS=$(sed -n 's/^ECRANS_TOUS="\(.*\)"$/\1/p' scripts/captures.sh | tr ' ' '\n' | grep -vxE 'resume2|nutrition2|activite2|muscu2|muscu3|profil-bas|courbe-7j|repas-liste|seance-corps|seance-dos|seance-femme|seance-femme-dos|verrou' | tr '\n' ' ')
  fi
  ECRANS=$(echo $ECRANS | tr ' ' '\n' | awk -v p="$PART" -v n="$PARTS" 'NR % n == p % n' | tr '\n' ' ')
  echo "Écrans de cette part : $ECRANS"
  export TEST_RUNNER_ECRANS="$ECRANS" TEST_RUNNER_MINUTES=55
fi
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
choix = []
for rt, appareils in json.load(sys.stdin)["devices"].items():
    if "iOS" not in rt:
        continue
    version = [int(x) for x in re.findall(r"\d+", rt.split("iOS")[-1])]
    for a in appareils:
        if a["name"].startswith("iPhone") and not re.search(r"Duo|Fold|Flip", a["name"]):
            choix.append((version, "Pro Max" in a["name"], a["name"], a["udid"]))
choix.sort()
print(choix[-1][3])')
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcodebuild -skipMacroValidation -skipPackagePluginValidation -project AskesisNatif.xcodeproj -scheme AskesisGestes -configuration Debug \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath build -resultBundlePath "$SORTIE/gestes.xcresult" \
  "${SUITES[@]}" -parallel-testing-enabled NO -collect-test-diagnostics never CODE_SIGNING_ALLOWED=NO test > "$SORTIE/gestes.log" 2>&1
code=$?
grep -E "error:|Test Case .*(passed|failed)|TEST (SUCCEEDED|FAILED)|Executed" "$SORTIE/gestes.log" | sort -u | cut -c1-400 | head -80
grep -aoE "ROBOT\|.*" "$SORTIE/gestes.log" > "$SORTIE/robot.txt" || true
wc -l "$SORTIE/robot.txt"
xcrun xcresulttool export attachments --path "$SORTIE/gestes.xcresult" --output-path "$SORTIE/photos" >/dev/null 2>&1 || true
rm -rf "$SORTIE/gestes.xcresult"
if [ $code -ne 0 ]; then tail -40 "$SORTIE/gestes.log" | cut -c1-400; fi
exit $code
