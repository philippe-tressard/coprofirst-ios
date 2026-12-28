#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# compiler-avant-envoi.sh <commit> — ce commit compile-t-il, tests compris (#856) ? Appelé par le
# pre-push. Le 27/12/2026, un fichier d'essai de la montre ignorait un élément ajouté à l'iPhone : vu en
# CI seulement, et tous les contrôles sont repartis.
#
# Il compile, il ne teste pas : `tests-simulateur.sh` (les verrous du poste) avec CONSTRUIRE_SEUL, comme le
# job « Build des tests d'interface », pour chaque FAMILLE de cibles que le lot touche — celles dont la CI
# jouerait les tests (`portee_cibles.py`) : l'iPhone, l'Apple TV, la montre. L'arbre compilé se note dans le
# dossier git commun : le renvoyer ne coûte rien. Un Xcode du poste plus récent que celui de la CI peut
# encore laisser passer ce qu'elle refuse.
# Rien à compiler : un commit déjà sur origin/main, ou un lot hors du build (documentation, `hors_build.py`).
# INCONNU, donc refusé : un commit qui n'est pas HEAD, ou une copie qui porte autre chose que lui (le
# fichier oublié au `git add` compile ici, pas en CI).
#
# Passer outre, tracé : ENVOI_SANS_COMPILER="<raison>" git push …
set -uo pipefail
# Git nomme son dépôt à ses crochets : les paquets que Xcode résout par git liraient celui-ci.
unset $(git rev-parse --local-env-vars)
#: Le job de la CI → l'APPAREIL qui bâtit la même chose (tests-simulateur.sh).
FAMILLES=(construire:iphone ecran-de-hall:tv montre:montre)

# Sous le verrou : chaque famille, même après un échec, pour les dire toutes. 2 l'emporte (INCONNU).
if [ "${1:-}" = --compiler ]; then
  shift
  bash scripts/generer-projet.sh || exit 2
  pire=0
  for appareil in "$@"; do
    echo "── $appareil : l'app et ses tests" >&2
    CONSTRUIRE_SEUL=oui APPAREIL=$appareil RESULTATS=.build/Envoi/$appareil bash scripts/tests-simulateur.sh > /dev/null
    code=$?
    [ "$code" -eq 0 ] || grep -hE "(error|erreur): " ".build/Envoi/$appareil/build.log" 2>/dev/null | sort -u | head -20 >&2
    [ "$code" -eq 0 ] || echo "❌ $appareil : sortie $code (.build/Envoi/$appareil/build.log)" >&2
    [ "$code" -ne 2 ] && [ "$pire" -ne 2 ] && [ "$code" -ne 0 ] && pire=1
    [ "$code" -ne 2 ] || pire=2
  done
  exit "$pire"
fi

SHA=${1:?commit attendu}

refuser() { printf '❌ envoi refusé : %s\n   Passer outre, tracé : ENVOI_SANS_COMPILER="<raison>" git push …\n' "$1" >&2; exit 1; }

COMMUN=$(git rev-parse --path-format=absolute --git-common-dir) && ARBRE=$(git rev-parse --verify -q "$SHA^{tree}") \
  || refuser "dépôt ou commit $SHA illisible (INCONNU)"
if [ -n "${ENVOI_SANS_COMPILER:-}" ]; then
  printf '%s %s %s\n' "$(date '+%F %T')" "$SHA" "$ENVOI_SANS_COMPILER" >> "$COMMUN/envois-sans-compiler.log"
  echo "⚠ envoi SANS compilation : $ENVOI_SANS_COMPILER" >&2
  exit 0
fi
[ ! -f "$COMMUN/arbres-compiles/$ARBRE" ] || exit 0
git merge-base --is-ancestor "$SHA" origin/main 2>/dev/null && exit 0
# Une base illisible rend une liste vide, et la liste vide joue tout (portee_cibles.py).
BASE=$(git merge-base origin/main "$SHA" 2>/dev/null) || BASE=$SHA
JOUER=$(git -c core.quotePath=false diff --name-only --no-renames "$BASE" "$SHA" | python3 -I scripts/portee_cibles.py) \
  || refuser "portée du lot illisible (INCONNU)"
APPAREILS=()
for f in "${FAMILLES[@]}"; do [[ "$JOUER" != *"\"${f%%:*}\""* ]] || APPAREILS+=("${f#*:}"); done
[ ${#APPAREILS[@]} -gt 0 ] || exit 0
[ "$(git rev-parse HEAD)" = "$(git rev-parse "$SHA^{commit}")" ] || refuser "${SHA:0:9} n'est pas le commit de cette copie : l'envoyer depuis la sienne"
RESTE=$(git status --porcelain --untracked-files=all) || refuser "état de la copie illisible (INCONNU)"
[ -z "$RESTE" ] || refuser "la copie porte autre chose que ce commit, la CI ne le verra pas :
$RESTE"

echo "── compilation avant l'envoi, tests compris : ${APPAREILS[*]} (#856)" >&2
COMPILER=(bash scripts/compiler-avant-envoi.sh --compiler "${APPAREILS[@]}")
# Une tâche courte : elle passe devant les suites complètes qui attendent (verrou_poste.py, LIBELLES_COURTS).
VERROU=${VERROU_POSTE:-$HOME/.claude/bin/verrou_poste.py}
[ -n "${VERROU_POSTE_TENU:-}" ] || [ ! -f "$VERROU" ] \
  || COMPILER=(env VERROU_POSTE_TENU=1 python3 "$VERROU" prendre --libelle "compilation avant envoi (CoproFirst-iOS)" --depot "$PWD" -- "${COMPILER[@]}")
"${COMPILER[@]}" >&2
case $? in
  0) ;;
  2) refuser "la compilation n'a pas pu se jouer (INCONNU, ci-dessus)" ;;
  *) refuser "une cible ne compile pas (ci-dessus)" ;;
esac
mkdir -p "$COMMUN/arbres-compiles" && : > "$COMMUN/arbres-compiles/$ARBRE"
find "$COMMUN/arbres-compiles" -type f -mtime +30 -delete
echo "✅ les cibles touchées compilent, tests compris" >&2
