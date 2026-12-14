#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# lancer-xcodebuild.sh — `lancer`, l'appel borné de xcodebuild. À SOURCER
# (scripts/tests-simulateur.sh, qui fixe XCODEBUILD, RESULTATS, RESUME, LIMITE_TEST et
# SILENCE_MAX) ; son autotest est celui de tests-simulateur.sh.
#
# xcodebuild, son journal à l'écran et dans $1, et sa sortie pour code de retour. En
# arrière-plan et attendu par `wait` : un signal (l'arrêt par le pid) est alors traité tout de
# suite — bash le garderait jusqu'à la fin d'une commande de premier plan. Trois bornes, sous
# `scripts/borne.py` :
#   - chaque test sous sa limite (`LIMITE_TEST`), aux seules actions qui jouent des tests ;
#   - xcodebuild coupé s'il se tait `SILENCE_MAX` s (#457) ;
#   - le passage entier coupé avant l'échéance du job (`scripts/echeance_job.py restant`, #523) :
#     un test commencé tard dépassait le job avant sa propre limite, et GitHub coupait sans un mot.
# Coupé, c'est INCONNU (sortie 2), le dernier test commencé nommé au résumé, et `$RESULTATS/coupe`
# le dit à l'appelant, avec sa cause (« silence » ou « echeance ») : seule la première peut ouvrir
# la relance d'un passage qui n'a jamais lancé l'app (#591).

lancer() {
  local journal=$1 dernier limites=() budget coupure="" titre quoi cause
  shift
  case "$1" in test | test-without-building) limites=(-test-timeouts-enabled YES
    -default-test-execution-time-allowance "$LIMITE_TEST" -maximum-test-execution-time-allowance "$LIMITE_TEST") ;; esac
  if ! budget=$(python3 -I scripts/echeance_job.py restant); then
    echo echeance > "$RESULTATS/coupe"
    echo "::error title=Échéance du job (#523)::$budget" >&2
    echo "**Échéance du job (#523)** : $budget. Rien n'est joué." >> "$RESUME"
    return 2
  fi
  rm -f "$RESULTATS/code"
  { python3 -I scripts/borne.py --silence "$SILENCE_MAX" "$budget" xcodebuild -- "$XCODEBUILD" "$@" ${limites[@]+"${limites[@]}"} 2>&1
    echo $? > "$RESULTATS/code"; } | tee "$journal" &
  wait $!
  if grep -qF "xcodebuild — muet depuis $SILENCE_MAX s" "$journal"; then
    coupure="silence|xcodebuild muet (#457)|aucune sortie en $SILENCE_MAX s, coupé|un gel du runner ou du simulateur"
  elif grep -qF "xcodebuild — plus de $budget s" "$journal"; then
    coupure="echeance|Échéance du job (#523)|coupé avant la limite du job, sa marge gardée (scripts/echeance_job.py)|sinon GitHub coupait le job sans un mot"
  fi
  [ -n "$coupure" ] || return "$(cat "$RESULTATS/code" 2>/dev/null || echo 2)"
  local genre
  IFS='|' read -r genre titre quoi cause <<< "$coupure"
  dernier=$(sed -nE "s/^Test Case '-\[[A-Za-z]+\.([A-Za-z0-9_]+) ([A-Za-z0-9_]+)\]' started.*/\1\/\2/p" "$journal" | tail -n 1)
  echo "$genre" > "$RESULTATS/coupe"
  echo "::error title=$titre::$quoi — dernier test commencé : ${dernier:-aucun}" >&2
  echo "**$titre** : $quoi — dernier test commencé : \`${dernier:-aucun}\`. INCONNU : $cause, rien n'est jugé, sans relance." >> "$RESUME"
  return 2
}
