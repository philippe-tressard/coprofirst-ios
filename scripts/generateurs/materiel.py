# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Ce que le CONTRAT borne d'une fiche de « Matériel & clés » (coprofirst#4362, #910) et que le
client généré n'expose pas : le nombre d'exemplaires sous un repère (`maximum` de
`ObjetCree.quantite`) et la longueur de chaque texte (`maxLength`), dans `openapi.json`, la
pièce jointe de la release → `CoproFirst/Fonctions/EspaceCS/Materiel/Genere/LimitesMateriel.swift`.

swift-openapi-generator ne rend d'un champ que son type : la borne se perd. Écrite à la main dans
la feuille, elle aurait divergé le jour où le serveur la change (`standards/09` §8).

Le schéma vit AU-DESSUS du plancher : il se lit à la release de sa porte
(`contrat.AU_DESSUS_DU_PLANCHER`), comme le contrat du client le greffe ; une version qui le sert
déjà (la concordance d'une montée) le lit chez elle.
"""

from __future__ import annotations

import json

from generateurs import contrat
from generateurs._commun import FONCTIONS, ecrire_table
from generateurs._source import Version

SOURCES: list[str] = []
PIECES_JOINTES = ["openapi.json"]

PORTE = "materielEtCles"
SCHEMA = "ObjetCree"
#: Le champ du contrat → la borne lue, le nom généré, ce qu'elle dit.
BORNES = (
    ("quantite", "maximum", "quantiteMax", "Les exemplaires identiques sous un seul repère"),
    ("libelle", "maxLength", "libelleMax", "Le nom"),
    ("rangement", "maxLength", "rangementMax", "Le rangement"),
    ("repere", "maxLength", "repereMax", "Le repère de l'étiquette"),
    ("note", "maxLength", "noteMax", "La note"),
)


def bornes(schema: dict) -> list[tuple[str, int, str]]:
    """Chaque borne de `BORNES`, lue dans `SCHEMA` : un entier d'au moins 1, sinon tout s'arrête."""
    try:
        champs = schema["components"]["schemas"][SCHEMA]["properties"]
    except (KeyError, TypeError) as erreur:
        raise SystemExit(f"❌ {SCHEMA} introuvable dans openapi.json : {erreur}") from erreur
    lues = []
    for champ, cle, nom, quoi in BORNES:
        # Un champ facultatif pose sa borne dans la branche non nulle de son `anyOf`.
        declare = champs.get(champ, {})
        valeur = next((b[cle] for b in [declare, *declare.get("anyOf", [])] if cle in b), None)
        # Le contrat écrit `99.0` ; `bool` est un `int` en Python : un `true` ne passe pas pour une borne.
        if isinstance(valeur, bool) or not isinstance(valeur, (int, float)) or valeur != int(valeur) or valeur < 1:
            raise SystemExit(f"❌ {SCHEMA}.{champ}.{cle} n'est pas un entier d'au moins 1 : {valeur!r}")
        lues.append((nom, int(valeur), f"{quoi} (`{cle}` de `{SCHEMA}.{champ}`)"))
    return lues


def publie(ctx) -> tuple[dict, str]:
    """Le contrat qui déclare `SCHEMA`, et la version où il est lu."""
    try:
        schema = json.loads(ctx.version.piece_jointe("openapi.json"))
    except ValueError as erreur:
        raise SystemExit(f"❌ openapi.json de {ctx.version.etiquette} illisible : {erreur}") from erreur
    if SCHEMA in schema.get("components", {}).get("schemas", {}):
        return schema, ctx.version.etiquette
    declaree = contrat.AU_DESSUS_DU_PLANCHER.get(PORTE)
    if declaree is None:
        raise SystemExit(f"❌ {SCHEMA} absent de {ctx.version.etiquette}, et la porte {PORTE} n'est plus déclarée")
    return json.loads(Version(declaree[0]).piece_jointe("openapi.json")), declaree[0]


def autotest() -> None:
    """Le lecteur refuse ce qui n'est pas une borne, et lit `99.0` comme 99."""
    def schema(**champs) -> dict:
        complet = {champ: {cle: 5} for champ, cle, _, _ in BORNES}
        complet.update(champs)
        return {"components": {"schemas": {SCHEMA: {"properties": complet}}}}
    lues = dict((n, v) for n, v, _ in bornes(schema(
        quantite={"maximum": 99.0}, note={"anyOf": [{"type": "string", "maxLength": 7}, {"type": "null"}]})))
    assert (lues["quantiteMax"], lues["noteMax"]) == (99, 7), lues
    for fautif in ({"maximum": True}, {"maximum": 0}, {"maximum": 1.5}, {}):
        try:
            bornes(schema(quantite=fautif))
        except SystemExit:
            continue
        raise AssertionError(f"une borne fautive est passée : {fautif}")


def generer(ctx) -> str:
    autotest()
    schema, etiquette = publie(ctx)
    lues = bornes(schema)
    corps = "".join(f"    /// {quoi}.\n    static let {nom} = {valeur}\n" for nom, valeur, quoi in lues)
    ecrire_table(
        ctx, FONCTIONS / "EspaceCS" / "Materiel" / "Genere" / "LimitesMateriel.swift",
        f"pièce jointe openapi.json de la release {etiquette} ({SCHEMA}, au-dessus du plancher : porte {PORTE})",
        "LimitesMateriel",
        "Ce que le contrat borne d'une fiche de « Matériel & clés », et que le client généré n'expose pas (#910).",
        corps)
    return ", ".join(f"{nom} {valeur}" for nom, valeur, _ in lues)
