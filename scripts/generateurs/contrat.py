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

from generateurs import _ecartees, _enumerations, _greffe, _plancher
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
    # Vidé à chaque montée de ce que le plancher atteint (#727).
    # Deux locataires sur un même lot, et qui s'est suivi sur chaque lot (coprofirst#4323, #887).
    "secondsLocataires": ("v4.71.0", "les deux locataires d'un lot et les locataires successifs", (
        "/admin/seconds-locataires", "/admin/seconds-locataires/meme-foyer", "/admin/seconds-locataires/depart",
        "/admin/locataires-successifs")),
    # Le message de bienvenue d'un arrivant part aussi au groupe (coprofirst#4342, #892). Sans chemin : le corps de la
    # route du plancher change de schéma, `partager_whatsapp` s'ajoute à l'envoi et `groupe` se relit du corps servi.
    "accueilAuGroupe": ("v4.75.0", "l'accueil d'un arrivant partagé sur le groupe", ()),
    # Retirer sa photo de profil (coprofirst#4351, #893) : une méthode de plus sur un chemin du plancher.
    "retraitPhoto": ("v4.76.0", "le retrait de sa photo de profil", ()),
    # Qui loue, à côté du locataire sur les baux du conseil (coprofirst#4364, #906) : un champ de plus sur une route
    # du plancher.
    "bailleurAuConseil": ("v4.78.0", "le nom du bailleur sur les baux du conseil", ()),
    # Une fiche de l'annuaire se relie au seul inscrit de ce prénom ET de ce nom (coprofirst#4368, #907). Sans chemin :
    # la route du plancher reçoit un paramètre de plus, `prenom`. Le serveur le lit dès la v4.80.0, mais sous le
    # contrat 4.47.0, celui de la v4.79.0 qui ne le lit PAS et relie encore au nom seul : la porte se prend donc à
    # la première release dont le contrat suffit à le dire (v4.82.0, contrat 4.48.0).
    "inscritParPrenom": (
        "v4.82.0", "l'inscrit d'une fiche de l'annuaire relié par le prénom et le nom (lu dès v4.80.0)", ()),
    # Espace CS › « Matériel & clés » : qui a quoi, et où ça se range (coprofirst#4362, #910).
    "materielEtCles": ("v4.79.0", "les clés et le matériel de la copropriété", (
        "/materiel", "/materiel/archives", "/materiel/etiquettes.pdf", "/materiel/{objet_id}",
        "/materiel/{objet_id}/historique", "/materiel/{objet_id}/photos", "/materiel/{objet_id}/archivage",
        "/materiel/{objet_id}/prendre", "/materiel/{objet_id}/confier", "/materiel/{objet_id}/vu",
        "/materiel/{objet_id}/perdre", "/materiel/{objet_id}/retrouver", "/materiel/prets/{detention_id}",
        "/materiel/prets/{detention_id}/rendre")),
    # Le périmètre du rangement d'un objet, à côté du lieu exact (coprofirst#4435, #934). Sans chemin : `ObjetRead`,
    # greffé à la v4.79.0, sert deux champs de plus — `rangement_lieu` et `rangement_perimetre`, relus du corps servi
    # — et `rangement_perimetre` s'ajoute à l'envoi d'une fiche.
    "rangementParPerimetre": ("v4.91.0", "le périmètre du rangement d'un objet", ()),
}

#: Les MÉTHODES qu'une porte ajoute à un chemin que le plancher sert déjà, en `/route:methode` (`_greffe.
#: ajouter_methodes`). Littéral seulement : coprofirst le lit par `ast.literal_eval` à la déclaration d'une version.
METHODES_AJOUTEES: dict[str, tuple[str, ...]] = {
    "retraitPhoto": ("/uploads/avatar:delete",),
}

#: Les routes du PLANCHER qu'une porte complète : un paramètre de requête facultatif, ou des champs facultatifs de ses
#: schémas (déclarés dans `SCHEMAS_COMPLETES`). Rien d'autre n'y change (`_greffe.completer_routes`, #875).
ROUTES_COMPLETEES: dict[str, tuple[str, ...]] = {
    "bailleurAuConseil": ("/bailleur/baux-du-conseil",),
    "inscritParPrenom": ("/admin/annuaire/rapprochement",),
}


#: Les schémas du PLANCHER qu'une route greffée sert avec des champs de plus, et pourquoi (#764). Admis si la
#: release ne fait qu'AJOUTER des champs facultatifs (`_greffe.champs_ajoutes`) ; refusé sinon, et refusé
#: quand plus aucune greffe ne le complète. Chaque route du plancher qui sert ce schéma lit alors ces champs
#: par le type généré, `nil` d'une installation antérieure.
SCHEMAS_COMPLETES: dict[str, str] = {
    "BailArrivantOut": "le nom du bailleur, sur les baux du conseil (coprofirst#4364, #906)",
}


#: Les champs que le plancher déclare et que l'app lit UN À UN (#727) : retirés du contrat du client, sinon un seul
#: champ illisible ferait échouer toute une réponse qui s'affichait avant. Leurs lectures restent déclarées
#: `AuDessusDuPlancher`. Un champ que le plancher ne déclare pas arrête la génération.
LUS_UN_A_UN: dict[str, tuple[str, ...]] = {
    "TicketRead": ("nombre_suites", "a_la_main", "prestataires_en_main", "stand_by_reprise", "a_confirmer_le"),
    "StatutServi": ("a_proposer",),
    "BailOut": ("locataire_cle", "date_entree_connue"),
    "BailArrivantOut": ("locataire_cle", "acces_par_le_conseil", "bienvenue_publiee", "date_entree_connue",
                        "arrivee_ancienne"),
    "AccesAdminOut": ("personne_exterieure", "peut_confier", "locataire_nom"),
    "AccesPorteur": ("personne_exterieure", "peut_confier", "note_occupant", "modifie_le"),
    "NotificationRead": ("etiquettes",),
    "EtatReglement": ("avertissement_question",),
    "UserRead": ("regle_autres_batiments_mail", "telemetrie_a_demander", "telemetrie_question_a_poser",
                 "telemetrie_muette", "telemetrie_question_reposee"),
}


def sans_champs_lus_un_a_un(schema: dict, champs: dict[str, tuple[str, ...]], exiger: bool = True) -> dict:
    """Retire du contrat du client les champs de `LUS_UN_A_UN`."""
    schemas = schema.get("components", {}).get("schemas", {})
    for nom, retires in champs.items():
        cible = schemas.get(nom)
        absents = [c for c in retires if cible is None or c not in cible.get("properties", {})]
        if absents and exiger:
            raise SystemExit(f"❌ LUS_UN_A_UN : {nom} ne déclare pas {', '.join(absents)} au plancher")
        if cible is None:
            continue
        for champ in retires:
            cible.get("properties", {}).pop(champ, None)
        if "required" in cible:
            cible["required"] = [c for c in cible["required"] if c not in retires]
    return schema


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


def autotest() -> None:
    """La greffe d'une route (`_greffe`), les routes écartées, les champs lus un à un, puis les énumérations."""
    _greffe.autotest()
    _ecartees.autotest()
    autotest_un_a_un()
    _enumerations.autotest()


def autotest_un_a_un() -> None:
    """Un champ lu un à un quitte le contrat du client, requis compris ; un champ inconnu arrête (#727)."""
    essai = {"components": {"schemas": {"S": {"properties": {"a": {}, "b": {}}, "required": ["a", "b"]}}}}
    lu = sans_champs_lus_un_a_un(json.loads(json.dumps(essai)), {"S": ("b",)})["components"]["schemas"]["S"]
    if lu != {"properties": {"a": {}}, "required": ["a"]}:
        raise SystemExit(f"❌ autotest contrat : champ lu un à un mal retiré ({lu})")
    try:
        sans_champs_lus_un_a_un(essai, {"S": ("absent",)})
    except SystemExit:
        return
    raise SystemExit("❌ autotest contrat : un champ inconnu de LUS_UN_A_UN doit arrêter la génération")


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
| Écartées, dépréciées et jamais appelées | {", ".join(f"`{c}`" for c in _plancher.ECARTEES) or "aucune"} |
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
    if orphelines := sorted(set(METHODES_AJOUTEES) - set(AU_DESSUS_DU_PLANCHER)):
        raise SystemExit(f"❌ METHODES_AJOUTEES : {', '.join(orphelines)} n'est pas une porte d'AU_DESSUS_DU_PLANCHER")
    for porte, (etiquette, ouvre, chemins) in AU_DESSUS_DU_PLANCHER.items():
        refuser_au_plancher(f"porte {porte}", etiquette, "contrat.AU_DESSUS_DU_PLANCHER")
        publiee = Version(etiquette)
        publie = json.loads(publiee.piece_jointe("openapi.json"))
        contrat = publiee.contrat()
        portes[porte] = (contrat, etiquette, ouvre)
        methodes = METHODES_AJOUTEES.get(porte, ())
        servi = all(c in schema.get("paths", {}) for c in chemins) and _greffe.methodes_servies(schema, methodes)
        if servi and ctx.version.etiquette != _plancher.VERSION:
            continue  # une version plus récente que le plancher les sert déjà (concordance --montee)
        nommes = _greffe.ajouter_routes(schema, publie, chemins, etiquette, SCHEMAS_COMPLETES, completes)
        dits = _greffe.completer_routes(schema, publie, ROUTES_COMPLETEES.get(porte, ()), etiquette, SCHEMAS_COMPLETES,
                                        completes)
        dits += _greffe.ajouter_methodes(schema, publie, methodes, etiquette, SCHEMAS_COMPLETES, completes)
        # Une porte sans chemin dit un comportement servi sur une route du plancher (`mesureParJeton`).
        quoi = (f"`{'`, `'.join(chemins)}` et {', '.join(f'`{n}`' for n in nommes) or 'aucun schéma'}"
                if chemins else f"{ouvre}, sur {', '.join(dits) or 'une route du plancher'}")
        ajouts.append(f"{quoi}, de {etiquette} (contrat {contrat}) — porte `VersionContrat.{porte}`")
    if ctx.version.etiquette == _plancher.VERSION:
        _greffe.refuser_les_inutiles(SCHEMAS_COMPLETES, completes)
    ajouts += [f"`{nom}` complété de {', '.join(f'`{c}`' for c in champs)}, facultatifs"
               for nom, champs in sorted(completes.items())]
    au_plancher = ctx.version.etiquette == _plancher.VERSION
    schema = _ecartees.ecarter(schema, _plancher.ECARTEES, _ecartees.code_de_l_app(), au_plancher)
    schema = sans_champs_lus_un_a_un(schema, LUS_UN_A_UN, au_plancher)
    ajouts += [f"`{nom}` sans {', '.join(f'`{c}`' for c in champs)}, lus un à un (#727)"
               for nom, champs in sorted(LUS_UN_A_UN.items())]
    schema = _enumerations.enumerations_ouvertes(sans_cookies(nullable(schema)))
    if fermees := _enumerations.enumerations_fermees_servies(schema):
        raise SystemExit(f"❌ énumération servie restée fermée : {', '.join(fermees)} (#444)")
    ctx.ecrire(CONTRAT, json.dumps(schema, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
    ctx.ecrire(CLIENT / "Sources" / "ClientAPI" / "Genere" / "EnumerationsOuvertes.swift",
               _enumerations.conformites_swift(ctx, _enumerations.types_ouverts(schema)))
    ctx.ecrire(CLIENT / "PROVENANCE-OPENAPI.md", provenance(ctx, version, ajouts))
    ctx.ecrire(PLANCHER_SWIFT, plancher_swift(ctx, version, portes))
    return f"contrat {version}, {len(schema.get('paths', {}))} chemins, {len(portes)} porte(s) au-dessus"
