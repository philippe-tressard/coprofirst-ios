# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le CONTRAT d'API : `openapi.json`, la pièce jointe de la release de coprofirst
(coprofirst#2456), normalisée pour swift-openapi-generator
→ `Paquets/ClientAPI/Sources/ClientAPI/openapi.json` et `PROVENANCE-OPENAPI.md` ;
et la version de ce contrat → `CoproFirst/Session/ContratDuPlancher.swift`
(`VersionContrat.plancher`) : sous elle, la découverte dit que la résidence doit être
mise à jour (#83).

La version se lit dans ce que la release PUBLIE : `info.version` d'`openapi.json`, la
version que chaque installation sert en `version_contrat` (GET /config) — jamais dans les
sources de l'API (#237 ; `api/app/contrat/reference.json` la tenait, coprofirst la
recopie dans le contrat publié). Hors de X.Y.Z, la génération s'arrête (#86).

Le client se génère depuis ce fichier à chaque build ; aucune route ne s'écrit à la
main. Seule la copie de l'app est normalisée, jamais le contrat publié.

Une route servie AU-DESSUS du plancher (#286) se déclare dans `AU_DESSUS_DU_PLANCHER` :
elle se prend telle que la publie la release qui l'introduit, avec les schémas qu'elle
nomme, et s'AJOUTE au contrat du plancher — rien de ce qu'il porte ne change. L'app ne
l'appelle que derrière sa PORTE, générée ici dans `ContratDuPlancher.swift` à la version
du contrat de cette release : `installation.sert(.<porte>)`.
"""

from __future__ import annotations

import json
import pathlib
import re

from generateurs import _plancher
from generateurs._commun import refuser_au_plancher
from generateurs._source import Version

SOURCES: list[str] = []  # tout vient du contrat publié (#237)
PIECES_JOINTES = ["openapi.json"]

CLIENT = pathlib.Path("Paquets/ClientAPI")
CONTRAT = CLIENT / "Sources" / "ClientAPI" / "openapi.json"
PLANCHER_SWIFT = pathlib.Path("CoproFirst/Session/ContratDuPlancher.swift")
VERSION = re.compile(r"^(\d+)\.(\d+)\.(\d+)$")

#: Les routes servies au-dessus du plancher, par PORTE : la release qui les publie, ce
#: qu'elles ouvrent, et leurs chemins. Le jour où le plancher les sert, la génération
#: échoue : la déclaration se retire, et la porte avec elle (comme `AuDessusDuPlancher`
#: pour un champ, #89).
AU_DESSUS_DU_PLANCHER: dict[str, tuple[str, str, tuple[str, ...]]] = {
    # « moderation » (v3.118.0, /masquages) : au plancher depuis v3.121.2 (#313), retirée.
    # « agenda » (v3.128.0, /tickets/{ticket_id}/agenda, #435) : au plancher depuis v3.130.1
    # (#451), retirée.
    # Le fichier `.ics` (`/agenda.ics`) ne se déclare pas : l'app ajoute le rendez-vous par
    # la feuille du système, et le site retire lui-même « Fichier .ics » des autres
    # agendas d'un appareil Apple (`autresAgendas`, coprofirst#3164).
    # « televisions » (v3.131.0, /televisions, la TV du compte, #443) et « mesureParJeton »
    # (v3.132.0, la mesure d'audience par jeton d'appareil, #456) : au plancher depuis v3.133.14
    # (#473), retirées ; `portee` du jeton d'appareil se lit par le type généré.
    # « manuelAnglais » (v3.148.0, contrat 3.5.0, le manuel en anglais, #554) : au plancher depuis
    # v3.149.3 (#569), retirée ; son chemin se lit dans `cheminsDuManuel` (generateurs/manuel.py).
    # « constatsTelecommandes » (v3.157.0, contrat 3.14.0, /acces/admin/constats-telecommandes,
    # coprofirst#3698, #3702) : au plancher depuis v3.158.1 (#686), retirée.
    # La proposition de reclassement d'un dossier Bug, à son auteur (coprofirst#3733, lot 2c, #717) :
    # lue avec le dossier, décidée par l'encart de la fiche (`PropositionReclassement`).
    "reclassement": ("v4.6.0", "la proposition de reclassement d'un dossier Bug",
                     ("/tickets/{ticket_id}/reclassement",)),
    # Un badge du lot confié à une personne extérieure, ou repris (coprofirst#3777, #720) : offert
    # dans Mes lots & accès sur `peut_confier`, relu dans le corps servi (`ConfiablesServis`).
    "personneExterieure": ("v4.7.0", "un badge du lot confié à une personne extérieure",
                           ("/acces/{type_cle}/{objet_id}/personne-exterieure",)),
    # Le conseil enregistre le locataire qui emménage, sur un lot dont le copropriétaire n'a pas de
    # compte (coprofirst#3778, #723) : la liste du conseil, le geste, sa correction, la fin du bail.
    "arrivants": ("v4.9.0", "le locataire qui emménage, enregistré par le conseil",
                  ("/bailleur/baux-du-conseil", "/bailleur/arrivants", "/bailleur/arrivants/{bail_id}",
                   "/bailleur/arrivants/{bail_id}/terminer")),
    # La connexion par passkey (coprofirst#3775), obligatoire pour l'administrateur inscrit depuis
    # v4.17.0 (#725) : présentée par ASAuthorization, sur les seuls domaines des droits de l'app
    # (`PasskeysDeLApp.domaines`).
    "passkeys": ("v4.10.0", "la connexion par passkey",
                 ("/auth/passkeys/connexion/defi", "/auth/passkeys/connexion")),
    # Espace CS › Fiches (coprofirst#3780, #746), à v4.27.0 et non à la release qui l'a publié : `occupants`,
    # tous les occupants d'un lot, y remplace `occupant`, déprécié (coprofirst#3946) ; `porteurs` d'un accès
    # et `auteur` d'un dossier y nomment chaque personne (coprofirst#3954, #755). Le PDF (`…/pdf`) reste au site.
    "fiches": ("v4.27.0", "les fiches des personnes et des lots, au conseil",
               ("/admin/fiches/recherche", "/admin/fiches/personnes/{compte_id}", "/admin/fiches/lots/{lot_id}")),
    # Les badges d'un bail (coprofirst#3934, #754) : le conseil confie et reprend ceux du lot tant qu'aucun
    # copropriétaire n'y est inscrit (`acces_par_le_conseil`, servi), et chacun relit qui a remis quoi.
    # Le bailleur transfère les siens par le site : l'app ne lui en porte que l'historique.
    "accesDuBail": ("v4.25.0", "les badges d'un bail, confiés par le conseil, et leur historique",
                    ("/bailleur/arrivants/{bail_id}/acces", "/bailleur/arrivants/{bail_id}/remettre-acces",
                     "/bailleur/arrivants/{bail_id}/rendre-acces", "/bailleur/arrivants/{bail_id}/acces/historique",
                     "/bailleur/baux/{bail_id}/acces/historique")),
    # Le message de bienvenue d'un nouveau locataire (coprofirst#3935, #760) : une fois par personne, le
    # serveur refuse le second (409). `bienvenue_publiee`, sur le bail, se relit dans le corps servi.
    "bienvenue": ("v4.27.0", "le message de bienvenue d'un locataire, publié par le conseil",
                  ("/bailleur/arrivants/{bail_id}/bienvenue",)),
    # Où est chaque badge, sous son bail (coprofirst#3955, #756) : UNE lecture pour tous les baux en cours. La même
    # release sert la date d'entrée inconnue (coprofirst#3956) et reprend aussi un badge du lot sans bail
    # (coprofirst#3962) : une seule porte pour les trois.
    "badgesDesBaux": ("v4.28.0", "les badges sous chaque bail, et sa date d'entrée facultative",
                      ("/bailleur/acces-des-baux", "/bailleur/acces-des-baux-du-conseil")),
}


def nullable(noeud):
    """`anyOf: [X, {type: null}]` → X rendu nullable (forme OpenAPI 3.1 `type: [t, "null"]`).

    FastAPI écrit ainsi tout champ `Optional[...]`, et swift-openapi-generator 1.14
    ne lit pas cette forme : il SUPPRIME le champ en silence (« Schema "null" is
    not supported, skipping ») — `TicketRead` y perdait `me_concerne`,
    `perimetre_cible`, `auteur_nom`… Pour une référence (`$ref`), la nullabilité
    tombe : un champ facultatif absent ou `null` se décode en `nil` de toute façon.
    """
    if isinstance(noeud, list):
        return [nullable(n) for n in noeud]
    if not isinstance(noeud, dict):
        return noeud
    noeud = {cle: nullable(valeur) for cle, valeur in noeud.items()}
    branches = noeud.get("anyOf")
    if isinstance(branches, list) and {"type": "null"} in branches:
        autres = [b for b in branches if b != {"type": "null"}]
        if len(autres) == 1:
            seule = dict(autres[0])
            if isinstance(seule.get("type"), str):
                seule["type"] = [seule["type"], "null"]
            reste = {cle: valeur for cle, valeur in noeud.items() if cle != "anyOf"}
            return {**seule, **reste} if "$ref" not in seule else seule
    return noeud


def sans_cookies(schema: dict) -> dict:
    """Retire les paramètres `in: cookie` de chaque route (#26).

    Le serveur déclare ses cookies de session (`access_token`, `refresh_token`)
    comme paramètres de chaque route ; swift-openapi-generator ne sait pas les
    générer et le dit ~390 fois au build (« Cookie params is not supported »),
    noyant les avertissements qui comptent. L'app n'a pas à les passer : iOS
    (`URLSession` et son stockage de cookies) les envoie seul.
    """
    for chemin in schema.get("paths", {}).values():
        for cible in [chemin, *(o for o in chemin.values() if isinstance(o, dict))]:
            if "parameters" in cible:
                gardes = [p for p in cible["parameters"] if p.get("in") != "cookie"]
                if gardes:
                    cible["parameters"] = gardes
                else:
                    del cible["parameters"]
    return schema


def schemas_servis(schema: dict) -> set[str]:
    """Les schémas qu'une RÉPONSE nomme, directement ou par ceux qu'ils nomment."""
    schemas = schema.get("components", {}).get("schemas", {})
    servis: set[str] = set()
    for chemin in schema.get("paths", {}).values():
        for operation in chemin.values():
            if isinstance(operation, dict):
                schemas_nommes(operation.get("responses", {}), schemas, servis)
    return servis


def enumeration_ouverte(noeud) -> dict | None:
    """L'énumération que `noeud` OUVRE (`anyOf: [enum, string]`, `ouvrir`), ou `None`.

    Le seul lieu qui reconnaît le motif : la génération, la concordance (une valeur
    retirée) et le juge de l'API simulée (une valeur hors de l'énumération) le lisent ici."""
    branches = noeud.get("anyOf") if isinstance(noeud, dict) else None
    if isinstance(branches, list) and len(branches) == 2 and branches[1] == {"type": "string"} \
            and isinstance(branches[0], dict) and isinstance(branches[0].get("enum"), list):
        return branches[0]
    return None


def ouvrir(noeud, lieu: str):
    """Chaque énumération de `noeud` réécrite `anyOf: [l'énumération, string]` (#444).

    Le motif d'énumération OUVERTE que documente swift-openapi-generator (« Open enums »,
    Useful-OpenAPI-patterns) : la valeur connue se lit typée (`value1`), une valeur que le
    client ne connaît pas encore garde sa chaîne (`value2`) au lieu de lever — une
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
        if not all(isinstance(v, str) for v in valeurs):
            raise SystemExit(f"❌ {lieu} : énumération non textuelle, que l'app ne sait pas ouvrir (#444)")
        reste = {cle: valeur for cle, valeur in noeud.items() if cle not in ("enum", "type", "default")}
        return {**reste, "anyOf": [{"type": "string", "enum": valeurs}, {"type": "string"}]}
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


def contient_ouverte(noeud) -> bool:
    if enumeration_ouverte(noeud):
        return True
    enfants = noeud.values() if isinstance(noeud, dict) else noeud if isinstance(noeud, list) else []
    return any(contient_ouverte(enfant) for enfant in enfants)


def types_ouverts(schema: dict) -> list[str]:
    """Le type Swift de chaque énumération ouverte, tel que le nomme le générateur
    (`namingStrategy: idiomatic`) : `Components.Schemas.StatutAcces`, ou
    `Components.Schemas.Annonce.TonPayload` pour celle d'une propriété. Une énumération
    ouverte plus profonde arrête la génération : son nom se déclarerait ici d'abord."""
    schemas = schema.get("components", {}).get("schemas", {})
    noms = []
    for nom in sorted(schemas_servis(schema)):
        sch = schemas.get(nom, {})
        if enumeration_ouverte(sch):
            noms.append(f"Components.Schemas.{nom}")
            continue
        for propriete, champ in sorted((sch.get("properties") or {}).items()):
            if enumeration_ouverte(champ):
                mot = "".join(part[:1].upper() + part[1:] for part in propriete.split("_"))
                noms.append(f"Components.Schemas.{nom}.{'_' if propriete in RESERVES_SWIFT else ''}{mot}Payload")
            elif contient_ouverte(champ):
                raise SystemExit(f"❌ {nom}.{propriete} : énumération ouverte imbriquée — nommer son type (#444)")
    return noms


def conformites_swift(ctx, noms: list[str]) -> str:
    corps = ctx.entete("openapi.json de la release (énumérations des schémas servis)")
    corps += "\n/// Chaque énumération ouverte du contrat (#444) : `brute` et `connue(_:)` (`EnumerationOuverte`).\n"
    corps += "".join(f"extension {nom}: EnumerationOuverte {{}}\n" for nom in noms)
    return corps


def schemas_nommes(noeud, schemas: dict, vus: set[str] | None = None) -> set[str]:
    """Les schémas que `noeud` nomme (`#/components/schemas/X`), et ceux qu'ils nomment."""
    vus = set() if vus is None else vus
    if isinstance(noeud, dict):
        ref = noeud.get("$ref")
        if isinstance(ref, str) and ref.startswith("#/components/schemas/"):
            nom = ref.rsplit("/", 1)[-1]
            if nom not in vus:
                vus.add(nom)
                schemas_nommes(schemas.get(nom), schemas, vus)
        for valeur in noeud.values():
            schemas_nommes(valeur, schemas, vus)
    elif isinstance(noeud, list):
        for valeur in noeud:
            schemas_nommes(valeur, schemas, vus)
    return vus


def ajouter_routes(base: dict, publie: dict, chemins, origine: str) -> list[str]:
    """Ajoute à `base` les `chemins` du contrat `publie` et les schémas qu'ils nomment.

    Ajout SEULEMENT : un chemin que `base` sert déjà, absent de `publie`, ou un schéma
    homonyme d'une autre forme arrête la génération — le client du plancher ne change
    jamais en silence. Rend les schémas ajoutés."""
    schemas = publie.get("components", {}).get("schemas", {})
    cibles = base.setdefault("components", {}).setdefault("schemas", {})
    ajoutes = []
    for chemin in chemins:
        if chemin in base.get("paths", {}):
            raise SystemExit(f"❌ {chemin} : le plancher le sert déjà — retirer sa déclaration "
                             "(AU_DESSUS_DU_PLANCHER) et sa porte")
        if chemin not in publie.get("paths", {}):
            raise SystemExit(f"❌ {chemin} : absent du contrat de {origine}")
        base["paths"][chemin] = publie["paths"][chemin]
        for nom in sorted(schemas_nommes(publie["paths"][chemin], schemas)):
            if nom not in schemas:
                raise SystemExit(f"❌ {chemin} nomme le schéma {nom}, absent du contrat de {origine}")
            if nom in cibles:
                if cibles[nom] != schemas[nom]:
                    raise SystemExit(f"❌ schéma {nom} : sa forme diffère entre le plancher et {origine}")
                continue
            cibles[nom] = schemas[nom]
            ajoutes.append(nom)
    return ajoutes


def autotest() -> None:
    """Un chemin déjà servi, absent ou un schéma qui change de forme sont refusés ; le reste s'ajoute."""
    publie = {"paths": {"/b": {"get": {"r": {"$ref": "#/components/schemas/B"}}}},
              "components": {"schemas": {"B": {"properties": {"c": {"$ref": "#/components/schemas/C"}}},
                                         "C": {"type": "string"}}}}
    base = {"paths": {"/a": {}}, "components": {"schemas": {"C": {"type": "string"}}}}
    if ajouter_routes(base, publie, ["/b"], "t") != ["B"] or "/b" not in base["paths"]:
        raise SystemExit("❌ autotest contrat : une route au-dessus du plancher ne s'ajoute pas")
    for cas, chemins in ((base, ["/b"]), ({"paths": {}}, ["/z"]),
                         ({"paths": {}, "components": {"schemas": {"C": {"type": "integer"}}}}, ["/b"])):
        try:
            ajouter_routes(json.loads(json.dumps(cas)), publie, chemins, "t")
        except SystemExit:
            continue
        raise SystemExit(f"❌ autotest contrat : {chemins} aurait dû être refusé")
    autotest_enumerations()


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


# Le fichier que le script ÉCRIT : une chaîne, pas la déclaration de ce module.
# REUSE-IgnoreStart
def provenance(ctx, contrat: str, ajouts: list[str]) -> str:
    return f"""<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Provenance de `openapi.json`

GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.

| | |
|---|---|
| Source | {ctx.provenance}, pièce jointe `openapi.json` de la release |
| Commit | `{ctx.commit}` (`{ctx.version.etiquette}`) |
| Version du contrat | `{contrat}` (`info.version` du contrat publié, servie par chaque installation en `version_contrat` de `GET /config`) |
| Préfixe servi | `/api` : les chemins du schéma s'entendent sous `https://<hôte>/api` |
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, string]` — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
| Au-dessus du plancher | {"<br>".join(ajouts) or "aucune route"} |
"""
# REUSE-IgnoreEnd


def version_swift(version: str) -> str:
    return "VersionContrat({}, {}, {})".format(*VERSION.match(version).groups())


def plancher_swift(ctx, version: str, portes: dict[str, tuple[str, str, str]]) -> str:
    corps = ctx.entete("openapi.json de la release (info.version)")
    corps += "\n/// Le contrat du PLANCHER : celui sur lequel l'app se génère (`scripts/generateurs/_plancher.py`).\n"
    corps += "extension VersionContrat {\n"
    corps += "    /// Une installation qui sert un contrat plus ancien ne se décode plus : la découverte\n"
    corps += "    /// le dit (« cette résidence doit être mise à jour »), au lieu d'une erreur muette.\n"
    corps += f"    static let plancher = {version_swift(version)}\n"
    for porte, (contrat, etiquette, ouvre) in sorted(portes.items()):
        corps += "\n"
        corps += f"    /// Au-dessus du plancher : {ouvre} — servi depuis {etiquette} (contrat {contrat}).\n"
        corps += f"    static let {porte} = {version_swift(contrat)}\n"
    corps += "}\n"
    return corps


def version_du_contrat(ctx, schema: dict) -> str:
    """`info.version` du contrat publié : la version que les installations servent."""
    try:
        publiee = schema["info"]["version"]
    except (KeyError, TypeError) as erreur:
        raise SystemExit(f"❌ version du contrat de {ctx.version.etiquette} illisible : {erreur}") from erreur
    if not isinstance(publiee, str) or not VERSION.match(publiee):
        raise SystemExit(f"❌ openapi.json de {ctx.version.etiquette} : version « {publiee} » hors de X.Y.Z")
    return publiee


def generer(ctx) -> str:
    try:
        schema = json.loads(ctx.version.piece_jointe("openapi.json"))
    except ValueError as erreur:
        raise SystemExit(f"❌ openapi.json de {ctx.version.etiquette} illisible : {erreur}") from erreur
    version = version_du_contrat(ctx, schema)
    portes, ajouts = {}, []
    for porte, (etiquette, ouvre, chemins) in AU_DESSUS_DU_PLANCHER.items():
        refuser_au_plancher(f"porte {porte}", etiquette, "contrat.AU_DESSUS_DU_PLANCHER")
        publiee = Version(etiquette)
        publie = json.loads(publiee.piece_jointe("openapi.json"))
        contrat = publiee.contrat()
        portes[porte] = (contrat, etiquette, ouvre)
        if all(c in schema.get("paths", {}) for c in chemins) and ctx.version.etiquette != _plancher.VERSION:
            continue  # une version plus récente que le plancher les sert déjà (concordance --montee)
        nommes = ajouter_routes(schema, publie, chemins, etiquette)
        # Une porte sans chemin dit un comportement servi sur une route du plancher (`mesureParJeton`).
        quoi = (f"`{'`, `'.join(chemins)}` et {', '.join(f'`{n}`' for n in nommes) or 'aucun schéma'}"
                if chemins else f"{ouvre}, sur une route du plancher")
        ajouts.append(f"{quoi}, de {etiquette} (contrat {contrat}) — porte `VersionContrat.{porte}`")
    schema = enumerations_ouvertes(sans_cookies(nullable(schema)))
    if fermees := enumerations_fermees_servies(schema):
        raise SystemExit(f"❌ énumération servie restée fermée : {', '.join(fermees)} (#444)")
    ctx.ecrire(CONTRAT, json.dumps(schema, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
    ctx.ecrire(CLIENT / "Sources" / "ClientAPI" / "Genere" / "EnumerationsOuvertes.swift",
               conformites_swift(ctx, types_ouverts(schema)))
    ctx.ecrire(CLIENT / "PROVENANCE-OPENAPI.md", provenance(ctx, version, ajouts))
    ctx.ecrire(PLANCHER_SWIFT, plancher_swift(ctx, version, portes))
    return f"contrat {version}, {len(schema.get('paths', {}))} chemins, {len(ajouts)} porte(s) au-dessus"
