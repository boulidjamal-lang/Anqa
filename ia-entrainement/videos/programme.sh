#!/bin/bash
# Les vidéos des exercices écrits dans $WAN/prog/ordre.txt (un nom d'exos.py par ligne), l'une après l'autre : environ 25 minutes chacune sans carte
# graphique. Une étape coupée reprend où elle en était ; `touch $WAN/prog/stop` arrête après la vidéo en cours. usage : programme.sh [python]
P=${1:-python3}; ICI=$(cd "$(dirname "$0")" && pwd); export WAN=${WAN:-$HOME/wan} THP_MEM_ALLOC_ENABLE=1; cd "$WAN" || exit 1
while read -r nom; do
  [ -z "$nom" ] && continue; [ -f prog/stop ] && break; [ -f "prog/$nom.fait" ] && continue; echo "== $nom $(date +%H:%M)"
  [ -f "prog/$nom.cond" ] || $P "$ICI/preparer_exercice.py" "$nom" || continue
  [ -f "prog/$nom.latents" ] || $P "$ICI/animer_exercice.py" "$nom" animate 4 "${GRAINE:-3}" || continue
  $P "$ICI/decoder.py" animate 20 "prog/$nom.latents" && $P "$ICI/monter_exercice.py" "$nom" && touch "prog/$nom.fait"
done < prog/ordre.txt
