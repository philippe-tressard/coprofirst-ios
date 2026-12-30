#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# produits-tests.sh — un build de l'app iPhone par exécution : les six lots d'interface (#408),
# les unitaires et l'échantillon iPad (#461) jouent les mêmes produits. À SOURCER
# (scripts/tests-simulateur.sh), qui les appelle de `jouer_passage`, après l'écriture des
# empreintes (#328) et le contrôle « hors projet » : le build de tête et ceux qui le jouent
# jugent donc les mêmes sources, par le même chemin.
#
#   - `CONSTRUIRE_SEUL=oui` : `build-for-testing` pour la destination que les lots résolvent
#     (un iPhone, le système de la CI), avec TOUTES les images du catalogue — l'iPad joue ces
#     produits —, puis la version de Xcode écrite à côté des produits.
#     Ni simulateur démarré ni test joué. Le job « Build des tests d'interface » de la CI en
#     fait une archive tar (l'artefact perd sinon les bits d'exécution).
#   - `SANS_BUILD=oui` : les produits reçus se jouent par leur `.xctestrun`, en
#     `test-without-building` (le premier passage comme les relances) — jamais `test`, jamais
#     un build de repli. Produits absents, mêlés (plus d'un `.xctestrun`) ou faits par un autre
#     Xcode : INCONNU, sortie 2. L'empreinte du binaire reçu se juge ensuite comme celle d'un
#     binaire construit ici (« Binaire joué », #328) : des produits d'un autre commit rendent
#     INCONNU.
#
# Ces fonctions emploient `lancer`, `$XCODEBUILD`, `$RESULTATS` et `$RESUME` du script qui
# les source.

PRODUITS=${PRODUITS:-.build/DerivedData/Build/Products}

# La version de Xcode, en une ligne (« Xcode 26.6 Build version 17F… »).
version_xcode() {
  "$XCODEBUILD" -version 2>/dev/null | tr '\n' ' ' | sed 's/ *$//'
}

# $@ : les arguments communs du passage (projet, schéma, destination, DerivedData).
construire_produits() {
  local version
  version=$(version_xcode)
  [ -n "$version" ] || { echo "❓ INCONNU : version de Xcode illisible (xcodebuild -version)" >&2; return 2; }
  # Les produits se jouent aussi sur l'iPad (#461) : bâti pour UN appareil, le catalogue d'images
  # ne garde que les siennes (mesuré le 29/11/2026 : `--filter-for-thinning-device-configuration
  # iPhone18,1`, les seules images @3x et l'icône du téléphone) — ici, toutes.
  lancer "$RESULTATS/build.log" build-for-testing "$@" ENABLE_ONLY_ACTIVE_RESOURCES=NO || {
    # Muet, coupé au silence (#457) : un gel du runner, pas une compilation ratée — INCONNU, comme
    # un passage de tests ; le résumé le dit déjà (`lancer`), sans « en échec » qui le contredirait (#469).
    [ ! -e "$RESULTATS/coupe" ] || return 2
    echo "❌ build-for-testing en échec : $RESULTATS/build.log" >&2
    echo "Build des tests : en échec." >> "$RESUME"
    return 1
  }
  python3 -I scripts/avertissements_isolation.py "$RESULTATS/build.log" "$RESUME" || return $?
  # Jugé sur le journal du build, pas supposé : un Xcode qui filtrerait quand même le catalogue
  # pour l'appareil du build ferait jouer l'iPad sans ses images (#461). Les filtres d'actool
  # seuls : `--filter-for-swift-os`, de swiftStdLibTool, n'en est pas un.
  if grep -Eq -- '--filter-for-(thinning-device-configuration|device-model|device-os-version) ' "$RESULTATS/build.log"; then
    echo "❌ produits bâtis pour un seul appareil (actool --filter-for-…) : l'iPad ne les jouerait pas en entier (#461)" >&2
    echo "Build des tests : en échec — catalogue d'images aminci pour l'appareil du build (#461)." >> "$RESUME"
    return 1
  fi
  mkdir -p "$PRODUITS" && echo "$version" > "$PRODUITS/version-xcode.txt" || return 2
  echo "Build des tests : produits pour $DESTINATION, $version — aucun test joué ici (#408)." >> "$RESUME"
}

# Les produits reçus : `XCTESTRUN` posé, sortie 0 ; sinon INCONNU, sortie 2.
produits_recus() {
  local trouves=() f recue ici motif=""
  for f in "$PRODUITS"/*.xctestrun; do [ ! -e "$f" ] || trouves+=("$f"); done
  recue=$(cat "$PRODUITS/version-xcode.txt" 2>/dev/null)
  ici=$(version_xcode)
  if [ "${#trouves[@]}" -ne 1 ]; then
    motif="${#trouves[@]} .xctestrun dans $PRODUITS, un seul attendu — produits absents ou mêlés"
  elif [ -z "$recue" ] || [ "$recue" != "$ici" ]; then
    motif="produits faits par « ${recue:-Xcode inconnu} », joués par « ${ici:-Xcode illisible} »"
  fi
  if [ -n "$motif" ]; then
    echo "❓ INCONNU : $motif. Aucun test joué : relancer l'exécution entière (#408)." >&2
    echo "Produits reçus : INCONNU — $motif ; aucun test joué." >> "$RESUME"
    return 2
  fi
  XCTESTRUN=${trouves[0]}
  echo "Produits reçus : $(basename "$XCTESTRUN"), $recue — sans build ici (#408)." >> "$RESUME"
}
