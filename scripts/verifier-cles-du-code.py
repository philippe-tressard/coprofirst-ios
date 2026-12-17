#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Chaque texte écrit dans le code est une clé du catalogue, jugé SANS build (#676).

Le juge de la CI, `catalogue.py extraire --verifier`, lit les `.stringsdata` que le compilateur
écrit, donc après un build, dans le job de l'app ; le rejeu au poste ne le joue pas. Le
17/12/2026, deux écarts n'ont été vus qu'en CI, au job de la montre :
- une table générée au plancher v3.155.0 : « Marquer urgent » et deux aides, dans
  `Charte/OptionsDuSite.swift`, régénérées sans que le catalogue suive ;
- deux phrases sur plusieurs lignes (`\"\"\"`), laissées en « affaire » par un renommage fait
  ligne par ligne, quand le catalogue disait déjà « dossier ».

Ce juge relit le littéral des deux écritures qui portent presque tout le texte de l'interface
(`Text("…")` et `Langue.texte("…")`, sur une ligne ou sur plusieurs), dans les apps
(`verifier-phrases-doublees.CIBLES`), quand le littéral est l'argument entier (suivi de `)` ou
de `,` : `Text("a" + b)` est une chaîne, pas une clé). Il refuse un texte absent du catalogue.
C'est un sous-ensemble du juge de la CI, qui reste le seul juge complet : un littéral interpolé
(`\\(nom)`, dont le type fixe le format) et `Button("…")`, `Label("…")`… ne sont lus que par lui.

Sortie : 0 conforme, 1 refus. `--autotest` prouve que le juge refuse et laisse passer.
"""

from __future__ import annotations

import importlib.util
import pathlib
import re
import sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
_spec = importlib.util.spec_from_file_location("phrases", RACINE / "scripts/verifier-phrases-doublees.py")
phrases = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(phrases)

APPEL = re.compile(r'(?<![\w.])(?:Text|Langue\.texte)\(\s*(""")?')
SUR_UNE_LIGNE = re.compile(r'"((?:[^"\\\n]|\\.)*)"\s*[),]')
FIN_MULTILIGNE = re.compile(r'\n([ \t]*)"""')
APRES_MULTILIGNE = re.compile(r'\s*[),]')
ECHAPPE = re.compile(r'\\(u\{([0-9A-Fa-f]+)\}|.)')
ECHAPPES = {"n": "\n", "t": "\t", "0": "\0"}


def desechapper(texte: str) -> str:
    """Le texte tel que Swift le lit : `\\n`, `\\u{00A0}`, `\\"`…"""
    return ECHAPPE.sub(lambda m: chr(int(m.group(2), 16)) if m.group(2) else ECHAPPES.get(m.group(1), m.group(1)),
                       texte)


def multiligne(texte: str, debut: int) -> str | None:
    """Le contenu d'un `\"\"\"` qui s'ouvre à `debut` (fin de la ligne d'ouverture) : l'indentation
    de la fermeture retirée, une ligne finie par `\\` jointe à la suivante, sans saut."""
    fin = FIN_MULTILIGNE.search(texte, debut)
    if not fin or not APRES_MULTILIGNE.match(texte, fin.end()):
        return None
    retrait = fin.group(1)
    lignes = texte[texte.index("\n", debut) + 1:fin.start()].split("\n")
    lignes = [ligne[len(retrait):] if ligne.startswith(retrait) else ligne.lstrip() for ligne in lignes]
    return re.sub(r"\\\n", "", "\n".join(lignes))


def textes(source: str) -> list[str]:
    """Les littéraux de `Text(…)` et `Langue.texte(…)`, hors des lignes de commentaire."""
    sans_commentaires = "\n".join("" if ligne.lstrip().startswith("//") else ligne
                                  for ligne in source.split("\n"))
    trouves = []
    for m in APPEL.finditer(sans_commentaires):
        if m.group(1):
            contenu = multiligne(sans_commentaires, m.end())
        else:
            lit = SUR_UNE_LIGNE.match(sans_commentaires, m.end())
            contenu = lit.group(1) if lit else None
        if contenu is not None and "\\(" not in contenu:
            trouves.append(desechapper(contenu))
    return trouves


def absents(cles: set[str], fichiers: dict[str, str]) -> list[tuple[str, str]]:
    """(fichier, texte) de chaque littéral qui n'est pas une clé."""
    return [(chemin, t) for chemin, source in sorted(fichiers.items())
            for t in textes(source) if t and t not in cles]


def autotest() -> bool:
    cles = {"Marquer urgent", "Les messages, du plus récent.", "Ouvrez un dossier, il sera suivi.", "A\u00a0: b\n\nc"}
    cas = [
        ('Text("Marquer urgent")', 0),
        ('Langue.texte("Marquer urgente")', 1),
        ('x = Langue.texte("""\n    Les messages, du \\\n    plus récent.\n    """)', 0),
        ('Text("A\\u{00A0}: b\\n\\nc")', 0),
        ('Text("Marquer urgente" + suite)', 0),
        ('Text("Les \\(n) messages")', 0),
        ('Text("""\n        Ouvrez un dossier, \\\n        elle sera suivie.\n        """)', 1),
        ('// Text("Marquer urgente")', 0),
        ('Text(verbatim: "Marquer urgente")', 0),
        ('MonText("Marquer urgente")', 0),
    ]
    bon = True
    for source, attendu in cas:
        if len(absents(cles, {"A.swift": source})) != attendu:
            print(f"❌ autotest : {source!r} → attendu {attendu} refus")
            bon = False
    return bon


def main() -> int:
    if "--autotest" in sys.argv:
        if not autotest():
            return 1
        print("✅ autotest des clés du code")
        return 0
    cles, fichiers = phrases.lire()
    trouves = absents(cles, fichiers)
    for chemin, texte in trouves:
        print(f"❌ {chemin} : « {texte} » n'est pas une clé du catalogue — `catalogue.py extraire` après un "
              "build, ou le texte du code à corriger (#676)")
    if trouves:
        return 1
    print("✅ chaque texte du code est une clé du catalogue")
    return 0


if __name__ == "__main__":
    sys.exit(main())
