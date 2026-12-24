# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Une absence qui suit une FRAPPE s'attend : `XCTAssertTrue(x.disparait())`, jamais
`XCTAssertFalse(x.exists)` (#699).

Une liste qui filtre se redessine APRÈS la frappe. Lue aussitôt, l'absence d'une ligne qui
était là avant tient au minutage du runner : sur main 5e6cf46 (run 50361598838), « incendie
controles » tapé, `prestataire.2` — déjà présent — a rendu la main tout de suite, et
`prestataire.1` existait encore. `disparait()` n'est jamais plus faible : absente, la ligne
rend la main d'emblée, comme `.exists` ; présente, elle a le plafond commun pour partir.

Ce juge lit les instructions ENTIÈRES (une instruction coupée sur plusieurs lignes se lit
d'un bloc) et refuse un `XCTAssertFalse(… .exists …)` dont l'instruction précédente, les
constats (`XCTAssert…`) et les liaisons (`let x = …`) mis à part, est une frappe : `saisir(` ou
`saisirAuFocus(`, le point commun (Saisie.swift, #788), ou `typeText(`. Hors de sa vue, et dit : une absence
lue après un autre geste (toucher, balayage) — elle y affirme le plus souvent « pas encore
là » sur une page déjà prouvée, que `disparait()` affaiblirait en tolérant un passage.

Une instruction qui ne se ferme pas (parenthèses déséquilibrées) n'est pas lue : refusée,
INCONNU, jamais admise.

Sortie : 0 conforme, 1 refus (chaque absence fautive à sa ligne). `--autotest` prouve que le
juge refuse et laisse passer.
"""

from __future__ import annotations

import contextlib
import io
import pathlib
import re
import sys
import tempfile

#: Une chaîne littérale d'une ligne : ses parenthèses ne comptent pas.
CHAINE = re.compile(r'"(?:[^"\\\n]|\\.)*"')
ABSENCE = re.compile(r"^XCTAssertFalse\(.*\.exists\b", re.S)
FRAPPE = re.compile(r"(?<!func )\b(?:typeText|saisir(?:AuFocus)?)\(")
#: Une instruction qui n'agit pas sur l'app : un constat, une liaison sans geste.
SANS_GESTE = re.compile(r"XCTAssert|let \w+ = ")
CONSEIL = "XCTAssertTrue(élément.disparait(), …) : la liste filtre après la frappe (#699)"


def instructions(texte: str) -> tuple[list[tuple[int, str]], int | None]:
    """Les instructions du fichier, (ligne de début, texte joint), et la ligne d'une instruction
    restée ouverte à la fin (`None` si toutes se ferment)."""
    sortie: list[tuple[int, str]] = []
    courante: list[str] = []
    debut, profondeur = 0, 0
    for numero, ligne in enumerate(texte.split("\n"), start=1):
        nette = CHAINE.sub('""', ligne).split("//")[0].strip()  # les chaînes vidées, puis le commentaire
        if not courante and not nette:
            continue
        if not courante:
            debut = numero
        courante.append(nette)
        profondeur += nette.count("(") - nette.count(")")
        if profondeur <= 0:
            sortie.append((debut, " ".join(courante)))
            courante, profondeur = [], 0
    return sortie, (debut if courante else None)


def fautes(texte: str) -> tuple[list[int], int | None]:
    """Les lignes des absences lues juste après une frappe, et celle d'une instruction ouverte."""
    lues, ouverte = instructions(texte)
    refus = []
    for i, (numero, instruction) in enumerate(lues):
        if not ABSENCE.match(instruction):
            continue
        j = i - 1
        while j >= 0 and SANS_GESTE.match(lues[j][1]):
            j -= 1
        if j >= 0 and FRAPPE.search(lues[j][1]):
            refus.append(numero)
    return refus, ouverte


def juger(chemins: list[str]) -> int:
    code = 0
    for chemin in chemins:
        refus, ouverte = fautes(pathlib.Path(chemin).read_text(encoding="utf-8"))
        for numero in refus:
            print(f"❌ {chemin}:{numero} : absence lue aussitôt après une frappe — {CONSEIL}")
            code = 1
        if ouverte is not None:
            print(f"❌ INCONNU : {chemin}:{ouverte} : instruction jamais fermée, absences non lues (#699)")
            code = 1
    return code


def autotest() -> int:
    refuses = {
        "absence après la frappe, un constat entre (main 5e6cf46)": (
            'recherche.typeText("incendie controles")\n'
            'XCTAssertTrue(app.elementAcces("prestataire.2").apparait())\n'
            'XCTAssertFalse(app.elementAcces("prestataire.1").exists, "la recherche filtre")\n'),
        "absence coupée sur deux lignes, juste après la frappe": (
            'recherche.typeText("toiture")\n'
            'XCTAssertFalse(\n    app.elementAcces("avis.affaire.45").exists, "le titre (ne) correspond pas")\n'),
        "absence après la frappe du point commun (#788)": (
            'app.saisir("alix", dans: recherche)\nXCTAssertFalse(app.elementAcces("x").exists)\n'),
        "absence après une frappe sans toucher": (
            'app.saisirAuFocus("alix", dans: recherche)\nXCTAssertFalse(app.elementAcces("x").exists)\n'),
        "absence après la frappe, une liaison entre (AdminUITests)": (
            'app.saisir("dominique", dans: recherche)\nlet d = app.elementAcces("admin.utilisateur.12")\n'
            'XCTAssertTrue(d.apparait())\nXCTAssertFalse(camille.exists, "la recherche filtre")\n'),
    }
    admis = {
        "absence attendue": (
            'recherche.typeText("toiture")\n'
            'XCTAssertTrue(app.elementAcces("avis.affaire.45").disparait(), "le titre ne correspond pas")\n'),
        "absence après un toucher (hors de vue)": (
            'app.toucher(gestes)\nXCTAssertFalse(app.elementAcces("x").exists)\n'),
        "aide de frappe déclarée, puis une absence": (
            'func saisir(_ texte: String) {\nXCTAssertFalse(app.elementAcces("x").exists)\n'),
        "absence sondée après la frappe": (
            'champ.typeText("a")\nXCTAssertFalse(app.elementAcces("x").sonde())\n'),
        "frappe suivie d'un geste, puis l'absence": (
            'champ.typeText("a")\napp.toucher(valider)\nXCTAssertFalse(app.elementAcces("x").exists)\n'),
    }
    code = 0
    for nom, texte in refuses.items():
        if not fautes(texte)[0]:
            print(f"❌ autotest : « {nom} » n'est pas refusé")
            code = 1
    for nom, texte in admis.items():
        if fautes(texte) != ([], None):
            print(f"❌ autotest : « {nom} » est refusé à tort")
            code = 1
    with tempfile.NamedTemporaryFile("w", suffix=".swift", encoding="utf-8", delete=False) as f:
        f.write('XCTAssertFalse(app.elementAcces("x").exists\n')
    with contextlib.redirect_stdout(io.StringIO()):
        ouverte_admise = juger([f.name]) == 0
    if ouverte_admise:
        print("❌ autotest : une instruction ouverte est admise au lieu d'INCONNU")
        code = 1
    pathlib.Path(f.name).unlink()
    if code == 0:
        print("✅ autotest des absences après une frappe")
    return code


if __name__ == "__main__":
    if sys.argv[1:] == ["--autotest"]:
        sys.exit(autotest())
    sys.exit(juger(sys.argv[1:]))
