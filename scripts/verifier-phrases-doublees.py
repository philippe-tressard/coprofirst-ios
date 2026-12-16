#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Une phrase d'interface s'écrit UNE fois (#604) : la skill `swiftui-patterns` le dit des textes
(« écrits une fois, dans un `enum` du domaine »), et rien ne le tenait — l'audit du 13/12/2026
en a trouvé six écrites deux fois, dont « N non lues » avec deux singuliers entre l'iPhone et
l'Apple TV.

Ce juge refuse une CLÉ du catalogue (`Commun/Texte/Localizable.xcstrings`) de plus de 25
caractères écrite en littéral dans deux fichiers Swift des apps (iPhone, TV, montre). Une phrase
interpolée se compare par sa forme (`\\(nom)` ⇆ `%@`). Une phrase courte (« Annuler », « Se
déconnecter ») n'est pas visée : un même mot peut nommer deux gestes.

Restent permis : les commentaires, les fichiers générés (`Genere/`) et les données SIMULÉES
(`Fixtures*.swift`, `Apercu*.swift`, `*Simule*.swift`), qui recopient ce que le serveur sert.

Sortie : 0 conforme, 1 refus. `--autotest` prouve que le juge refuse et laisse passer.
"""

from __future__ import annotations

import json
import pathlib
import re
import subprocess
import sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
CATALOGUE = "CoproFirst/Commun/Texte/Localizable.xcstrings"
CIBLES = ("CoproFirst/", "CoproFirstTV/", "CoproFirstWatch/")
LONGUEUR_MIN = 25
LITTERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
INTERPOLATION = re.compile(r"\\\((?:[^()]|\([^()]*\))*\)")
FORMAT = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|@|f|\.\d+f)")


def forme(texte: str) -> str:
    """La phrase, ses valeurs effacées : `\\(nom)` et `%@` deviennent `%@`."""
    return FORMAT.sub("%@", INTERPOLATION.sub("%@", texte))


def permis(chemin: str) -> bool:
    nom = chemin.rsplit("/", 1)[-1]
    return "/Genere/" in chemin or nom.startswith(("Fixtures", "Apercu")) or "Simule" in nom


def doublons(cles: set[str], fichiers: dict[str, str]) -> dict[str, set[str]]:
    """Forme d'une clé longue → les fichiers qui l'écrivent, quand ils sont deux ou plus."""
    visees = {forme(c) for c in cles if len(c) > LONGUEUR_MIN}
    vus: dict[str, set[str]] = {}
    for chemin, texte in fichiers.items():
        if permis(chemin):
            continue
        for ligne in texte.splitlines():
            if ligne.lstrip().startswith("//"):
                continue
            for m in LITTERAL.finditer(ligne.split(" // ")[0]):
                f = forme(m.group(1))
                if f in visees:
                    vus.setdefault(f, set()).add(chemin)
    return {f: c for f, c in vus.items() if len(c) > 1}


def lire() -> tuple[set[str], dict[str, str]]:
    cles = set(json.loads((RACINE / CATALOGUE).read_text(encoding="utf-8"))["strings"])
    suivis = subprocess.run(["git", "ls-files", "--", *(f"{c}*.swift" for c in CIBLES)],
                            cwd=RACINE, capture_output=True, text=True, check=True).stdout.split()
    return cles, {f: (RACINE / f).read_text(encoding="utf-8") for f in suivis}


def autotest() -> bool:
    cles = {"Aucune demande en attente.", "Rejeter la demande de %@ ?", "Se déconnecter"}
    cas = [
        ({"A.swift": 'Text("Aucune demande en attente.")', "B.swift": 'Langue.texte("Aucune demande en attente.")'}, 1),
        ({"A.swift": 'f("Rejeter la demande de \\(nom) ?")', "B.swift": 'g("Rejeter la demande de \\(n.nom) ?")'}, 1),
        ({"A.swift": 'Text("Se déconnecter")', "B.swift": 'Text("Se déconnecter")'}, 0),
        ({"A.swift": 'Text("Aucune demande en attente.")', "FixturesB.swift": '"Aucune demande en attente."'}, 0),
        ({"A.swift": 'Text("Aucune demande en attente.")', "B.swift": '// "Aucune demande en attente."'}, 0),
        ({"A.swift": 'Text("Aucune demande en attente.")'}, 0),
    ]
    bon = True
    for fichiers, attendu in cas:
        if len(doublons(cles, fichiers)) != attendu:
            print(f"❌ autotest : {fichiers} → attendu {attendu} doublon(s)")
            bon = False
    return bon


def main() -> int:
    if "--autotest" in sys.argv:
        if not autotest():
            return 1
        print("✅ autotest des phrases doublées")
        return 0
    trouves = doublons(*lire())
    for f, chemins in sorted(trouves.items()):
        print(f"❌ « {f} » écrite dans {len(chemins)} fichiers : {', '.join(sorted(chemins))} — l'écrire une fois, "
              "dans l'enum du domaine, et l'y lire (#604)")
    if trouves:
        return 1
    print("✅ chaque phrase d'interface écrite une fois")
    return 0


if __name__ == "__main__":
    sys.exit(main())
