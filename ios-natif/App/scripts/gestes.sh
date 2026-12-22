#!/usr/bin/env bash
# Le test de gestes de la séance (dossier Gestes) dans un simulateur : compile l'app de démonstration, la touche comme un
# doigt, et garde le journal et les photos prises en route.
# Usage : scripts/gestes.sh <dossier de sortie>
set -uo pipefail
SORTIE="$1"
mkdir -p "$SORTIE"
# Ce que le SDK dit des gestes UIKit dans SwiftUI (pour écrire l'appui long sans deviner).
F=$(find "$(xcode-select -p)/Platforms/iPhoneSimulator.platform" \( -path '*/SwiftUI.framework/Modules/*' -o -path '*/SwiftUICore.framework/Modules/*' \) -name 'arm64-apple-ios-simulator.swiftinterface' 2>/dev/null)
for f in $F; do grep -n -A60 'protocol UIGestureRecognizerRepresentable\|struct UIGestureRecognizerRepresentableCoordinateSpaceConverter' "$f"; done > "$SORTIE/sdk-gestes.txt" 2>/dev/null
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
  -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test > "$SORTIE/gestes.log" 2>&1
code=$?
grep -E "error:|Test Case .*(passed|failed)|TEST (SUCCEEDED|FAILED)|Executed" "$SORTIE/gestes.log" | sort -u | cut -c1-400 | head -80
xcrun xcresulttool export attachments --path "$SORTIE/gestes.xcresult" --output-path "$SORTIE/photos" >/dev/null 2>&1 || true
rm -rf "$SORTIE/gestes.xcresult"
if [ $code -ne 0 ]; then tail -40 "$SORTIE/gestes.log" | cut -c1-400; fi
exit $code
