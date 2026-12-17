#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le projet XcodeGen ENTIER, tel que les juges le lisent (#675).

`project.yml` inclut d'autres fichiers (`include:`), que XcodeGen fusionne ; les juges lisaient
`project.yml` seul. Une cible déplacée dans une inclusion — pour garder le fichier sous 500
lignes — leur aurait échappé : ses sources hors de la portée des tests, ses droits hors de la
fiche de confidentialité. `texte()` rend `project.yml` avec ses inclusions PERMANENTES fusionnées :
les enfants d'un bloc de premier niveau (`targets:`, `schemes:`) s'ajoutent à la fin du bloc de
même nom, un bloc absent s'ajoute à la fin du texte. Une inclusion CONDITIONNELLE (`enable:`)
ne l'est pas : celui qui la juge la lit à part, et elle se déclare (`verifier-lectures-projet.py`).

Défaut fermé : une inclusion illisible, une valeur au premier niveau d'une inclusion, une
inclusion imbriquée, ou un enfant que le bloc de `project.yml` porte déjà (XcodeGen fusionnerait
en profondeur, ce que ce lecteur ne fait pas) lèvent `Illisible` — INCONNU chez chaque juge,
jamais un projet amputé.

Le build atteint ce lecteur (la portée des tests, l'empreinte des paquets) : il ne nomme aucun
script. Qu'aucun juge ne lise `project.yml` sans lui se vérifie à part, hors du build
(`verifier-lectures-projet.py`). Sans argument : le texte entier ; `--autotest` : la fusion.
"""
from __future__ import annotations

import pathlib
import re
import sys
from typing import Callable

RACINE = pathlib.Path(__file__).resolve().parent.parent
PROJET = "project.yml"
#: Une clé de premier niveau, et ce qui la suit sur sa ligne.
CLE = re.compile(r"^([A-Za-z_][\w-]*):(.*)$")
#: Un enfant d'un bloc de premier niveau (retrait 2).
ENFANT = re.compile(r"^  ([A-Za-z0-9_][\w-]*):")
Lire = Callable[[str], "str | None"]


class Illisible(ValueError):
    """Le projet ne se lit pas entier : INCONNU chez le juge, jamais un projet amputé (une
    `ValueError` : les juges qui rendent déjà INCONNU sur elle le font sans un mot de plus)."""


def lecteur(racine: pathlib.Path) -> Lire:
    """Le texte d'un fichier sous `racine`, ou `None` s'il n'y est pas."""
    return lambda chemin: (racine / chemin).read_text(encoding="utf-8") if (racine / chemin).is_file() else None


def _blocs(texte: str) -> list[tuple[str, str, list[str]]]:
    """PURE : (clé, valeur sur sa ligne, lignes d'enfants) de chaque bloc de premier niveau ;
    les commentaires de premier niveau ne sont à aucun bloc."""
    lignes = texte.splitlines()
    tetes = [(i, m) for i, ligne in enumerate(lignes) if (m := CLE.match(ligne))]
    return [(m.group(1), m.group(2).split("#", 1)[0].strip(),
             [l for l in lignes[i + 1:(tetes[n + 1][0] if n + 1 < len(tetes) else len(lignes))] if not l.startswith("#")])
            for n, (i, m) in enumerate(tetes)]


def inclusions(projet: str) -> list[tuple[str, bool]]:
    """PURE : les fichiers de `include:`, (chemin, permanente) — `enable:` la rend conditionnelle."""
    trouvees: list[list] = []
    for cle, _, enfants in _blocs(projet):
        if cle != "include":
            continue
        for ligne in enfants:
            if m := re.match(r"^  - path:\s*(\S+)\s*$", ligne):
                trouvees.append([m.group(1), True])
            elif trouvees and re.match(r"^    enable:", ligne):
                trouvees[-1][1] = False
    return [(c, p) for c, p in trouvees]


def fusionner(projet: str, inclus: dict[str, str]) -> str:
    """PURE : `projet` avec les blocs de chaque inclusion permanente ajoutés (voir l'en-tête)."""
    lignes = projet.splitlines()
    for chemin, texte_inclus in inclus.items():
        for cle, valeur, enfants in _blocs(texte_inclus):
            if valeur or cle == "include":
                raise Illisible(f"{chemin} : « {cle}: » {'inclut à son tour' if cle == 'include' else 'porte une valeur'}"
                                " — ce lecteur ne le fusionne pas")
            tetes = [(i, m.group(1), m.group(2).split("#", 1)[0].strip())
                     for i, ligne in enumerate(lignes) if (m := CLE.match(ligne))]
            hote = next(((i, v) for i, c, v in tetes if c == cle), None)
            if hote is None:
                lignes += [f"{cle}:", *enfants]
                continue
            debut, valeur_hote = hote
            if valeur_hote:
                raise Illisible(f"{PROJET} : « {cle}: » porte une valeur, que {chemin} complète")
            fin = next((i for i, _, _ in tetes if i > debut), len(lignes))
            while fin - 1 > debut and (not lignes[fin - 1].strip() or lignes[fin - 1].startswith("#")):
                fin -= 1  # les commentaires de la clé suivante restent avec elle
            doubles = ({m.group(1) for l in lignes[debut + 1:fin] if (m := ENFANT.match(l))}
                       & {m.group(1) for l in enfants if (m := ENFANT.match(l))})
            if doubles:
                raise Illisible(f"{chemin} : « {cle}: » redéclare {', '.join(sorted(doubles))} de {PROJET} — "
                                "XcodeGen fusionnerait en profondeur, ce lecteur non")
            while enfants and not enfants[-1].strip():
                enfants = enfants[:-1]
            lignes[fin:fin] = enfants
    return "\n".join(lignes) + "\n"


def texte(lire: Lire | None = None) -> str:
    """`project.yml` et ses inclusions permanentes, en un texte ; `Illisible` sinon."""
    lire = lire or lecteur(RACINE)
    projet = lire(PROJET)
    if projet is None:
        raise Illisible(f"{PROJET} illisible")
    inclus = {}
    for chemin, permanente in inclusions(projet):
        if permanente:
            if (lu := lire(chemin)) is None:
                raise Illisible(f"{chemin}, inclus par {PROJET}, illisible")
            inclus[chemin] = lu
    return fusionner(projet, inclus)


def texte_ou_inconnu(lire: Lire | None = None) -> str:
    """`texte()`, ou la sortie 2 dite « ❓ INCONNU » : pour un juge qui n'a pas d'autre porte."""
    try:
        return texte(lire)
    except Illisible as erreur:
        print(f"❓ INCONNU : {erreur}")
        raise SystemExit(2) from erreur


def autotest() -> int:
    base = ("# en-tête\nname: P\ninclude:\n  - path: a.yml\n    enable: ${X}\n  - path: b.yml\n"
            "targets:\n  A:\n    type: application\n\n# la clé suivante\noptions:\n  o: 1\n")
    b = "# SPDX\ntargets:\n  # B\n  B:\n    type: bundle.ui-testing\n\nschemes:\n  S:\n    build: {}\n"
    lire = {PROJET: base, "a.yml": "targets:\n  A:\n    x: 1\n", "b.yml": b}.get
    erreurs = []
    fusion = texte(lire)
    attendu = base.replace("    type: application\n", "    type: application\n  # B\n  B:\n    type: bundle.ui-testing\n") \
        + "schemes:\n  S:\n    build: {}\n"
    if fusion != attendu:
        erreurs.append(f"fusion inattendue :\n{fusion}")
    if inclusions(base) != [("a.yml", False), ("b.yml", True)]:
        erreurs.append(f"inclusions mal lues : {inclusions(base)}")
    if texte({PROJET: "targets:\n  A:\n    t: 1\n"}.get) != "targets:\n  A:\n    t: 1\n":
        erreurs.append("un projet sans inclusion ne se rend pas tel quel")
    for nom, lu in {
        "inclusion absente": {PROJET: base, "a.yml": ""}.get,
        "projet absent": {}.get,
        "cible redéclarée": {PROJET: base, "b.yml": "targets:\n  A:\n    y: 2\n"}.get,
        "valeur au premier niveau": {PROJET: base, "b.yml": "name: Q\n"}.get,
        "inclusion imbriquée": {PROJET: base, "b.yml": "include:\n  - path: c.yml\n"}.get,
    }.items():
        try:
            texte(lu)
            erreurs.append(f"{nom} : lu sans Illisible")
        except Illisible:
            pass
    for e in erreurs:
        print(f"❌ {e}")
    return 1 if erreurs else 0


def main(arguments: list[str]) -> int:
    if arguments == ["--autotest"]:
        code = autotest()
        print("✅ autotest du lecteur de project.yml" if code == 0 else "❌ autotest du lecteur de project.yml en échec")
        return code
    sys.stdout.write(texte())
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
