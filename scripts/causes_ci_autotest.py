# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'autotest de `causes_ci.py` : chaque cause lue comme GitHub et `tests-simulateur.sh` les servent.
Il reçoit le module (`c`) et n'en recopie rien ; ses fabriques servent aussi l'autotest de l'alerte.
"""

from __future__ import annotations

import json
import pathlib
import subprocess
import tempfile

ENV = {"GITHUB_REPOSITORY": "d/r", "GITHUB_RUN_ID": "100", "GITHUB_RUN_ATTEMPT": "1", "JOB_ID": "7"}
JOURNAL = ("Test Case '-[CoproFirstUITests.FilUITests testUn]' started.\n"
           "Test Case '-[CoproFirstUITests.FilUITests testDeux]' started.\n    t =     1.00s Launch\n")


def etape(nom: str, conclusion: str | None) -> dict:
    return {"name": nom, "status": "completed" if conclusion else "in_progress", "conclusion": conclusion}


def job(*etapes: dict, nom: str = "Interface (1/7)", numero: int = 7, conclusion: str | None = None) -> dict:
    """Un job en cours, comme l'a lu la sonde : l'étape d'alerte y tourne encore."""
    return {"id": numero, "name": nom, "conclusion": conclusion,
            "steps": [etape("Set up job", "success"), *etapes, etape("Run ./.github/actions/alerte-rouge", None)]}


def resume(*tests: str, rates: int | None = None) -> str:
    return json.dumps({"result": "Failed" if tests else "Passed", "failedTests": len(tests) if rates is None else rates,
                       "testFailures": [{"targetName": "CoproFirstUITests", "testIdentifierString": t, "failureText": "x"}
                                        for t in tests]})


def deposer(racine: pathlib.Path, fichiers: dict[str, str], dossier: str = "Resultats") -> None:
    """Le dossier de résultats d'un passage, vidé d'abord comme le fait `tests-simulateur.sh`."""
    ou = racine / ".build" / dossier
    ou.mkdir(parents=True, exist_ok=True)
    for vieux in ou.iterdir():
        vieux.unlink()
    for nom, texte in fichiers.items():
        (ou / nom).write_text(texte, encoding="utf-8")


def autotest(c) -> int:
    rouges = []

    def lire(lectures: list, *, env: dict | None = None, fichiers: dict | None = None, notes=(), run=()) -> list[str] | str:
        """Les causes, ou « illisible » ; lectures : ce que GitHub sert du job, une par question."""
        reste = list(lectures)

        def gh(args: list[str]) -> str:
            if "/attempts/" in args[1]:
                return json.dumps({"jobs": list(run)})
            lu = reste.pop(0) if len(reste) > 1 else reste[0]
            if isinstance(lu, Exception):
                raise lu
            return lu if isinstance(lu, str) else json.dumps(lu)

        with tempfile.TemporaryDirectory() as d:
            racine = pathlib.Path(d)
            if fichiers is not None:
                deposer(racine, fichiers)
            ici = {**ENV, "RUNNER_TEMP": d, **(env or {})}
            for note in notes:
                c.noter(ici, *note)
            try:
                return c.causes(ici, gh, racine, lambda _: None)
            except c.CauseIllisible:
                return "illisible"

    def cas(libelle: str, obtenu, attendu) -> None:
        if obtenu != attendu:
            rouges.append(f"❌ {libelle} : {obtenu!r}, attendu {attendu!r}")

    tombee, seul = job(etape("Tests", "failure"), etape("Suite", "skipped")), ["Interface (1/7) / Tests"]
    cas("l'étape tombée", lire([tombee]), seul)
    cas("l'étape coupée par la limite du job", lire([job(etape("Tests", "cancelled"))]), ["Interface (1/7) / Tests (coupée)"])
    pas_encore = job(etape("Tests", None))
    cas("GitHub en retard de deux lectures", lire([pas_encore, pas_encore, tombee]), seul)
    cas("jamais d'étape tombée : illisible, pas « rien »", lire([pas_encore]), "illisible")
    cas("sans identifiant du job", lire([tombee], env={"JOB_ID": ""}), "illisible")
    cas("GitHub en panne", lire([subprocess.CalledProcessError(1, "gh")]), "illisible")
    cas("une réponse qui n'est pas du JSON", lire(["<html>"]), "illisible")
    cas("une réponse d'une autre forme", lire(["[]"]), "illisible")

    un = "Interface (1/7) / CoproFirstUITests/FilUITests/testUn()"
    cas("le test tombé", lire([tombee], fichiers={"resume.json": resume("FilUITests/testUn()")}), [un])
    cas("un test tombé deux fois compte une fois",
        lire([tombee], fichiers={"resume.json": resume("FilUITests/testUn()", "FilUITests/testUn()", rates=1)}), [un])
    cas("la relance prime sur le passage",
        lire([tombee], fichiers={"resume.json": resume("FilUITests/testUn()", "FilUITests/testDeux()"), "relance.log": "",
                                 "relance.json": resume("FilUITests/testUn()")}), [un])
    cas("une relance verte ne nomme aucun test (le budget du lot est tombé)",
        lire([tombee], fichiers={"resume.json": resume("FilUITests/testUn()"), "relance.log": "", "relance.json": resume()}), seul)
    cas("une relance rouge n'écrit pas de résumé : les tests du passage, ceux qu'elle a rejoués",
        lire([tombee], fichiers={"resume.json": resume("FilUITests/testUn()"), "relance.log": ""}), [un])
    cas("tests verts, l'étape d'après tombe", lire([tombee], fichiers={"resume.json": resume()}), seul)
    cas("aucun résumé (build, runner)", lire([tombee], fichiers={"tests.log": JOURNAL}), seul)
    cas("un résumé illisible", lire([tombee], fichiers={"resume.json": ""}), "illisible")
    cas("des échecs que rien ne nomme", lire([tombee], fichiers={"resume.json": resume(rates=2)}), "illisible")
    cas("vingt tests se nomment", len(lire([tombee], fichiers={"resume.json": resume(*(f"F/t{i}()" for i in range(20)))})), 20)
    cas("vingt et un, une seule cause", lire([tombee], fichiers={"resume.json": resume(*(f"F/t{i}()" for i in range(21)))}),
        ["Interface (1/7) / plus de 20 tests"])
    cas("xcodebuild muet : le dernier test commencé", lire([tombee], fichiers={"coupe": "silence\n", "tests.log": JOURNAL}),
        ["Interface (1/7) / CoproFirstUITests/FilUITests/testDeux() muet"])
    cas("coupé à l'échéance : le test en cours n'y est pour rien",
        lire([tombee], fichiers={"coupe": "echeance\n", "tests.log": JOURNAL}), seul)
    deux = job(etape("Tests", "failure"), etape("Résultat du lot rouge", "failure"))
    cas("le test explique la première étape, pas la suivante", lire([deux], fichiers={"resume.json": resume("FilUITests/testUn()")}),
        [un, "Interface (1/7) / Résultat du lot rouge"])

    cas("le contrôle noté", lire([tombee], notes=[("ecart", "x.py : `500`\nlignes")]), ["Interface (1/7) / x.py : 500 lignes"])
    cas("une panne distante, la même dans tous les jobs", lire([tombee], notes=[("panne",)]), [c.PANNE])
    cas("un écart pendant la panne", lire([tombee], notes=[("panne",), ("ecart", "x")]), ["Interface (1/7) / x"])
    cas("hors de la CI, rien ne se note", (c.noter({}, "panne"), c.notees({})), (None, ([], False)))

    juge = job(etape("Juger", "cancelled"), nom="Dépôt de main", numero=6, conclusion="cancelled")
    suit = {"JUGE_ANNULE": "true"}
    cas("le job suivi est tombé, pas le nôtre", lire([pas_encore], env=suit, run=[juge, pas_encore]), ["Dépôt de main / Juger (coupée)"])
    cas("le nôtre est tombé, le suivi est vert", lire([tombee], env=suit, run=[job(numero=6, conclusion="success"), tombee]), seul)
    cas("les deux", lire([tombee], env=suit, run=[juge, tombee]), ["Dépôt de main / Juger (coupée)", *seul])
    perdu = {"id": 6, "name": "Dépôt de main", "conclusion": "failure", "steps": []}
    cas("un job suivi sans étape (runner perdu)", lire([pas_encore], env=suit, run=[perdu]), ["Dépôt de main / sans étape tombée (failure)"])
    print("\n".join(rouges) or "✅ autotest des causes d'un rouge")
    return 1 if rouges else 0
