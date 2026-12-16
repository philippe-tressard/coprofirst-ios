#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# autotest-gestes-simulateur.sh — les cas de #658, sourcés par
# scripts/autotest-tests-simulateur.sh, qui fournit le faux xcodebuild (et xcrun), `passage`,
# `fin`, `joues` et `attendu`. De vrais passages, chacun dans son processus :
#   - Xcode sans premier lancement : INCONNU AVANT le verrou commun, rien de joué ;
#   - un simctl sans réponse au démarrage, puis à l'extinction de fin : coupé à
#     `LIMITE_SIMCTL`, le passage sort sans vert, et le verrou est rendu ;
#   - le choix du simulateur (`destination-simulateur.sh`) sur un simctl sans réponse : INCONNU.
# Chaque cas a été vu rouge en retirant la ligne qu'il éprouve.

autotest_gestes() {
  local a s
  # Le premier lancement d'Xcode pas fait (le 16/12/2026, après une mise à jour) : sortie 2,
  # dite, sans prendre le verrou commun ni le verrou iOS.
  rm -rf "$d/verrou" "$d/appels"; echo 69 > "$d/premier-lancement"
  passage M VERROU_POSTE_TENU= & a=$!
  fin "$a"
  attendu "sortie d'un Xcode sans premier lancement" "$?" 2
  attendu "verrou commun pris sans Xcode prêt" "$(grep -c '^verrou-poste' "$d/appels" 2>/dev/null)" 0
  attendu "passage joué sans Xcode prêt" "$(joues)" 0
  grep -q 'premier lancement' "$d/M.txt" \
    || { echo "❌ un Xcode sans premier lancement ne se dit pas"; rate=$((rate + 1)); }
  rm -f "$d/premier-lancement"

  # Le démarrage du simulateur sans réponse : coupé, rien de joué, le verrou rendu.
  rm -f "$d/appels"; touch "$d/geler-simctl-bootstatus"
  passage N LIMITE_SIMCTL=1 & a=$!
  fin "$a"; s=$?
  [ "$s" -ne 0 ] && [ "$s" -ne 124 ] \
    || { echo "❌ un démarrage sans réponse : sortie $s (ni vert, ni figé, attendu)"; rate=$((rate + 1)); }
  attendu "passage joué sur un démarrage sans réponse" "$(joues)" 0
  [ ! -e "$d/verrou" ] || { echo "❌ le verrou n'est pas rendu après un simctl coupé"; rate=$((rate + 1)); }
  grep -q 'simctl bootstatus — sans réponse' "$d/N.txt" \
    || { echo "❌ le simctl coupé ne se dit pas"; rate=$((rate + 1)); }
  rm -f "$d/geler-simctl-bootstatus"

  # L'extinction de fin sans réponse (24 min au poste, le 16/12/2026) : les tests verts, mais le
  # passage sort INCONNU dans la limite, et rend le verrou.
  # Un simulateur que ce passage démarre (un cas d'avant le laisse « déjà démarré »).
  rm -f "$d/appels" "$d/deja-demarre"; touch "$d/geler-simctl-shutdown"
  passage O LIMITE_SIMCTL=1 & a=$!
  fin "$a"
  attendu "sortie d'une extinction sans réponse" "$?" 2
  attendu "passage joué avant l'extinction sans réponse" "$(joues)" 1
  [ ! -e "$d/verrou" ] || { echo "❌ le verrou n'est pas rendu après l'extinction coupée"; rate=$((rate + 1)); }
  rm -f "$d/geler-simctl-shutdown"

  # Le choix du simulateur, sur un `simctl list` sans réponse : INCONNU, dans la limite.
  touch "$d/geler-simctl-list"
  FAUX_DOSSIER="$d" XCRUN="$d/faux" LIMITE_SIMCTL=1 bash scripts/destination-simulateur.sh > "$d/P.txt" 2>&1 & a=$!
  fin "$a"
  attendu "sortie du choix du simulateur sur un simctl sans réponse" "$?" 2
  rm -f "$d/geler-simctl-list"
}
