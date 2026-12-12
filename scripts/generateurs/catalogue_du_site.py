# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'ANGLAIS DU SITE (#568) : `catalogueAnglais`, la table publiée par laquelle le site traduit ses
écrans (`tables-clients.json`, depuis v3.149.0) — clé : le texte français, valeur : son anglais relu.

L'app n'en embarque rien : `scripts/traductions_site.py` y confronte le catalogue de l'app, pour que
la même source française se dise en anglais comme le site la dit (`standards/11` §8 : mêmes libellés).
Elle se lit à la version que déclare `_plancher.TABLES_AU_DESSUS` : au plancher, la table n'existe pas.

→ `Langue/CatalogueDuSite.json` (données, sans en-tête : `REUSE.toml` le déclare).
"""

from __future__ import annotations

import json
import pathlib

SOURCES: list[str] = []  # la table catalogueAnglais de tables-clients.json

CATALOGUE_DU_SITE = pathlib.Path("Langue/CatalogueDuSite.json")


def entrees(valeur) -> dict[str, str]:
    """`{français: anglais}` de la table publiée ; une forme inattendue arrête la génération."""
    if not isinstance(valeur, dict) or not valeur or not all(
            isinstance(fr, str) and fr and isinstance(en, str) and en for fr, en in valeur.items()):
        raise SystemExit("❌ catalogueAnglais : une table de textes français → anglais était attendue")
    return dict(sorted(valeur.items()))


def generer(ctx) -> str:
    lues = entrees(ctx.table("catalogueAnglais"))
    contenu = {
        "source": f"{ctx.source_table('catalogueAnglais')}, tables-clients.json (GÉNÉRÉ par scripts/generer.py)",
        "catalogue": lues,
    }
    ctx.ecrire(CATALOGUE_DU_SITE, json.dumps(contenu, ensure_ascii=False, indent=1) + "\n")
    return f"{len(lues)} textes de l'anglais du site"


def autotest() -> None:
    assert entrees({"Oui": "Yes", "Annuler": "Cancel"}) == {"Annuler": "Cancel", "Oui": "Yes"}
    for mauvais in ({}, [], {"Oui": ""}, {"Oui": None}, {"": "Yes"}):
        try:
            entrees(mauvais)
        except SystemExit:
            continue
        raise AssertionError(f"catalogue du site : forme acceptée à tort — {mauvais}")
