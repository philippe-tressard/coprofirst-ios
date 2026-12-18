#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# autotest-verrou-simulateur.sh — une famille de l'autotest de scripts/tests-simulateur.sh,
# SOURCÉE par scripts/autotest-tests-simulateur.sh (qui atteignait 498 lignes, #675) : de vrais
# passages, chacun dans son processus — deux en même temps, verrou orphelin ou sans fiche, arrêt
# par le pid, CI, lanceur, extinction du simulateur (#108) ; le verrou commun du poste pris
# d'abord, ni repris s'il est tenu, ni en CI, et son absence dite (#255) ; un verrou qui ne peut
# pas se poser, INCONNU. Ses aides (`passage`, `fin`, `joues`, `attendu`) servent aussi à
# autotest-gestes-simulateur.sh. Tout lit les variables locales de `autotest` (d, rate, vert),
# qui l'appelle : la portée de bash est dynamique.

# ── Le verrou, l'arrêt et l'extinction : de vrais passages, chacun dans son processus ──
# $1 nom (sa sortie va dans $d/$1.txt), puis des variables d'environnement en plus.
# `exec` : le pid du lancement en arrière-plan est celui du script.
passage() {
  local nom=$1
  shift
  exec env FAUX_DOSSIER="$d" XCODEBUILD="$d/faux" XCRUN="$d/faux" MESURER=0 \
    DESTINATION='platform=iOS Simulator,id=X' RESULTATS="$d/r-$nom" GITHUB_STEP_SUMMARY="$d/resume-$nom.md" \
    PROJET="$d/projet" SOURCES_TESTS="$d/sources" GITHUB_ACTIONS= VERROU="$d/verrou" VERROU_PAS=0.1 VERROU_QUI="$nom" \
    VERROU_POSTE="$d/faux-verrou-poste.py" VERROU_POSTE_TENU=1 VEILLE_DU_POSTE=non "$@" \
    "$BASH" scripts/tests-simulateur.sh > "$d/$nom.txt" 2>&1
}
# Attendre qu'une commande réussisse, 10 s au plus.
jusqua() {
  local n=0
  until "$@" 2>/dev/null; do
    n=$((n + 1))
    [ "$n" -lt 100 ] || return 1
    sleep 0.1
  done
}
# La sortie du passage $1, attendue 10 s au plus : au-delà il est arrêté, sortie 124 —
# un verrou qui ne se rend plus ne fige pas l'autotest.
fin() {
  if ! jusqua eval "! kill -0 $1"; then
    kill "$1"
    rm -f "$d/retenir"
    jusqua eval "! kill -0 $1" || kill -9 "$1"
    wait "$1" 2> /dev/null
    return 124
  fi
  wait "$1"
}
joues() { local n; n=$(grep -c '^test ' "$d/appels" 2>/dev/null); echo "${n:-0}"; }
attendu() { [ "$2" = "$3" ] || { echo "❌ $1 : $2 (attendu $3)"; rate=$((rate + 1)); }; }

autotest_verrou() {
  local a b sa sb intrus
  echo "$vert" > "$d/resume.json"
  echo 0 > "$d/sortie-test"

  # Deux passages en même temps : le second attend, dit qui tient le verrou, puis joue (#108).
  rm -f "$d/appels"; touch "$d/retenir"
  passage A & a=$!
  jusqua grep -q '^test ' "$d/appels" || { echo "❌ le premier passage ne joue pas"; rate=$((rate + 1)); }
  attendu "le pid de la fiche du verrou" "$(cat "$d/verrou/pid" 2>/dev/null)" "$a"
  passage B & b=$!
  jusqua grep -q '⏳ simulateur pris par A (pid '"$a"') depuis 20' "$d/B.txt" \
    || { echo "❌ le second passage ne dit pas qui tient le verrou, ni depuis quand"; rate=$((rate + 1)); }
  sleep 0.5
  attendu "passages joués pendant que le premier tient le verrou" "$(joues)" 1
  rm -f "$d/retenir"
  fin "$a"; sa=$?
  fin "$b"; sb=$?
  attendu "sorties des deux passages" "$sa $sb" "0 0"
  attendu "passages joués, l'un après l'autre" "$(joues)" 2
  attendu "extinctions du simulateur démarré" "$(grep -c '^simctl shutdown X$' "$d/appels")" 2
  [ ! -e "$d/verrou" ] || { echo "❌ le verrou n'est pas rendu"; rate=$((rate + 1)); }

  # Un verrou sans fiche, tout frais : son preneur écrit sa fiche — il ne se reprend pas.
  # Sa fiche dit ensuite un processus mort : orphelin, il se reprend.
  rm -f "$d/appels"; mkdir "$d/verrou"
  passage C & a=$!
  jusqua grep -q '⏳' "$d/C.txt"; sleep 0.5
  attendu "passage joué sous un verrou frais sans fiche" "$(joues)" 0
  echo 99999999 > "$d/verrou/pid"
  fin "$a"
  attendu "sortie après la reprise d'un verrou orphelin" "$?" 0
  grep -q '🔓 verrou orphelin repris' "$d/C.txt" \
    || { echo "❌ la reprise du verrou orphelin ne se dit pas"; rate=$((rate + 1)); }
  attendu "passage joué après la reprise" "$(joues)" 1
  [ ! -e "$d/verrou" ] || { echo "❌ le verrou repris n'est pas rendu"; rate=$((rate + 1)); }

  # Un verrou sans fiche depuis plus d'une minute : son preneur est mort avant de l'écrire.
  mkdir "$d/verrou"; touch -t 202001010000 "$d/verrou"
  passage D & a=$!
  fin "$a"
  attendu "sortie après la reprise d'un vieux verrou sans fiche" "$?" 0

  # L'arrêt par le pid de la fiche : xcodebuild ne survit pas, simulateur éteint, verrou rendu.
  rm -f "$d/appels" "$d/pid-test"; touch "$d/retenir"
  passage E & a=$!
  jusqua grep -q '^test ' "$d/appels" && jusqua test -s "$d/pid-test"
  kill "$(cat "$d/verrou/pid")"
  fin "$a"
  attendu "sortie d'un passage arrêté par son pid" "$?" 143
  jusqua eval '! kill -0 "$(cat "$d/pid-test")"' \
    || { echo "❌ xcodebuild survit au passage arrêté"; rate=$((rate + 1)); }
  attendu "extinction du simulateur à l'arrêt" "$(grep -c '^simctl shutdown X$' "$d/appels")" 1
  [ ! -e "$d/verrou" ] || { echo "❌ le verrou n'est pas rendu à l'arrêt"; rate=$((rate + 1)); }
  rm -f "$d/retenir"

  # Le verrou d'un autre, vivant : en CI il ne coûte rien (pas de verrou), et il n'est pas touché.
  sleep 30 & intrus=$!
  rm -f "$d/appels"; mkdir "$d/verrou"; echo "$intrus" > "$d/verrou/pid"
  passage F GITHUB_ACTIONS=true & a=$!
  fin "$a"
  attendu "sortie en CI malgré le verrou d'un autre" "$?" 0
  attendu "fiche du verrou d'un autre après un passage de CI" "$(cat "$d/verrou/pid" 2>/dev/null)" "$intrus"
  { kill "$intrus"; wait "$intrus"; } 2>/dev/null

  # Le verrou tenu par un ancêtre (un lanceur l'a pris pour ce passage) : ni attendu, ni rendu.
  # Et un simulateur déjà démarré avant le passage ne s'éteint pas.
  rm -f "$d/appels"; echo $$ > "$d/verrou/pid"; touch "$d/deja-demarre"
  passage G & a=$!
  fin "$a"
  attendu "sortie sous le verrou d'un ancêtre" "$?" 0
  attendu "fiche du verrou d'un ancêtre après le passage" "$(cat "$d/verrou/pid" 2>/dev/null)" "$$"
  attendu "extinctions d'un simulateur déjà démarré" "$(grep -c '^simctl shutdown' "$d/appels")" 0

  # Le verrou COMMUN du poste (#255) : pris d'abord, avec un libellé, et il DEVIENT le
  # passage ; déjà tenu, il ne se reprend pas ; en CI, pas de verrou ; absent, le passage
  # joue et le dit. Le faux verrou s'inscrit aux appels, puis devient la commande.
  cat > "$d/faux-verrou-poste.py" <<'FAUX'
import os, sys
with open(os.path.join(os.environ["FAUX_DOSSIER"], "appels"), "a", encoding="utf-8") as f:
    f.write("verrou-poste " + " ".join(sys.argv[1:sys.argv.index("--")]) + "\n")
commande = sys.argv[sys.argv.index("--") + 1:]
os.execvp(commande[0], commande)
FAUX
  rm -f "$d/appels"
  passage I VERROU_POSTE_TENU= & a=$!
  fin "$a"
  attendu "sortie sous le verrou commun" "$?" 0
  attendu "verrou commun pris" "$(grep -c '^verrou-poste prendre --libelle xcodebuild test (CoproFirst-iOS)' "$d/appels")" 1
  attendu "Xcode prêt, puis le verrou commun (#658)" "$(head -2 "$d/appels" | cut -d' ' -f1 | xargs)" "-checkFirstLaunchStatus verrou-poste"
  attendu "passage joué sous le verrou commun" "$(joues)" 1
  rm -f "$d/appels"
  passage J & a=$!
  fin "$a"
  attendu "verrou commun repris alors qu'il est tenu" "$(grep -c '^verrou-poste' "$d/appels")" 0
  rm -f "$d/appels"
  passage K VERROU_POSTE_TENU= GITHUB_ACTIONS=true & a=$!
  fin "$a"
  attendu "verrou commun pris en CI" "$(grep -c '^verrou-poste' "$d/appels")" 0
  rm -f "$d/appels"
  passage L VERROU_POSTE_TENU= VERROU_POSTE="$d/absent.py" & a=$!
  fin "$a"
  attendu "sortie sans verrou commun" "$?" 0
  attendu "passage joué sans verrou commun" "$(joues)" 1
  grep -q 'sans verrou commun du poste' "$d/L.txt" \
    || { echo "❌ l'absence du verrou commun ne se dit pas"; rate=$((rate + 1)); }

  # Un verrou qui ne peut pas se poser (son répertoire n'existe pas) : INCONNU, sans attendre.
  rm -rf "$d/verrou" "$d/appels"
  passage H VERROU="$d/absent/verrou" & a=$!
  fin "$a"
  attendu "sortie quand le verrou ne peut pas se poser" "$?" 2
  attendu "passage joué sans verrou possible" "$(joues)" 0
}
