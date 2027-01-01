#!/bin/bash
# planche.sh sortie.jpg "(q…)" noms… : une ligne par scène, réparties sur 4 files, petit format
cd /tmp/claude-0/-home-user-muscu/84a40ab8-68f8-52d8-a691-47231d9f74ec/scratchpad/bl; out=$1; q=$2; shift 2; i=0; L=("" "" "" ""); for n in "$@"; do k=$((i%4)); L[$k]="${L[$k]:+${L[$k]} }$n"; i=$((i+1)); done
for k in 0 1 2 3; do (for n in ${L[$k]}; do ECH=${ECH:-3} ECHELLE=${ECHELLE:-.36} ../venv-bl/bin/python exo3d.py voir $n "$q" v/pl- > v/pl-$n.log 2>&1 || (echo "$n : $(grep -E "Error|line" v/pl-$n.log | tail -2 | tr '\n' ' ')"); done) & done; wait
../venv-bl/bin/python v2/planche.py "$out" "$@"
