#!/usr/bin/env bash
# Télécharge les bibliothèques Swift de l'app avant de la compiler, en trois essais : un Mac qui ne joint pas github.com pendant
# quelques secondes (« Could not resolve host ») faisait échouer tout le reste. Le projet Xcode doit être fabriqué (XcodeGen).
# Usage : scripts/paquets.sh [-derivedDataPath build] (le même dossier que la compilation qui suit)
set -uo pipefail
for essai in 1 2 3; do
  if xcodebuild -resolvePackageDependencies -skipMacroValidation -skipPackagePluginValidation \
    -project AskesisNatif.xcodeproj -scheme AskesisNatif "$@" > paquets.log 2>&1; then
    echo "Bibliothèques prêtes (essai $essai)"
    exit 0
  fi
  echo "Essai $essai raté :"
  grep -E "error:|fatal:" paquets.log | sort -u | cut -c1-300 | tail -5
  if [ "$essai" -lt 3 ]; then sleep $((essai * 20)); fi
done
exit 1
