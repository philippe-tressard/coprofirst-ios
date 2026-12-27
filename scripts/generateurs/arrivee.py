# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Ce que le CONTRAT borne d'une arrivée ou d'un achat déclaré (coprofirst#4130, #837), et que le client généré
n'expose pas : longueurs des champs et nombre de biens → `CoproFirst/Commun/Arrivee/Genere/LimitesArrivee.swift`.

La route est au-dessus du plancher : ses bornes se lisent dans la release qui la publie, celle de sa porte.
"""

from __future__ import annotations

import json
import pathlib

from generateurs._commun import _version, ecrire_table
from generateurs.audience import _nombre
from generateurs.contrat import AU_DESSUS_DU_PLANCHER, nullable

SOURCES: list[str] = []
PIECES_JOINTES = ["openapi.json"]

PORTE = "arriveeDeclaree"
#: Les deux corps envoyés — la personne, le conseil — portent les mêmes bornes.
CORPS = ("ArriveeSaisie", "ArriveeCompletee")
CIBLE = pathlib.Path("CoproFirst/Commun/Arrivee/Genere/LimitesArrivee.swift")
#: constante → (champ, borne, ce qu'elle dit) ; le numéro d'un bien se lit de `BienSaisi`.
BORNES = {
    "ancien": ("ancien_coproprietaire", "maxLength", "Les caractères du nom de l'ancien copropriétaire."),
    "interphone": ("nom_interphone", "maxLength", "Les caractères du nom pour l'interphone."),
    "societe": ("societe", "maxLength", "Les caractères du nom de la société."),
    "biens": ("biens", "maxItems", "Les biens d'une même déclaration."),
}


def bornes(schema: dict) -> dict[str, int]:
    """Chaque borne, la même dans les deux corps, et la longueur du numéro d'un bien."""
    schemas = schema.get("components", {}).get("schemas", {})

    def lire(corps: str, champ: str, cle: str) -> int:
        try:
            return _nombre(nullable(schemas[corps]["properties"][champ])[cle], f"{corps}.{champ}.{cle}")
        except (KeyError, TypeError) as erreur:
            raise SystemExit(f"❌ {corps}.{champ}.{cle} introuvable dans openapi.json : {erreur}") from erreur

    lues = {}
    for nom, (champ, cle, _) in BORNES.items():
        valeurs = {corps: lire(corps, champ, cle) for corps in CORPS}
        if len(set(valeurs.values())) != 1:
            raise SystemExit(f"❌ {champ}.{cle} diffère d'un corps à l'autre : {valeurs}")
        lues[nom] = valeurs[CORPS[0]]
    return lues | {"numero": lire("BienSaisi", "numero", "maxLength")}


def autotest() -> None:
    """Les bornes communes se lisent ; une borne absente, ou qui diffère, arrête tout."""
    def corps(biens) -> dict:
        texte = {"anyOf": [{"type": "string", "maxLength": 5}, {"type": "null"}]}
        return {"properties": {"ancien_coproprietaire": texte, "nom_interphone": texte, "societe": texte,
                               "biens": {"type": "array", "maxItems": biens}}}

    def schema(*biens) -> dict:
        numero = {"anyOf": [{"type": "string", "maxLength": 2}, {"type": "null"}]}
        return {"components": {"schemas": {"BienSaisi": {"properties": {"numero": numero}}}
                               | {nom: corps(n) for nom, n in zip(CORPS, biens)}}}

    if bornes(schema(3, 3)) != {"ancien": 5, "interphone": 5, "societe": 5, "biens": 3, "numero": 2}:
        raise SystemExit("❌ autotest arrivee : les bornes communes devraient se lire")
    for cas in (schema(3, 4), schema(3), schema(3, None)):
        try:
            bornes(cas)
        except SystemExit:
            continue
        raise SystemExit("❌ autotest arrivee : une borne absente ou différente aurait dû être refusée")


def generer(ctx) -> str:
    version = _version(AU_DESSUS_DU_PLANCHER[PORTE][0])
    lues = bornes(json.loads(version.piece_jointe("openapi.json")))
    dits = {nom: dit for nom, (_, _, dit) in BORNES.items()} | {"numero": "Les caractères du numéro d'un bien."}
    corps = "".join(f"    /// {dits[nom]}\n    static let {nom} = {valeur}\n" for nom, valeur in lues.items())
    ecrire_table(
        ctx, CIBLE, f"pièce jointe openapi.json de la release {version.etiquette} ({', '.join(CORPS)}, BienSaisi)",
        "LimitesArrivee", "Ce que le contrat borne d'une arrivée ou d'un achat déclaré (#837) ; au-delà, 422.", corps)
    return f"{len(lues)} bornes d'une arrivée déclarée"
