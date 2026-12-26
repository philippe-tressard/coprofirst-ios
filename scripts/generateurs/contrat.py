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
nomme, et s'AJOUTE au contrat du plancher — rien de ce qu'il porte ne change ; un schéma du
plancher y gagne au plus des champs facultatifs, déclaré (`SCHEMAS_COMPLETES`, #764). L'app ne
l'appelle que derrière sa PORTE, générée ici dans `ContratDuPlancher.swift` à la version
du contrat de cette release : `installation.sert(.<porte>)`.
"""

from __future__ import annotations

import json
import pathlib
import re

from generateurs import _greffe, _plancher
from generateurs._commun import refuser_au_plancher
from generateurs._greffe import schemas_nommes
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
    # Espace CS › Fiches (coprofirst#3780, #746), plus haut que la release qui l'a publié : `occupants`,
    # tous les occupants d'un lot, y remplace `occupant` (coprofirst#3946) ; `porteurs` d'un accès
    # et `auteur` d'un dossier y nomment chaque personne (coprofirst#3954, #755). Le PDF (`…/pdf`) reste au site.
    # À v4.30.0 (#765), la release qui donne sa fiche à une personne sans compte (coprofirst#3972) : ce que les
    # releases d'avant ont ajouté (3.41.0, 4.1.0, #764) s'y lit par son type.
    "fiches": ("v4.30.0", "les fiches des personnes et des lots, au conseil",
               ("/admin/fiches/recherche", "/admin/fiches/personnes/{compte_id}", "/admin/fiches/lots/{lot_id}",
                "/admin/fiches/sans-compte/{reference}")),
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
    # Qui a fait quoi sur un bail, et quand (coprofirst#3974, #767) : chacun par sa route, bailleur, conseil,
    # locataire, baux supprimés compris. Le locataire y lit TOUS ses baux, `mon-bail` n'en sert qu'un.
    "historiqueDuBail": ("v4.31.0", "l'historique d'un bail, et tous les baux du locataire",
                         ("/bailleur/baux/{bail_id}/historique", "/bailleur/arrivants/{bail_id}/historique",
                          "/bailleur/mes-locations/{bail_id}/historique", "/bailleur/mes-locations",
                          "/bailleur/baux-supprimes", "/bailleur/baux-supprimes-du-conseil",
                          "/bailleur/mes-locations-supprimees")),
    # Le nom servi d'un lot (`nom_du_lot`, #783). Aucune route : le champ est servi avant 4.4.0, mais il dit
    # alors le numéro de l'acte à la place de la porte, « Place 490 » (coprofirst#3975).
    "nomDuLot": ("v4.30.0", "le nom d'un lot par sa porte ou sa place, plus par le numéro de l'acte", ()),
    # « Ma fiche » de Mes lots & accès (coprofirst#4026, #792) : la sienne, et son PDF.
    "maFiche": ("v4.38.0", "sa propre fiche et son PDF", ("/ma-fiche", "/ma-fiche/pdf")),
    # La bannière détaillée d'une alerte ⚡ (coprofirst#4053, #809) : le jeton de lecture du téléphone, puis
    # l'alerte que lit l'extension de notification, application fermée (`BanniereDetaillee`).
    "avertissement": ("v4.42.0", "l'alerte lue pour la bannière du téléphone",
                      ("/appareils/{abonnement}/jeton-lecture", "/appareils/avertissement")),
    # « Où se trouve mon lot » (coprofirst#3990, #747) : le plan de l'étage de ses lots, voisins muets. Au
    # contrat 4.12.0, le premier à servir les portions et la pièce partagée — comme l'app Android.
    "mesNiveaux": ("v4.37.0", "le plan de l'étage de ses lots", ("/plan/mes-niveaux",)),
    # Un lot rendu par son locataire ou retiré par son bailleur, les commentaires d'un bail (coprofirst#4055, #820) :
    # après `historiqueDuBail`, dont elle complète `GesteBailOut`.
    "retourDeLot": ("v4.43.0", "rendre un lot loué, le retirer, et commenter un bail",
                    ("/bailleur/mes-lots-a-rendre", "/bailleur/mes-lots-loues/{lot_id}/rendre",
                     "/bailleur/locataires-sans-bail", "/bailleur/lots/{lot_id}/locataires/{locataire_id}/retirer",
                     "/bailleur/baux/{bail_id}/commentaires", "/bailleur/arrivants/{bail_id}/commentaires",
                     "/bailleur/mes-locations/{bail_id}/commentaires", "/bailleur/lots-rendus",
                     "/bailleur/lots-rendus-du-conseil", "/bailleur/mes-lots-rendus")),
    # La connexion par la page du site, ouverte dans le navigateur du système (coprofirst#3905, #804) : la
    # passkey sur TOUTE installation. Les deux autres routes (`/auth/app/defi`, `/code`) sont à la page seule.
    "connexionApp": ("v4.45.0", "la connexion de l'app par le navigateur", ("/auth/app/session",)),
    # Espace CS › Plan des lots (coprofirst#3855, #3931, #747) : les niveaux dessinés, le contour de la
    # résidence et la coupe, réservés au conseil. Même release que `mesNiveaux`, dont il partage les formes.
    "planDuConseil": ("v4.37.0", "le plan des lots du conseil",
                      ("/plan", "/plan/niveaux", "/plan/niveaux/{niveau_id}", "/lots/schema-coupe")),
}


#: Les schémas du PLANCHER qu'une route greffée sert avec des champs de plus, et pourquoi (#764). Admis si la
#: release ne fait qu'AJOUTER des champs facultatifs (`_greffe.champs_ajoutes`) ; refusé sinon, et refusé
#: quand plus aucune greffe ne le complète. Chaque route du plancher qui sert ce schéma lit alors ces champs
#: par le type généré, `nil` d'une installation antérieure.
SCHEMAS_COMPLETES: dict[str, str] = {
    "LotRead": "le lot d'une fiche du conseil ; `nom_courant` et `designation_reglement` (contrat 4.1.0, "
               "coprofirst#3959, #761) s'ajoutent à celui de Mes lots",
    "GesteBailOut": "une ligne de l'historique d'un bail ; `commentaire` (contrat 4.18.0, coprofirst#4055, #820)",
    "UserRead": "le compte que rend la connexion par le navigateur (#804) ; `passkey_a_enregistrer` (contrat 3.25.0, "
                "coprofirst#3823, #742), `passkey_exigee` et `sans_mot_de_passe` s'ajoutent à celui de GET /auth/me",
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


def autotest() -> None:
    """La greffe d'une route (`_greffe`), puis les énumérations ouvertes."""
    _greffe.autotest()
    autotest_enumerations()
    autotest_enumerations_entieres()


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
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, son type]`, chaîne ou entier — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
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
    portes, ajouts, completes = {}, [], {}
    for porte, (etiquette, ouvre, chemins) in AU_DESSUS_DU_PLANCHER.items():
        refuser_au_plancher(f"porte {porte}", etiquette, "contrat.AU_DESSUS_DU_PLANCHER")
        publiee = Version(etiquette)
        publie = json.loads(publiee.piece_jointe("openapi.json"))
        contrat = publiee.contrat()
        portes[porte] = (contrat, etiquette, ouvre)
        if all(c in schema.get("paths", {}) for c in chemins) and ctx.version.etiquette != _plancher.VERSION:
            continue  # une version plus récente que le plancher les sert déjà (concordance --montee)
        nommes = _greffe.ajouter_routes(schema, publie, chemins, etiquette, SCHEMAS_COMPLETES, completes)
        # Une porte sans chemin dit un comportement servi sur une route du plancher (`mesureParJeton`).
        quoi = (f"`{'`, `'.join(chemins)}` et {', '.join(f'`{n}`' for n in nommes) or 'aucun schéma'}"
                if chemins else f"{ouvre}, sur une route du plancher")
        ajouts.append(f"{quoi}, de {etiquette} (contrat {contrat}) — porte `VersionContrat.{porte}`")
    if ctx.version.etiquette == _plancher.VERSION:
        _greffe.refuser_les_inutiles(SCHEMAS_COMPLETES, completes)
    ajouts += [f"`{nom}` complété de {', '.join(f'`{c}`' for c in champs)}, facultatifs"
               for nom, champs in sorted(completes.items())]
    schema = enumerations_ouvertes(sans_cookies(nullable(schema)))
    if fermees := enumerations_fermees_servies(schema):
        raise SystemExit(f"❌ énumération servie restée fermée : {', '.join(fermees)} (#444)")
    ctx.ecrire(CONTRAT, json.dumps(schema, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
    ctx.ecrire(CLIENT / "Sources" / "ClientAPI" / "Genere" / "EnumerationsOuvertes.swift",
               conformites_swift(ctx, types_ouverts(schema)))
    ctx.ecrire(CLIENT / "PROVENANCE-OPENAPI.md", provenance(ctx, version, ajouts))
    ctx.ecrire(PLANCHER_SWIFT, plancher_swift(ctx, version, portes))
    return f"contrat {version}, {len(schema.get('paths', {}))} chemins, {len(portes)} porte(s) au-dessus"
