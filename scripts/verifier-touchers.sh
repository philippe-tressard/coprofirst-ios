#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# Un toucher des tests d'interface passe par le point commun (#217) : `app.toucher(élément)`
# (CoproFirstUITests/Gestes.swift) attend qu'il soit à l'écran, touchable et immobile — un
# `tap()` direct partait trop tôt et ne faisait rien, sans erreur. Les `tap()` directs qui
# restent sont une dette au PLAFOND, qui ne fait que baisser : un de plus échoue, un de moins
# aussi (baisser le plafond dans le même lot). Une classe convertie n'en a plus aucun.
# Un balayage de côté aussi (#183) : aucun `swipeLeft()`/`swipeRight()` direct — un onglet
# s'amène par `app.toucher` ou `app.amenerDansSaRangee`, une ligne se balaie par `app.balayer`.
# Un onglet se touche JUSQU'À SON EFFET, `app.toucher(_:jusqua:)` : nu, un toucher perdu sous
# charge laissait la page d'avant, sans reprise (#183, PR #332). Le juge, scripts/touchers_onglets.py
# (#334), lit l'appel entier et reconnaît un identifiant à segment `onglet`, préfixé ou non, et
# une variable nommée `onglet…` ; il refuse aussi un `tap()` direct et un `toucherAuDessin` sur
# un onglet (#340) — le point commun d'un onglet est `app.toucherLOnglet`. Hors de sa vue, et
# dit : un onglet trouvé par son libellé en ligne ou rangé dans une variable nommée autrement —
# la convention de nom `onglet…` le rend visible.
# Il tient aussi les touchers qui ont leur point commun (`POINTS_COMMUNS`) : ✏️ d'une affaire par
# `app.ouvrirModificationAffaire()` (#400), le × d'un prestataire par `app.retirerPrestataire(id)`
# (#390) — une variable qui reçoit leur identifiant est jugée comme lui ; une pastille qui bascule
# (les périmètres) par `app.retenir(pastille)`, `jusqua:` refusé (#681).
# Et le détail d'une affaire s'ouvre par `app.ouvrirAffaire(carte, numero:)` (#458) : un toucher nu
# suivi de `attendreDetailAffaire(…)` est refusé. Une aide `ouvrir…` qui finit par un geste nu
# l'est aussi (#532), même suivie du constat de son effet (#534) : l'appelant lit la page
# aussitôt, sans reprise d'un toucher perdu.
# Une boucle de gestes passe par `Attente.repeter(auPlus:tantQue:_:)` (#494) : aucun
# `for … in … where …` dans les tests d'interface (iPhone, TV, montre). `where` FILTRE les tours
# sans sortir de la boucle — l'élément arrivé, la condition se réévaluait à chaque tour restant
# (≈ 77 min sur 249 des tests d'interface, main bea1d9c).
# Une FRAPPE passe par `app.saisir(texte, dans: champ)` (#788) : un champ touché NU sous charge
# restait sans focus, et la frappe arrêtait le test (« Neither element nor any descendant has
# keyboard focus », run 51603548643). `typeText` ne s'écrit que dans Saisie.swift, sans exception.
# Appelé par scripts/verifier-depot.sh. Sortie : 0 conforme, 1 refus.
set -uo pipefail
cd "$(dirname "$0")/.."

PLAFOND_TAP=16
POINT_ATTENTE=CoproFirstUITests/Attente.swift
# Les points communs eux-mêmes, seuls à toucher par `tap()` : Attente.swift, ses gestes
# (Gestes.swift, #611) et les gestes à valeur (AttenteEtat.swift, #468).
POINTS_COMMUNS_TAP="$POINT_ATTENTE
CoproFirstUITests/Gestes.swift
CoproFirstUITests/AttenteEtat.swift"
POINT_SAISIE=CoproFirstUITests/Saisie.swift
CLASSES_TOUCHER="CoproFirstUITests/AccesUITests.swift CoproFirstUITests/SuppressionCompteUITests.swift
CoproFirstUITests/HistoriqueUITests.swift
CoproFirstUITests/PrestatairesAffaireUITests.swift
CoproFirstUITests/PrestatairesUITests.swift
CoproFirstUITests/HorsLigneUITests.swift CoproFirstUITests/ConnexionUITests.swift
CoproFirstUITests/PasskeyUITests.swift CoproFirstUITests/PasskeyAEnregistrerUITests.swift
CoproFirstUITests/BarreLateraleUITests.swift
CoproFirstUITests/CartesDuFilUITests.swift CoproFirstUITests/SaisieAffaireUITests.swift
CoproFirstUITests/MessagesAffaireUITests.swift CoproFirstUITests/LogoResidenceUITests.swift
CoproFirstUITests/DelegationsCSUITests.swift CoproFirstUITests/EspaceCSUITests.swift
CoproFirstUITests/ApercusSaisieUITests.swift CoproFirstUITests/CommunauteUITests.swift
CoproFirstUITests/AffairesUITests.swift CoproFirstUITests/ConfirmationHoteUITests.swift
CoproFirstUITests/BauxCSUITests.swift
CoproFirstUITests/AdminUITests.swift CoproFirstUITests/ParcoursUITests.swift
CoproFirstUITests/AProposUITests.swift"

# $@ : les fichiers à lire. Rend le nombre de `tap()` directs hors commentaires.
compter_tap() { cat "$@" /dev/null | grep -E '\.tap\(\)' | grep -vcE '^[[:space:]]*///?' ; }
compter_balayages() { cat "$@" /dev/null | grep -E '\.swipe(Left|Right)\(\)' | grep -vcE '^[[:space:]]*///?' ; }
# $@ : les fichiers à lire. Rend leurs lignes `for … in … where …`, hors commentaires, nommées.
boucles_where() { grep -nHE '(^|[^[:alnum:]_])for [^{]* in [^{]* where ' "$@" /dev/null | grep -vE '^[^:]+:[0-9]+:[[:space:]]*///?' ; }
# $@ : les fichiers à lire. Rend leurs lignes qui nomment `typeText`, hors commentaires.
frappes_nues() { grep -nHE '(^|[^[:alnum:]_])typeText([^[:alnum:]_]|$)' "$@" /dev/null | grep -vE '^[^:]+:[0-9]+:[[:space:]]*///?' ; }

autotest() {
  local d ok=0
  d=$(mktemp -d) || return 1
  printf '        app.boutons["x"].tap()\n        // un .tap() direct se nomme ici\n        app.toucher(y)\n' > "$d/a"
  [ "$(compter_tap "$d/a")" = 1 ] || ok=1
  [ "$(compter_tap)" = 0 ] || ok=1
  printf '        onglet.swipeLeft()\n        // un swipeRight() se nomme ici\n' > "$d/b"
  [ "$(compter_balayages "$d/b")" = 1 ] || ok=1
  printf '        for _ in 0..<6 where !x.isHittable { app.swipeUp() }\n        /// for _ in 0..<n where …\n' > "$d/c"
  printf '        Attente.repeter(auPlus: 6, tantQue: !x.isHittable) { app.swipeUp() }\n        for y in ys { }\n' > "$d/e"
  [ "$(boucles_where "$d/c" | wc -l | tr -d ' ')" = 1 ] || ok=1
  [ -z "$(boucles_where "$d/e")" ] || ok=1
  printf '        champ.tap()\n        champ.typeText("x")\n        app.typeText("y")\n        champ\n            .typeText(z)\n' > "$d/f"
  printf '        app.saisir("x", dans: champ)\n        // jamais champ.typeText("x")\n        app.saisirAuFocus("y")\n' > "$d/g"
  [ "$(frappes_nues "$d/f" | wc -l | tr -d ' ')" = 3 ] || ok=1
  [ -z "$(frappes_nues "$d/g")" ] || ok=1
  rm -rf "${d:?}"
  return $ok
}

autotest || { echo "❌ autotest du compte des tap() directs en échec"; exit 1; }
FICHIERS=$(git ls-files 'CoproFirstUITests/*.swift' | grep -vxF "$POINTS_COMMUNS_TAP")
[ -n "$FICHIERS" ] || { echo "❌ INCONNU : aucun test d'interface à lire"; exit 1; }
# shellcheck disable=SC2086
TAPS=$(compter_tap $FICHIERS)
fautes=0
if [ "$TAPS" -gt "$PLAFOND_TAP" ]; then
  echo "❌ $TAPS tap() directs dans les tests d'interface, plafond $PLAFOND_TAP — app.toucher(élément), $POINT_ATTENTE"
  fautes=1
elif [ "$TAPS" -lt "$PLAFOND_TAP" ]; then
  echo "❌ $TAPS tap() directs : baisser PLAFOND_TAP à $TAPS dans scripts/verifier-touchers.sh"
  fautes=1
fi
for f in $CLASSES_TOUCHER; do
  [ -f "$f" ] || { echo "❌ $f, déclarée convertie, n'existe plus"; fautes=1; continue; }
  [ "$(compter_tap "$f")" = 0 ] || { echo "❌ $f est convertie : aucun tap() direct — app.toucher(élément)"; fautes=1; }
done
# shellcheck disable=SC2086
BALAYAGES=$(compter_balayages $FICHIERS)
[ "$BALAYAGES" = 0 ] || { echo "❌ $BALAYAGES swipeLeft()/swipeRight() directs — app.toucher, app.balayer, $POINT_ATTENTE"; fautes=1; }
BOUCLES=$(git ls-files 'CoproFirstUITests/*.swift' 'CoproFirstTVUITests/*.swift' 'CoproFirstWatchUITests/*.swift')
# shellcheck disable=SC2086
WHERE=$(boucles_where $BOUCLES)
[ -z "$WHERE" ] || {
  echo "$WHERE"
  echo "❌ boucle for … where dans les tests d'interface : elle ne s'arrête pas à l'arrivée — Attente.repeter(auPlus:tantQue:_:), $POINT_ATTENTE (#494)"
  fautes=1
}
[ -f "$POINT_SAISIE" ] || { echo "❌ INCONNU : $POINT_SAISIE, le point commun des frappes, n'existe pas"; fautes=1; }
# shellcheck disable=SC2046,SC2086
FRAPPES=$(frappes_nues $(printf '%s\n' $BOUCLES | grep -vxF "$POINT_SAISIE"))
[ -z "$FRAPPES" ] || {
  echo "$FRAPPES"
  echo "❌ typeText hors du point commun — app.saisir(texte, dans: champ), ou app.saisirAuFocus(texte, dans: champ) quand l'app donne elle-même le focus ($POINT_SAISIE, #788)"
  fautes=1
}
# Son autotest est joué par verifier-depot.sh, comme celui de tout script à `--autotest`.
command -v python3 >/dev/null || { echo "❌ INCONNU : python3 absent, touchers d'onglet non lus (#334)"; exit 1; }
# shellcheck disable=SC2086
python3 -I scripts/touchers_onglets.py $FICHIERS || fautes=1
# Le point commun touche par une COORDONNÉE, jamais `élément.tap()` : celui-ci demande le point
# d'activation, et un « Not hittable » arrête le test sans reprise (#699, main 212cabd).
GESTES_TAP=$(grep -nE '[]A-Za-z_]\.tap\(\)' CoproFirstUITests/Gestes.swift | grep -vE '^[0-9]+: *//' || true)
[ -z "$GESTES_TAP" ] || {
  echo "$GESTES_TAP"
  echo "❌ Gestes.swift : un toucher par l'élément — par sa coordonnée, element.coordinate(withNormalizedOffset:).tap() (#699)"
  fautes=1
}
# Une absence après une frappe s'attend, `disparait()` (#699) : la liste filtre après la frappe.
# shellcheck disable=SC2086
python3 -I scripts/absences_apres_frappe.py $FICHIERS || fautes=1
[ "$fautes" = 0 ] || exit 1
echo "✅ touchers au point commun ($TAPS tap() directs au plafond)"
