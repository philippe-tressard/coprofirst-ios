# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La copie EMBARQUÉE du contenu de la vitrine (#51), une par langue de l'interface (#592) :
`site/contenu.json` et `site/en/contenu.json` de coprofirst-site, à un commit épinglé →
`CoproFirst/Entree/Contenu/Genere/ContenuEmbarque.swift`.

L'app lit https://coprofirst.fr/contenu.json (https://coprofirst.fr/en/contenu.json en anglais)
et en garde la dernière lecture en cache, une par langue ; cette copie sert au premier lancement
et hors ligne. Chaque copie dit sa langue (`"langue"`) : une autre que celle attendue est refusée
ici, comme l'app la refuse à la lecture (`PagesVitrine.lire`). Elle ne vient pas de coprofirst
(`SOURCES` est vide) : `ctx.lire_site` la lit au commit `COMMIT`, immuable comme une
étiquette — la concordance la régénère donc à l'identique, quel que soit le plancher.

Le commit ne monte que par décision, comme le plancher : on change `COMMIT` (un commit
de la branche principale de coprofirst-site), puis `python3 scripts/generer.py`, et
le test `ContenuVitrineTests` dit si la copie porte encore chaque `id` dont l'app
dépend (`ContenuVitrine.idsRequis`).

Le JSON est réécrit sans en changer une valeur : l'en-tête sur une ligne, puis une
section par ligne, pour qu'un diff dise quelle section a changé. Une seule chose en est
RETIRÉE : le lien vers une release de CoproFirst (« Version 3.101.3 · 15/11/2026 »), qui
daterait le repli — le site la monte à chaque version, la copie ne monte que par décision
(#359). En ligne, l'app lit le contenu servi, mention comprise.
"""

from __future__ import annotations

import json
import pathlib

from generateurs._commun import ecrire_table

SOURCES: list[str] = []
COMMIT = "6f1169ae1abfe4de401c9abb3ced707ac638c060"
RAISON = "identique à l'octet à ce que coprofirst.fr sert le 13/12/2026, en français et en anglais (coprofirst-site#243, #248)"
#: Langue de l'interface → (chemin dans coprofirst-site, nom de la constante Swift). Le français
#: garde le chemin et le nom d'avant.
CHEMINS = {"fr": ("site/contenu.json", "francais"), "en": ("site/en/contenu.json", "anglais")}
# Le format que l'app sait lire (`ContenuDuSite.formatConnu`) : un autre est refusé ici.
FORMAT_CONNU = 1
SORTIE = pathlib.Path("CoproFirst/Entree/Contenu/Genere/ContenuEmbarque.swift")


def une_section_par_ligne(donnees: dict) -> str:
    """Le même JSON : l'en-tête sur une ligne, puis une section par ligne."""
    tete = {cle: valeur for cle, valeur in donnees.items() if cle != "sections"}
    compact = json.dumps(tete, ensure_ascii=False, separators=(",", ":"))
    lignes = [json.dumps(s, ensure_ascii=False, separators=(",", ":")) for s in donnees["sections"]]
    texte = compact[:-1] + ',"sections":[\n' + ",\n".join(lignes) + "\n]}"
    if json.loads(texte) != donnees:
        raise SystemExit("❌ vitrine : la réécriture du JSON en change le contenu")
    return texte


def sans_mention_de_version(donnees: dict) -> dict:
    """Le contenu sans les liens vers une release (`…/releases/tag/v…`) : ils dateraient la copie."""
    sections = []
    for section in donnees["sections"]:
        liens = section.get("liens")
        if isinstance(liens, list):
            garde = [l for l in liens if "/releases/tag/" not in str(l.get("adresse", ""))]
            section = {**section, "liens": garde}
        sections.append(section)
    return {**donnees, "sections": sections}


def litteral_brut(texte: str, retrait: str) -> str:
    """Une chaîne brute Swift sur plusieurs lignes (`#\"\"\"…\"\"\"#`), avec assez de `#`
    pour que rien du texte ne la ferme ni ne s'y lise comme un échappement."""
    dieses = "#"
    while f'"""{dieses}' in texte or f"\\{dieses}" in texte:
        dieses += "#"
    corps = "\n".join(retrait + ligne for ligne in texte.split("\n"))
    return f'{dieses}"""\n{corps}\n{retrait}"""{dieses}'


def une_copie(ctx, langue: str, chemin: str) -> tuple[str, list]:
    """La copie de `chemin`, relue et réécrite ; refusée si illisible, d'un autre format ou d'une
    autre langue que `langue`."""
    brut = ctx.lire_site(COMMIT, chemin)
    try:
        donnees = json.loads(brut.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as erreur:
        raise SystemExit(f"❌ vitrine : {chemin} illisible au commit {COMMIT} ({erreur})") from erreur
    if donnees.get("format") != FORMAT_CONNU or not isinstance(donnees.get("sections"), list):
        raise SystemExit(f"❌ vitrine : {chemin} n'est pas au format {FORMAT_CONNU} — l'app ne saurait pas le lire")
    if donnees.get("langue") != langue:
        raise SystemExit(f"❌ vitrine : {chemin} dit la langue {donnees.get('langue')!r}, {langue!r} attendue")
    return une_section_par_ligne(sans_mention_de_version(donnees)), [s.get("id") for s in donnees["sections"]]


def generer(ctx) -> str:
    corps, resume = "", []
    for langue, (chemin, nom) in CHEMINS.items():
        texte, ids = une_copie(ctx, langue, chemin)
        corps += (f"    /// `{chemin}` au commit épinglé par `scripts/generateurs/vitrine.py` ({RAISON}).\n"
                  f"    static let {nom} = {litteral_brut(texte, '    ')}\n\n")
        resume.append(f"{langue} : {len(ids)} sections ({', '.join(map(str, ids))})")
    cas = "".join(f"        case .{langue}: {nom}\n" for langue, (_, nom) in CHEMINS.items())
    corps += f"    /// La copie de `langue`.\n    static func json(_ langue: Langue) -> String {{\n        switch langue {{\n{cas}        }}\n    }}\n"
    ecrire_table(
        ctx, SORTIE, ", ".join(c for c, _ in CHEMINS.values()), "ContenuEmbarque",
        "Le contenu de la vitrine (coprofirst.fr), embarqué, une copie par langue : premier lancement et hors ligne (#51, #592).",
        corps, provenance=ctx.provenance_site(COMMIT))
    return f"{' ; '.join(resume)}, coprofirst-site {COMMIT[:7]}"
