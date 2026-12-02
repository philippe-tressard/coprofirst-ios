#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# autotest-produits-tests.sh — un morceau de l'autotest de scripts/tests-simulateur.sh,
# SOURCÉ par scripts/autotest-tests-simulateur.sh (qui passait 500 lignes, #469) : un build
# pour six lots (#408) — le build seul, les produits reçus, absents, mêlés ou d'un autre Xcode,
# et un build-for-testing muet, INCONNU (#469). `autotest_produits` lit les variables locales
# de `autotest` (d, rate, vert, cafeine), qui l'appelle : la portée de bash est dynamique.

autotest_produits() {
  # Un build pour six lots (#408) : le build seul ne joue rien et écrit la version de Xcode ;
  # un lot SANS_BUILD ne lance jamais `test`, et des produits absents, mêlés ou d'un autre
  # Xcode rendent INCONNU, sans un test joué. $1 nom, $2 sortie attendue, $3 la variable.
  produits() {
    rm -f "$d/appels"
    echo 0 > "$d/sortie-relance"
    echo "$vert" > "$d/resume.json"
    local sortie
    ( export "$3=oui"
      FAUX_DOSSIER=$d XCODEBUILD=$d/faux XCRUN=$d/faux MESURER=0 DESTINATION='platform=iOS Simulator,id=X' \
        RESULTATS=$d/r GITHUB_STEP_SUMMARY=$d/resume.md PROJET=$d/projet SOURCES_TESTS=$d/sources \
        VEILLE_DU_POSTE=non CAFEINE=$cafeine PMSET_JOURNAL=$d/pmset PRODUITS=$d/produits passer ) > "$d/sortie.txt" 2>&1
    sortie=$?
    [ "$sortie" = "$2" ] || { echo "❌ $1 : sortie $sortie (attendu $2)"; rate=$((rate + 1)); }
    if grep -q '^test ' "$d/appels" 2>/dev/null; then echo "❌ $1 : un build par \`test\`"; rate=$((rate + 1)); fi
  }
  rm -rf "$d/produits"
  produits "build seul" 0 CONSTRUIRE_SEUL
  # Toutes les images, pas celles du seul appareil du build : l'iPad joue ces produits (#461).
  grep -q '^build-for-testing -project .* ENABLE_ONLY_ACTIVE_RESOURCES=NO$' "$d/appels" && ! grep -q '^test-without-building' "$d/appels" \
    && [ "$(cat "$d/produits/version-xcode.txt" 2>/dev/null)" = "Xcode 26.6 Build version 17F00" ] \
    || { echo "❌ le build seul ne construit pas pour tous les appareils, joue des tests ou n'écrit pas sa version de Xcode"; rate=$((rate + 1)); }
  # Un catalogue aminci malgré l'option : le build échoue, plutôt qu'un iPad joué sans ses images.
  echo 'actool --filter-for-thinning-device-configuration iPhone18,1' > "$d/journal-build"
  produits "build aminci pour un appareil : échec" 1 CONSTRUIRE_SEUL
  rm -f "$d/journal-build"
  # Un build-for-testing qui gèle sans un mot (#469) : coupé au silence comme un passage de tests
  # (#457), INCONNU (2), jamais « en échec » (1) — un gel du runner n'est pas une compilation ratée.
  # Le gel lâché au bout de 20 s : sans la coupure, ce cas rougit au lieu de figer l'autotest.
  local gardien_build
  : > "$d/resume.md"
  touch "$d/geler-build"; (sleep 20; rm -f "$d/geler-build") > /dev/null 2>&1 & gardien_build=$!
  SILENCE_MAX=1 produits "build-for-testing muet : INCONNU" 2 CONSTRUIRE_SEUL
  pkill -P "$gardien_build" 2>/dev/null; kill "$gardien_build" 2>/dev/null; rm -f "$d/geler-build"
  ! grep -q 'Build des tests : en échec' "$d/resume.md" && grep -q '^\*\*xcodebuild muet (#457)\*\*' "$d/resume.md" \
    || { echo "❌ un build muet se dit « en échec », ou ne se dit pas muet (#469)"; rate=$((rate + 1)); }
  produits "produits sans .xctestrun : INCONNU" 2 SANS_BUILD
  ! grep -q '^test-without-building' "$d/appels" \
    || { echo "❌ des tests joués sans produits"; rate=$((rate + 1)); }
  touch "$d/produits/CoproFirst_iphonesimulator.xctestrun"
  produits "produits reçus : vert" 0 SANS_BUILD
  # Les lots de la CI jouent `test-without-building` : la limite par test y est aussi (#457).
  grep -q '^test-without-building .*-test-timeouts-enabled YES .*-maximum-test-execution-time-allowance 2400' "$d/appels" \
    || { echo "❌ les produits reçus jouent sans la limite par test (#457)"; rate=$((rate + 1)); }
  grep -q '^test-without-building -xctestrun '"$d"'/produits/CoproFirst_iphonesimulator.xctestrun' "$d/appels" \
    && grep -q '^Produits reçus : CoproFirst_iphonesimulator.xctestrun, Xcode 26.6' "$d/resume.md" \
    || { echo "❌ les produits reçus ne se jouent pas par leur .xctestrun, ou ne se disent pas"; rate=$((rate + 1)); }
  touch "$d/produits/Autre.xctestrun"
  produits "produits mêlés : INCONNU" 2 SANS_BUILD
  rm "$d/produits/Autre.xctestrun"
  echo "Xcode 27.2 Build version 18A00" > "$d/produits/version-xcode.txt"
  produits "produits d'un autre Xcode : INCONNU" 2 SANS_BUILD
  ! grep -q '^test-without-building' "$d/appels" \
    || { echo "❌ des produits d'un autre Xcode joués"; rate=$((rate + 1)); }
}
