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

#: #702 : deux gels réels (main 5e6cf46, job 155450119301 ; PR #693, job 155294864725), et une
#: attente ordinaire de 30 s, interrogée chaque seconde (extrait : ses pas du milieu ôtés, écarts
#: sous le seuil) — qui n'en est pas un.
JOURNAL_GELS = """\
Test Case '-[CoproFirstUITests.ConfirmationHoteUITests testUnHoteJamaisVuSeConfirmeAvantLeMotDePasse]' started.
    t =    30.15s Waiting 30.0s for "faceid.plusTard" Button to exist
    t =    31.20s     Checking `Expect predicate `existsNoRetry == 1` for object "faceid.plusTard" Button`
    t =    31.20s         Checking existence of `"faceid.plusTard" Button`
    t =    60.44s         Capturing element debug description
Test Case '-[CoproFirstUITests.ConnexionUITests testUneConnexionFraicheMeneDroitALaPorteDuMotDePasseTemporaire]' started.
    t =    33.65s     Synthesize event
    t =    33.98s     Wait for fr.coprofirst.app to idle
    t =    61.73s Checking `Expect predicate `hasKeyboardFocus == 1` for object "connexion.motDePasse" SecureTextField`
Test Case '-[CoproFirstUITests.PrestatairesUITests testNoterUnPrestataireSurUneAffaireAChoisir]' started.
    t =   122.07s Waiting 30.0s for Any (First Match) to exist
    t =   123.11s     Checking `Expect predicate `existsNoRetry == 1` for object Any (First Match)`
    t =   124.13s     Checking `Expect predicate `existsNoRetry == 1` for object Any (First Match)`
    t =   138.02s     Checking `Expect predicate `existsNoRetry == 1` for object Any (First Match)`
    t =   151.79s     Checking `Expect predicate `existsNoRetry == 1` for object Any (First Match)`
    t =   152.81s Collecting debug information to assist test failure triage
"""

#: Chaque cause de `CAUSES_RELANCE`, avec le message d'échec RÉEL du run qui l'a montrée (le
#: `failureText` du résumé de xcresult, recopié du journal) : une cause ne s'ajoute pas sans
#: sa mesure, et sa mesure n'est pas fabriquée depuis le motif.
MESURES = {
    "Lost connection to the application": PERTE,  # #50, run 42066224812
    "Failed to get background assertion for target app": LANCEMENT,  # #246, run 43858383798
    # #457, run 46210169917, job 141245968910
    "Timed out while launching application via Xcode":
        "Failed to launch <app> via Xcode: Timed out while launching application via Xcode.",
    # #282, run 44135010683
    "Timed out while evaluating UI query": "Failed to get matching snapshots: Timed out while evaluating UI query.",
    # #474, run 47339386968, job 145067159866 (PR #518, Interface 3/6)
    "Failed to get list of active applications: Accessibility error kAXErrorIPCTimeout":
        "Failed to get list of active applications: Accessibility error kAXErrorIPCTimeout "
        "from AXUIElementCopyMultipleAttributeValues for 1102",
    # #474, run 47359916364, jobs 145140111850 et 145185089879 (main, Échantillon iPad, ⌘N)
    "Failed to synthesize event: Timed out while synthesizing event":
        "Failed to synthesize event: Timed out while synthesizing event.",
    # #580, run 48997981014, job 150711838234 (PR #578, Échantillon iPad)
    "Failed to get list of active applications: Timed out while fetching attributes "
    "'XC_kAXXCAttributeFocusedApplications'":
        "Failed to get list of active applications: Timed out while fetching attributes "
        "'XC_kAXXCAttributeFocusedApplications' for AX element pid: 1641, elementOrHash.elementID: 0.",
    # #557, run 48788724897 (PR #551, Interface 3/6)
    "Failed to get screenshot: Timed out while requesting screenshot":
        "Failed to get screenshot: Timed out while requesting screenshot.",
}
#: Ce qui ressemble à une cause sans en être une : un vrai échec, ou une variante jamais mesurée.
#: Aucun ne relance — le run reste rouge.
VRAIS_ECHECS = {
    "une assertion": "XCTAssertTrue failed - « affaire.modifier » attendu",
    "un élément introuvable": "Failed to tap \"affaire.modifier\" Button: No matches found for Elements matching "
                              "predicate '\"affaire.modifier\" IN identifiers'",
    "le fil de l'app occupé (un gel possible, #323)":
        "Failed to get matching snapshots: Unable to perform work on main run loop, process main thread busy for 30.0s",
    "kAXErrorIPCTimeout ailleurs que la liste des apps (non mesuré)":
        "Failed to get matching snapshots: Accessibility error kAXErrorIPCTimeout",
    "un événement refusé, pas expiré (non mesuré)": "Failed to synthesize event: Couldn't synthesize event",
    "un autre attribut expiré que celui des apps au premier plan (non mesuré)":
        "Failed to get list of active applications: Timed out while fetching attributes 'XC_kAXXCAttributeWindows'",
    "une capture refusée, pas expirée (non mesuré)": "Failed to get screenshot: Couldn't capture screenshot",
}


def _autotest_causes(b) -> int:
    """#474 : chaque cause déclarée relance, seule ; aucun vrai échec ne relance, seul ou à côté d'elle."""
    rate = 0
    if set(MESURES) != set(b.CAUSES_RELANCE):
        print(f"❌ causes sans mesure : {sorted(set(b.CAUSES_RELANCE) - set(MESURES))} ; "
              f"mesures sans cause : {sorted(set(MESURES) - set(b.CAUSES_RELANCE))}")
        rate += 1
    test = "PrestatairesAffaireUITests/testLeConseilRetireEtAjouteUnPrestataire()"
    seul = ["-only-testing:CoproFirstUITests/PrestatairesAffaireUITests/testLeConseilRetireEtAjouteUnPrestataire"]
    for motif, message in MESURES.items():
        if motif not in message:
            print(f"❌ la mesure de « {motif} » ne porte pas son motif")
            rate += 1
        sortie, raison, liste = b.decider(_resume((b.CIBLE_INTERFACE, test, message)))
        if sortie != 0 or liste != seul:
            print(f"❌ « {motif} » seul : sortie {sortie} ({raison}), {liste} — une relance attendue")
            rate += 1
        for nom, echec in VRAIS_ECHECS.items():
            sortie, raison, _ = b.decider(_resume((b.CIBLE_INTERFACE, test, message), (b.CIBLE_INTERFACE, test, echec)))
            if sortie != 1:
                print(f"❌ « {motif} » et {nom} dans le même test : sortie {sortie} ({raison}) — aucune relance attendue")
                rate += 1
    for nom, echec in VRAIS_ECHECS.items():
        sortie, raison, _ = b.decider(_resume((b.CIBLE_INTERFACE, test, echec)))
        if sortie != 1:
            print(f"❌ {nom}, seul : sortie {sortie} ({raison}) — aucune relance attendue")
            rate += 1
    return rate


#: #806, run 51766091861, job 160036846605 : les deux messages, mesurés l'un derrière l'autre.
SUITE = ("Failed to get launch progress for <XCUIApplicationImpl: 0x108011b80 fr.coprofirst.app at "
         "/Users/runner/CoproFirst.app>: Failed to send signal 19 to process 7096: 3")


def _autotest_suite_de_lancement(b) -> int:
    """#806 : « signal 19 » relance derrière un lancement expiré du test d'avant, jamais autrement."""
    def journal(*tests: tuple[str, str]) -> str:
        return "".join(f"Test Case '-[CoproFirstUITests.AffairesUITests {nom}]' started.\n    t =     0.18s Set Up\n"
                       f"<unknown>:0: error: -[CoproFirstUITests.AffairesUITests {nom}] : {texte}\n" for nom, texte in tests)

    expire, assertion = MESURES[b.LANCEMENT_EXPIRE], VRAIS_ECHECS["une assertion"]
    un, deux = ("testUn", expire), ("testDeux", SUITE)
    cas = {
        "derrière un lancement expiré": ((un, deux), journal(un, deux), 0),
        "derrière un lancement expiré en échec attendu, hors du résumé (l'échauffement, #808)":
            ((deux,), journal(un, deux).replace("error: ", "Expected failure in "), 0),
        "seul": ((deux,), journal(deux), 1),
        "seul, derrière un test sain": ((deux,), journal(("testUn", "rien"), deux), 1),
        "avant le lancement expiré": ((un, deux), journal(deux, un), 1),
        "deux tests après lui": ((un, deux), journal(un, ("testSain", "rien"), deux), 1),
        "sans journal": ((un, deux), "", 1),
        "derrière lui, avec un vrai échec": ((un, deux, ("testDeux", assertion)), journal(un, deux), 1),
        "un autre signal, derrière lui": ((un, ("testDeux", SUITE.replace("signal 19", "signal 9"))), journal(un, deux), 1),
    }
    rate = 0
    for nom, (echecs, texte, attendu) in cas.items():
        sortie, raison, liste = b.decider(
            _resume(*((b.CIBLE_INTERFACE, f"AffairesUITests/{t}()", m) for t, m in echecs)), texte)
        if sortie != attendu or len(liste) != (0 if attendu else len(echecs)):
            print(f"❌ « signal 19 » {nom} : sortie {sortie} ({raison}), {liste} — {attendu} attendue")
            rate += 1
    return rate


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
    # #616, run 49118623165 : un test à XCTExpectFailure compte dans expectedFailures, pas passedTests.
    for passes, attendus_echec, rates, resultat, n, attendu in [
            (1, 0, 0, "Passed", 1, True), (0, 0, 0, "Passed", 1, False), (1, 0, 1, "Failed", 1, False),
            (2, 0, 0, "Passed", 1, False), (1, 1, 0, "Passed", 2, True), (0, 1, 0, "Passed", 1, True),
            (1, 1, 0, "Passed", 1, False)]:
        verte, motif = b.relance_verte({"passedTests": passes, "expectedFailures": attendus_echec,
                                        "failedTests": rates, "result": resultat}, n)
        if verte != attendu:
            print(f"❌ relance_verte({passes}+{attendus_echec} attendu(s), {rates}, {resultat}, {n}) : {verte} ({motif})")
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
            ("que des échecs attendus (#616) : vert",
             {"passedTests": 0, "failedTests": 0, "expectedFailures": 1, "result": "Passed"}, 0),
            ("résumé qui n'est pas un objet : INCONNU", [], 2)]:
        obtenu, motif = b.joues(resume)
        if obtenu != sortie or not motif:
            print(f"❌ joues, {nom} : sortie {obtenu} ({motif})")
            rate += 1
    rate += _autotest_filtres(b)
    rate += _autotest_causes(b)
    rate += _autotest_suite_de_lancement(b)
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
    lus = b.gels(JOURNAL_GELS)
    attendus = {"ConfirmationHoteUITests/testUnHoteJamaisVuSeConfirmeAvantLeMotDePasse",
                "ConnexionUITests/testUneConnexionFraicheMeneDroitALaPorteDuMotDePasseTemporaire"}
    if set(lus) != attendus or any(len(v) != 1 for v in lus.values()) or b.gels(JOURNAL):
        print(f"❌ gels : deux attendus, aucun sur une attente ordinaire ni sur JOURNAL — {lus}")
        rate += 1
    if len(b.rendre_gels(lus)[1]) != 2 or b.rendre_gels({})[1]:
        print("❌ une annotation par gel, aucune sans gel")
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


