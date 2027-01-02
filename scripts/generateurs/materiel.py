# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Ce que le CONTRAT borne d'une fiche de « Matériel & clés » (coprofirst#4362, #910) et que le
client généré n'expose pas : la quantité la plus large, celle d'un stock (`maximum` de
`ObjetCree.quantite`) et la longueur de chaque texte (`maxLength`), dans `openapi.json`, la
pièce jointe de la release → `CoproFirst/Fonctions/EspaceCS/Materiel/Genere/LimitesMateriel.swift`.

La lecture d'une borne est écrite une fois, dans `_bornes.py` (#943).

Le schéma est au plancher depuis v4.82.4 (#897) : il se lit à la version générée.
"""

from __future__ import annotations

from generateurs._bornes import autotest, bornes, corps, publie
from generateurs._commun import FONCTIONS, ecrire_table

SOURCES: list[str] = []
PIECES_JOINTES = ["openapi.json"]

SCHEMA = "ObjetCree"
#: Le champ du contrat → la borne lue, le nom généré, ce qu'elle dit.
BORNES = (
    ("quantite", "maximum", "quantiteMax", "La quantité la plus large, celle d'un stock"),
    ("libelle", "maxLength", "libelleMax", "Le nom"),
    ("rangement", "maxLength", "rangementMax", "Le rangement"),
    ("repere", "maxLength", "repereMax", "Le repère de l'étiquette"),
    ("note", "maxLength", "noteMax", "La note"),
)


def generer(ctx) -> str:
    autotest()
    lues = bornes(publie(ctx), SCHEMA, BORNES)
    ecrire_table(
        ctx, FONCTIONS / "EspaceCS" / "Materiel" / "Genere" / "LimitesMateriel.swift",
        f"pièce jointe openapi.json de la release ({SCHEMA})",
        "LimitesMateriel",
        "Ce que le contrat borne d'une fiche de « Matériel & clés », et que le client généré n'expose pas (#910).",
        corps(lues))
    return ", ".join(f"{nom} {valeur}" for nom, valeur, _ in lues)
