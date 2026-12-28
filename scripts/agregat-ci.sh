#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# Le juge de l'agrégat « Build, tests, SwiftLint » (job `ios` de ci.yml), le check que la
# protection de main exige (#288, #459). Lit, dans l'environnement :
#   BROUILLON  `true` si la PR est en brouillon, `false` sinon ;
#   DETECTION  le résultat du job de détection (success, failure…) ;
#   JOUER      la liste JSON des jobs que la détection a servie (scripts/portee_cibles.py) ;
#   BESOINS    `toJSON(needs)` de l'agrégat.
# Vert seulement si chaque job de BESOINS hors la détection est `success`, ou `skipped` ALORS
# QUE la détection est verte et ne l'a pas mis dans JOUER : un saut justifié par la liste lue.
# Un brouillon n'a joué aucun test. Le job s'y saute, sous un autre nom (#856) ; s'il jouait quand même,
# rouge, et il le dit (#826) ; BROUILLON illisible, rouge aussi.
# Tout autre saut (en cascade derrière un job rouge), une annulation, une détection rouge ou une
# liste illisible rendent rouge — jamais vert par défaut.
# Sortie : 0 vert, 1 rouge. `--autotest` joue des `needs` simulés.
set -uo pipefail

juger() {
  case "${BROUILLON:-}" in
    false) ;;
    true)
      echo "::error::PR en brouillon : les tests n'ont PAS été joués (#826). Ils partent quand elle devient « prête » ; avant, à la demande : le workflow « CI à la demande » sur sa branche."
      return 1 ;;
    *) echo "::error::brouillon ou non : illisible (« ${BROUILLON:-} »)"; return 1 ;;
  esac
  jq -r 'to_entries[] | "\(.key) : \(.value.result)"' <<<"$BESOINS" || { echo "::error::needs illisibles"; return 1; }
  # Sans autre job que la détection : rien n'est jugé, rouge.
  [ "$(jq 'del(.detection) | length' <<<"$BESOINS")" -ge 1 ] \
    || { echo "::error::aucun job à juger dans needs"; return 1; }
  [ "$DETECTION" = success ] || { echo "::error::détection « $DETECTION » : aucun saut n'est justifié"; return 1; }
  jq -e 'type == "array"' <<<"$JOUER" >/dev/null 2>&1 \
    || { echo "::error::liste des jobs à jouer illisible : « $JOUER »"; return 1; }
  local rouges
  rouges=$(jq -r --argjson jouer "$JOUER" 'del(.detection) | to_entries[]
    | select(.value.result != "success")
    | select((.value.result == "skipped" and (.key | IN($jouer[]) | not)) | not) | .key' <<<"$BESOINS")
  [ -z "$rouges" ] || { echo "::error::pas verts, ou sautés sans que la portée lue le justifie : $(echo $rouges)"; return 1; }
  echo "Verts, ou sautés par la portée lue (jouer = $JOUER)."
}

autotest() {
  local ko=0 cas
  # nom|DETECTION|JOUER|BESOINS|attendu|BROUILLON (absent : false)
  while IFS='|' read -r nom detection jouer besoins attendu brouillon; do
    BROUILLON=${brouillon:-false} DETECTION=$detection JOUER=$jouer BESOINS=$besoins juger >/dev/null 2>&1
    [ "$?" = "$attendu" ] || { echo "❌ autotest de l'agrégat : « $nom »"; ko=1; }
  done <<'CAS'
tout vert|success|["a","b"]|{"detection":{"result":"success"},"a":{"result":"success"},"b":{"result":"success"}}|0
saut justifié|success|["a"]|{"detection":{"result":"success"},"a":{"result":"success"},"b":{"result":"skipped"}}|0
documentation seule|success|[]|{"detection":{"result":"success"},"a":{"result":"skipped"},"b":{"result":"skipped"}}|0
sauté en cascade|success|["a","b"]|{"detection":{"result":"success"},"a":{"result":"failure"},"b":{"result":"skipped"}}|1
sauté alors qu'à jouer|success|["a","b"]|{"detection":{"result":"success"},"a":{"result":"success"},"b":{"result":"skipped"}}|1
annulé hors liste|success|["a"]|{"detection":{"result":"success"},"a":{"result":"success"},"b":{"result":"cancelled"}}|1
rouge à jouer|success|["a"]|{"detection":{"result":"success"},"a":{"result":"failure"}}|1
détection rouge|failure||{"detection":{"result":"failure"},"a":{"result":"skipped"}}|1
liste illisible|success|macos=true|{"detection":{"result":"success"},"a":{"result":"skipped"}}|1
aucun job|success|[]|{"detection":{"result":"success"}}|1
brouillon, tout sauté|success|[]|{"detection":{"result":"success"},"a":{"result":"skipped"}}|1|true
brouillon, tout vert|success|["a"]|{"detection":{"result":"success"},"a":{"result":"success"}}|1|true
brouillon illisible|success|["a"]|{"detection":{"result":"success"},"a":{"result":"success"}}|1|null
CAS
  [ "$ko" = 0 ] && echo "✅ autotest de l'agrégat"
  return "$ko"
}

if [ "${1:-}" = "--autotest" ]; then
  autotest
  exit $?
fi
juger
