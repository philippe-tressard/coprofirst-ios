#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# Le ticket et le verdict d'une alerte planifiée, selon son juge : écrits une fois pour la santé
# de main (#353, scripts/sante_main.py) et l'équilibre des lots d'interface (#610,
# scripts/equilibre_lots.py), chacun avec son étiquette et son titre.
#   alerte_planifiee.sh ticket   — DECISION (ouvrir | mettre-a-jour | fermer | rien), NUMERO,
#                                  ETIQUETTE, COULEUR, DESCRIPTION, TITRE, FERMETURE (« Fermé par … »)
#   alerte_planifiee.sh verdict  — VERDICT (vert | rouge | rodage | inconnu), ETIQUETTE : rouge
#                                  et INCONNU rendent le pas rouge ; un rodage (#781), non
# Le rapport du juge, écrit dans $RUNNER_TEMP/$ETIQUETTE.md, est le corps du ticket (le lien du
# run y est ajouté) et s'affiche au verdict.
set -euo pipefail
RAPPORT="$RUNNER_TEMP/$ETIQUETTE.md"
case "${1:-}" in
  ticket)
    RUN="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
    printf '\nExécution : %s\n' "$RUN" >> "$RAPPORT"
    case "$DECISION" in
      ouvrir)
        gh label create "$ETIQUETTE" --repo "$GITHUB_REPOSITORY" --color "$COULEUR" --force \
          --description "$DESCRIPTION"
        gh issue create --repo "$GITHUB_REPOSITORY" --label "$ETIQUETTE" --body-file "$RAPPORT" --title "$TITRE" ;;
      mettre-a-jour)
        gh issue edit "$NUMERO" --repo "$GITHUB_REPOSITORY" --body-file "$RAPPORT" ;;
      fermer)
        gh issue close "$NUMERO" --repo "$GITHUB_REPOSITORY" --reason completed \
          --comment "✅ Revenu sous le seuil ($RUN). $FERMETURE" ;;
      rien) ;;
      *) echo "❓ décision illisible : « $DECISION »"; exit 1 ;;
    esac ;;
  verdict)
    cat "$RAPPORT"
    case "$VERDICT" in
      vert) echo "✅ sous le seuil" ;;
      # Borné par son juge (RODAGE_JOURS d'equilibre_lots.py) : au-delà, il rend INCONNU.
      rodage) echo "::notice::⏳ pas encore jugé, ce n'est pas un vert — $(grep -m1 '^rodage' "$RAPPORT")" ;;
      rouge) echo "❌ au-delà du seuil — ticket « $ETIQUETTE »"; exit 1 ;;
      *) echo "❓ INCONNU — trop peu de mesures, ou une mesure illisible : ce n'est pas un vert"; exit 1 ;;
    esac ;;
  *) echo "usage : alerte_planifiee.sh ticket|verdict"; exit 2 ;;
esac
