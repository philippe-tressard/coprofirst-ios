#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# style-avant-commit.sh — SwiftLint au poste, avant le commit (#491). Le 01/12/2026, #489 a
# rougi en CI sur `opening_brace` : un vrai écart de style, que rien n'arrêtait avant un run
# macOS complet. Le hook pre-commit joue ici la commande du job « Unitaires », sur le dépôt
# entier (0,5 s à froid, 0,1 s ensuite) — la même liste de dossiers que la CI, `.swiftlint.yml`.
#
# Hors de `verifier-depot.sh` à dessein : le job « Dépôt » tourne sur ubuntu, sans SwiftLint,
# et un contrôle qui ne peut pas jouer n'y serait qu'un INCONNU de plus à chaque passage.
#
# Sortie : 0 propre, 1 refus, 2 INCONNU — SwiftLint absent, ou à une autre version que celle
# d'outillage.env : un autre outil que la CI ne juge pas à sa place, et ne passe pas en silence.
#
# `--autotest` joue le VRAI hook dans un dépôt d'essai : faute refusée AVANT les contrôles du
# dépôt, version étrangère et outil absent INCONNUS, dépôt propre accepté. SwiftLint y est
# simulé, pour jouer partout ; à la version épinglée, le vrai rejoue en plus la faute de #489.
set -euo pipefail

juger() {
  local epingle servie
  epingle=$(sed -n 's/^SWIFTLINT_VERSION=//p' outillage.env)
  [ -n "$epingle" ] || { echo "❓ INCONNU : outillage.env ne dit pas SWIFTLINT_VERSION" >&2; return 2; }
  command -v swiftlint >/dev/null || {
    echo "❓ INCONNU : SwiftLint absent — installer la $epingle (README › Outillage)" >&2; return 2; }
  servie=$(swiftlint version 2>/dev/null) || servie="illisible"
  [ "$servie" = "$epingle" ] || {
    echo "❓ INCONNU : SwiftLint $servie au poste, $epingle en CI — installer la $epingle (README › Outillage)" >&2
    return 2; }
  swiftlint lint --strict --quiet || {
    echo "❌ SwiftLint --strict refuse ce dépôt : la CI le refuserait aussi (job « Unitaires »)" >&2; return 1; }
}

autotest() {
  local source racine epingle fautes=0 hors cas=0
  source=$(cd "$(dirname "$0")/.." && pwd -P)
  # Sous le hook, GIT_DIR et GIT_INDEX_FILE désignent CE dépôt : sans les ôter, le dépôt d'essai
  # serait le vrai, et son hook relancerait cet autotest.
  # shellcheck disable=SC2046
  unset $(git rev-parse --local-env-vars)
  d=$(mktemp -d)  # globale : le nettoyage de sortie la lit après le retour de la fonction
  trap 'rm -rf "$d"' EXIT
  mkdir -p "$d/depot/scripts" "$d/depot/.githooks" "$d/depot/CoproFirst" "$d/faux" "$d/sans"
  cp "$source/.githooks/pre-commit" "$d/depot/.githooks/"
  cp "$source/scripts/style-avant-commit.sh" "$d/depot/scripts/"
  cp "$source/outillage.env" "$source/.swiftlint.yml" "$d/depot/"
  printf '#!/bin/bash\ntouch depot.joue\n' > "$d/depot/scripts/verifier-depot.sh"
  printf 'import os, sys\nsys.exit(int(os.environ.get("ESSAIS", "0")))\n' > "$d/depot/scripts/verifier-essais-partages.py"
  printf '#!/bin/bash\n[ "${1:-}" = version ] && { echo "$VERSION_FACTICE"; exit 0; }\n[[ " $* " == *" --strict "* ]] || exit 0\n! grep -rq "^struct Essai$" CoproFirst\n' \
    > "$d/faux/swiftlint"
  chmod +x "$d/faux/swiftlint"
  git init -q "$d/depot"
  racine=$(git -C "$d/depot" rev-parse --show-toplevel)
  [ "$racine" = "$(cd "$d/depot" && pwd -P)" ] \
    || { echo "❓ INCONNU : le dépôt d'essai ($racine) n'est pas isolé du vrai" >&2; return 2; }
  epingle=$(sed -n 's/^SWIFTLINT_VERSION=//p' "$source/outillage.env")
  hors=$(PATH="$d/sans:/usr/bin:/bin" command -v swiftlint || true)
  [ -z "$hors" ] || { echo "❓ INCONNU : $hors empêche de jouer le cas « SwiftLint absent »" >&2; return 2; }

  joue() {  # libellé, chemin de recherche, version simulée, code attendu, contrôles du dépôt joués ?
    local code=0 suite=non
    cas=$((cas + 1))
    rm -f "$d/depot/depot.joue"
    # Le retard sur l'amont (claude-config#836) : un ~/.claude factice, sans script sauf demande (CONFIG=).
    ( cd "$d/depot" && PATH="$2" VERSION_FACTICE="$3" CLAUDE_CONFIG_DIR="${CONFIG:-$d/sans}" \
        bash .githooks/pre-commit ) >"$d/sortie" 2>&1 || code=$?
    [ -f "$d/depot/depot.joue" ] && suite=oui
    [ "$code" = "$4" ] && [ "$suite" = "$5" ] && return 0
    echo "❌ $1 : sortie $code (attendu $4), contrôles du dépôt joués : $suite (attendu $5)" >&2
    fautes=$((fautes + 1))
  }
  local faux="$d/faux:/usr/bin:/bin" faute=$'struct Essai\n{\n    let valeur = 1\n}\n' propre=$'struct Essai {\n    let valeur = 1\n}\n'

  printf %s "$propre" > "$d/depot/CoproFirst/Essai.swift"
  joue "dépôt propre" "$faux" "$epingle" 0 oui
  ESSAIS=1 joue "essai partagé qui ne compile pas chez la montre" "$faux" "$epingle" 1 non
  ESSAIS=2 joue "essais partagés non jugés" "$faux" "$epingle" 2 non
  joue "version étrangère" "$faux" "0.0.1" 2 non
  joue "SwiftLint absent" "$d/sans:/usr/bin:/bin" "" 2 non
  printf %s "$faute" > "$d/depot/CoproFirst/Essai.swift"
  joue "faute indexée" "$faux" "$epingle" 1 non
  # Le retard : le hook APPELLE le script partagé avec la branche de travail et en suit le verdict
  # (le contrôle lui-même est éprouvé dans claude-config), et n'en garde aucune copie.
  printf %s "$propre" > "$d/depot/CoproFirst/Essai.swift"
  mkdir -p "$d/config/skills/nouveau-projet"
  printf '#!/bin/sh\necho "$@" > "%s/appel"\necho "refus du faux script" >&2\nexit 1\n' "$d" \
    > "$d/config/skills/nouveau-projet/retard-amont.sh"
  chmod +x "$d/config/skills/nouveau-projet/retard-amont.sh"
  CONFIG="$d/config" joue "retard : le script partagé refuse" "$faux" "$epingle" 1 non
  grep -q "refus du faux script" "$d/sortie" && [ "$(cat "$d/appel" 2>/dev/null)" = main ] \
    || { echo "❌ retard : le hook doit appeler le script avec « main » et en suivre le refus" >&2; fautes=$((fautes + 1)); }
  if grep -vE '^[[:space:]]*#' "$source/.githooks/pre-commit" | grep -qE 'git[[:space:]]+fetch|rev-list[[:space:]]+--count|@\{u(pstream)?\}'; then
    echo "❌ le hook mesure le retard lui-même : appeler retard-amont.sh, sans copie (claude-config#836)" >&2
    fautes=$((fautes + 1)); fi
  printf %s "$faute" > "$d/depot/CoproFirst/Essai.swift"
  local bilan="$cas cas simulés — vrai SwiftLint $epingle absent, sa faute non rejouée"
  if [ "$(swiftlint version 2>/dev/null || true)" = "$epingle" ]; then
    joue "faute de #489, vrai SwiftLint" "$PATH" "" 1 non
    grep -q opening_brace "$d/sortie" || { echo "❌ vrai SwiftLint : refus sans opening_brace" >&2; fautes=$((fautes + 1)); }
    printf %s "$propre" > "$d/depot/CoproFirst/Essai.swift"
    joue "dépôt propre, vrai SwiftLint" "$PATH" "" 0 oui
    bilan="$cas cas, dont 2 au vrai SwiftLint $epingle"
  fi
  [ "$fautes" -eq 0 ] && echo "✅ style-avant-commit : $bilan"
}

if [ "${1:-}" = --autotest ]; then autotest; exit $?; fi
cd "$(dirname "$0")/.."
juger
