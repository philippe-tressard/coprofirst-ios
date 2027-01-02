# SPDX-FileCopyrightText: 2027 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Lire ce que le CONTRAT borne d'un schéma (`maximum`, `maxLength`) et que le client généré n'expose pas :
une seule écriture, pour « Matériel & clés » (#910) et pour un accès du parc (#943).

swift-openapi-generator ne rend d'un champ que son type : la borne se perd. Écrite à la main dans la
feuille, elle aurait divergé le jour où le serveur la change (`standards/09` §8).
"""

from __future__ import annotations

import json

#: (champ du contrat, borne lue, nom généré, ce qu'elle dit)
Borne = tuple[str, str, str, str]


def bornes(contrat: dict, schema: str, declarees: tuple[Borne, ...]) -> list[tuple[str, int, str]]:
    """Chaque borne déclarée, lue dans `schema` : un entier d'au moins 1, sinon tout s'arrête."""
    try:
        champs = contrat["components"]["schemas"][schema]["properties"]
    except (KeyError, TypeError) as erreur:
        raise SystemExit(f"❌ {schema} introuvable dans openapi.json : {erreur}") from erreur
    lues = []
    for champ, cle, nom, quoi in declarees:
        # Un champ facultatif pose sa borne dans la branche non nulle de son `anyOf`.
        declare = champs.get(champ, {})
        valeur = next((b[cle] for b in [declare, *declare.get("anyOf", [])] if cle in b), None)
        # Le contrat écrit `99.0` ; `bool` est un `int` en Python : un `true` ne passe pas pour une borne.
        if isinstance(valeur, bool) or not isinstance(valeur, (int, float)) or valeur != int(valeur) or valeur < 1:
            raise SystemExit(f"❌ {schema}.{champ}.{cle} n'est pas un entier d'au moins 1 : {valeur!r}")
        lues.append((nom, int(valeur), f"{quoi} (`{cle}` de `{schema}.{champ}`)"))
    return lues


def publie(ctx) -> dict:
    """Le contrat de la version générée."""
    try:
        return json.loads(ctx.version.piece_jointe("openapi.json"))
    except ValueError as erreur:
        raise SystemExit(f"❌ openapi.json de {ctx.version.etiquette} illisible : {erreur}") from erreur


def corps(lues: list[tuple[str, int, str]]) -> str:
    """Les constantes Swift de bornes lues."""
    return "".join(f"    /// {quoi}.\n    static let {nom} = {valeur}\n" for nom, valeur, quoi in lues)


def autotest() -> None:
    """Le lecteur refuse ce qui n'est pas une borne, et lit `99.0` comme 99."""
    declarees: tuple[Borne, ...] = (("quantite", "maximum", "quantiteMax", "q"), ("note", "maxLength", "noteMax", "n"))

    def contrat(**champs) -> dict:
        complet = {champ: {cle: 5} for champ, cle, _, _ in declarees}
        complet.update(champs)
        return {"components": {"schemas": {"Essai": {"properties": complet}}}}
    lues = dict((n, v) for n, v, _ in bornes(contrat(
        quantite={"maximum": 99.0}, note={"anyOf": [{"type": "string", "maxLength": 7}, {"type": "null"}]}),
        "Essai", declarees))
    assert (lues["quantiteMax"], lues["noteMax"]) == (99, 7), lues
    for fautif in ({"maximum": True}, {"maximum": 0}, {"maximum": 1.5}, {}):
        try:
            bornes(contrat(quantite=fautif), "Essai", declarees)
        except SystemExit:
            continue
        raise AssertionError(f"une borne fautive est passée : {fautif}")
