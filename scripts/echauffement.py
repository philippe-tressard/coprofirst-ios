# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'échauffement d'un lot d'interface, et ce qu'il absorbe (#808).

En CI, le simulateur gèle surtout sur les premiers tests d'un lot. `AAEchauffementUITests`,
premier par ordre alphabétique, lance l'app et frappe dans un champ avant les vrais tests,
jusqu'à deux tours calmes ou l'heure que donne `hors_tests.py`. Il ne juge rien : tombé, il se dit au résumé et en annotation, sans rougir le lot,
sans relance, et sans excuser aucun test tombé après lui.

    python3 -I scripts/echauffement.py resume <journal> <résumé.md>
        ce que l'échauffement a fait, au résumé du run ; rien s'il n'est pas du passage.
        Imprime les annotations. Joué ailleurs qu'en tête, il n'échauffe rien : INCONNU, dit.
    python3 -I scripts/echauffement.py mesurer <journal>...
        une ligne par lot, avec ou sans échauffement : la mesure d'avant et celle d'après.

Un SILENCE : `SEUIL_SILENCE` secondes au moins entre deux pas horodatés d'un test, quel que
soit le pas — les gels du démarrage tombent aussi sur « Setting up automation session ». Seuls
comptent les tests qui lancent l'app ; les `PREMIERS` premiers se disent à part : un gel qui ne
ferait que glisser d'un test au suivant se verrait là.

`--autotest` le prouve.
"""

from __future__ import annotations

import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bilan_tests_ui import CIBLE_INTERFACE, DEBUT_TEST, PAS  # noqa: E402  (les mêmes repères)

CLASSE = "AAEchauffementUITests"
SEUIL_SILENCE = 10.0
PREMIERS = 4
LANCEMENT = re.compile(r"Launch fr\.coprofirst\.app\b")
FIN = re.compile(r"Test Case '-\[\w+\.(?P<classe>\w+) \w+\]' (?P<issue>passed|failed|skipped) \((?P<duree>[\d.]+) seconds\)")
#: Ce que XCTest écrit d'un échec, attendu (`XCTExpectFailure`) ou non.
ECHEC = re.compile(r"(?:error: -\[\w+\.\w+ \w+\] :|Expected failure in -\[\w+\.\w+ \w+\]:) (?P<motif>.+)$")


@dataclass
class Test:
    classe: str
    nom: str
    lance: bool = False
    issue: str = "sans fin"
    duree: float = 0.0
    silences: list[float] = field(default_factory=list)
    echecs: list[str] = field(default_factory=list)


def lire(journal: str) -> list[Test]:
    """Les tests d'interface, dans l'ordre où ils ont joué."""
    tests: list[Test] = []
    courant, avant = None, 0.0
    for ligne in journal.splitlines():
        if m := DEBUT_TEST.search(ligne):
            courant, avant = None, 0.0
            if m["cible"] == CIBLE_INTERFACE:
                courant = Test(m["classe"], m["methode"])
                tests.append(courant)
        elif courant and (m := FIN.search(ligne)):
            courant.issue, courant.duree, courant = m["issue"], float(m["duree"]), None
        elif courant and (m := PAS.search(ligne)):
            quand = float(m["t"])
            if quand - avant >= SEUIL_SILENCE:
                courant.silences.append(quand - avant)
            avant, courant.lance = quand, courant.lance or bool(LANCEMENT.search(m["quoi"]))
        elif courant and (m := ECHEC.search(ligne)):
            courant.echecs.append(m["motif"].strip())
    return tests


def silences(tests: list[Test]) -> str:
    tous = [s for t in tests for s in t.silences]
    return f"{len(tous)} ({sum(tous):.0f} s)"


def partager(tests: list[Test]) -> tuple[list[Test], list[Test], list[Test]]:
    """(échauffement, les `PREMIERS` vrais tests qui lancent l'app, les suivants)."""
    chauffe = [t for t in tests if t.classe == CLASSE]
    vrais = [t for t in tests if t.classe != CLASSE and t.lance]
    return chauffe, vrais[:PREMIERS], vrais[PREMIERS:]


def mesurer(journal: str) -> str:
    chauffe, premiers, suivants = partager(lire(journal))
    duree = f"{sum(t.duree for t in chauffe):.0f} s, silences {silences(chauffe)}" if chauffe else "aucun"
    return (f"durée : {duree} | {len(premiers)} premiers tests : silences {silences(premiers)} "
            f"| {len(suivants)} suivants : silences {silences(suivants)}")


def duree(journal: str) -> float:
    """Les secondes de l'échauffement : du temps hors tests (`hors_tests.py`), il ne juge rien."""
    return sum(t.duree for t in lire(journal) if t.classe == CLASSE)


def resumer(journal: str) -> tuple[list[str], list[str]]:
    """(lignes du résumé, annotations GitHub) ; rien si l'échauffement n'est pas du passage."""
    tests = lire(journal)
    chauffe = [t for t in tests if t.classe == CLASSE]
    if not chauffe:
        return [], []
    if tests[0].classe != CLASSE:
        dit = (f"INCONNU : joué après {tests[0].classe}/{tests[0].nom}, il n'a rien échauffé — "
               "son nom doit rester le premier par ordre alphabétique")
        return [f"Échauffement (#808) — {dit}."], [f"::warning title=Échauffement (#808)::{dit}"]
    lignes, annotations = [f"Échauffement (#808) — {mesurer(journal)}."], []
    rates = [t for t in chauffe if t.echecs or t.issue != "passed"]
    for t in rates:
        dit = t.echecs[0][:200] if t.echecs else f"test {t.issue}, aucun motif au journal"
        lignes.append(f"**Échauffement tombé** : {dit}. Il ne rougit pas le lot et n'excuse aucun test tombé après lui.")
        annotations.append(f"::warning title=Échauffement tombé (#808)::{dit}")
    return lignes, annotations


# ── Autotest ────────────────────────────────────────────────────────────────────
def extrait(classe: str, pas: str, issue: str = "passed", secondes: float = 40.0) -> str:
    nom = f"-[{CIBLE_INTERFACE}.{classe} testUn]"
    return f"Test Case '{nom}' started.\n{pas}Test Case '{nom}' {issue} ({secondes} seconds).\n"


SAIN = "    t =     0.10s Set Up\n    t =     0.20s     Launch fr.coprofirst.app\n    t =     3.00s Tap\n"
GELE = "    t =     0.20s     Launch fr.coprofirst.app\n    t =    30.20s         Setting up automation session\n"
#: L'échec attendu, tel que XCTest l'écrit (au poste, 25/12/2026) : le test est dit « passed ».
TOMBE = ("    t =     0.16s     Launch fr.coprofirst.app\n<unknown>:0: Expected failure in "
         f"-[{CIBLE_INTERFACE}.{CLASSE} testUn]: Failed to launch fr.coprofirst.app : Timed out\n"
         "    t =     0.34s Tear Down\n")


def autotest() -> int:
    vrais = "".join(extrait(f"C{i}UITests", GELE if i in (0, 5) else SAIN) for i in range(6))
    unitaire = "Test Case '-[CoproFirstTests.UnTests testDeux]' started.\n    t =    50.00s Set Up\n"
    sans_app = extrait("AttenteUITests", "    t =    12.00s Set Up\n")
    cas = {
        "avant, sans échauffement": (mesurer(vrais), ["aucun |", "4 premiers tests : silences 1 (30 s)",
                                                      "2 suivants : silences 1 (30 s)"]),
        "l'échauffement hors des vrais tests": (mesurer(extrait(CLASSE, GELE) + vrais),
                                               ["40 s, silences 1 (30 s)", "4 premiers tests : silences 1 (30 s)"]),
        "un test qui ne lance pas l'app ne compte pas": (mesurer(sans_app + vrais), ["4 premiers tests : silences 1 (30 s)"]),
        "sa durée": (str(duree(unitaire + extrait(CLASSE, SAIN, secondes=70.5) + vrais)), ["70.5"]),
        "calme : dit, sans annotation": (repr(resumer(unitaire + extrait(CLASSE, SAIN) + vrais)), ["(#808) — durée : 40 s", ", [])"]),
        "tombé : dit et annoté": (repr(resumer(extrait(CLASSE, TOMBE) + vrais)),
                                  ["Échauffement tombé** : Failed to launch", "::warning title=Échauffement tombé"]),
        "sans fin (coupé) : dit": (repr(resumer(extrait(CLASSE, SAIN).split("Test Case '-[")[0] + "Test Case '-["
                                                + extrait(CLASSE, SAIN).split("Test Case '-[")[1])), ["sans fin", "::warning"]),
        "joué en second : INCONNU": (repr(resumer(vrais + extrait(CLASSE, SAIN))), ["INCONNU : joué après C0UITests/testUn", "::warning"]),
        "absent du passage : rien": (repr(resumer(vrais)), ["([], [])"]),
    }
    rates = [f"{nom} : {lu}" for nom, (lu, attendus) in cas.items() if any(a not in lu for a in attendus)]
    for r in rates:
        print(f"❌ {r}")
    print("✅ echauffement : autotest" if not rates else f"── {len(rates)} cas en échec")
    return 1 if rates else 0


def main(argv: list[str]) -> int:
    if argv == ["--autotest"]:
        return autotest()
    if argv == ["--extrait-tombe"]:  # pour l'autotest de tests-simulateur.sh
        print(extrait(CLASSE, TOMBE) + extrait("AccesUITests", SAIN), end="")
        return 0
    if len(argv) == 3 and argv[0] == "resume":
        lignes, annotations = resumer(Path(argv[1]).read_text(encoding="utf-8", errors="replace"))
        with open(argv[2], "a", encoding="utf-8") as f:
            f.write("".join(f"{ligne}\n" for ligne in lignes))
        print("\n".join(annotations))
        return 0
    if len(argv) >= 2 and argv[0] == "mesurer":
        for chemin in argv[1:]:
            print(f"{Path(chemin).stem} — {mesurer(Path(chemin).read_text(encoding='utf-8', errors='replace'))}")
        return 0
    print("usage : echauffement.py resume <journal> <résumé.md> | mesurer <journal>... | --autotest", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
