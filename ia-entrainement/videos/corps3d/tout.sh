#!/bin/bash
# rend tous les exercices demandés, l'un après l'autre, puis les range au format de l'app (gestes/<identifiant>.geste) ; saute ceux qui sont finis (REFAIRE=1 : tout refaire)
cd "$(dirname "$0")"; mkdir -p films gestes; P=${PYTHON:-python3}
for n in "$@"; do
  [ -f films/$n.fini ] && [ -z "$REFAIRE" ] && continue
  ECH=12 ECHELLE=1 $P exo3d.py film $n films/$n > films/$n.log 2>&1 && $P film.py films/$n/a films/$n.mp4 3 >> films/$n.log 2>&1
  i=$($P -c "import exos3d_noms as E;print(E.ident('$n'))"); $P geste3d.py $n gestes/$i.geste > films/$n.geste.log 2>&1 && touch films/$n.fini
  echo "$(date +%H:%M:%S) $n $(ls films/$n | grep -c png) poses, $(tail -1 films/$n.geste.log)"
done
