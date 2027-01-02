# SPDX-FileCopyrightText: 2027 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Ce que le CONTRAT borne de la saisie d'un accès du parc (`AccesAdminBody`, #943) : la longueur du
code, du commentaire du conseil, de la note pour l'occupant et du numéro de dossier, dans `openapi.json`,
la pièce jointe de la release → `CoproFirst/Fonctions/EspaceCS/Badges/Genere/LimitesAcces.swift`.

La lecture d'une borne est écrite une fois, dans `_bornes.py`.
"""

from __future__ import annotations

from generateurs._bornes import autotest, bornes, corps, publie
from generateurs._commun import FONCTIONS, ecrire_table

SOURCES: list[str] = []
PIECES_JOINTES = ["openapi.json"]

SCHEMA = "AccesAdminBody"
#: Le champ du contrat → la borne lue, le nom généré, ce qu'elle dit.
BORNES = (
    ("code", "maxLength", "codeMax", "La référence gravée sur l'objet"),
    ("commentaire", "maxLength", "commentaireMax", "Le commentaire du conseil"),
    ("note_occupant", "maxLength", "noteMax", "La note pour l'occupant"),
    ("ticket_numero", "maxLength", "dossierMax", "Le numéro du dossier lié"),
)


def generer(ctx) -> str:
    autotest()
    lues = bornes(publie(ctx), SCHEMA, BORNES)
    ecrire_table(
        ctx, FONCTIONS / "EspaceCS" / "Badges" / "Genere" / "LimitesAcces.swift",
        f"pièce jointe openapi.json de la release ({SCHEMA})",
        "LimitesAcces",
        "Ce que le contrat borne de la saisie d'un accès du parc, et que le client généré n'expose pas (#943).",
        corps(lues))
    return ", ".join(f"{nom} {valeur}" for nom, valeur, _ in lues)
