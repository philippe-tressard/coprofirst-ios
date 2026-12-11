#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Un descriptif du site ne promet pas, dans l'app, un geste qu'elle laisse au site (#402).

Les descriptifs d'onglets se GÉNÈRENT depuis le site (`Tables…descriptifs`). Quand l'écran
de l'app fait moins que celui du site — une ligne `fait` de `Parite/PARITE.md` dont la note
nomme le site (« … restent au site », « … : site ») —, le texte doit avoir été RELU, et classé
dans `CoproFirst/Commun/Onglets/DescriptifsRelus.swift` : tu (avec sa raison) ou gardé (sur
l'empreinte du texte relu). Refusé :

- un écran qui affiche une table générée sans passer par `DescriptifsRelus.affiches(…, page:)` ;
- le descriptif d'un onglet partiel qui n'est ni tu ni gardé ;
- un texte gardé que le site a changé depuis la relecture (l'empreinte diffère : à relire) ;
- une ligne qui ne sert plus : un onglet sans descriptif, un gardé dont l'onglet n'est plus
  partiel, un onglet à la fois tu et gardé.

La correspondance table → page se lit dans l'appel `affiches(TablesX.descriptifs, page: "…")`
des écrans : aucune seconde liste.

Usage : python3 scripts/verifier-descriptifs.py [--autotest]
Sortie : 0 conforme, 1 refus, 2 INCONNU (un fichier manque ou ne se lit pas).
"""

from __future__ import annotations

import hashlib
import pathlib
import re
import sys

RACINE = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "scripts"))
import portee  # noqa: E402  (la liste des dossiers, #341)

RELUS = "CoproFirst/Commun/Onglets/DescriptifsRelus.swift"
PARITE = "Parite/PARITE.md"

CHAINE = r'"((?:[^"\\\n]|\\.)*)"'
ENTREE = re.compile(r'^\s*"([\w-]+)\.([\w-]+)":\s*' + CHAINE + r",", re.M)
APPEL = re.compile(r'DescriptifsRelus\.affiches\(\s*(Tables\w+)\.descriptifs,\s*page:\s*"([\w-]+)"\s*\)')
LECTURE = re.compile(r"\b(Tables\w+)\.descriptifs\b")
LIGNE = re.compile(r"^\|\s*`([^`]+)`\s*\|\s*`([^`]+)`\s*\|\s*([^|]+?)\s*\|[^|]*\|(.*)\|\s*$", re.M)
PARTIEL = re.compile(r"\bsite\b")


def empreinte(texte: str) -> str:
    return hashlib.sha256(texte.encode()).hexdigest()[:8]


def bloc(texte: str, nom: str) -> str:
    """Le corps du dictionnaire `static let <nom>: [String: String] = [ … ]` jusqu'à sa
    fermeture — ou du `static var <nom>: [String: String] { [ … ] }` calculé, quand ses
    valeurs sont des textes traduits (`tableau_calcule`, #540)."""
    m = re.search(rf"static (?:let {nom}: \[String: String\] = |var {nom}: \[String: String\] \{{\s*)\[(.*?)^\s*\]",
                  texte, re.S | re.M)
    return m.group(1) if m else ""


def descriptifs(table: str) -> dict[str, str]:
    """Les descriptifs d'une table générée : id → littéral (tel qu'écrit, échappements compris),
    nu ou dans sa porte de traduction (`Langue.texte("…")`, #540)."""
    return dict(re.findall(r'^\s*"([\w-]+)":\s*(?:Langue\.texte\()?' + CHAINE + r"\)?,", bloc(table, "descriptifs"),
                           re.M))


def partiels(parite: str) -> set[tuple[str, str]]:
    """Les onglets `fait` dont la note nomme le site : l'app y fait moins que lui."""
    return {(p, o) for p, o, etat, note in LIGNE.findall(parite) if etat == "fait" and PARTIEL.search(note)}


def juger(relus: str, ecrans: dict[str, str], tables: dict[str, str], parite: str) -> list[str]:
    """`ecrans` : chemin → source (hors Genere/ et RELUS) ; `tables` : nom d'enum → source générée."""
    refus = []
    tus = {(p, o): r for p, o, r in ENTREE.findall(bloc(relus, "tus"))}
    gardes = {(p, o): e for p, o, e in ENTREE.findall(bloc(relus, "gardes"))}
    if not tus and not gardes:
        return [f"{RELUS} : aucune entrée lue — format changé ?"]
    pages: dict[str, str] = {}
    for chemin, source in sorted(ecrans.items()):
        appels = APPEL.findall(source)
        for table, page in appels:
            pages[table] = page
        nus = len(LECTURE.findall(source)) - len(appels)
        if nus:
            refus.append(f"{chemin} : {nus} lecture(s) d'une table de descriptifs sans DescriptifsRelus.affiches")
    lus: dict[tuple[str, str], str] = {}
    for table, page in pages.items():
        if table not in tables:
            refus.append(f"{table} : table de descriptifs introuvable dans les fichiers générés")
            continue
        lus |= {(page, o): t for o, t in descriptifs(tables[table]).items()}
    partiel = partiels(parite)
    if not partiel:
        refus.append(f"{PARITE} : aucune ligne « fait » qui nomme le site — format changé ?")
    for cle in sorted(set(tus) & set(gardes)):
        refus.append(f"{cle[0]}.{cle[1]} : à la fois tu et gardé")
    for cle, texte in sorted(lus.items()):
        nom = f"{cle[0]}.{cle[1]}"
        if cle in gardes and gardes[cle] != empreinte(texte):
            refus.append(f"{nom} : le site a changé ce descriptif ({empreinte(texte)}, relu {gardes[cle]}) — le relire")
        if cle in partiel and cle not in tus and cle not in gardes:
            refus.append(f"{nom} : l'app laisse une part au site ({PARITE}) — taire ou garder ce descriptif, relu")
    for cle in sorted((set(tus) | set(gardes)) - set(lus)):
        refus.append(f"{cle[0]}.{cle[1]} : aucun descriptif affiché de cet onglet — la ligne ne sert plus")
    for cle in sorted((set(gardes) & set(lus)) - partiel):
        refus.append(f"{cle[0]}.{cle[1]} : gardé, mais l'onglet ne laisse plus rien au site — la ligne ne sert plus")
    return refus


def lire_depot() -> tuple[str, dict[str, str], dict[str, str], str]:
    ecrans, tables = {}, {}
    for chemin in portee.fichiers(RACINE, portee.CODE):
        f = chemin.relative_to(RACINE).as_posix()
        texte = chemin.read_text(encoding="utf-8")
        if "/Genere/" in f:
            for nom in re.findall(r"^enum (Tables\w+)", texte, re.M):
                tables[nom] = texte
        elif f != RELUS:
            ecrans[f] = texte
    return (RACINE / RELUS).read_text(encoding="utf-8"), ecrans, tables, (RACINE / PARITE).read_text(encoding="utf-8")


def autotest() -> int:
    table = 'enum TablesX {\n    static let descriptifs: [String: String] = [\n' \
        '        "a": "Exporter tout.",\n        "b": "Lire.",\n        "c": "Voir.",\n    ]\n}\n'
    parite = "| `p` | `a` | fait | #1 | lire ; exporter reste au site |\n" \
        "| `p` | `b` | fait | #1 | lire ; écrire : site |\n| `p` | `c` | fait | #1 | tout |\n"
    ecran = 'let d = DescriptifsRelus.affiches(TablesX.descriptifs, page: "p")\n'

    def relus(tus: str, gardes: str) -> str:
        return f"static let tus: [String: String] = [\n{tus}    ]\nstatic let gardes: [String: String] = [\n{gardes}    ]\n"

    bon = relus('        "p.a": "promet l\'export",\n', f'        "p.b": "{empreinte("Lire.")}",\n')
    cas = {
        "conforme": (bon, ecran, 0),
        "onglet partiel non classé": (relus('        "p.a": "x",\n', '        "p.z": "0",\n'), ecran, 2),
        "texte gardé changé": (relus('        "p.a": "x",\n', '        "p.b": "00000000",\n'), ecran, 1),
        "tu sans descriptif": (bon.replace('"p.a": "promet', '"p.a": "promet').replace("    ]\nstatic", '        "p.y": "x",\n    ]\nstatic', 1), ecran, 1),
        "gardé d'un onglet complet": (bon.replace(f'"p.b": "{empreinte("Lire.")}",', f'"p.b": "{empreinte("Lire.")}",\n        "p.c": "{empreinte("Voir.")}",'), ecran, 1),
        "tu et gardé": (bon.replace('"p.a": "promet', '"p.b": "promet'), ecran, 2),
        "lecture nue": (bon, ecran + "Text(TablesX.descriptifs[o])\n", 1),
    }
    ok = True
    for nom, (r, e, attendus) in cas.items():
        refus = juger(r, {"E.swift": e}, {"TablesX": table}, parite)
        if len(refus) != attendus:
            print(f"❌ autotest « {nom} » : {len(refus)} refus au lieu de {attendus} — {refus}")
            ok = False
    calculee = 'enum TablesX {\n    static var descriptifs: [String: String] {\n        [\n' \
        '            "a": Langue.texte("Exporter tout."),\n            "b": Langue.texte("Lire."),\n' \
        '            "c": Langue.texte("Voir."),\n        ]\n    }\n}\n'
    if juger(bon, {"E.swift": ecran}, {"TablesX": calculee}, parite):
        print("❌ autotest « table calculée » : ses descriptifs (Langue.texte) ne se lisent pas")
        ok = False
    if ok:
        print("✅ verifier-descriptifs.py : autotest")
    return 0 if ok else 1


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        return autotest()
    try:
        refus = juger(*lire_depot())
    except OSError as e:
        print(f"❓ INCONNU : descriptifs non jugés — {e}")
        return 2
    for r in refus:
        print(f"❌ {r}")
    if not refus:
        print("✅ descriptifs relus : aucun ne promet un geste laissé au site")
    return 1 if refus else 0


if __name__ == "__main__":
    sys.exit(main())
