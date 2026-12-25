# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le temps HORS TESTS d'un lot d'interface (#440, suite de #408).

L'étape d'un lot joue ses tests, mais aussi CoreSimulator, le démarrage du simulateur, la
désinstallation de l'app et du runner (#328) et leur installation. `BUDGET_LOT` (#243) ne juge
que l'étape entière : un hors-tests qui dérive (une régression de `tests-simulateur.sh`, un
runner plus lent à démarrer) ne se voyait pas, caché par des tests plus courts.

    python3 -I scripts/hors_tests.py <secondes de l'étape> <lot> <journal>...

Les journaux sont ceux des passages de xcodebuild (`tests.log`, et `relance.log` s'il y a eu
une relance) : le temps des tests est la somme des durées murales de la suite « Selected
tests » (« Executed N tests … in X (Y) seconds », la seconde valeur). Un journal absent est
ignoré (pas de relance) ; aucune suite lue dans aucun journal : INCONNU, jamais un hors-tests
calculé sur zéro test.

Le résultat s'écrit en une ligne (pour le résumé du run). Au-delà de `PLAFOND_HORS_TESTS`
minutes (10 par défaut, le critère de #408), une annotation d'ERREUR la signale.

SIGNALÉ, PAS ROUGE (décision du 01/12/2026, #440) : la sortie est 0 dans tous les cas. Mesuré
sur main dd75a00 (run 46716272545), le hors-tests va de 4,8 à 9,6 min selon les lots — il dépend
du runner, dont la saturation est connue (#412) ; un lot rouge pour lui coûterait une relance de
70 min sans qu'aucun test n'ait échoué. La coupure du job reste tenue par `BUDGET_LOT`.

L'échauffement du lot (#808) compte HORS tests : il ne juge rien. Son temps est ce qui reste sous
le plafond au moment de lancer les tests, `RESERVE_FIN` gardée pour ce qui les suit :

    python3 -I scripts/hors_tests.py --budget-echauffement <secondes déjà passées>

`--autotest` prouve la mesure, le dépassement simulé et l'INCONNU.
"""

from __future__ import annotations

import os
import pathlib
import re
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import echauffement  # noqa: E402  (sa durée n'est pas du temps de tests, #808)

PLAFOND_MIN = float(os.environ.get("PLAFOND_HORS_TESTS", "10"))
#: Ce que l'étape fait après les tests : 2,9 min au plus sur 21 lots (25/12/2026, #808).
RESERVE_FIN = 180
#: L'échauffement ne dure jamais plus, même quand il reste du temps.
ECHAUFFEMENT_MAX = 240
#: L'en-tête de la suite qui réunit tout le passage, puis sa ligne de durée.
SUITE = re.compile(r"Test Suite 'Selected tests' (?:passed|failed)")
DUREE = re.compile(r"Executed \d+ tests?,.* in [\d.]+ \(([\d.]+)\) seconds")


def secondes_de_tests(journaux: list[pathlib.Path]) -> float | None:
    """La somme des durées murales de « Selected tests » ; None si aucune ne se lit."""
    total, lues = 0.0, 0
    for journal in journaux:
        if not journal.is_file():
            continue
        texte = journal.read_text(encoding="utf-8", errors="replace")
        lignes = texte.splitlines()
        total -= echauffement.duree(texte)
        for i, ligne in enumerate(lignes[:-1]):
            if SUITE.search(ligne) and (m := DUREE.search(lignes[i + 1])):
                total += float(m.group(1))
                lues += 1
    return total if lues else None


def budget_echauffement(passees: float) -> int:
    """Les secondes offertes à l'échauffement ; 0 : il ne fait qu'un tour."""
    return int(min(max(PLAFOND_MIN * 60 - RESERVE_FIN - passees, 0), ECHAUFFEMENT_MAX))


def juger(etape: float, lot: str, journaux: list[pathlib.Path]) -> list[str]:
    """Les lignes à écrire : le constat, puis l'annotation s'il y a lieu."""
    tests = secondes_de_tests(journaux)
    if tests is None:
        return [f"Lot {lot} : temps hors tests INCONNU — aucune suite « Selected tests » lue dans les journaux.",
                f"::warning title=Hors tests INCONNU (#440)::lot {lot} : aucune durée de tests lue"]
    hors = max(etape - tests, 0.0) / 60
    lignes = [f"Lot {lot} : {hors:.1f} min hors tests ({tests / 60:.1f} min de tests, étape de {etape / 60:.1f}), "
              f"plafond {PLAFOND_MIN:g}"]
    if hors > PLAFOND_MIN:
        lignes.append(f"::error title=Hors tests au-delà du plafond (#440)::lot {lot} : {hors:.1f} min > "
                      f"{PLAFOND_MIN:g} — simulateur, désinstallation, installation ou échauffement ont dérivé (signalé, le lot n'est pas rouge)")
    return lignes


def autotest() -> int:
    ok = True
    with tempfile.TemporaryDirectory() as d:
        racine = pathlib.Path(d)
        tests = racine / "tests.log"
        tests.write_text(
            "Test Suite 'CoproFirstUITests.xctest' passed at x.\n\t Executed 3 tests, with 0 failures (0 unexpected) "
            "in 99.0 (99.5) seconds\nTest Suite 'Selected tests' passed at x.\n\t Executed 3 tests, with 0 failures "
            "(0 unexpected) in 1000.0 (1200.0) seconds\n", encoding="utf-8")
        relance = racine / "relance.log"
        relance.write_text("Test Suite 'Selected tests' failed at x.\n\t Executed 1 test, with 1 failure "
                           "(0 unexpected) in 50.0 (60.0) seconds\n", encoding="utf-8")
        cas = {
            "sous le plafond": (1200 + 9 * 60, [tests], 1),
            "au-delà du plafond": (1200 + 11 * 60, [tests], 2),
            "relance comptée": (1260 + 9 * 60, [tests, relance, racine / "absent.log"], 1),
            "aucune suite : INCONNU": (600, [racine / "absent.log"], 2),
        }
        for nom, (etape, journaux, attendu) in cas.items():
            lignes = juger(etape, "1", journaux)
            if len(lignes) != attendu:
                print(f"❌ autotest : « {nom} » : {lignes}")
                ok = False
        chauffe = racine / "chauffe.log"
        chauffe.write_text(echauffement.extrait(echauffement.CLASSE, "", secondes=120.0)
                           + tests.read_text(encoding="utf-8"), encoding="utf-8")
        if secondes_de_tests([chauffe]) != 1080.0:
            print("❌ autotest : l'échauffement compte comme du temps de tests (#808)")
            ok = False
        if [budget_echauffement(s) for s in (0, 330, 500)] != [240, 90, 0]:
            print("❌ autotest : le temps de l'échauffement ne suit pas ce qui reste sous le plafond (#808)")
            ok = False
        if "INCONNU" not in juger(600, "1", [racine / "absent.log"])[0]:
            print("❌ autotest : sans durée lue, le hors-tests n'est pas INCONNU")
            ok = False
        if "::error" not in juger(1200 + 11 * 60, "1", [tests])[-1]:
            print("❌ autotest : le dépassement ne pose pas d'annotation d'erreur")
            ok = False
    return 0 if ok else 1


if __name__ == "__main__":
    if sys.argv[1:] == ["--autotest"]:
        sys.exit(autotest())
    if len(sys.argv) == 3 and sys.argv[1] == "--budget-echauffement":
        print(budget_echauffement(float(sys.argv[2])))
        sys.exit(0)
    if len(sys.argv) < 4:
        print("usage : hors_tests.py <secondes de l'étape> <lot> <journal>...", file=sys.stderr)
        sys.exit(2)
    for ligne in juger(float(sys.argv[1]), sys.argv[2], [pathlib.Path(a) for a in sys.argv[3:]]):
        print(ligne)
    sys.exit(0)
