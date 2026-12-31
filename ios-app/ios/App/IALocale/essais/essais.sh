#!/bin/bash
# Les essais des parties d'IALocale qui n'ont besoin ni de MLX ni d'un iPhone (Mac ou Linux, avec swiftc) :
# les versions de Gemma sur l'iPhone, et une réponse coupée par la limite de jetons.
# En argument, facultatif : un fichier de vraies réponses du banc d'essai (ia-entrainement/liaison/repondre.py).
set -e
ICI=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d)
swiftc -o "$T/versions" "$ICI/../Sources/IALocale/Versions.swift" "$ICI/versions/main.swift" && "$T/versions"
swiftc -o "$T/coupe" "$ICI/../Sources/IALocale/JSONCoupe.swift" "$ICI/coupe/main.swift" && "$T/coupe" "$@"
