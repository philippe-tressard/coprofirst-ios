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
  Et les GELS de l'app (#702) : un pas qui attend l'app (son lancement, son repos, une
  photographie de son arbre) suivi de RIEN pendant `SEUIL_GEL` secondes. Ils se déclarent au
  résumé et en annotation, jamais en relance : un rouge qui suit un gel se lit d'abord comme
  le gel, et un gel qui revient au même écran est un défaut de l'app à chercher.
- `decider <résumé.json> <journal>` — le résumé de `xcresulttool get test-results summary`.
  Une relance n'est permise que si CHAQUE échec est un test d'interface tombé sur
  une cause déclarée dans `CAUSES_RELANCE`, ou sur la suite d'un lancement expiré du test
  joué juste avant, lue au journal (#806), et pas plus de `PLAFOND_TESTS` tests.
  Imprime alors un `-only-testing:` par test (sortie 0) ; sinon le motif du refus
  (sortie 1), et `rejeu_instable.py` juge s'il se rejoue une fois, consigné (#856) ; un résumé
  illisible rend INCONNU (sortie 2), jamais une relance.
- `relance-verte <résumé.json> <n>` — la relance ne compte verte que si son résumé
  dit les n tests rejoués et passés — un `XCTExpectFailure` passé compris (#616).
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
Le jeu de cas vit dans `bilan_tests_ui_autotest.py`, pour que ce juge tienne sous 500 lignes.
"""

from __future__ import annotations

import json
import re
import sys

#: La seule liste des causes qui ouvrent droit à UNE relance — ajouter une cause
#: demande une mesure (un run qui la montre) et son ticket ; son message réel entre dans
#: `MESURES` (bilan_tests_ui_autotest.py), sinon l'autotest rougit (#474). #50 : la perte de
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
    # un gel possible de l'app, que rien ne doit relancer en silence (rejoué, il se consigne : #856).
    "Timed out while evaluating UI query": "photographie de l'arbre d'accessibilité expirée (runner saturé)",
    # #474, run 47339386968 (job 145067159866) : XCTest bloque dans « Check for interrupting
    # elements » et le canal d'accessibilité du RUNNER expire ; les autres tests passent. Seule
    # la phrase mesurée : kAXErrorIPCTimeout ailleurs reste rouge tant qu'un run ne l'a pas montré.
    "Failed to get list of active applications: Accessibility error kAXErrorIPCTimeout":
        "liste des apps actives expirée (canal d'accessibilité du runner)",
    # #474, run 47359916364 (jobs 145140111850, 145185089879) : la synthèse de ⌘N expire, l'app
    # vivante. Au poste, c'est aussi l'effet de la veille (#322) : le résumé la dit à part.
    "Failed to synthesize event: Timed out while synthesizing event":
        "synthèse d'un événement expirée (simulateur du runner)",
    # #580, run 48997981014 (job 150711838234, Échantillon iPad) : le même blocage que #474 dans
    # « Check for interrupting elements », dit par une autre phrase — l'attribut nommé, mesuré tel quel.
    "Failed to get list of active applications: Timed out while fetching attributes "
    "'XC_kAXXCAttributeFocusedApplications'":
        "liste des apps actives expirée (attribut des apps au premier plan, canal d'accessibilité du runner)",
    # #557, run 48788724897 (Interface 3/6) : la capture d'écran expire juste après une attente
    # réussie, l'app vivante ; le même test est vert au poste, à la même tête, sous le système de la CI.
    "Failed to get screenshot: Timed out while requesting screenshot":
        "capture d'écran expirée (runner saturé)",
}
#: L'app jamais lancée : la cause de `CAUSES_RELANCE` dont la suite, ci-dessous, peut dépendre.
LANCEMENT_EXPIRE = "Timed out while launching application via Xcode"
#: #806, run 51766091861 (job 160036846605) : le test qui SUIT un lancement expiré tombe à son tour,
#: xcodebuild signalant un processus disparu. Cause seulement si le test joué juste avant porte
#: `LANCEMENT_EXPIRE` au journal ; seul, ce message reste rouge : aucun run ne l'a montré ainsi.
SUITE_DE_LANCEMENT = re.compile(r"Failed to get launch progress for .*Failed to send signal 19 to process \d+")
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
#: Mesuré le 19/12/2026 sur 13 journaux rouges et 2 verts (#702) : un pas qui attend l'app est
#: suivi du suivant en moins de 5 s sur un runner sain ; les gels vont de 22 à 99 s (lancement,
#: repos après « Se connecter », existence de la feuille Face ID). Aucun sur les journaux verts.
SEUIL_GEL = 20.0
#: Les pas qui attendent une réponse de l'APP : son lancement, son repos, une photographie de son arbre.
PAS_DE_L_APP = re.compile(r"Launch \S+$|Wait for \S+ to idle|Checking existence of|Checking `Expect predicate"
                          r"|Requesting snapshot of accessibility hierarchy")
#: Un pas horodaté et ce qu'il fait.
PAS = re.compile(r"\bt =\s+(?P<t>\d+(?:\.\d+)?)s\s+(?P<quoi>.*?)\s*$")
#: La ligne que `app.toucher(_:jusqua:)` écrit à chaque reprise (CoproFirstUITests/Gestes.swift).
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


def suit_un_lancement_expire(ident: str, texte: str, journal: str) -> str | None:
    """Le nom de la cause si ce message est la suite du lancement expiré du test d'AVANT (#806)."""
    if not SUITE_DE_LANCEMENT.search(texte):
        return None
    debuts = list(DEBUT_TEST.finditer(journal))
    for avant, celui_ci in zip(debuts, debuts[1:]):
        if f"{celui_ci['classe']}/{celui_ci['methode']}()" == ident:
            expire = LANCEMENT_EXPIRE in journal[avant.end():celui_ci.start()]
            return "suite du lancement expiré du test d'avant (simulateur du runner)" if expire else None
    return None


def decider(resume: dict, journal: str = "") -> tuple[int, str, list[str]]:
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
        if cause_declaree(texte) is None and suit_un_lancement_expire(ident, texte, journal) is None:
            return 1, f"{ident} est tombé pour une autre raison : {texte.splitlines()[0][:160]}", []
    if len(tests) > PLAFOND_TESTS:
        return 1, f"{len(tests)} tests tombés (plafond {PLAFOND_TESTS}) : ce n'est plus un accroc du runner", []
    cause = " ; ".join(dict.fromkeys(
        cause_declaree(texte) or suit_un_lancement_expire(ident, texte, journal) for _, ident, texte in lus))
    seuls = [f"-only-testing:{cible}/{ident.removesuffix('()')}" for cible, ident in tests]
    return 0, f"{cause} — {', '.join(i for _, i in tests)}", seuls


def _echecs_attendus(resume: dict) -> int:
    """Les tests passés « en échec attendu » (`XCTExpectFailure`) : xcresulttool les compte
    à part de `passedTests`, et un résumé d'avant ce champ en a zéro (#616)."""
    return int(resume.get("expectedFailures", 0))


def _dont_prevus(prevus: int) -> str:
    """Les échecs attendus dits à part, pour que le compte se compare au xcresult."""
    return f" et {prevus} en échec attendu" if prevus else ""


def relance_verte(resume: dict, attendus: int) -> tuple[bool, str]:
    """La relance est verte si son résumé compte exactement les tests relancés, tous passés.

    Un `-only-testing:` qui ne vise rien sort en 0 sans avoir rien joué : la sortie
    de xcodebuild ne suffit pas à dire vert. Un test à `XCTExpectFailure` passé se compte
    dans `expectedFailures`, pas dans `passedTests` (#616).
    """
    try:
        passes, rates, resultat = int(resume["passedTests"]), int(resume["failedTests"]), resume["result"]
        prevus = _echecs_attendus(resume)
    except (KeyError, TypeError, ValueError) as erreur:
        return False, f"INCONNU : résumé de la relance illisible ({erreur!r})"
    if resultat == "Passed" and rates == 0 and passes + prevus == attendus:
        return True, f"{passes + prevus} test(s) rejoué(s), tous verts{_dont_prevus(prevus)}"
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
        prevus = _echecs_attendus(resume)
        sautes = int(resume.get("skippedTests", 0))
    except (KeyError, TypeError, ValueError, AttributeError) as erreur:
        return 2, f"INCONNU : résumé de xcresult illisible ({erreur!r})"
    if passes + prevus + rates == 0:
        return 2, (f"INCONNU : aucun test joué ({sautes} sauté(s)) — un filtre -only-testing qui ne vise aucun "
                   "test sort en 0 sans rien jouer. Un filtre par argument, à la forme Cible/Classe[/méthode].")
    if rates or resultat != "Passed":
        return 2, f"INCONNU : xcodebuild sort en 0, son résumé dit {resultat} et {rates} test(s) en échec"
    return 0, f"{passes} passé(s){_dont_prevus(prevus)}, {sautes} sauté(s)"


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


def gels(journal: str) -> dict[str, list[str]]:
    """Par test : chaque gel de l'app, « <durée> s après « <pas> » » (`SEUIL_GEL`, #702)."""
    courant, lus, avant = "?", {}, None
    for ligne in journal.splitlines():
        if m := DEBUT_TEST.search(ligne):
            courant, avant = f"{m['classe']}/{m['methode']}", None
            continue
        if not (m := PAS.search(ligne)):
            continue
        quand = float(m["t"])
        # Une requête qui expire et se réessaie, « (retry N) », est déjà dite par `lenteurs`.
        if avant and quand - avant[0] >= SEUIL_GEL and PAS_DE_L_APP.search(avant[1]) \
                and not NOUVEL_ESSAI.search(ligne):
            lus.setdefault(courant, []).append(f"{quand - avant[0]:.0f} s après « {avant[1][:70]} »")
        avant = (quand, m["quoi"])
    return lus


def rendre_gels(lus: dict[str, list[str]]) -> tuple[list[str], list[str]]:
    """(lignes du résumé en Markdown, annotations GitHub) — chaque gel se déclare, aucun ne relance."""
    if not lus:
        return ["Gels de l'app : aucun."], []
    resume = ["| Test | Gel de l'app (sans réponse pendant) |", "|---|---|"]
    annotations = []
    for test, liste in sorted(lus.items()):
        for gel in liste:
            resume.append(f"| `{test}` | {gel} |")
            annotations.append(
                f"::warning title=App gelée ({test})::{gel} — l'app ou le runner ne répondait plus (#702). "
                "Un rouge qui suit se lit d'abord comme ce gel ; un gel qui revient au même écran est un "
                "défaut de l'app à chercher, jamais une relance.")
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


def autotest() -> int:
    """Le jeu de cas vit à part (`bilan_tests_ui_autotest.py`, #474) ; il reçoit ce juge-ci,
    chargé par son chemin : sous `python3 -I`, le dossier du script n'est pas dans `sys.path`."""
    import importlib.util
    from pathlib import Path

    spec = importlib.util.spec_from_file_location("bilan_autotest", Path(__file__).with_name("bilan_tests_ui_autotest.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.autotest(sys.modules[__name__])


def main(argv: list[str]) -> int:
    if argv[1:] == ["--autotest"]:
        return autotest()
    if len(argv) == 4 and argv[1] == "decider":
        try:
            with open(argv[2], encoding="utf-8") as f:
                resume = json.load(f)
            with open(argv[3], encoding="utf-8", errors="replace") as f:
                journal = f.read()
        except (OSError, ValueError) as erreur:
            print(f"INCONNU : résumé de xcresult ou journal illisible ({erreur})", file=sys.stderr)
            return 2
        sortie, motif, seuls = decider(resume, journal)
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
        lignes_g, annotations_g = rendre_gels(gels(journal))
        lignes = lignes + [""] + lignes_r + [""] + lignes_g
        annotations = annotations + annotations_r + annotations_g
        with open(argv[3], "a", encoding="utf-8") as f:
            f.write("\n".join(lignes) + "\n\n")
        print("\n".join(annotations))
        return 0
    print("usage : bilan_tests_ui.py --autotest | decider <résumé.json> <journal> | relance-verte <résumé.json> <n> "
          "| joues <résumé.json> | filtres <arbre.json> <filtre>… | lenteurs <journal> <résumé.md>",
          file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
