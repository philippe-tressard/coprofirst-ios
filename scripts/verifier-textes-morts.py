#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Un texte déclaré se lit (#602) : chaque membre `static` d'un `enum Textes…` est nommé au moins
une fois hors de sa déclaration.

L'action `cles-mortes` compare le catalogue aux clés que le compilateur EXTRAIT : une déclaration
que rien n'appelle est compilée, sa clé reste « employée », et le texte mort survit au catalogue
comme dans le code — l'audit du 13/12/2026 en a trouvé dix.

Un membre compte comme lu quand il est nommé :
- qualifié, `TextesX.membre` (ou par un alias `typealias T = TextesX`), dans n'importe quel
  fichier Swift du dépôt — apps et tests ;
- nu, `membre` ou `Self.membre`, dans le corps de son `enum` ou d'une `extension TextesX`.

Un texte qui attend son écran se déclare dans `EN_ATTENTE`, avec son ticket et sa date ; la
déclaration rougit dès que le texte est lu ou retiré (elle ne sert plus).

Sortie : 0 conforme, 1 refus. `--autotest` prouve que le juge refuse et laisse passer.
"""

from __future__ import annotations

import pathlib
import re
import subprocess
import sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
OUVERTURE = re.compile(r"^\s*(?:(?:public|internal|private|fileprivate|nonisolated)\s+)*(enum|extension)\s+(Textes\w*)\b")
MEMBRE = re.compile(r"^\s*(?:@\w+\s+)*(?:(?:private|fileprivate|internal|public|nonisolated)\s+)*static\s+(?:var|let|func)\s+(\w+)")
#: Textes déclarés dont l'ÉCRAN manque, pas le texte qui est en trop : `Enum.membre` → raison.
EN_ATTENTE = {
    "TextesResidence.nonConfiguree": "#645 (14/12/2026) : l'état vide d'une fiche jamais saisie (404)",
    "TextesResidence.nonConfigureeDetail": "#645 (14/12/2026) : l'état vide d'une fiche jamais saisie (404)",
}
ALIAS = re.compile(r"\btypealias\s+(\w+)\s*=\s*(Textes\w*)\b")


def sans_commentaire(ligne: str) -> str:
    return re.sub(r'"(?:[^"\\]|\\.)*"', '""', ligne).split("//")[0]


def code_seul(ligne: str) -> str:
    """La ligne sans son commentaire `//` ni le texte de ses chaînes ; les interpolations `\\( … )`
    restent, elles sont du code. Une phrase qui dit « titre » ne lit pas `titre`."""
    sortie, dans, i, n = [], False, 0, len(ligne)
    while i < n:
        c = ligne[i]
        if dans:
            if ligne.startswith("\\(", i):
                profondeur, j = 1, i + 2
                while j < n and profondeur:
                    profondeur += {"(": 1, ")": -1}.get(ligne[j], 0)
                    j += 1
                sortie.append(" " + ligne[i + 2:j - 1] + " ")
                i = j
                continue
            if c == "\\":
                i += 2
                continue
            if c == '"':
                dans = False
                sortie.append('"')
            i += 1
            continue
        if c == '"':
            dans = True
            sortie.append('"')
        elif ligne.startswith("//", i):
            break
        else:
            sortie.append(c)
        i += 1
    return "".join(sortie)


def corps(lignes: list[str], debut: int) -> range:
    """Les lignes du bloc ouvert à `debut`, accolades comptées hors chaînes et commentaires."""
    profondeur, ouvert = 0, False
    for i in range(debut, len(lignes)):
        code = sans_commentaire(lignes[i])
        profondeur += code.count("{") - code.count("}")
        ouvert = ouvert or "{" in code
        if ouvert and profondeur <= 0:
            return range(debut, i + 1)
    return range(debut, len(lignes))


def morts(fichiers: dict[str, str]) -> list[str]:
    """`fichier:ligne Enum.membre` de chaque membre que rien ne nomme."""
    declares: list[tuple[str, int, str, str]] = []  # fichier, ligne, enum, membre
    blocs: dict[str, list[tuple[str, range]]] = {}  # enum → (fichier, lignes) de ses corps
    alias: dict[str, set[str]] = {}
    for chemin, texte in fichiers.items():
        lignes = texte.splitlines()
        for m in ALIAS.finditer(texte):
            alias.setdefault(m.group(2), set()).add(m.group(1))
        for i, ligne in enumerate(lignes):
            o = OUVERTURE.match(ligne)
            if not o:
                continue
            bloc = corps(lignes, i)
            blocs.setdefault(o.group(2), []).append((chemin, bloc))
            for j in bloc:
                d = MEMBRE.match(lignes[j])
                if d:
                    declares.append((chemin, j, o.group(2), d.group(1)))
    lus: list[str] = []
    code = {c: [code_seul(l) for l in t.splitlines()] for c, t in fichiers.items()}
    for chemin, ligne, enum, membre in declares:
        noms = "|".join(re.escape(n) for n in {enum, *alias.get(enum, set())})
        qualifie = re.compile(rf"\b(?:{noms})\s*\.\s*{re.escape(membre)}\b")
        nu = re.compile(rf"(?<![\w.])(?:Self\s*\.\s*)?{re.escape(membre)}\b")
        trouve = any(qualifie.search(l) for c, ls in code.items() for l in ls)
        if not trouve:
            trouve = any(
                nu.search(code[c][j]) for c, bloc in blocs[enum] for j in bloc if (c, j) != (chemin, ligne))
        if not trouve:
            lus.append(f"{chemin}:{ligne + 1} {enum}.{membre}")
    return lus


def lire() -> dict[str, str]:
    suivis = subprocess.run(["git", "ls-files", "--", "*.swift"], cwd=RACINE, capture_output=True, text=True,
                            check=True).stdout.split()
    return {f: (RACINE / f).read_text(encoding="utf-8") for f in suivis}


def autotest() -> bool:
    decl = 'enum TextesA {\n    static var titre: String { Langue.texte("Titre") }\n' \
           '    static func phrase(_ n: Int) -> String { "\\(n) \\(titre)" }\n}\n'
    cas = [
        ({"A.swift": decl}, ["A.swift:3 TextesA.phrase"]),  # titre lu par phrase, phrase lu par personne
        ({"A.swift": decl, "B.swift": "Text(TextesA.phrase(2))"}, []),
        ({"A.swift": decl, "B.swift": "typealias T = TextesA\nText(T.phrase(2))"}, []),
        ({"A.swift": decl, "B.swift": "// TextesA.phrase(2)\nlet phrase = 1"}, ["A.swift:3 TextesA.phrase"]),
        ({"A.swift": decl.replace("\\(titre)", "x"), "B.swift": "Text(TextesA.phrase(2))"}, ["A.swift:2 TextesA.titre"]),
        # titre lu par l'interpolation de phrase, même si sa propre phrase dit « titre »
        ({"A.swift": decl.replace('Langue.texte("Titre")', 'Langue.texte("Le titre")'),
          "B.swift": "Text(TextesA.phrase(2))"}, []),
        # « titre » écrit dans une phrase n'est pas une lecture de `titre`
        ({"A.swift": decl.replace("\\(titre)", "titre"), "B.swift": "Text(TextesA.phrase(2))"},
         ["A.swift:2 TextesA.titre"]),
        ({"A.swift": decl, "B.swift": "extension TextesA {\n    static var b: String { phrase(1) }\n}\nText(TextesA.b)"}, []),
    ]
    bon = True
    for fichiers, attendu in cas:
        if (obtenu := morts(fichiers)) != attendu:
            print(f"❌ autotest : {fichiers} → {obtenu}, attendu {attendu}")
            bon = False
    return bon


def main() -> int:
    if "--autotest" in sys.argv:
        if not autotest():
            return 1
        print("✅ autotest des textes morts")
        return 0
    trouves, attente = [], set(EN_ATTENTE)
    for t in morts(lire()):
        nom = t.split(" ", 1)[1]
        if nom in attente:
            attente.discard(nom)
        else:
            trouves.append(t)
    for nom in sorted(attente):
        print(f"❌ {nom} : déclaré en attente ({EN_ATTENTE[nom]}), mais lu ou retiré — retirer la déclaration")
    for t in trouves:
        print(f"❌ {t} : déclaré, lu nulle part — le retirer, et sa clé du catalogue (#602)")
    if trouves or attente:
        return 1
    print(f"✅ chaque texte déclaré est lu ({len(EN_ATTENTE)} en attente de leur écran)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
