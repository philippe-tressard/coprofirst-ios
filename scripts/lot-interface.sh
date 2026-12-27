#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# lot-interface.sh — joue le lot d'interface `$LOT` sur `$DERNIER`, et juge sa durée contre
# `$BUDGET_LOT` (#243). L'étape du job « Interface » de .github/workflows/ci.yml, sortie du workflow
# avec #856 pour qu'il tienne sous 500 lignes ; les filtres du lot : scripts/filtres-lot.sh.
# Sortie : celle des tests ; 1 si, verts, ils dépassent leur budget.
set -uo pipefail
cd "$(dirname "$0")/.."

: "${LOT:?}" "${DERNIER:?}" "${BUDGET_LOT:?}" "${GITHUB_STEP_SUMMARY:?}"
# Un LOT_ faux est INCONNU, rien ne se joue.
lus=$(bash scripts/filtres-lot.sh) || exit $?
filtres=()
while IFS= read -r f; do [ -z "$f" ] || filtres+=("$f"); done <<< "$lus"
debut=$SECONDS
# Le statut se garde pour que la durée s'écrive aussi sur un échec.
statut=0
bash scripts/tests-simulateur.sh "${filtres[@]}" || statut=$?
minutes=$(( (SECONDS - debut + 59) / 60 ))
echo "Lot $LOT : $minutes min de tests, build reçu du job « Build des tests d'interface » (budget $BUDGET_LOT)" >> "$GITHUB_STEP_SUMMARY"
# Le temps HORS tests (simulateur, désinstallation, installation), plafond 10 min :
# signalé par une annotation d'erreur, le lot n'en devient pas rouge (#440).
hors=$(python3 -I scripts/hors_tests.py "$(( SECONDS - debut ))" "$LOT" \
  .build/Resultats/tests.log .build/Resultats/relance.log) \
  || hors="Lot $LOT : temps hors tests INCONNU — scripts/hors_tests.py en échec"
echo "$hors"
grep -v '^::' <<< "$hors" >> "$GITHUB_STEP_SUMMARY"
[ "$statut" = 0 ] || exit "$statut"
if [ "$minutes" -gt "$BUDGET_LOT" ]; then
  echo "::error::lot $LOT : $minutes min > $BUDGET_LOT — rééquilibrer les LOT_ sur les durées mesurées (#243)"
  exit 1
fi
