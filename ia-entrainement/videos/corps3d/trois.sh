#!/bin/bash
# trois.sh dossier-figé nom : un seul exercice, calculé en trois morceaux à la fois
B=/tmp/claude-0/-home-user-muscu/84a40ab8-68f8-52d8-a691-47231d9f74ec/scratchpad/bl; cd $B/$1; n=$2; P=$B/../venv-bl/bin/python; export LIBGESTE=$B/../libgeste3.so; rm -f films/$n.fini
for r in "0 11" "11 22" "22 32"; do set -- $r; ECH=12 ECHELLE=1 $P exo3d.py film $n films/$n $1 $2 > films/$n-$1.log 2>&1 & done; wait
cat films/$n-0.log films/$n-11.log films/$n-22.log > films/$n.log; $P film.py films/$n/a films/$n.mp4 3 >> films/$n.log 2>&1
i=$($P -c "import exos3d_noms as E;print(E.ident('$n'))"); $P geste3d.py $n gestes/$i.geste > films/$n.geste.log 2>&1 && touch films/$n.fini
echo "$(date +%H:%M:%S) $n $(grep -c '^'$n' q ' films/$n.log) poses, $(tail -1 films/$n.geste.log)"
