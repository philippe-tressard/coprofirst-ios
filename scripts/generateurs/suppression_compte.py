# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La longueur du commentaire qui accompagne la suppression d'un compte (#875), que le CONTRAT borne et que le
client généré n'expose pas : `maxLength` de `motif` →
`CoproFirst/Fonctions/Profil/SuppressionCompte/Genere/LimitesSuppressionCompte.swift`.
"""

from __future__ import annotations

import json
import pathlib

from generateurs._commun import ecrire_table
from generateurs.audience import _nombre
from generateurs.contrat import nullable

SOURCES: list[str] = []
PIECES_JOINTES = ["openapi.json"]

CORPS, CHAMP = "DemandeSuppressionCreate", "motif"
CIBLE = pathlib.Path("CoproFirst/Fonctions/Profil/SuppressionCompte/Genere/LimitesSuppressionCompte.swift")


def borne(schema: dict) -> int:
    try:
        champ = nullable(schema["components"]["schemas"][CORPS]["properties"][CHAMP])
        return _nombre(champ["maxLength"], f"{CORPS}.{CHAMP}.maxLength")
    except (KeyError, TypeError) as erreur:
        raise SystemExit(f"❌ {CORPS}.{CHAMP}.maxLength introuvable dans openapi.json : {erreur}") from erreur


def autotest() -> None:
    """La borne se lit ; absente, elle arrête tout."""
    def schema(champ: dict) -> dict:
        return {"components": {"schemas": {CORPS: {"properties": {CHAMP: {"anyOf": [champ, {"type": "null"}]}}}}}}

    if borne(schema({"type": "string", "maxLength": 5})) != 5:
        raise SystemExit("❌ autotest suppression_compte : la borne devrait se lire")
    try:
        borne(schema({"type": "string"}))
    except SystemExit:
        return
    raise SystemExit("❌ autotest suppression_compte : une borne absente aurait dû être refusée")


def generer(ctx) -> str:
    maximum = borne(json.loads(ctx.version.piece_jointe("openapi.json")))
    corps = "    /// Les caractères qu'accepte le commentaire ; au-delà, le serveur répond 422.\n"
    corps += f"    static let commentaire = {maximum}\n"
    ecrire_table(
        ctx, CIBLE, f"pièce jointe openapi.json de la release ({CORPS}, {CHAMP}.maxLength)",
        "LimitesSuppressionCompte", "Ce que le contrat borne de la suppression d'un compte (#875).", corps)
    return f"{maximum} caractères au commentaire d'une suppression de compte"
