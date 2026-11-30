# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Lire un passage de `xcodebuild test` : ce qui est tombé, pourquoi, et si une relance est permise.

Appelé par `scripts/tests-simulateur.sh` (#50). Deux lectures :

- `lenteurs <journal>` — les requêtes d'accessibilité qui ont expiré, test par test.
  XCTest attend environ 30 s la photographie de l'arbre d'accessibilité de l'app,
  et réessaie deux fois (« (retry 1) », « (retry 2) ») ; une troisième expiration
  devient « Lost connection to the application ». Seul compte un nouvel essai venu
  `SEUIL_EXPIRATION` secondes au moins après le pas d'avant : XCTest écrit aussi
  « (retry N) » quand il résout de nouveau, ~1 s après, une requête dont l'élément est
  absent (un défilement qui le cherche) — rien n'a expiré (#321). Mesuré le 05/11/2026 : une
  expiration isolée paraît dans la moitié des runs, toutes branches confondues ;
  deux d'affilée, rarement — sauf sur une branche qui alourdit l'app. Les deux
  d'affilée se signalent donc, même sur un run vert : c'est la marche d'avant
  l'échec.
  Le même journal dit aussi les REPRISES du toucher « jusqu'à l'effet »
  (`app.toucher(_:jusqua:)`, #282) : un toucher qui n'a rien fait est rejoué, au plus
  deux fois, et chaque reprise se déclare au résumé et en annotation — jamais muette.
- `decider <résumé.json>` — le résumé de `xcresulttool get test-results summary`.
  Une relance n'est permise que si CHAQUE échec est un test d'interface tombé sur
  une cause déclarée dans `CAUSES_RELANCE`, et pas plus de `PLAFOND_TESTS` tests.
  Imprime alors un `-only-testing:` par test (sortie 0) ; sinon le motif du refus
  (sortie 1) ; un résumé illisible rend INCONNU (sortie 2), jamais une relance.
- `relance-verte <résumé.json> <n>` — la relance ne compte verte que si son résumé
  dit les n tests rejoués et passés.
- `joues <résumé.json>` — un passage sorti en 0 n'est vert que s'il a joué des tests :
  le compte s'imprime (sortie 0) ; zéro test joué, ou un résumé qui se contredit ou ne
  se lit pas, rend INCONNU (sortie 2), jamais vert (#96).
- `filtres <arbre.json> <filtre>…` — l'arbre de `xcresulttool get test-results tests`.
  CHAQUE filtre `-only-testing:` doit avoir joué au moins un test : un passage à deux
  filtres dont l'un ne vise rien sortait vert sur les tests de l'autre (#170). Le
  compte par filtre s'imprime (sortie 0) ; un filtre vide, ou un arbre illisible,
  rend INCONNU (sortie 2) en nommant le filtre.

`--autotest` rejoue ces lectures sur des extraits de journaux réels (runs
42066224812, 41940166154 et 43858383798) : un contrôle qui ne refuse rien ne prouve rien.
"""

from __future__ import annotations

import json
import re
import sys

#: La seule liste des causes qui ouvrent droit à UNE relance — ajouter une cause
#: demande une mesure (un run qui la montre) et son ticket. #50 : la perte de
#: connexion après trois requêtes d'accessibilité expirées, l'app vivante.
CAUSES_RELANCE = {
    "Lost connection to the application": "perte de connexion à l'app (trois requêtes d'accessibilité expirées)",
    # #246, run 43858383798 : le simulateur du runner n'a pas pu lancer l'app (app.launch()).
    "Failed to get background assertion for target app": "lancement de l'app refusé par le simulateur (background assertion)",
    # #457, run 46210169917 (lot 3, job 141245968910) : « Failed to launch … via Xcode », l'app jamais lancée.
    "Timed out while launching application via Xcode": "lancement de l'app expiré (simulateur du runner)",
    # #282, run 44135010683 (essai 1, échantillon iPad) : la photographie de l'arbre
    # d'accessibilité n'aboutit pas, l'app vivante — la marche d'avant « Lost connection »
    # (#50). « main thread busy » n'y est PAS : c'est le fil de l'APP qui ne répond plus,
    # un gel possible de l'app, que rien ne doit relancer en silence.
    "Timed out while evaluating UI query": "photographie de l'arbre d'accessibilité expirée (runner saturé)",
}
#: Au-delà, ce n'est plus un accroc du runner : le run reste rouge.
PLAFOND_TESTS = 2
CIBLE_INTERFACE = "CoproFirstUITests"

DEBUT_TEST = re.compile(r"Test Case '-\[(?P<cible>\w+)\.(?P<classe>\w+) (?P<methode>\w+)\]' started")
NOUVEL_ESSAI = re.compile(r"\(retry (?P<rang>\d+)\)\s*$")
#: L'horodatage d'un pas de XCTest : « t =    99.66s ».
HORODATAGE = re.compile(r"\bt =\s+(?P<t>\d+(?:\.\d+)?)s\b")
#: Mesuré le 20/11/2026 sur 17 journaux (#321) : un nouvel essai vient à moins de 5 s
#: (élément absent, requête résolue de nouveau) ou à 25 s et plus (photographie expirée,
#: ~30 s) — jamais entre les deux.
SEUIL_EXPIRATION = 15.0
#: La ligne que `app.toucher(_:jusqua:)` écrit à chaque reprise (CoproFirstUITests/Attente.swift).
REPRISE = re.compile(r"↻ reprise du (?:toucher|balayage) (?P<rang>\d+)/(?P<plafond>\d+) : (?P<quoi>.*)$")
#: « AccesUITests/testSignalerPerduPuisDeclarer() » : un autre format ne se relance pas,
#: le `-only-testing:` qui en sortirait pourrait ne viser aucun test.
IDENTIFIANT = re.compile(r"^\w+/\w+\(\)$")


def cause_declaree(texte: str) -> str | None:
    """Le nom de la cause déclarée que porte ce message d'échec, ou None."""
    for motif, nom in CAUSES_RELANCE.items():
        if motif in texte:
            return nom
    return None


def decider(resume: dict) -> tuple[int, str, list[str]]:
    """(sortie, motif, -only-testing) — voir l'en-tête du module."""
    try:
        echecs = resume["testFailures"]
        nombre = int(resume["failedTests"])
        lus = [(e["targetName"], e["testIdentifierString"], e["failureText"]) for e in echecs]
    except (KeyError, TypeError, ValueError) as erreur:
        return 2, f"INCONNU : résumé de xcresult illisible ({erreur!r})", []
    if resume.get("result") != "Failed" or not lus:
        return 1, "aucun test en échec au résumé : l'échec vient d'ailleurs (build, lancement)", []
    tests = sorted({(cible, ident) for cible, ident, _ in lus})
    if len(tests) != nombre:
        return 2, f"INCONNU : {nombre} test(s) en échec au résumé, {len(tests)} dans sa liste", []
    for cible, ident, texte in lus:
        if cible != CIBLE_INTERFACE:
            return 1, f"{cible}/{ident} n'est pas un test d'interface", []
        if not IDENTIFIANT.match(ident):
            return 2, f"INCONNU : identifiant de test inattendu ({ident!r})", []
        if cause_declaree(texte) is None:
            return 1, f"{ident} est tombé pour une autre raison : {texte.splitlines()[0][:160]}", []
    if len(tests) > PLAFOND_TESTS:
        return 1, f"{len(tests)} tests tombés (plafond {PLAFOND_TESTS}) : ce n'est plus un accroc du runner", []
    cause = cause_declaree(lus[0][2])
    seuls = [f"-only-testing:{cible}/{ident.removesuffix('()')}" for cible, ident in tests]
    return 0, f"{cause} — {', '.join(i for _, i in tests)}", seuls


def relance_verte(resume: dict, attendus: int) -> tuple[bool, str]:
    """La relance est verte si son résumé compte exactement les tests relancés, tous passés.

    Un `-only-testing:` qui ne vise rien sort en 0 sans avoir rien joué : la sortie
    de xcodebuild ne suffit pas à dire vert.
    """
    try:
        passes, rates, resultat = int(resume["passedTests"]), int(resume["failedTests"]), resume["result"]
    except (KeyError, TypeError, ValueError) as erreur:
        return False, f"INCONNU : résumé de la relance illisible ({erreur!r})"
    if resultat == "Passed" and rates == 0 and passes == attendus:
        return True, f"{passes} test(s) rejoué(s), tous verts"
    return False, f"relance : {resultat}, {passes} passé(s) et {rates} en échec pour {attendus} relancé(s)"


def joues(resume: dict) -> tuple[int, str]:
    """(sortie, ce qui se dit) pour un passage que xcodebuild a sorti en 0.

    « Executed 0 tests » sort en 0 avec ** TEST SUCCEEDED ** (#96). Rejoué le
    11/11/2026 : deux `-only-testing:` passés en UN seul argument (une variable entre
    guillemets) ne visent aucun test — résumé « unknown », 0 test ; un filtre de
    méthode et des filtres de classe en arguments séparés, eux, jouent leurs 12 tests.
    """
    try:
        passes, rates, resultat = int(resume["passedTests"]), int(resume["failedTests"]), resume["result"]
        sautes = int(resume.get("skippedTests", 0))
    except (KeyError, TypeError, ValueError, AttributeError) as erreur:
        return 2, f"INCONNU : résumé de xcresult illisible ({erreur!r})"
    if passes + rates == 0:
        return 2, (f"INCONNU : aucun test joué ({sautes} sauté(s)) — un filtre -only-testing qui ne vise aucun "
                   "test sort en 0 sans rien jouer. Un filtre par argument, à la forme Cible/Classe[/méthode].")
    if rates or resultat != "Passed":
        return 2, f"INCONNU : xcodebuild sort en 0, son résumé dit {resultat} et {rates} test(s) en échec"
    return 0, f"{passes} passé(s), {sautes} sauté(s)"


#: Un test JOUÉ : passé, tombé, ou tombé comme prévu — pas sauté.
JOUE = {"Passed", "Failed", "Expected Failure"}
CIBLES = {"Unit test bundle", "UI test bundle"}


def chemins_joues(arbre: dict) -> list[tuple[str, ...]]:
    """Le chemin de chaque test joué, dans l'espace de noms des filtres : (cible, suite…, test).

    L'arbre du xcresult range les tests comme `-only-testing:` les nomme : un test
    XCTest ou d'une suite Swift Testing sous sa suite (« PiecesJointesUITests/testX() »),
    un `@Test` libre directement sous sa cible (« lesDeuxMenusSontInscrits() »).
    Lève KeyError, TypeError ou ValueError sur un arbre qui ne se lit pas.
    """
    chemins: list[tuple[str, ...]] = []

    def parcourir(noeud: dict, cible: str | None) -> None:
        if noeud["nodeType"] in CIBLES:
            cible = noeud["name"]
        if noeud["nodeType"] == "Test Case":
            if cible is None:
                raise ValueError(f"test hors de toute cible : {noeud.get('nodeIdentifier')!r}")
            if noeud.get("result") in JOUE:
                chemins.append((cible, *noeud["nodeIdentifier"].removesuffix("()").split("/")))
            return
        for enfant in noeud.get("children", []):
            parcourir(enfant, cible)

    for racine in arbre["testNodes"]:
        parcourir(racine, None)
    return chemins


def filtres(arbre: dict, demandes: list[str]) -> tuple[int, str]:
    """(sortie, ce qui se dit) : chaque filtre a-t-il joué au moins un test ? (#170)

    Un filtre se compare au chemin de chaque test, composant par composant :
    « Cible », « Cible/Classe », « Cible/Classe/methode » (parenthèses ou non).
    """
    try:
        chemins = chemins_joues(arbre)
    except (KeyError, TypeError, ValueError, AttributeError) as erreur:
        return 2, f"INCONNU : arbre des tests de xcresult illisible ({erreur!r})"
    if not demandes:
        return 2, "INCONNU : aucun filtre à vérifier"
    comptes = []
    for demande in demandes:
        parties = tuple(demande.removesuffix("()").split("/"))
        comptes.append((demande, sum(1 for c in chemins if c[:len(parties)] == parties)))
    vides = [d for d, n in comptes if n == 0]
    if vides:
        return 2, (f"INCONNU : {len(vides)} filtre(s) sur {len(demandes)} n'ont joué aucun test — "
                   f"{', '.join(vides)}. Nom mal écrit, ou fichier absent du projet Xcode "
                   "(bash scripts/generer-projet.sh) : les autres filtres ne disent rien de celui-ci.")
    return 0, "chaque filtre a joué — " + ", ".join(f"{d} : {n}" for d, n in comptes)


def lenteurs(journal: str) -> dict[str, int]:
    """Par test : le rang du dernier nouvel essai d'une requête EXPIRÉE (1 ou 2), s'il y en a eu.

    Un nouvel essai sans pas horodaté avant lui, dans son test, compte : son écart ne se
    mesure pas, et une alerte de trop vaut mieux qu'une expiration tue."""
    courant, rangs, avant = "?", {}, None
    for ligne in journal.splitlines():
        if m := DEBUT_TEST.search(ligne):
            courant, avant = f"{m['classe']}/{m['methode']}", None
            continue
        quand = float(h["t"]) if (h := HORODATAGE.search(ligne)) else None
        expire = avant is None or quand is None or quand - avant >= SEUIL_EXPIRATION
        if (m := NOUVEL_ESSAI.search(ligne)) and expire:
            rangs[courant] = max(rangs.get(courant, 0), int(m["rang"]))
        avant = quand if quand is not None else avant
    return rangs


def reprises(journal: str) -> dict[str, list[str]]:
    """Par test : chaque reprise du toucher « jusqu'à l'effet », telle que le test l'a écrite."""
    courant, lues = "?", {}
    for ligne in journal.splitlines():
        if m := DEBUT_TEST.search(ligne):
            courant = f"{m['classe']}/{m['methode']}"
        elif m := REPRISE.search(ligne):
            lues.setdefault(courant, []).append(f"{m['rang']}/{m['plafond']} : {m['quoi'].strip()}")
    return lues


def rendre_reprises(lues: dict[str, list[str]]) -> tuple[list[str], list[str]]:
    """(lignes du résumé en Markdown, annotations GitHub) — chaque reprise se déclare."""
    if not lues:
        return ["Touchers repris : aucun."], []
    resume = ["| Test | Toucher repris (rang/plafond : élément sans effet) |", "|---|---|"]
    annotations = []
    for test, liste in sorted(lues.items()):
        for reprise in liste:
            resume.append(f"| `{test}` | {reprise} |")
            annotations.append(
                f"::warning title=Toucher repris ({test})::{reprise} — un toucher perdu sous charge, "
                "rejoué (#282). Une reprise qui revient sur le même écran est un défaut à chercher.")
    return resume, annotations


def rendre_lenteurs(rangs: dict[str, int]) -> tuple[list[str], list[str]]:
    """(lignes du résumé en Markdown, annotations GitHub)."""
    if not rangs:
        return ["Requêtes d'accessibilité : aucune n'a expiré."], []
    resume = ["| Test | Requêtes d'accessibilité expirées d'affilée (au moins) |", "|---|---|"]
    annotations = []
    for test, rang in sorted(rangs.items()):
        resume.append(f"| `{test}` | {rang}{' ⚠️ au bord de la perte de connexion' if rang >= 2 else ''} |")
        if rang >= 2:
            annotations.append(
                f"::warning title=Requêtes d'accessibilité expirées ({test})::"
                f"{rang} requêtes d'affilée ont expiré (~30 s chacune), une de moins que la perte de "
                "connexion (#50). La cause est dans l'échec, s'il y en a un : un écran trop lourd "
                "à photographier, ou l'app gelée (« main thread busy », #323).")
    return resume, annotations


# ── Autotest ────────────────────────────────────────────────────────────────────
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


def _autotest_filtres() -> int:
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
        obtenu, motif = filtres(arbre, demandes)
        if obtenu != sortie:
            print(f"❌ filtres, {nom} : sortie {obtenu} ({motif})")
            rate += 1
    _, motif = filtres(arbre, ["CoproFirstTests", "CoproFirstUITests/Absente"])
    if "CoproFirstUITests/Absente" not in motif or "CoproFirstTests," in motif:
        print(f"❌ filtres : le motif ne nomme pas le seul filtre vide ({motif})")
        rate += 1
    for nom, illisible in [("sans testNodes", {}), ("test hors cible",
                           {"testNodes": [{"nodeType": "Test Case", "nodeIdentifier": "x()", "result": "Passed"}]}),
                           ("pas un objet", [])]:
        obtenu, motif = filtres(illisible, ["CoproFirstTests"])
        if obtenu != 2:
            print(f"❌ filtres, arbre {nom} : sortie {obtenu} ({motif})")
            rate += 1
    return rate


def autotest() -> int:
    acces = (CIBLE_INTERFACE, "AccesUITests/testSignalerPerduPuisDeclarer()", PERTE)
    affaires = (CIBLE_INTERFACE, "AffairesUITests/testLeFiltreSuiviNeGardeQueSonEtat()", PERTE)
    cas = [
        ("une perte de connexion : relance", _resume(acces), 0,
         ["-only-testing:CoproFirstUITests/AccesUITests/testSignalerPerduPuisDeclarer"]),
        ("deux, au plafond : relance", _resume(acces, affaires), 0, None),
        ("un lancement refusé par le simulateur (#246) : relance",
         _resume((CIBLE_INTERFACE, "ConnexionUITests/testUnSeulToucherSurSeConnecterOuvreLaResidence()", LANCEMENT)),
         0, ["-only-testing:CoproFirstUITests/ConnexionUITests/testUnSeulToucherSurSeConnecterOuvreLaResidence"]),
        ("un lancement expiré (#457) : relance", _resume((CIBLE_INTERFACE, "AffairesUITests/testX()",
         "Failed to launch <app> via Xcode: Timed out while launching application via Xcode.")), 0, None),
        ("une perte et un lancement refusé, au plafond : relance",
         _resume(acces, (CIBLE_INTERFACE, "ConnexionUITests/testX()", LANCEMENT)), 0, None),
        ("trois : refus", _resume(acces, affaires, (CIBLE_INTERFACE, "ResidenceUITests/testX()", PERTE)), 1, []),
        ("une assertion à côté : refus",
         _resume(acces, (CIBLE_INTERFACE, "AccesUITests/testSignalerPerduPuisDeclarer()", "XCTAssertTrue failed")),
         1, []),
        ("un test unitaire : refus", _resume(("CoproFirstTests", "AccesTests/unTest()", PERTE)), 1, []),
        ("rien en échec : refus", _resume(), 1, []),
        ("comptes discordants : INCONNU", _resume(acces, nombre=3), 2, []),
        ("résumé illisible : INCONNU", {"result": "Failed"}, 2, []),
        ("identifiant inattendu : INCONNU", _resume((CIBLE_INTERFACE, "testSansClasse()", PERTE)), 2, []),
    ]
    rate = 0
    for nom, resume, sortie, seuls in cas:
        obtenu, motif, liste = decider(resume)
        if obtenu != sortie or (seuls is not None and liste != seuls):
            print(f"❌ {nom} : sortie {obtenu} ({motif}), {liste}")
            rate += 1
    for passes, rates, resultat, attendu in [(1, 0, "Passed", True), (0, 0, "Passed", False),
                                             (1, 1, "Failed", False), (2, 0, "Passed", False)]:
        verte, motif = relance_verte({"passedTests": passes, "failedTests": rates, "result": resultat}, 1)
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
        obtenu, motif = joues(resume)
        if obtenu != sortie or not motif:
            print(f"❌ joues, {nom} : sortie {obtenu} ({motif})")
            rate += 1
    rate += _autotest_filtres()
    rangs = lenteurs(JOURNAL)
    if rangs != {"AccesUITests/testSignalerPerduPuisDeclarer": 2, "AffairesUITests/testUneCarteOuvreSonDetail": 1}:
        print(f"❌ lenteurs : {rangs}")
        rate += 1
    _, annotations = rendre_lenteurs(rangs)
    if len(annotations) != 1 or "testSignalerPerduPuisDeclarer" not in annotations[0]:
        print(f"❌ une seule annotation attendue, pour deux expirations d'affilée : {annotations}")
        rate += 1
    lues = reprises(JOURNAL)
    if list(lues) != ["BarreLateraleUITests/testLaBarreLateraleListeToutesLesPages"] or len(lues[
            "BarreLateraleUITests/testLaBarreLateraleListeToutesLesPages"]) != 2:
        print(f"❌ reprises : {lues}")
        rate += 1
    if len(rendre_reprises(lues)[1]) != 2 or rendre_reprises({})[1]:
        print("❌ une annotation par reprise, aucune sans reprise")
        rate += 1
    saturee = _resume(("CoproFirstUITests", "BarreLateraleUITests/testLaBarreLateraleListeToutesLesPages()",
                       "Failed to get matching snapshots: Timed out while evaluating UI query."))
    gel = _resume(("CoproFirstUITests", "ConnexionUITests/testUnSeulToucherSurSeConnecterOuvreLaResidence()",
                   "Failed to get matching snapshots: Unable to perform work on main run loop, "
                   "process main thread busy for 30.0s"))
    if decider(saturee)[0] != 0 or decider(gel)[0] != 1:
        print("❌ requête expirée : une relance ; fil de l'app occupé : aucune")
        rate += 1
    print("✅ bilan_tests_ui : autotest" if rate == 0 else f"── {rate} cas en échec")
    return 0 if rate == 0 else 1


def main(argv: list[str]) -> int:
    if argv[1:] == ["--autotest"]:
        return autotest()
    if len(argv) == 3 and argv[1] == "decider":
        try:
            with open(argv[2], encoding="utf-8") as f:
                resume = json.load(f)
        except (OSError, ValueError) as erreur:
            print(f"INCONNU : résumé de xcresult illisible ({erreur})", file=sys.stderr)
            return 2
        sortie, motif, seuls = decider(resume)
        print(motif, file=sys.stderr)
        print("\n".join(seuls))
        return sortie
    if len(argv) == 3 and argv[1] == "joues":
        try:
            with open(argv[2], encoding="utf-8") as f:
                sortie, motif = joues(json.load(f))
        except (OSError, ValueError) as erreur:
            sortie, motif = 2, f"INCONNU : résumé de xcresult illisible ({erreur})"
        print(motif)
        return sortie
    if len(argv) >= 3 and argv[1] == "filtres":
        try:
            with open(argv[2], encoding="utf-8") as f:
                sortie, motif = filtres(json.load(f), argv[3:])
        except (OSError, ValueError) as erreur:
            sortie, motif = 2, f"INCONNU : arbre des tests de xcresult illisible ({erreur})"
        print(motif)
        return sortie
    if len(argv) == 4 and argv[1] == "relance-verte":
        try:
            with open(argv[2], encoding="utf-8") as f:
                verte, motif = relance_verte(json.load(f), int(argv[3]))
        except (OSError, ValueError) as erreur:
            verte, motif = False, f"INCONNU : résumé de la relance illisible ({erreur})"
        print(motif)
        return 0 if verte else 1
    if len(argv) == 4 and argv[1] == "lenteurs":
        with open(argv[2], encoding="utf-8", errors="replace") as f:
            journal = f.read()
        lignes, annotations = rendre_lenteurs(lenteurs(journal))
        lignes_r, annotations_r = rendre_reprises(reprises(journal))
        lignes, annotations = lignes + [""] + lignes_r, annotations + annotations_r
        with open(argv[3], "a", encoding="utf-8") as f:
            f.write("\n".join(lignes) + "\n\n")
        print("\n".join(annotations))
        return 0
    print("usage : bilan_tests_ui.py --autotest | decider <résumé.json> | relance-verte <résumé.json> <n> "
          "| joues <résumé.json> | filtres <arbre.json> <filtre>… | lenteurs <journal> <résumé.md>",
          file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
