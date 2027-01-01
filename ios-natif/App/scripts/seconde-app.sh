#!/usr/bin/env bash
# La même app, sous un second identifiant : deux comptes sur le même iPhone. Change project.yml avant « xcodegen generate ».
set -euo pipefail
cd "$(dirname "$0")/.."
sed -i.avant -e 's/PRODUCT_BUNDLE_IDENTIFIER: com\.jambou\.askesis$/PRODUCT_BUNDLE_IDENTIFIER: com.jambou.askesis.natif/' \
  -e 's/PRODUCT_BUNDLE_IDENTIFIER: com\.jambou\.askesis\.activite$/PRODUCT_BUNDLE_IDENTIFIER: com.jambou.askesis.natif.activite/' \
  -e 's/CFBundleDisplayName: Askēsis$/CFBundleDisplayName: Askēsis natif/' project.yml
rm -f project.yml.avant
[ "$(grep -cE 'PRODUCT_BUNDLE_IDENTIFIER: com\.jambou\.askesis\.natif(\.activite)?$' project.yml)" = 2 ] && grep -q 'CFBundleDisplayName: Askēsis natif$' project.yml || { echo "::error::seconde-app.sh : project.yml a changé de forme"; exit 1; }
