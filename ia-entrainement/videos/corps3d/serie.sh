#!/bin/bash
# serie.sh dossier-figé noms… : l'un après l'autre
B=/tmp/claude-0/-home-user-muscu/84a40ab8-68f8-52d8-a691-47231d9f74ec/scratchpad/bl; d=$1; shift; for n in "$@"; do [ -e $B/films/$n.fini ] && [ $B/films/$n.fini -nt $B/$d/exo3d.py ] && continue; nice -n 5 bash $B/v2/trois.sh $d $n; done
