#!/bin/bash
# rend tous les exercices demandés, l'un après l'autre ; saute ceux qui sont finis
cd "$(dirname "$0")"; mkdir -p films
for n in "$@"; do
  [ -f films/$n/a31.png ] && [ -z "$REFAIRE" ] && continue
  ECH=18 ECHELLE=1 ${PYTHON:-python3} exo3d.py film $n films/$n > films/$n.log 2>&1
  ${PYTHON:-python3} film.py films/$n/a films/$n.mp4 3 >> films/$n.log 2>&1; echo "$(date +%H:%M:%S) $n $(ls films/$n | wc -l)"
done
