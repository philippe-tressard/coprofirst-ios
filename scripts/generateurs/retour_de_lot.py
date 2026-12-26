# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La longueur d'un commentaire de bail (coprofirst#4055, #820), que le CONTRAT borne et que le client
généré n'expose pas : `maxLength` de `commentaire`, la MÊME dans les trois corps qui en portent un — rendre
un lot, le retirer, commenter un bail → `CoproFirst/Commun/Baux/Genere/LimitesDuCommentaire.swift`.

Lue à la release de la porte `retourDeLot` : le plancher n'a pas ces routes. Une borne qui différerait
d'un corps à l'autre arrête la génération : la feuille n'en connaît qu'une.
"""

from __future__ import annotations

import json
import pathlib

from generateurs._commun import DEPOT, _version, ecrire_table
from generateurs.audience import _nombre
from generateurs.contrat import AU_DESSUS_DU_PLANCHER, nullable

SOURCES: list[str] = []
PIECES_JOINTES = ["openapi.json"]

CORPS = ("CommentaireBail", "RetourLot", "RetraitLot")
CIBLE = pathlib.Path("CoproFirst/Commun/Baux/Genere/LimitesDuCommentaire.swift")


def borne(schema: dict) -> int:
    """`maxLength` de `commentaire`, la même dans les trois corps."""
    lues = {}
    for nom in CORPS:
        try:
            champ = nullable(schema["components"]["schemas"][nom]["properties"]["commentaire"])
            lues[nom] = _nombre(champ["maxLength"], f"{nom}.commentaire.maxLength")
        except (KeyError, TypeError) as erreur:
            raise SystemExit(f"❌ {nom}.commentaire.maxLength introuvable dans openapi.json : {erreur}") from erreur
    if len(set(lues.values())) != 1:
        raise SystemExit(f"❌ la longueur d'un commentaire diffère d'un corps à l'autre : {lues}")
    return lues[CORPS[0]]


def autotest() -> None:
    """Une même borne se lit ; une borne absente, ou qui diffère, arrête tout."""
    def schema(*longueurs) -> dict:
        return {"components": {"schemas": {
            nom: {"properties": {"commentaire": {"anyOf": [{"type": "string", "maxLength": n}, {"type": "null"}]}}}
            for nom, n in zip(CORPS, longueurs)}}}

    if borne(schema(5, 5, 5)) != 5:
        raise SystemExit("❌ autotest retour_de_lot : la borne commune devrait se lire")
    for cas in (schema(5, 5, 6), schema(5, 5), schema(5, 5, None)):
        try:
            borne(cas)
        except SystemExit:
            continue
        raise SystemExit("❌ autotest retour_de_lot : une borne absente ou différente aurait dû être refusée")


def generer(ctx) -> str:
    etiquette = AU_DESSUS_DU_PLANCHER["retourDeLot"][0]
    maximum = borne(json.loads(_version(etiquette).piece_jointe("openapi.json")))
    corps = "    /// Les caractères qu'accepte un commentaire ; au-delà, le serveur répond 422.\n"
    corps += f"    static let caracteres = {maximum}\n"
    ecrire_table(
        ctx, CIBLE, f"pièce jointe openapi.json de la release ({', '.join(CORPS)}, commentaire.maxLength)",
        "LimitesDuCommentaire", "Ce que le contrat borne d'un commentaire de bail (#820).", corps,
        provenance=f"{DEPOT} {etiquette} (au-dessus du plancher {ctx.version.etiquette}, porte `retourDeLot`)")
    return f"{maximum} caractères par commentaire de bail"
