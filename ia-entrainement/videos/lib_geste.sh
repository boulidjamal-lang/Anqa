#!/bin/bash
# Le lecteur de l'app (dav1d et geste.c), en bibliothèque : `compresser.py` relit ainsi les vidéos exactement comme l'iPhone. usage : lib_geste.sh [sortie]
G="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)/../../ios-natif/Coeur/Sources/Gestes"; O=${1:-$(dirname "$0")/libgeste.so}
${CC:-clang} -std=gnu17 -O3 -fPIC -shared -w -D_GNU_SOURCE -I"$G" -I"$G/dav1d" -I"$G/include" "$G/geste.c" "$G"/seize/*.c "$G"/seize/*.S $(ls "$G"/dav1d/src/*.c | grep -v _tmpl.c) -lpthread -o "$O"
