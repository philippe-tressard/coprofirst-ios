# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Un onglet se touche JUSQU'À SON EFFET, `toucher(_:jusqua:)` (#183, #334).

Nu, un toucher d'onglet perdu sous charge laisse la page d'avant, sans reprise : le test
rougit 30 s plus loin, sur l'assertion suivante (PR #332, job 137398553134). Ce juge lit
l'appel ENTIER — swift-format le coupe parfois sur plusieurs lignes — et refuse un
`toucher(…)` sans `jusqua:` dont le premier argument désigne un onglet :

- un identifiant d'accessibilité dont un segment est `onglet` ou `onglets`, quel que soit
  son préfixe et l'outil qui le cherche (`elementAcces("onglet.badges")`,
  `el(app, "residence.sommaire.onglet.carnet")`, `"communaute.onglet.annonces"`) ;
- une variable dont le nom commence par `onglet` (`onglet`, `onglets`, `ongletCarnet`) :
  c'est la convention qui rend lisible un onglet trouvé par son LIBELLÉ.

Il refuse aussi (#340) un `tap()` DIRECT sur un onglet — ni attente qu'il soit immobile, ni
reprise —, et un `toucherAuDessin(…)` sur un onglet : le point commun d'un onglet est
`app.toucherLOnglet(_:jusqua:)` (GestesOnglets.swift), ou `app.toucher(_:jusqua:)`.

Hors de sa vue, et dit : un onglet trouvé par son libellé en ligne
(`app.buttons["Carnet d’entretien"]`) ou rangé dans une variable nommée autrement. Un texte ne
dit pas qu'un libellé est un onglet ; la convention de nom le dit — `onglet…` pour la variable.

Un appel qui ne se ferme pas (parenthèses déséquilibrées) n'est pas lu : il est refusé,
INCONNU, jamais admis.

Il tient de même les touchers qui ont leur POINT COMMUN, nommés dans `POINTS_COMMUNS` par le
motif entier de leur identifiant : ✏️ d'une affaire (#400 : nu, perdu sous charge, il laissait
le détail sans feuille, main 1c47c05) et le × d'un prestataire (#390 : la ligne et la feuille
restées, main 67be1cd), puis une entrée de la barre latérale, une catégorie d'affaire et
« Retirer cet avis » (#390 : trois touchers perdus sous charge, l'effet jamais lu). Pour eux, une variable qui REÇOIT l'identifiant (`let retirer =
app.elementAcces("modifier.prestataire.2.retirer")`) est jugée comme lui : c'est par elle que
le rouge de #390 passait. « ⭐ Noter » se touche jusqu'à sa feuille (#699), une carte du Fil, d'un
dossier ou d'une annonce jusqu'à sa fiche, une alerte à choisir jusqu'au compte du bouton,
« Se connecter » jusqu'à la confirmation de l'hôte, un bouton qui ouvre une feuille jusqu'à ce qu'elle
montre et « Tout marquer lu » jusqu'à sa disparition (#788). Une pastille qui BASCULE (`BASCULES` : le choix des périmètres, #681)
se touche par `app.retenir`, et `jusqua:` ne l'excuse pas : rejouée sur un effet lent, elle se défait.
« Tout sélectionner » des notifications de même (#708) : il devient « Tout désélectionner », et se
touche par `app.basculerAuLibelle`.
Le menu « Ajouter un prestataire » de même (#685) : rejoué, il se referme ; son choix passe par
`app.choisir`. L'« Enregistrer » d'une feuille d'accès se touche jusqu'à son effet (#685).

Il refuse enfin (#458) le détail d'une affaire ouvert par un toucher NU — `toucher(carte)` ou
`carte.tap()`, puis `attendreDetailAffaire(…)` : un toucher perdu sous charge laissait le fil, et
le test rougissait 30 s plus loin, puis sur chaque geste suivant (main be4a5ad). Le point commun
est `app.ouvrirAffaire(carte, numero:)`, qui touche jusqu'au numéro du détail. Hors de sa vue, et
dit : une attente du détail qui ne suit pas DIRECTEMENT le toucher.

Il refuse de même (#532) une aide `ouvrir…` qui FINIT par un geste nu — toucher sans `jusqua:`,
`tap()` direct, toucher au dessin —, un `return <nom>` final et les constats (`XCTAssert…`) qui le
suivent mis à part : son nom promet une page ouverte, et l'appelant lit aussitôt cette page. Un
constat de l'effet ne rejoue pas un toucher perdu : `ouvrirLaFiche` (AdminUITests) touchait la ligne
nu, puis attendait la fiche (#534). Nu, le toucher de la carte d'un avis s'est perdu
sous charge dans `ouvrirLAvis` : la liste est restée, et l'en-tête de l'avis a manqué 30 s plus
loin (PR #529, run 48108099807). Hors de sa vue, et dit : une ouverture nommée autrement — la
convention de nom `ouvrir…` la rend visible, comme `onglet…` un onglet — et un geste nu final
DANS un bloc (`if … { app.toucher(x) }`) : seule la fin du corps se lit.

Il tient aussi la BARRE DU BAS (#478) : un toucher dont l'élément est cherché dans `tabBars`,
en ligne (`app.tabBars.buttons["Résidence"]`) ou par une variable qui l'a reçue (`let barre =
app.tabBars.firstMatch`, puis `barre.buttons["Accès"]`). Nu, celui de « Accès » s'est perdu sur
un simulateur froid, premier test du lot, et la page d'avant est restée (main 2934e91, run
46680666897).

Il refuse enfin (#589) une touche du clavier matériel NUE, `typeKey(…)` : envoyée une fois,
⌘N s'est perdu sous charge sur l'échantillon iPad, quatre fois, et rien ne la rejouait. Le point
commun est `app.toucheClavier(_:jusqua:)` (AttenteClavier.swift), seul fichier où `typeKey` s'écrit.

Exceptions DÉCLARÉES (`EXCEPTIONS`) : un toucher qui n'est pas idempotent — ouvrir un menu,
qu'une reprise refermerait — reste nu, avec sa raison ; une exception qui ne sert plus
est refusée.

Sortie : 0 conforme, 1 refus (chaque appel fautif à sa ligne). `--autotest` prouve que le
juge refuse et laisse passer.
"""

from __future__ import annotations

import contextlib
import io
import pathlib
import re
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from touchers_tables import BASCULES, EXCEPTIONS, POINTS_COMMUNS  # noqa: E402  (après le chemin)

#: Le point commun d'une ouverture de détail (#458), conseillé à un toucher nu suivi de l'attente.
OUVRIR_AFFAIRE = "app.ouvrirAffaire(carte, numero:) (AttenteDetailAffaire.swift, #458)"
#: L'attente du détail chargé d'une affaire.
ATTENTE_DETAIL = re.compile(r"(?<![\w])attendreDetailAffaire\s*\(")
#: Une touche du clavier matériel (#589), et le seul fichier où elle s'écrit nue : son point commun.
TOUCHE = re.compile(r"(?<![\w])typeKey\s*\(")
TOUCHE_CHEZ = "CoproFirstUITests/AttenteClavier.swift"
TOUCHE_JUSQUA = "app.toucheClavier(touche, modificateurs, jusqua: effet) (AttenteClavier.swift, #589)"
#: Un `tap()` direct qui finit le texte lu.
TAP_FINAL = re.compile(r"\.tap\(\)\s*$")
#: Le conseil à une aide `ouvrir…` qui finit par un geste nu (#532).
OUVRIR_JUSQUA = "app.toucher(élément, jusqua: ce que montre la page ouverte) (#532)"
#: Une aide d'ouverture, par son nom.
AIDE_OUVRIR = re.compile(r"(?<![\w])func\s+(ouvrir\w*)\s*(?:<[^>{]*>\s*)?\(")
#: Le `return <nom>` qui finit une aide (`return app`).
RETOUR_FINAL = re.compile(r"\n\s*return\s+\w+\s*$")
#: Un constat (`XCTAssert…(`) en début d'instruction : il lit la page, il ne l'ouvre pas (#534).
CONSTAT = re.compile(r"(?:^|\n)[ \t]*XCTAssert\w*\s*\(")
#: Un geste DANS un constat : une aide `ouvrir…` ou un toucher en argument.
GESTE_DANS_CONSTAT = re.compile(r"\.(?:ouvrir|toucher)\w*\s*\(")
#: `let x = …` ou `var x = …`, jusqu'à la fin de la ligne.
LIAISON = re.compile(r"\b(?:let|var)\s+(\w+)\s*=\s*([^\n]*)")

APPEL = re.compile(r"(?<![\w])toucher\s*\(")
#: Un toucher au dessin, sans attente d'effet : jamais sur un onglet (#340).
APPEL_DESSIN = re.compile(r"(?<![\w])toucherAuDessin\s*\(")
#: Un `tap()` direct : son receveur est ce qui précède, sur la même ligne, depuis le début
#: de l'expression (#340).
TAP = re.compile(r"(?:^|[\s=(,])([\w.]+(?:\([^\n]*?\))?(?:\.[\w]+)*)\.tap\(\)", re.MULTILINE)
#: La barre du bas : ses entrées sont les pages de l'app (#478).
BARRE_DU_BAS = re.compile(r"\btabBars\b")
#: Le nom qui ouvre une expression (`barre` dans `barre.buttons["Accès"]`).
RACINE = re.compile(r"\s*(\w+)")
SEGMENT_ONGLET = re.compile(r"(?:^|\.)onglets?(?:\.|$)")
VARIABLE_ONGLET = re.compile(r"^onglet\w*$")
LITTERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')


def sans_commentaires(texte: str) -> str:
    """Le texte, commentaires `//` remplacés par des espaces (lignes et positions gardées)."""
    sortie = []
    for ligne in texte.split("\n"):
        dans_chaine, i = False, 0
        while i < len(ligne):
            c = ligne[i]
            if dans_chaine and c == "\\":
                i += 2
                continue
            if c == '"':
                dans_chaine = not dans_chaine
            elif not dans_chaine and ligne.startswith("//", i):
                ligne = ligne[:i] + " " * (len(ligne) - i)
                break
            i += 1
        sortie.append(ligne)
    return "\n".join(sortie)


def arguments(texte: str, debut: int) -> list[str] | None:
    """Les arguments de l'appel dont la parenthèse ouvrante est à `debut`, coupés aux
    virgules de premier niveau ; None si l'appel ne se ferme pas."""
    lu = appel_lu(texte, debut)
    return lu[0] if lu else None


def appel_lu(texte: str, debut: int) -> tuple[list[str], int] | None:
    """`arguments`, et la position qui suit la parenthèse fermante ; None si l'appel ne se ferme pas."""
    profondeur, dans_chaine, i, courant, parts = 0, False, debut, [], []
    while i < len(texte):
        c = texte[i]
        if dans_chaine:
            courant.append(c)
            if c == "\\" and i + 1 < len(texte):
                courant.append(texte[i + 1])
                i += 1
            elif c == '"':
                dans_chaine = False
        elif c == '"':
            dans_chaine = True
            courant.append(c)
        elif c in "([":
            profondeur += 1
            if profondeur > 1:
                courant.append(c)
        elif c in ")]":
            profondeur -= 1
            if profondeur == 0:
                parts.append("".join(courant))
                return [" ".join(p.split()) for p in parts], i + 1
            courant.append(c)
        elif c == "," and profondeur == 1:
            parts.append("".join(courant))
            courant = []
        else:
            courant.append(c)
        i += 1
    return None


def point_commun(argument: str, liees: dict[str, str] | None = None) -> str | None:
    """Le motif de POINTS_COMMUNS que l'argument désigne — par un littéral, ou par une variable
    qui a reçu ce littéral (`liees`) —, ou None."""
    for m in LITTERAL.finditer(argument):
        motif = next((k for k in POINTS_COMMUNS if re.fullmatch(k, m.group(1))), None)
        if motif:
            return motif
    return (liees or {}).get(argument.strip())


def liaisons(texte: str) -> dict[str, str]:
    """Les variables du fichier qui reçoivent un identifiant de POINTS_COMMUNS → son motif."""
    return {m.group(1): motif for m in LIAISON.finditer(texte) if (motif := point_commun(m.group(2)))}


def barres_du_bas(texte: str) -> set[str]:
    """Les variables du fichier qui reçoivent la barre du bas, ou une de ses entrées."""
    return {m.group(1) for m in LIAISON.finditer(texte) if BARRE_DU_BAS.search(m.group(2))}


def designe_un_onglet(argument: str, liees: dict[str, str] | None = None, barres: set[str] | None = None) -> bool:
    """Un onglet, une entrée de la barre du bas, ou un toucher qui a son point commun
    (`POINTS_COMMUNS`) : tous se touchent jusqu'à leur effet."""
    if VARIABLE_ONGLET.match(argument) or point_commun(argument, liees):
        return True
    racine = RACINE.match(argument)
    if BARRE_DU_BAS.search(argument) or (racine and racine.group(1) in (barres or set())):
        return True
    return any(SEGMENT_ONGLET.search(m.group(1)) for m in LITTERAL.finditer(argument))


def nus(chemin: str, texte: str) -> list[tuple[int, str, str | None]]:
    """Les touchers d'onglet sans `jusqua:` : (ligne, appel normalisé, motif du point commun ou None)."""
    propre = sans_commentaires(texte)
    liees, barres = liaisons(propre), barres_du_bas(propre)
    trouves = []
    for m in APPEL.finditer(propre):
        if propre[max(0, m.start() - 5) : m.start()] == "func ":
            continue
        args = arguments(propre, m.end() - 1)
        if args is None:
            ligne = propre.count("\n", 0, m.start()) + 1
            trouves.append((ligne, "INCONNU : appel illisible, parenthèses déséquilibrées", None))
            continue
        if any(a.startswith("jusqua:") for a in args[1:]) and point_commun(args[0], liees) not in BASCULES:
            continue
        if designe_un_onglet(args[0], liees, barres):
            appel = " ".join(propre[m.start() : propre.index("(", m.start())].split())
            prefixe = propre[: m.start()]
            objet = re.search(r"([\w.]*\.)$", prefixe)
            nom = (objet.group(1) if objet else "") + appel
            trouves.append((propre.count("\n", 0, m.start()) + 1, f"{nom}({', '.join(args)})", point_commun(args[0], liees)))
    for m in APPEL_DESSIN.finditer(propre):
        args = arguments(propre, m.end() - 1)
        if args and designe_un_onglet(args[0], liees, barres):
            trouves.append((propre.count("\n", 0, m.start()) + 1, f"toucherAuDessin({args[0]})", point_commun(args[0], liees)))
    for m in TAP.finditer(propre):
        receveur = m.group(1)
        if designe_un_onglet(receveur, liees, barres):
            trouves.append((propre.count("\n", 0, m.start(1)) + 1, f"{receveur}.tap()", point_commun(receveur, liees)))
    if chemin != TOUCHE_CHEZ:
        trouves += [(propre.count("\n", 0, m.start()) + 1, "typeKey(…)", TOUCHE_JUSQUA) for m in TOUCHE.finditer(propre)]
    trouves += ouvertures_nues(propre) + aides_ouvrir_nues(propre)
    return sorted(trouves)


def finit_par_un_geste_nu(avant: str) -> bool:
    """Le texte (sans blancs finaux) FINIT-il par un toucher sans `jusqua:`, un toucher au dessin
    ou un `tap()` direct ?"""
    if TAP_FINAL.search(avant):
        return True
    appels = sorted([*APPEL.finditer(avant), *APPEL_DESSIN.finditer(avant)], key=lambda a: a.start())
    if not appels:
        return False
    lu = appel_lu(avant, appels[-1].end() - 1)
    return bool(lu) and lu[1] == len(avant) and not any(a.startswith("jusqua:") for a in lu[0][1:])


def ouvertures_nues(propre: str) -> list[tuple[int, str, str | None]]:
    """Les attentes du détail d'une affaire dont l'instruction qui PRÉCÈDE est un toucher nu
    (sans `jusqua:`), un toucher au dessin ou un `tap()` direct (#458)."""
    trouves = []
    for m in ATTENTE_DETAIL.finditer(propre):
        if propre[max(0, m.start() - 5) : m.start()] == "func ":
            continue
        if finit_par_un_geste_nu(propre[: propre.rfind("\n", 0, m.start()) + 1].rstrip()):
            ligne = propre.count("\n", 0, m.start()) + 1
            trouves.append((ligne, "détail ouvert par un toucher nu", OUVRIR_AFFAIRE))
    return trouves


def corps(propre: str, debut: int) -> tuple[int, int] | None:
    """Les bornes (après `{`, sur `}`) du premier bloc ouvert à partir de `debut`, chaînes sautées ;
    None s'il ne se ferme pas."""
    ouvrante = propre.find("{", debut)
    profondeur, dans_chaine, i = 0, False, ouvrante
    while 0 <= i < len(propre):
        c = propre[i]
        if dans_chaine:
            dans_chaine = c == "\\" or c != '"'
            i += 2 if c == "\\" else 1
            continue
        if c == '"':
            dans_chaine = True
        elif c == "{":
            profondeur += 1
        elif c == "}":
            profondeur -= 1
            if profondeur == 0:
                return ouvrante + 1, i
        i += 1
    return None


def dernier_geste(corps_aide: str) -> str:
    """Le corps d'une aide jusqu'à son dernier geste : sans le `return <nom>` final ni les constats
    (`XCTAssert…`) qui le suivent — un geste nu suivi de l'attente de son effet reste nu (#534)."""
    texte = RETOUR_FINAL.sub("", corps_aide.rstrip()).rstrip()
    while constats := list(CONSTAT.finditer(texte)):
        lu = appel_lu(texte, constats[-1].end() - 1)
        if not lu or texte[lu[1]:].strip() or GESTE_DANS_CONSTAT.search(texte[constats[-1].start() :]):
            break  # un constat qui ouvre lui-même (`XCTAssertTrue(app.ouvrirAffaire(…))`) est un geste
        texte = texte[: constats[-1].start()].rstrip()
    return texte


def aides_ouvrir_nues(propre: str) -> list[tuple[int, str, str | None]]:
    """Les aides `ouvrir…` dont le DERNIER geste, `return <nom>` et constats finaux mis à part, est nu
    (#532, #534).
    Une aide illisible (paramètres ou corps qui ne se ferment pas) est refusée, INCONNU."""
    trouves = []
    for m in AIDE_OUVRIR.finditer(propre):
        ligne = propre.count("\n", 0, m.start()) + 1
        lu = appel_lu(propre, m.end() - 1)
        bornes = corps(propre, lu[1]) if lu else None
        if bornes is None:
            trouves.append((ligne, "INCONNU : aide ouvrir… illisible, parenthèses ou accolades déséquilibrées", None))
            continue
        if finit_par_un_geste_nu(dernier_geste(propre[bornes[0] : bornes[1]])):
            trouves.append((ligne, f"{m.group(1)}() finit par un geste nu", OUVRIR_JUSQUA))
    return trouves


def juger(racine: pathlib.Path, fichiers: list[str]) -> int:
    fautes, servies = 0, set()
    for f in fichiers:
        for ligne, appel, motif in nus(f, (racine / f).read_text(encoding="utf-8")):
            if (f, appel) in EXCEPTIONS:
                servies.add((f, appel))
                continue
            conseil = (POINTS_COMMUNS.get(motif, motif) if motif else
                       "app.toucherLOnglet(onglet) ou app.toucher(onglet, jusqua: effet) (#183, #334, #340, #478)")
            print(f"❌ {f}:{ligne} : {appel} — {conseil}")
            fautes += 1
    for f, appel in sorted(set(EXCEPTIONS) - servies):
        if f in fichiers:
            print(f"❌ exception de {f} sans emploi : « {appel} » — la retirer de EXCEPTIONS")
            fautes += 1
    return 1 if fautes else 0


def autotest() -> int:
    refuses = {
        "identifiant": 'app.toucher(app.elementAcces("onglet.badges"))',
        "préfixe": 'app.toucher(app.elementAcces("residence.sommaire.onglet.carnet"))',
        "autre outil": 'app.toucher(el(app, "communaute.onglet.annonces"))',
        "variable": "app.toucher(onglet)",
        "variable au pluriel": "app.toucher(onglets)",
        "plusieurs lignes": 'app.toucher(\n    app.elementAcces("site.onglet.\\(id)"))',
        "essais sans effet": "app.toucher(ongletCarnet, essais: 3)",
        "sans objet": "toucher(onglet)",
        "appel illisible": "app.toucher(carte",
        "tap direct": "onglet.tap()",
        "touche nue (#589)": 'app.typeKey("n", modifierFlags: .command)',
        "touche nue sur plusieurs lignes": "app.typeKey(\n    XCUIKeyboardKey.return, modifierFlags: [])",
        "tap direct, identifiant": '        app.elementAcces("onglet.badges").tap()',
        "tap direct, autre outil": '    el(app, "communaute.onglet.idees").tap()',
        "tap direct, variable": "ongletReporting.tap()",
        "au dessin": "app.toucherAuDessin(onglet)",
        "ouverture nue": 'app.toucher(app.elementAcces("affaire.modifier"))',
        "ouverture, tap direct": 'app.elementAcces("affaire.modifier").tap()',
        "× d'un prestataire nu": 'app.toucher(app.elementAcces("modifier.prestataire.12.retirer"))',
        "× par une variable": 'let retirer = app.elementAcces("modifier.prestataire.2.retirer")\napp.toucher(retirer)',
        "× par une variable, tap direct": 'let x = app.elementAcces("modifier.prestataire.2.retirer")\nx.tap()',
        "× interpolé nu": 'app.toucher(app.elementAcces("modifier.prestataire.\\(id).retirer"))',
        "ouverture par une variable": 'let modifier = app.elementAcces("affaire.modifier")\napp.toucher(modifier)',
        "entrée de la barre nue": 'app.toucher(app.elementAcces("barre.mes-demandes"))',
        "catégorie nue": 'let panne = el(app, "nouvelle.categorie.panne")\napp.toucher(panne)',
        "catégorie interpolée nue": 'app.toucher(el(app, "nouvelle.categorie.\\(code)"))',
        "pastille qui bascule, nue": 'let toit = app.elementAcces("a.perimetre.bat_a/toit")\napp.toucher(toit)',
        "pastille qui bascule, jusqu'à un effet": 'app.toucher(app.elementAcces("a.perimetre.bat_a"), jusqua: t)',
        "pastille qui bascule, tap direct": 'app.elementAcces("a.perimetre.bat_a").tap()',
        "pastille interpolée nue": 'app.toucher(app.elementAcces("a.perimetre.\\(code)"))',
        "retrait d'un avis nu": 'app.toucher(app.elementAcces("avis.9.retirer"), essais: Self.loin)',
        "menu d'ajout nu (#685)": 'let a = app.elementAcces("modifier.prestataires.ajouter")\napp.toucher(a)',
        "menu d'ajout jusqu'à un effet": 'app.toucher(app.elementAcces("modifier.prestataires.ajouter"), jusqua: c)',
        "enregistrer d'accès nu": 'app.toucher(app.elementAcces("acces.feuille.enregistrer"))',
        "noter nu (#699)": 'app.toucher(app.elementAcces("prestataire.1.noter"), essais: Self.loin)',
        "mode du reporting nu (#744)": 'app.toucher(app.elementAcces("reporting.mode.renouvellements"))',
        "carte du Fil nue (#788)": 'let c = app.buttons["fil.ticket_ouvert:41"]\napp.toucher(c)',
        "carte d'un dossier nue (#788)": 'app.toucher(app.elementAcces("affaires.carte.A-0041"))',
        "tout marquer lu nu (#788)": 'let tout = el(app, "notifications.toutMarquerLu")\napp.toucher(tout)',
        "se connecter au dessin (#788)": 'let valider = app.buttons["connexion.valider"]\napp.toucherAuDessin(valider)',
        "alerte choisie nue (#788)": 'let ligne = el(app, "notification.\\(id)")\napp.toucher(ligne)',
        "feuille ouverte nue, par une variable (#788)": 'let m = app.elementAcces("profil.modifierIdentite")\napp.toucher(m)',
        "feuille ouverte nue (#788)": 'app.toucher(el(app, "affaires.nouvelle"))',
        "feuille d'un avis, essais seuls (#788)": 'app.toucher(app.elementAcces("avis.9.modifier"), essais: Self.loin)',
        "feuille ouverte par un tap (#788)": 'let p = app.buttons["pastille.residence"]\np.tap()',
        "détail ouvert nu": 'app.toucher(carte)\nXCTAssertTrue(app.attendreDetailAffaire("A-0041"))',
        "détail ouvert par un tap": 'carte.tap()\n\n    XCTAssertTrue(app.attendreDetailAffaire("A-0031"), "x")',
        "détail ouvert au dessin": 'app.toucherAuDessin(carte)\nXCTAssertTrue(app.attendreDetailAffaire("A-1"))',
        "barre du bas en ligne": 'app.toucher(app.tabBars.buttons["Résidence"])',
        "barre du bas par une variable": 'let barre = app.tabBars.firstMatch\napp.toucher(barre.buttons["Accès"])',
        "barre du bas, entrée en variable": 'let admin = app.tabBars.buttons["Admin"]\napp.toucher(admin)',
        "barre du bas, tap direct": 'let barre = app.tabBars.firstMatch\nbarre.buttons.element(boundBy: 2).tap()',
        "détail ouvert, toucher sur deux lignes": 'app.toucher(\n    carte, essais: 3)\nXCTAssertTrue(app.attendreDetailAffaire("A-1"))',
        "aide ouvrir nue": 'private func ouvrirLAvis(_ app: XCUIApplication, question: String) {\n    app.toucher(carte)\n}',
        "aide ouvrir, tap direct": "func ouvrirLaFiche() {\n    ligne.tap()\n}",
        "aide ouvrir au dessin": "func ouvrirX() {\n    app.toucherAuDessin(carte)\n  }",
        "aide ouvrir nue, return final": "func ouvrirX() -> XCUIApplication {\n    app.toucher(\n      c, essais: 3)\n    return app\n}",
        "aide ouvrir générique": "func ouvrirX<T: Equatable>(_ t: T) {\n    app.toucher(carte)\n}",
        "aide ouvrir illisible": "func ouvrirX() {\n    app.toucher(carte, jusqua: e)\n",
        "aide ouvrir nue, puis constat": 'func ouvrirLaFiche() {\n    ligne.tap()\n    XCTAssertTrue(app.elementAcces("admin.fiche.fermer").apparait(), "la fiche")\n}',
        "aide ouvrir nue, constats sur deux lignes": 'func ouvrirX() -> XCUIApplication {\n    app.toucher(c)\n    XCTAssertTrue(\n      e.apparait(), "x)")\n    XCTAssert(f.exists)\n    return app\n}',
    }
    admis = {
        "effet": 'app.toucher(app.elementAcces("onglet.x"), jusqua: carte)',
        "effet à la ligne": "app.toucher(\n    onglet,\n    jusqua: app.elementAcces(\"y\"))",
        "onglet dans l'effet seul": 'app.toucher(plus, jusqua: app.elementAcces("onglet.reporting"))',
        "commentaire": "// app.toucher(onglet)",
        "commentaire en fin": 'app.toucher(carte)  // puis app.toucher(onglet)',
        "pas un onglet": 'app.toucher(app.elementAcces("residence.syndic"))',
        "entrée de la barre jusqu'à son effet": 'app.toucher(app.elementAcces("barre.faq"), jusqua: titre)',
        "catégorie jusqu'à son effet": 'let p = el(app, "nouvelle.categorie.panne")\napp.toucher(p, jusqua: retenue)',
        "retrait d'un avis jusqu'à son effet": 'app.toucher(app.elementAcces("avis.9.retirer"), jusqua: c, essais: 3)',
        "lieu du périmètre, pas une pastille": 'app.toucher(app.elementAcces("a.perimetre.lieu"))',
        "pastille par son point commun": 'app.retenir(app.elementAcces("a.perimetre.bat_a"))',
        "menu d'ajout par son point commun": 'let a = app.elementAcces("modifier.prestataires.ajouter")\napp.choisir(c, dans: a, jusqua: l)',
        "enregistrer d'accès jusqu'à son effet": 'app.toucher(app.elementAcces("acces.feuille.enregistrer"), jusqua: v)',
        "noter jusqu'à la feuille (#699)": 'app.toucher(app.elementAcces("contrat.3.noter"), jusqua: e)',
        "mode du reporting jusqu'à son effet (#744)": 'app.toucher(app.elementAcces("reporting.mode.suivi"), jusqua: e)',
        "carte du Fil jusqu'à sa fiche (#788)": 'app.toucher(app.buttons["fil.document:7"], jusqua: titre)',
        "se connecter jusqu'à la confirmation (#788)": 'app.toucher(app.buttons["connexion.valider"], jusqua: feuille)',
        "tout marquer lu jusqu'à sa disparition (#788)": 'let t = el(app, "notifications.toutMarquerLu")\napp.toucherJusquaDisparition(t)',
        "feuille jusqu'à ce qu'elle montre (#788)": 'let s = app.elementAcces("affaire.suite")\napp.toucher(s, jusqua: texte)',
        "menu qui mène à une feuille, pas son bouton (#788)": 'app.toucher(app.elementAcces("message.geste.modifier"))',
        "mot voisin": 'app.toucher(app.elementAcces("ongletsx.y"))',
        "déclaration": "func toucher(_ onglet: XCUIElement)",
        "point commun": 'app.toucherLOnglet(app.elementAcces("onglet.badges"))',
        "tap d'autre chose": 'app.elementAcces("cs.annuaire.conseil.0").tap()',
        "au dessin d'autre chose": "app.toucherAuDessin(carte)",
        "ouverture jusqu'à son effet": 'toucher(elementAcces("affaire.modifier"), jusqua: buttons["modifier.enregistrer"])',
        "ouverture lue sans toucher": 'XCTAssertTrue(app.elementAcces("affaire.modifier").exists)',
        "identifiant voisin": 'app.toucher(app.elementAcces("affaire.modifier.x"))',
        "× jusqu'à son effet": 'let r = app.elementAcces("modifier.prestataire.2.retirer")\napp.toucher(r, jusqua: actif)',
        "× lu sans toucher": 'let r = app.elementAcces("modifier.prestataire.2.retirer")\nXCTAssertTrue(r.exists)',
        "variable d'autre chose": 'let r = app.elementAcces("modifier.prestataire.2")\napp.toucher(r)',
        "même nom, autre fichier": "app.toucher(retirer)",
        "détail par son point commun": 'XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))',
        "détail jusqu'à son effet": 'toucher(carte, jusqua: numeroDuDetail(numero))\nreturn attendreDetailAffaire(numero)',
        "détail ouvert par un lien": 'let app = lancer()\nXCTAssertTrue(app.attendreDetailAffaire("A-0041"))',
        "détail après un autre geste": 'app.toucher(carte)\nXCTAssertTrue(x.exists)\nXCTAssertTrue(app.attendreDetailAffaire("A-1"))',
        "barre du bas jusqu'à son effet": 'let barre = app.tabBars.firstMatch\napp.toucher(barre.buttons["A"], jusqua: t)',
        "barre du bas lue": 'let barre = app.tabBars.firstMatch\nXCTAssertTrue(barre.buttons["Accès"].exists)',
        "barre voisine, sans tabBars": 'let barre = app.navigationBars.firstMatch\napp.toucher(barre.buttons["OK"])',
        "déclaration du détail": "func attendreDetailAffaire(_ numero: String) -> Bool {",
        "aide ouvrir jusqu'à son effet": "func ouvrirLAvis() {\n    app.toucher(carte, jusqua: titre)\n}",
        "aide ouvrir, constat qui ouvre": 'func ouvrirX() {\n    app.toucher(a)\n    XCTAssertTrue(app.ouvrirAffaire(c, numero: "A-1"))\n}',
        "aide ouvrir jusqu'à son effet, puis constat": "func ouvrirX() {\n    app.toucher(l, jusqua: e)\n    XCTAssertTrue(e.exists)\n}",
        "aide ouvrir, constat après un geste nu intermédiaire suivi d'une aide": "func ouvrirX() {\n    app.toucher(a)\n    app.ouvrirDansPlus(\"P\", jusqua: t)\n    XCTAssertTrue(t.exists)\n}",
        "aide ouvrir par une autre aide": 'func ouvrirP() -> XCUIApplication {\n    app.ouvrirDansPlus("P", jusqua: t)\n    return app\n}',
        "aide ouvrir, accolade en chaîne": 'func ouvrirX() {\n    let s = "}\\""\n    app.toucher(c, jusqua: e)\n}',
        "aide ouvrir, geste nu au milieu": "func ouvrirX() {\n    app.toucher(a)\n    app.toucher(b, jusqua: e)\n}",
        "aide d'un autre nom": "func afficher() {\n    app.toucher(carte)\n}",
    }
    ok = True
    for nom, code in refuses.items():
        if len(nus("a", code)) != 1:
            print(f"❌ autotest : « {nom} » n'est pas refusé")
            ok = False
    if nus(TOUCHE_CHEZ, 'typeKey(touche, modifierFlags: modificateurs)'):
        print("❌ autotest : la touche de son point commun (AttenteClavier.swift) est refusée à tort")
        ok = False
    for nom, code in admis.items():
        if nus("a", code):
            print(f"❌ autotest : « {nom} » est refusé à tort")
            ok = False
    with tempfile.TemporaryDirectory() as d, contextlib.redirect_stdout(io.StringIO()):
        racine = pathlib.Path(d)
        (racine / "CoproFirstUITests").mkdir()
        f = "CoproFirstUITests/AvisReglementUITests.swift"
        (racine / f).write_text("app.toucher(onglets)\n", encoding="utf-8")
        if juger(racine, [f]) != 0:
            print("❌ autotest : l'exception déclarée n'est pas admise")
            ok = False
        (racine / f).write_text("app.toucher(onglets, jusqua: x)\n", encoding="utf-8")
        if juger(racine, [f]) != 1:
            print("❌ autotest : une exception sans emploi n'est pas refusée")
            ok = False
    return 0 if ok else 1


if __name__ == "__main__":
    if sys.argv[1:] == ["--autotest"]:
        sys.exit(autotest())
    sys.exit(juger(pathlib.Path(__file__).resolve().parent.parent, sys.argv[1:]))
