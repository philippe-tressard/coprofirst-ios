# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le runner des tests d'interface a-t-il démarré ? Lu dans le journal de `xcodebuild test`.

    python3 -I scripts/demarrage_runner.py <journal>

Le 19/11/2026 (#50, run 44569208311, essai 1, lot 2/5 de #299), le runner n'a jamais
démarré : « Timed out waiting for AX loaded notification », puis « The test runner failed
to initialize for UI testing », et AUCUN test joué. Rien de l'app n'a été jugé : le
passage se rejoue une fois, déclaré (`scripts/tests-simulateur.sh`).

Le 12/12/2026 (#591, run 49012044071, lot 1/6), le runner a démarré mais le simulateur n'a
jamais lancé l'app : le premier test tombe sur « Timed out while launching application », le
suivant se tait après son « Launch », et xcodebuild est coupé au silence. Aucun test n'a joué
une ligne de l'app : c'est le même cas, le passage se rejoue une fois, simulateur redémarré.
Dès qu'un test passe, ou qu'une étape suit le lancement de l'app, ce n'est plus un démarrage
raté — la décision revient à `bilan_tests_ui.py decider` (ses causes, son plafond).

Sortie : 0 et la cause (un démarrage raté, aucun test joué) ; 1 et le motif sinon ;
2 (INCONNU) si le journal ne se lit pas — jamais une relance sur ce qu'on n'a pas lu.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bilan_tests_ui import DEBUT_TEST  # noqa: E402  (le même repère de début de test)
from echauffement import CLASSE as ECHAUFFEMENT  # noqa: E402  (#808)

#: Le message de xcodebuild quand le runner ne s'initialise pas ; sa cause suit.
RATE = "The test runner failed to initialize for UI testing"
CAUSE = re.compile(re.escape(RATE) + r"\. \(Underlying Error: (?P<cause>[^)]*)\)")
#: Le lancement de l'app par un test, une étape horodatée, et l'échec du lancement (#591).
LANCE = re.compile(r"\bt =\s+\S+s\s+Launch fr\.coprofirst\.app\b")
ETAPE = re.compile(r"\bt =\s+\S+s\s+(?P<etape>\S.*)$", re.MULTILINE)
LANCEMENT_EXPIRE = "Timed out while launching application"
#: Sauf l'échauffement, dit « passed » même quand il n'a pas pu lancer l'app (échec attendu, #808).
PASSE = re.compile(rf"Test Case '-\[\w+\.(?!{ECHAUFFEMENT} )\w+ \w+\]' passed")
#: Le message de `scripts/borne.py --silence` : un passage coupé au silence (#457).
MUET = "xcodebuild — muet depuis"


def app_jamais_lancee(journal: str) -> str | None:
    """Le motif si AUCUN test démarré n'a vu l'app lancée (#591), rien sinon : chacun s'arrête à
    son « Launch », par l'échec du lancement (puis seulement « Tear Down »), ou — le dernier
    seul, dans un passage coupé au silence — sans plus rien dire. Un test passé : rien."""
    debuts = list(DEBUT_TEST.finditer(journal))
    if not debuts or PASSE.search(journal):
        return None
    fins = [d.start() for d in debuts[1:]] + [len(journal)]
    for rang, (debut, fin) in enumerate(zip(debuts, fins)):
        lancements = list(LANCE.finditer(journal, debut.end(), fin))
        if not lancements:
            return None
        apres = journal[lancements[-1].end():fin]
        etapes = [e["etape"] for e in ETAPE.finditer(apres)]
        if LANCEMENT_EXPIRE in apres:
            if any(e != "Tear Down" for e in etapes):
                return None
        elif rang != len(debuts) - 1 or etapes or MUET not in apres:
            return None
    return (f"l'app ne s'est jamais lancée : {len(debuts)} test(s) démarré(s), chacun arrêté à son "
            f"« Launch » ({LANCEMENT_EXPIRE}, ou coupé au silence), aucun passé")


def demarrage(journal: str) -> tuple[int, str]:
    if DEBUT_TEST.search(journal):
        motif = app_jamais_lancee(journal)
        if motif:
            return 0, motif
        return 1, "des tests ont démarré et l'app s'est lancée : ce n'est pas un démarrage raté"
    if RATE not in journal:
        return 1, "le runner n'a pas signalé d'échec d'initialisation"
    trouve = CAUSE.search(journal)
    cause = trouve["cause"] if trouve else "cause non dite"
    return 0, f"runner de tests jamais initialisé ({cause}), aucun test joué"


# ── Autotest ────────────────────────────────────────────────────────────────────
#: L'extrait réel du journal du 19/11/2026 (run 44569208311, job 135719399078).
RATE_REEL = """\
CoproFirstUITests-Runner[21345:62325] [Default] Failed to initialize for UI testing: Error Domain=XCTDaemonErrorDomain Code=18 "Timed out waiting for AX loaded notification"
\tCoproFirstUITests-Runner (21345) encountered an error (The test runner failed to initialize for UI testing. (Underlying Error: Timed out waiting for AX loaded notification))
** TEST FAILED **
"""
DEBUT = "Test Case '-[CoproFirstUITests.AccesUITests testLesQuatreOngletsSOuvrent]' started.\n"
#: L'extrait réel du 12/12/2026 (#591, run 49012044071, job 150782756978, lot 1/6).
LANCEMENT_REEL = """\
Test Case '-[CoproFirstUITests.DelegationsCSUITests testLeReportingLesAnnoncesHallEtLesCourriels]' started.
    t =     0.00s Start Test at 2026-12-12 20:58:14.826
2026-12-12 20:59:35.005 xcodebuild[3626:16505] [MT] IDELaunchParametersSnapshot: no debugger version
    t =     1.45s Set Up
    t =     1.48s Open fr.coprofirst.app
    t =     1.48s     Launch fr.coprofirst.app
<unknown>:0: error: -[CoproFirstUITests.DelegationsCSUITests testLeReportingLesAnnoncesHallEtLesCourriels] : Failed to launch <XCUIApplicationImpl: 0x106ff5e40 fr.coprofirst.app at /Users/runner/work/coprofirst-ios/coprofirst-ios/.build/DerivedData/Build/Products/Debug-iphonesimulator/CoproFirst.app> via Xcode: Timed out while launching application via Xcode.
    t =    63.33s Tear Down
Test Case '-[CoproFirstUITests.DelegationsCSUITests testLeReportingLesAnnoncesHallEtLesCourriels]' failed (73.890 seconds).
Test Case '-[CoproFirstUITests.DelegationsCSUITests testLesDelegationsSAcceptentSeRevoquentEtSeCreent]' started.
    t =     0.01s Start Test at 2026-12-12 20:59:28.774
    t =     0.23s Set Up
    t =     0.24s         Open fr.coprofirst.app
    t =     0.24s             Launch fr.coprofirst.app
2026-12-12 20:59:37.020 xcodebuild[3626:16505] [MT] IDELaunchParametersSnapshot: no debugger version
** BUILD INTERRUPTED **
❓ INCONNU : xcodebuild — muet depuis 600 s, arrêté avec tous ses descendants (groupe de processus) : rien n'a été jugé, ce n'est pas un vert.
"""


def autotest() -> int:
    rates = []
    sortie, motif = demarrage(RATE_REEL)
    if sortie != 0 or "AX loaded notification" not in motif:
        rates.append(f"le démarrage raté du 19/11 : {sortie} ({motif})")
    # Un runner qui tombe APRÈS des tests joués : la décision est ailleurs (bilan_tests_ui).
    if demarrage(DEBUT + RATE_REEL)[0] != 1:
        rates.append("un échec d'initialisation après un test démarré ne rejoue pas le passage")
    if demarrage("** TEST FAILED **\n")[0] != 1:
        rates.append("un échec sans le message du runner ne rejoue rien")
    # #591 : l'app jamais lancée, le dernier test muet et coupé au silence — rejoué.
    sortie, motif = demarrage(LANCEMENT_REEL)
    if sortie != 0 or "jamais lancée : 2 test(s)" not in motif:
        rates.append(f"l'app jamais lancée du 12/12 : {sortie} ({motif})")
    premier = LANCEMENT_REEL.split("Test Case '-[CoproFirstUITests.DelegationsCSUITests testLesDelegations")[0]
    if demarrage(premier)[0] != 0:
        rates.append("un seul test, son lancement expiré : rejoué")
    # #808 : l'échauffement qui n'a pas lancé l'app est dit « passed » ; il n'empêche pas ce rejeu.
    chauffe = premier.replace("DelegationsCSUITests", ECHAUFFEMENT).replace("' failed (", "' passed (")
    if demarrage(chauffe + LANCEMENT_REEL)[0] != 0:
        rates.append("l'app jamais lancée, échauffement compris : rejoué")
    vus = {
        "l'échauffement a lancé l'app": chauffe.replace("    t =    63.33s Tear Down", "    t =    63.33s Tap") + LANCEMENT_REEL,
        "une étape après le lancement": LANCEMENT_REEL.replace(
            "Launch fr.coprofirst.app\n2026-12-12 20:59:37", "Launch fr.coprofirst.app\n    t =     9.00s Tap\n2026"),
        "un test passé": DEBUT + "Test Case '-[CoproFirstUITests.AccesUITests testA]' passed (1.0 seconds).\n"
                         + LANCEMENT_REEL,
        "le dernier muet, sans coupure au silence": LANCEMENT_REEL.split("** BUILD INTERRUPTED **")[0],
        "un test qui ne lance pas l'app": DEBUT + "    t =     0.10s Set Up\n" + LANCEMENT_REEL,
        "un muet suivi d'un autre test": LANCEMENT_REEL.split("** BUILD")[0] + LANCEMENT_REEL,
    }
    for cas, journal in vus.items():
        if demarrage(journal)[0] != 1:
            rates.append(f"{cas} : l'app s'est lancée ou rien ne le prouve, aucune relance")
    for r in rates:
        print(f"❌ {r}")
    print("✅ demarrage_runner : autotest" if not rates else f"── {len(rates)} cas en échec")
    return 0 if not rates else 1


def main(argv: list[str]) -> int:
    if argv == ["--autotest"]:
        return autotest()
    if argv == ["--extrait-591"]:  # l'extrait réel, pour l'autotest de tests-simulateur.sh
        print(LANCEMENT_REEL, end="")
        return 0
    if len(argv) != 1:
        print("usage : demarrage_runner.py <journal> | --autotest | --extrait-591", file=sys.stderr)
        return 2
    try:
        journal = Path(argv[0]).read_text(encoding="utf-8", errors="replace")
    except OSError as erreur:
        print(f"INCONNU : journal illisible ({erreur})")
        return 2
    sortie, motif = demarrage(journal)
    print(motif)
    return sortie


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
