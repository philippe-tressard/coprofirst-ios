# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Les énumérations OUVERTES du contrat du client (#444, #798), sorties de `contrat.py` (#934, 500 lignes) :
une énumération qu'une RÉPONSE sert s'ouvre (`anyOf` : ses valeurs connues, ou une valeur du même type), pour
qu'une valeur neuve d'une installation plus récente ne fasse plus tomber la réponse ; celle d'un ENVOI reste
fermée. Règles pures, éprouvées par `autotest`, que `contrat.autotest` joue."""

from __future__ import annotations

import json

from generateurs._greffe import schemas_nommes


def schemas_servis(schema: dict) -> set[str]:
    """Les schémas qu'une RÉPONSE nomme, directement ou par ceux qu'ils nomment."""
    schemas = schema.get("components", {}).get("schemas", {})
    servis: set[str] = set()
    for chemin in schema.get("paths", {}).values():
        for operation in chemin.values():
            if isinstance(operation, dict):
                schemas_nommes(operation.get("responses", {}), schemas, servis)
    return servis


#: Les types qu'une énumération s'ouvre : ceux que swift-openapi-generator sait énumérer.
TYPES_D_ENUMERATION = {"string": str, "integer": int}


def enumeration_ouverte(noeud) -> dict | None:
    """L'énumération que `noeud` OUVRE (`anyOf: [enum, son type]`, `ouvrir`), ou `None`.

    Le seul lieu qui reconnaît le motif : la génération, la concordance (une valeur
    retirée) et le juge de l'API simulée (une valeur hors de l'énumération) le lisent ici."""
    branches = noeud.get("anyOf") if isinstance(noeud, dict) else None
    if isinstance(branches, list) and len(branches) == 2 and isinstance(branches[0], dict) \
            and isinstance(branches[0].get("enum"), list):
        genre = branches[0].get("type", "string")
        if genre in TYPES_D_ENUMERATION and branches[1] == {"type": genre}:
            return branches[0]
    return None


def type_enumere(noeud: dict, valeurs: list, lieu: str) -> str:
    """`string` ou `integer` (#798) ; booléens, flottants, `number` et mélanges arrêtent la génération.
    `type(v) is` : en Python, `True` est aussi un `int`."""
    declare = noeud.get("type")
    declares = {t for t in (declare if isinstance(declare, list) else [declare]) if t not in (None, "null")}
    for nom, classe in TYPES_D_ENUMERATION.items():
        # Sans `type`, seules des chaînes se reconnaissent (`Literal` d'un schéma ancien).
        if declares <= {nom} and (declares or nom == "string") and all(type(v) is classe for v in valeurs):
            return nom
    raise SystemExit(f"❌ {lieu} : énumération ni de chaînes ni d'entiers, que l'app ne sait pas ouvrir (#444)")


def ouvrir(noeud, lieu: str):
    """Chaque énumération de `noeud` réécrite `anyOf: [l'énumération, son type]` (#444, #798).

    Le motif d'énumération OUVERTE que documente swift-openapi-generator (« Open enums »,
    Useful-OpenAPI-patterns) : la valeur connue se lit typée (`value1`), une valeur que le
    client ne connaît pas encore garde sa chaîne ou son entier (`value2`) au lieu de lever — une
    `DecodingError` faisait tomber la réponse ENTIÈRE (le Fil pour un rattachement neuf).
    Un `$ref` ne se suit pas : le schéma nommé s'ouvre lui-même s'il est servi. Une
    énumération rendue nullable (`type: [string, "null"]`) perd sa nullabilité : un champ
    facultatif absent ou `null` se décode en `nil` ; requis, la génération s'arrête.
    """
    if isinstance(noeud, list):
        return [ouvrir(n, lieu) for n in noeud]
    if not isinstance(noeud, dict):
        return noeud
    if isinstance(noeud.get("enum"), list):
        valeurs = [v for v in noeud["enum"] if v is not None]
        genre = type_enumere(noeud, valeurs, lieu)
        reste = {cle: valeur for cle, valeur in noeud.items() if cle not in ("enum", "type", "default")}
        return {**reste, "anyOf": [{"type": genre, "enum": valeurs}, {"type": genre}]}
    ouverts = {cle: ouvrir(valeur, f"{lieu}.{cle}") for cle, valeur in noeud.items()}
    for propriete in noeud.get("required", []) if isinstance(noeud.get("properties"), dict) else []:
        champ = noeud["properties"].get(propriete, {})
        if "enum" in champ and "null" in (champ.get("type") or []):
            raise SystemExit(f"❌ {lieu}.{propriete} : énumération requise ET nullable — "
                             "ouverte, elle ne lirait plus `null` (#444)")
    return ouverts


def enumerations_ouvertes(schema: dict) -> dict:
    """Ouvre (`ouvrir`) toute énumération d'un schéma SERVI ; celles qui ne servent qu'à
    l'envoi restent fermées : l'app n'y écrit que ce que le compilateur connaît."""
    schemas = schema.get("components", {}).get("schemas", {})
    for nom in sorted(schemas_servis(schema)):
        if nom in schemas:
            schemas[nom] = ouvrir(schemas[nom], nom)
    return schema


def enumerations_fermees_servies(schema: dict) -> list[str]:
    """Les énumérations encore FERMÉES d'un schéma servi : le juge de `ouvrir` (#444)."""
    schemas = schema.get("components", {}).get("schemas", {})
    fermees = []

    def chercher(noeud, lieu):
        if isinstance(noeud, dict):
            if isinstance(noeud.get("enum"), list):
                fermees.append(lieu)
            for cle, valeur in noeud.items():
                if cle == "anyOf" and enumeration_ouverte(noeud):
                    continue  # ouverte : l'énumération, puis sa chaîne
                chercher(valeur, f"{lieu}.{cle}")
        elif isinstance(noeud, list):
            for i, valeur in enumerate(noeud):
                chercher(valeur, f"{lieu}.{i}")

    for nom in sorted(schemas_servis(schema)):
        chercher(schemas.get(nom), nom)
    return fermees


#: Les mots réservés de Swift qu'un nom de propriété peut prendre : le générateur les
#: préfixe d'un `_` (`type` → `_type`, son énumération `_TypePayload`).
RESERVES_SWIFT = {"type", "protocol", "self", "class", "struct", "enum", "default", "case"}


def textuelle_ouverte(noeud) -> bool:
    """Seule une énumération de CHAÎNES se conforme à `EnumerationOuverte` (`RawValue == String`) :
    une d'entiers (`SignePlan.angle`, #798) reste ouverte sans `brute` — aucun écran ne la lit."""
    connue = enumeration_ouverte(noeud)
    return connue is not None and connue["type"] == "string"


def contient_textuelle(noeud) -> bool:
    if textuelle_ouverte(noeud):
        return True
    enfants = noeud.values() if isinstance(noeud, dict) else noeud if isinstance(noeud, list) else []
    return any(contient_textuelle(enfant) for enfant in enfants)


def types_ouverts(schema: dict) -> list[str]:
    """Le type Swift de chaque énumération ouverte, tel que le nomme le générateur
    (`namingStrategy: idiomatic`) : `Components.Schemas.StatutAcces`, ou
    `Components.Schemas.Annonce.TonPayload` pour celle d'une propriété. Une énumération
    ouverte plus profonde arrête la génération : son nom se déclarerait ici d'abord."""
    schemas = schema.get("components", {}).get("schemas", {})
    noms = []
    for nom in sorted(schemas_servis(schema)):
        sch = schemas.get(nom, {})
        if textuelle_ouverte(sch):
            noms.append(f"Components.Schemas.{nom}")
            continue
        for propriete, champ in sorted((sch.get("properties") or {}).items()):
            if textuelle_ouverte(champ):
                mot = "".join(part[:1].upper() + part[1:] for part in propriete.split("_"))
                noms.append(f"Components.Schemas.{nom}.{'_' if propriete in RESERVES_SWIFT else ''}{mot}Payload")
            elif contient_textuelle(champ):
                raise SystemExit(f"❌ {nom}.{propriete} : énumération ouverte imbriquée — nommer son type (#444)")
    return noms


def conformites_swift(ctx, noms: list[str]) -> str:
    corps = ctx.entete("openapi.json de la release (énumérations des schémas servis)")
    corps += "\n/// Chaque énumération de chaînes ouverte du contrat (#444) : `brute` et `connue(_:)` (`EnumerationOuverte`).\n"
    corps += "".join(f"extension {nom}: EnumerationOuverte {{}}\n" for nom in noms)
    return corps


def autotest_enumerations_entieres() -> None:
    """Une énumération d'ENTIERS servie s'ouvre aussi (#798), sans conformité Swift ; le reste est refusé."""
    angle = {"type": "integer", "enum": [0, 90], "default": 0}
    essai = {"paths": {"/x": {"get": {"responses": {"200": {"$ref": "#/components/schemas/Signe"}}}}},
             "components": {"schemas": {"Signe": {"properties": {
                 "angle": dict(angle), "autres": {"type": "array", "items": dict(angle)}}}}}}
    ouvert = enumerations_ouvertes(json.loads(json.dumps(essai)))
    attendu = {"anyOf": [{"type": "integer", "enum": [0, 90]}, {"type": "integer"}]}
    if ouvert["components"]["schemas"]["Signe"]["properties"]["angle"] != attendu:
        raise SystemExit("❌ autotest contrat : une énumération d'entiers servie ne s'ouvre pas")
    if enumerations_fermees_servies(ouvert) or types_ouverts(ouvert):
        raise SystemExit("❌ autotest contrat : une énumération d'entiers ouverte est mal jugée ou conformée")
    illisibles = ({"type": "boolean", "enum": [True]}, {"type": "integer", "enum": [True]},
                  {"type": "number", "enum": [1.5]}, {"type": "number", "enum": [1]},
                  {"type": "integer", "enum": [1, "a"]}, {"enum": [{"a": 1}]})
    for illisible in illisibles:
        try:
            ouvrir(dict(illisible), "essai")
        except SystemExit:
            continue
        raise SystemExit(f"❌ autotest contrat : {illisible} aurait dû arrêter la génération")


def autotest_enumerations() -> None:
    """Une énumération servie s'ouvre, celle de l'envoi reste fermée, le juge voit une fermée (#444)."""
    enum = {"type": "string", "enum": ["a", "b"]}
    essai = {"paths": {"/x": {"post": {"requestBody": {"$ref": "#/components/schemas/Envoi"},
                                       "responses": {"200": {"$ref": "#/components/schemas/Lu"}}}}},
             "components": {"schemas": {"Envoi": {"properties": {"e": dict(enum)}},
                                        "Lu": {"properties": {"e": {**enum, "type": ["string", "null"]},
                                                              "s": {"$ref": "#/components/schemas/S"}}},
                                        "S": dict(enum)}}}
    ouvert = enumerations_ouvertes(json.loads(json.dumps(essai)))
    attendu = {"anyOf": [{"type": "string", "enum": ["a", "b"]}, {"type": "string"}]}
    lu = ouvert["components"]["schemas"]
    if lu["Lu"]["properties"]["e"] != attendu or lu["S"] != attendu or lu["Envoi"] != essai["components"]["schemas"]["Envoi"]:
        raise SystemExit("❌ autotest contrat : une énumération servie ne s'ouvre pas, ou celle de l'envoi s'ouvre")
    if enumerations_fermees_servies(ouvert) or enumerations_fermees_servies(essai) != ["Lu.properties.e", "S"]:
        raise SystemExit("❌ autotest contrat : le juge des énumérations fermées se trompe")
    requise = json.loads(json.dumps(essai))
    requise["components"]["schemas"]["Lu"]["required"] = ["e"]
    try:
        enumerations_ouvertes(requise)
    except SystemExit:
        return
    raise SystemExit("❌ autotest contrat : une énumération requise et nullable aurait dû arrêter la génération")


def autotest() -> None:
    """Les énumérations de chaînes (#444), puis celles d'entiers (#798)."""
    autotest_enumerations()
    autotest_enumerations_entieres()
