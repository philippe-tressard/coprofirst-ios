#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# gestes-simulateur.sh — les gestes de scripts/tests-simulateur.sh sur le simulateur,
# sourcés : démarrer, redémarrer, lire et désinstaller ses apps, lire son journal. Chaque
# `simctl` y passe par `simctl_borne`, sous scripts/borne.py (#658).
#
# Le 16/12/2026, deux passages ont tenu le verrou commun du poste sans rien faire : l'un
# 24 min sur un `simctl shutdown` de fin, l'autre 80 min sur un `simctl list` qui
# attendait `xcodebuild -runFirstLaunch` — Xcode venait d'être mis à jour, ses
# composants système pas encore installés, et cette installation demande un
# administrateur. Un `simctl` sans réponse au-delà de `LIMITE_SIMCTL` est coupé avec
# tout son groupe : INCONNU, et le passage rend le verrou. `xcode_pret`, AVANT le verrou,
# refuse un Xcode dont le premier lancement n'est pas fait.

# Le plus long `simctl` sain mesuré : le démarrage (`bootstatus -b`) d'un simulateur
# froid, quelques minutes sous charge.
LIMITE_SIMCTL=${LIMITE_SIMCTL:-600}
# La sortie d'erreur du passage, gardée : un appel dont l'erreur est jetée dit quand
# même qu'il a été coupé.
exec 4>&2

# `simctl` sous sa limite : la sortie de simctl, ou 2 (INCONNU) s'il a été coupé.
simctl_borne() {
  python3 -I scripts/borne.py "$LIMITE_SIMCTL" "simctl $1" -- "$XCRUN" simctl "$@"
  local code=$?
  [ "$code" -ne 2 ] || echo "❓ INCONNU : simctl $1 — sortie 2 : coupé après $LIMITE_SIMCTL s (#658), ou son propre échec." >&4
  return "$code"
}

# Xcode a-t-il fini son premier lancement ? Sinon, `simctl` lance `xcodebuild
# -runFirstLaunch`, qui attend un administrateur sans fin (#658) : INCONNU, sans verrou.
xcode_pret() {
  python3 -I scripts/borne.py 60 "xcodebuild -checkFirstLaunchStatus" -- \
    "$XCODEBUILD" -checkFirstLaunchStatus > /dev/null 2>&1 && return 0
  echo "❓ INCONNU : Xcode n'a pas fini son premier lancement (xcodebuild -checkFirstLaunchStatus) :" \
    "ses composants système ne sont pas installés, et tout simctl attendrait sans fin (#658)." \
    "Geste de l'administrateur : sudo xcodebuild -runFirstLaunch. Aucun verrou pris, aucun test joué." >&2
  return 2
}

# Ce que le simulateur a dit de la fin de l'app : tuée (jetsam), terminée, ou rien —
# rien, c'est l'app vivante et figée, pas morte.
fin_de_l_app() {
  local udid=${DESTINATION##*id=}
  simctl_borne spawn "$udid" log show --last 45m --style compact --predicate \
    'eventMessage CONTAINS "fr.coprofirst.app" AND (eventMessage CONTAINS[c] "jetsam" OR eventMessage CONTAINS[c] "terminat" OR eventMessage CONTAINS[c] "exited")' \
    2>/dev/null | grep -v '^Timestamp' | tail -n 12
}

# Le simulateur démarré, attendu jusqu'à la fin de son démarrage, AVANT le build : ses
# tâches de premier démarrage se font pendant la compilation, pas pendant les tests.
demarrer_simulateur() {
  local udid=${DESTINATION##*id=}
  # Déjà démarré (par Xcode, par Philippe) : il n'est pas à ce passage, qui le laisse.
  # Une liste qui ne se lit pas (coupée, #658) ne dit pas qui l'a démarré : il n'est pas éteint.
  local demarres
  if demarres=$(simctl_borne list devices booted 2>/dev/null); then
    grep -q "$udid" <<< "$demarres" || A_ETEINDRE=$udid
  fi
  if ! simctl_borne bootstatus "$udid" -b > /dev/null 2>&1; then
    echo "❌ simulateur $udid : démarrage non confirmé (simctl bootstatus) — INCONNU, aucun test joué." >&2
    return 1
  fi
  echo "Simulateur $udid démarré avant le build ($(date -u +%H:%M:%S) UTC)."
}

# Le simulateur éteint puis redémarré, avant la relance d'un passage qui n'a jamais lancé l'app
# (#591) : la relance retrouverait sinon le même simulateur bloqué. L'extinction de fin suit
# l'état d'AVANT le passage, pas ce redémarrage.
redemarrer_simulateur() {
  local a_eteindre=$A_ETEINDRE
  simctl_borne shutdown "${DESTINATION##*id=}" > /dev/null 2>&1
  demarrer_simulateur || return 1
  A_ETEINDRE=$a_eteindre
}

# Les apps du projet installées sur ce simulateur (identifiants `fr.coprofirst.app…`). Sortie 2
# si la liste ne se lit pas : une liste vide ne prouverait rien.
nos_apps() {
  local liste
  liste=$(simctl_borne listapps "$1" 2>/dev/null) && grep -q 'CFBundleIdentifier' <<< "$liste" || return 2
  # Aucune des nôtres : grep sort en 1, ce qui n'est pas une erreur (pipefail).
  { grep -oE 'CFBundleIdentifier = "?fr\.coprofirst\.app[A-Za-z0-9.-]*' <<< "$liste" || true; } \
    | sed -E 's/.*= "?//' | sort -u
}

# Ni l'app ni le runner d'un passage d'avant : désinstallés, ils s'installent EN ENTIER (#328).
# Installés par-dessus, le simulateur les met à jour par un patch différentiel (« Delta patch
# update … from 1 (1.0) to 1 (1.0) ») : au poste, le 23/11/2026, le binaire du passage d'avant
# a joué 3 fois sur 7 ainsi, 0 sur 4 désinstallés. INCONNU (2) s'il en reste un.
desinstaller() {
  local udid=${DESTINATION##*id=} ids id
  if ! ids=$(nos_apps "$udid"); then
    echo "❌ simulateur $udid : ses apps ne se lisent pas (simctl listapps) — INCONNU, aucun test joué." >&2
    return 2
  fi
  for id in $ids; do simctl_borne uninstall "$udid" "$id" > /dev/null 2>&1; done
  if ! ids=$(nos_apps "$udid") || [ -n "$ids" ]; then
    echo "❌ simulateur $udid : encore installé(s) après simctl uninstall : ${ids:-liste illisible} — INCONNU, aucun test joué." >&2
    return 2
  fi
  echo "Installation : complète, rien d'un passage d'avant (#328)."
}
