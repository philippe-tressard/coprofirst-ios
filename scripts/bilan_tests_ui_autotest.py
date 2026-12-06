# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'autotest de `bilan_tests_ui.py` : ses lectures rejouées sur des extraits de journaux et de
résumés réels. Sorti du juge pour qu'il tienne sous 500 lignes (standards/02 §6, #474) ; il
reçoit le juge (`b`), chargé par son chemin, et n'en recopie rien.
"""

from __future__ import annotations

PERTE = ("Failed to get matching snapshots: Lost connection to the application (pid 22209). "
         "(Underlying Error: Impossible de communiquer avec une application d’aide.)")
LANCEMENT = ("Failed to get background assertion for target app with pid 58391: "
             "Timed out while acquiring background assertion.")
JOURNAL = """\
Test Case '-[CoproFirstUITests.AccesUITests testLesQuatreOngletsSOuvrent]' started.
    t =    10.20s     Checking existence of `"onglet.badges" Any`
Test Case '-[CoproFirstUITests.AccesUITests testSignalerPerduPuisDeclarer]' started.
    t =    67.20s     Checking existence of `"acces.declarer.code" Any`
    t =    99.66s     Checking existence of `"acces.declarer.code" Any` (retry 1)
    t =   132.22s     Checking existence of `"acces.declarer.code" Any` (retry 2)
Test Case '-[CoproFirstUITests.AffairesUITests testUneCarteOuvreSonDetail]' started.
    t =    46.83s     Find the "FAQ" Any (retry 1)
Test Case '-[CoproFirstUITests.SondageUITests testUnVoteAPreciserCommenteSousLaCharte]' started.
    t =    10.12s Find the "reponses.entete" Any
    t =    11.22s     Find the "reponses.entete" Any (retry 1)
    t =    12.34s     Find the "reponses.entete" Any (retry 2)
Test Case '-[CoproFirstUITests.BarreLateraleUITests testLaBarreLateraleListeToutesLesPages]' started.
↻ reprise du toucher 1/2 : "barre.mon-lot" Button sans effet ("Mes lots & accès" NavigationBar) en 10 s (#282)
↻ reprise du balayage 1/2 : "reponse.33" Any sans effet ("reponse.33.supprimer" Any) en 10 s (#282)
"""


def _resume(*echecs: tuple[str, str, str], nombre: int | None = None) -> dict:
    return {
        "result": "Failed" if echecs else "Passed",
        "failedTests": len({(c, i) for c, i, _ in echecs}) if nombre is None else nombre,
        "testFailures": [
            {"targetName": c, "testIdentifierString": i, "failureText": t, "testName": i} for c, i, t in echecs],
    }


def _arbre(*tests: tuple[str, str, str]) -> dict:
    """Un arbre de xcresult à la forme réelle (12/11/2026) : (cible, identifiant, résultat)."""
    cibles: dict[str, dict] = {}
    for cible, ident, resultat in tests:
        noeud = cibles.setdefault(cible, {
            "name": cible, "nodeType": "UI test bundle" if "UI" in cible else "Unit test bundle", "children": []})
        cas = {"name": ident.rsplit("/", 1)[-1], "nodeIdentifier": ident, "nodeType": "Test Case",
               "result": resultat, "children": [{"name": "1", "nodeType": "Arguments", "result": resultat}]}
        if "/" in ident:
            suite = ident.split("/")[0]
            parent = next((s for s in noeud["children"] if s["name"] == suite), None)
            if parent is None:
                parent = {"name": suite, "nodeType": "Test Suite", "children": []}
                noeud["children"].append(parent)
            parent["children"].append(cas)
        else:
            noeud["children"].append(cas)
    return {"testNodes": [{"name": "CoproFirst", "nodeType": "Test Plan", "children": list(cibles.values())}]}


def _autotest_filtres(b) -> int:
    arbre = _arbre(("CoproFirstTests", "lesDeuxMenusSontInscrits()", "Passed"),
                   ("CoproFirstTests", "AProposTests/laMention()", "Passed"),
                   ("CoproFirstTests", "AProposTests/unSaute()", "Skipped"),
                   ("CoproFirstUITests", "AccesUITests/testSignaler()", "Passed"),
                   ("CoproFirstUITests", "PiecesJointesUITests/testSaute()", "Skipped"))
    cas = [
        ("une cible", ["CoproFirstTests"], 0),
        ("une cible et une classe d'interface jouée", ["CoproFirstTests", "CoproFirstUITests/AccesUITests"], 0),
        ("un test par sa méthode, avec ou sans parenthèses",
         ["CoproFirstUITests/AccesUITests/testSignaler", "CoproFirstTests/AProposTests/laMention()"], 0),
        ("un @Test libre, sous sa cible", ["CoproFirstTests/lesDeuxMenusSontInscrits()"], 0),
        ("un filtre sur deux reste vide (le passage du 11/11/2026) : INCONNU",
         ["CoproFirstTests", "CoproFirstUITests/PiecesJointesUITestsAbsente"], 2),
        ("une classe dont tous les tests sont sautés : INCONNU",
         ["CoproFirstTests", "CoproFirstUITests/PiecesJointesUITests"], 2),
        ("un nom tronqué ne vaut pas la classe : INCONNU", ["CoproFirstUITests/AccesUI"], 2),
        ("la classe sous une autre cible : INCONNU", ["CoproFirstTests/AccesUITests"], 2),
        ("une cible inconnue : INCONNU", ["CoproFirstTest"], 2),
        ("aucun filtre : INCONNU", [], 2),
    ]
    rate = 0
    for nom, demandes, sortie in cas:
        obtenu, motif = b.filtres(arbre, demandes)
        if obtenu != sortie:
            print(f"❌ filtres, {nom} : sortie {obtenu} ({motif})")
            rate += 1
    _, motif = b.filtres(arbre, ["CoproFirstTests", "CoproFirstUITests/Absente"])
    if "CoproFirstUITests/Absente" not in motif or "CoproFirstTests," in motif:
        print(f"❌ filtres : le motif ne nomme pas le seul filtre vide ({motif})")
        rate += 1
    for nom, illisible in [("sans testNodes", {}), ("test hors cible",
                           {"testNodes": [{"nodeType": "Test Case", "nodeIdentifier": "x()", "result": "Passed"}]}),
                           ("pas un objet", [])]:
        obtenu, motif = b.filtres(illisible, ["CoproFirstTests"])
        if obtenu != 2:
            print(f"❌ filtres, arbre {nom} : sortie {obtenu} ({motif})")
            rate += 1
    return rate


def autotest(b) -> int:
    acces = (b.CIBLE_INTERFACE, "AccesUITests/testSignalerPerduPuisDeclarer()", PERTE)
    affaires = (b.CIBLE_INTERFACE, "AffairesUITests/testLeFiltreSuiviNeGardeQueSonEtat()", PERTE)
    cas = [
        ("une perte de connexion : relance", _resume(acces), 0,
         ["-only-testing:CoproFirstUITests/AccesUITests/testSignalerPerduPuisDeclarer"]),
        ("deux, au plafond : relance", _resume(acces, affaires), 0, None),
        ("un lancement refusé par le simulateur (#246) : relance",
         _resume((b.CIBLE_INTERFACE, "ConnexionUITests/testUnSeulToucherSurSeConnecterOuvreLaResidence()", LANCEMENT)),
         0, ["-only-testing:CoproFirstUITests/ConnexionUITests/testUnSeulToucherSurSeConnecterOuvreLaResidence"]),
        ("un lancement expiré (#457) : relance", _resume((b.CIBLE_INTERFACE, "AffairesUITests/testX()",
         "Failed to launch <app> via Xcode: Timed out while launching application via Xcode.")), 0, None),
        ("une perte et un lancement refusé, au plafond : relance",
         _resume(acces, (b.CIBLE_INTERFACE, "ConnexionUITests/testX()", LANCEMENT)), 0, None),
        ("trois : refus", _resume(acces, affaires, (b.CIBLE_INTERFACE, "ResidenceUITests/testX()", PERTE)), 1, []),
        ("une assertion à côté : refus",
         _resume(acces, (b.CIBLE_INTERFACE, "AccesUITests/testSignalerPerduPuisDeclarer()", "XCTAssertTrue failed")),
         1, []),
        ("un test unitaire : refus", _resume(("CoproFirstTests", "AccesTests/unTest()", PERTE)), 1, []),
        ("rien en échec : refus", _resume(), 1, []),
        ("comptes discordants : INCONNU", _resume(acces, nombre=3), 2, []),
        ("résumé illisible : INCONNU", {"result": "Failed"}, 2, []),
        ("identifiant inattendu : INCONNU", _resume((b.CIBLE_INTERFACE, "testSansClasse()", PERTE)), 2, []),
    ]
    rate = 0
    for nom, resume, sortie, seuls in cas:
        obtenu, motif, liste = b.decider(resume)
        if obtenu != sortie or (seuls is not None and liste != seuls):
            print(f"❌ {nom} : sortie {obtenu} ({motif}), {liste}")
            rate += 1
    for passes, rates, resultat, attendu in [(1, 0, "Passed", True), (0, 0, "Passed", False),
                                             (1, 1, "Failed", False), (2, 0, "Passed", False)]:
        verte, motif = b.relance_verte({"passedTests": passes, "failedTests": rates, "result": resultat}, 1)
        if verte != attendu:
            print(f"❌ relance_verte({passes}, {rates}, {resultat}) : {verte} ({motif})")
            rate += 1
    for nom, resume, sortie in [
            ("457 passés, 2 sautés : vert",
             {"passedTests": 457, "failedTests": 0, "skippedTests": 2, "result": "Passed"}, 0),
            ("aucun test joué (le résumé réel du 11/11/2026) : INCONNU",
             {"passedTests": 0, "failedTests": 0, "skippedTests": 0, "result": "unknown", "totalTestCount": 0}, 2),
            ("aucun test joué, résultat « Passed » : INCONNU",
             {"passedTests": 0, "failedTests": 0, "skippedTests": 0, "result": "Passed"}, 2),
            ("que des tests sautés : INCONNU",
             {"passedTests": 0, "failedTests": 0, "skippedTests": 3, "result": "Passed"}, 2),
            ("sortie 0 et un échec au résumé : INCONNU", {"passedTests": 3, "failedTests": 1, "result": "Failed"}, 2),
            ("résumé illisible : INCONNU", {"result": "Passed"}, 2),
            ("résumé qui n'est pas un objet : INCONNU", [], 2)]:
        obtenu, motif = b.joues(resume)
        if obtenu != sortie or not motif:
            print(f"❌ joues, {nom} : sortie {obtenu} ({motif})")
            rate += 1
    rate += _autotest_filtres(b)
    rangs = b.lenteurs(JOURNAL)
    if rangs != {"AccesUITests/testSignalerPerduPuisDeclarer": 2, "AffairesUITests/testUneCarteOuvreSonDetail": 1}:
        print(f"❌ lenteurs : {rangs}")
        rate += 1
    _, annotations = b.rendre_lenteurs(rangs)
    if len(annotations) != 1 or "testSignalerPerduPuisDeclarer" not in annotations[0]:
        print(f"❌ une seule annotation attendue, pour deux expirations d'affilée : {annotations}")
        rate += 1
    lues = b.reprises(JOURNAL)
    if list(lues) != ["BarreLateraleUITests/testLaBarreLateraleListeToutesLesPages"] or len(lues[
            "BarreLateraleUITests/testLaBarreLateraleListeToutesLesPages"]) != 2:
        print(f"❌ reprises : {lues}")
        rate += 1
    if len(b.rendre_reprises(lues)[1]) != 2 or b.rendre_reprises({})[1]:
        print("❌ une annotation par reprise, aucune sans reprise")
        rate += 1
    saturee = _resume(("CoproFirstUITests", "BarreLateraleUITests/testLaBarreLateraleListeToutesLesPages()",
                       "Failed to get matching snapshots: Timed out while evaluating UI query."))
    gel = _resume(("CoproFirstUITests", "ConnexionUITests/testUnSeulToucherSurSeConnecterOuvreLaResidence()",
                   "Failed to get matching snapshots: Unable to perform work on main run loop, "
                   "process main thread busy for 30.0s"))
    if b.decider(saturee)[0] != 0 or b.decider(gel)[0] != 1:
        print("❌ requête expirée : une relance ; fil de l'app occupé : aucune")
        rate += 1
    print("✅ bilan_tests_ui : autotest" if rate == 0 else f"── {rate} cas en échec")
    return 0 if rate == 0 else 1


