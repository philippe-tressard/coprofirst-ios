# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La GREFFE d'une route servie au-dessus du plancher (#286) : ses chemins et les schémas qu'elle nomme
s'ajoutent au contrat du plancher, sans rien y changer. Une exception, déclarée par schéma et avec sa
raison (`contrat.SCHEMAS_COMPLETES`, #764) : un schéma du plancher peut y gagner des champs FACULTATIFS —
une réponse du plancher, qui ne les sert pas, se lit toujours. Une route du plancher peut de même gagner un
paramètre de requête facultatif (`contrat.ROUTES_COMPLETEES`, #875). Règles pures, éprouvées par `autotest`."""

from __future__ import annotations

import json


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


def _forme(champ):
    """Un champ sans ce qui ne se lit pas : son titre, sa description."""
    return {c: v for c, v in champ.items() if c not in ("title", "description")} if isinstance(champ, dict) else champ


def _meme_champ(avant, apres) -> bool:
    """Le même champ ; une longueur maximale posée là où il n'y en avait pas ne compte pas : le client généré n'en
    porte aucune, et le contrat du plancher garde son champ (`mot_de_passe`, v4.67.0, #875)."""
    avant, apres = _forme(avant), _forme(apres)
    if isinstance(avant, dict) and isinstance(apres, dict) and "maxLength" not in avant:
        apres = {c: v for c, v in apres.items() if c != "maxLength"}
    return avant == apres


def champs_ajoutes(plancher: dict, publie: dict) -> list[str] | None:
    """Les champs que `publie` AJOUTE au schéma `plancher`, tous facultatifs — `None` dès qu'il fait autre chose :
    un champ retiré, un type changé, un champ devenu requis ou facultatif, un ajout requis, une autre règle."""
    def reste(schema: dict) -> dict:
        return {c: v for c, v in _forme(schema).items() if c not in ("properties", "required")}

    avant, apres = plancher.get("properties"), publie.get("properties")
    if not isinstance(avant, dict) or not isinstance(apres, dict) or reste(plancher) != reste(publie):
        return None
    if set(plancher.get("required", [])) != set(publie.get("required", [])):
        return None  # un ajout requis, ou un champ du plancher qui change de caractère
    if any(c not in apres or not _meme_champ(avant[c], apres[c]) for c in avant):
        return None
    return [c for c in apres if c not in avant]


def _ajouter_schemas(cibles: dict, schemas: dict, route: dict, chemin: str, origine: str,
                     admis: dict[str, str] | None, completes: dict[str, list[str]] | None) -> list[str]:
    """Les schémas que nomme `route`, ajoutés à `cibles` ; un homonyme y est identique, ou gagne des champs facultatifs
    déclarés (`admis`)."""
    ajoutes = []
    for nom in sorted(schemas_nommes(route, schemas)):
        if nom not in schemas:
            raise SystemExit(f"❌ {chemin} nomme le schéma {nom}, absent du contrat de {origine}")
        if nom in cibles:
            if cibles[nom] != schemas[nom]:
                champs = champs_ajoutes(cibles[nom], schemas[nom])
                if champs is None:
                    raise SystemExit(f"❌ schéma {nom} : sa forme diffère entre le plancher et {origine}")
                if champs and nom not in (admis or {}):
                    raise SystemExit(f"❌ schéma {nom} : {origine} y ajoute {', '.join(champs)} — le déclarer "
                                     "avec sa raison (SCHEMAS_COMPLETES)")
                for champ in champs:
                    cibles[nom]["properties"][champ] = schemas[nom]["properties"][champ]
                if champs and completes is not None:
                    completes.setdefault(nom, []).extend(champs)
            continue
        cibles[nom] = schemas[nom]
        ajoutes.append(nom)
    return ajoutes


def ajouter_routes(base: dict, publie: dict, chemins, origine: str, admis: dict[str, str] | None = None,
                   completes: dict[str, list[str]] | None = None) -> list[str]:
    """Ajoute à `base` les `chemins` du contrat `publie` et les schémas qu'ils nomment.

    Ajout SEULEMENT : un chemin que `base` sert déjà, absent de `publie`, ou un schéma
    homonyme d'une autre forme arrête la génération — le client du plancher ne change
    jamais en silence. Seul un schéma déclaré (`admis`) y gagne des champs facultatifs, notés
    dans `completes` (#764). Rend les schémas ajoutés."""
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
        ajoutes += _ajouter_schemas(cibles, schemas, publie["paths"][chemin], chemin, origine, admis, completes)
    return ajoutes


def _parametres(operation: dict) -> dict[tuple, dict]:
    """Les paramètres d'une opération, par lieu et nom ; les cookies n'en sont pas (`contrat.sans_cookies`)."""
    return {(p.get("in"), p.get("name")): p for p in operation.get("parameters", []) if p.get("in") != "cookie"}


def completer_routes(base: dict, publie: dict, chemins, origine: str, admis: dict[str, str] | None = None,
                     completes: dict[str, list[str]] | None = None) -> list[str]:
    """Une route du PLANCHER qu'une release sert avec un paramètre de requête facultatif de plus, ou des schémas aux
    champs facultatifs de plus (#875) : seuls ces ajouts se prennent. Rend les ajouts, pour la provenance."""
    schemas = publie.get("components", {}).get("schemas", {})
    cibles = base["components"]["schemas"]
    dits = []
    for chemin in chemins:
        basse, haute = base.get("paths", {}).get(chemin), publie.get("paths", {}).get(chemin)
        if basse is None or haute is None:
            raise SystemExit(f"❌ {chemin} : absent du plancher ou de {origine} — une route neuve se déclare dans "
                             "AU_DESSUS_DU_PLANCHER")
        if set(basse) != set(haute):
            raise SystemExit(f"❌ {chemin} : ses méthodes diffèrent entre le plancher et {origine}")
        avant = len(completes or {})
        neufs = []
        for methode, operation in basse.items():
            connus, servis = _parametres(operation), _parametres(haute[methode])
            sans = [{c: v for c, v in _forme(o).items() if c not in ("parameters", "summary")}
                    for o in (operation, haute[methode])]
            if sans[0] != sans[1] or any(servis.get(cle) != p for cle, p in connus.items()):
                raise SystemExit(f"❌ {methode} {chemin} : {origine} y change autre chose qu'un ajout")
            for (lieu, nom), parametre in servis.items():
                if (lieu, nom) in connus:
                    continue
                if lieu != "query" or parametre.get("required"):
                    raise SystemExit(f"❌ {methode} {chemin} : {nom} n'est pas un paramètre de requête facultatif")
                operation.setdefault("parameters", []).append(parametre)
                neufs.append(nom)
        _ajouter_schemas(cibles, schemas, haute, chemin, origine, admis, completes)
        if not neufs and len(completes or {}) == avant:
            raise SystemExit(f"❌ {chemin} : {origine} n'y ajoute rien — retirer sa déclaration (ROUTES_COMPLETEES)")
        dits.append(f"`{chemin}`" + (f" et son paramètre {', '.join(f'`{n}`' for n in neufs)}" if neufs else ""))
    return dits


def methodes_servies(base: dict, declarees) -> bool:
    """Chaque `/route:methode` de `declarees` est-elle déjà dans `base` ?"""
    chemins = base.get("paths", {})
    return all(methode in chemins.get(chemin, {}) for chemin, _, methode in (d.partition(":") for d in declarees))


def ajouter_methodes(base: dict, publie: dict, declarees, origine: str, admis: dict[str, str] | None = None,
                     completes: dict[str, list[str]] | None = None) -> list[str]:
    """Une méthode servie au-dessus du plancher sur un chemin qu'il sert déjà (`/route:methode`) : elle seule
    s'ajoute, avec les schémas qu'elle nomme. Rend les ajouts, pour la provenance."""
    schemas = publie.get("components", {}).get("schemas", {})
    cibles = base.setdefault("components", {}).setdefault("schemas", {})
    dits = []
    for declaree in declarees:
        chemin, _, methode = declaree.partition(":")
        basse, haute = base.get("paths", {}).get(chemin), publie.get("paths", {}).get(chemin)
        if basse is None:
            raise SystemExit(f"❌ {declaree} : le plancher n'a pas ce chemin — une route neuve se déclare dans "
                             "AU_DESSUS_DU_PLANCHER")
        if methode in basse:
            raise SystemExit(f"❌ {declaree} : le plancher la sert déjà — retirer sa déclaration "
                             "(METHODES_AJOUTEES) et sa porte")
        if haute is None or methode not in haute:
            raise SystemExit(f"❌ {declaree} : absente du contrat de {origine}")
        basse[methode] = haute[methode]
        _ajouter_schemas(cibles, schemas, haute[methode], declaree, origine, admis, completes)
        dits.append(f"`{methode.upper()} {chemin}`")
    return dits


def refuser_les_inutiles(admis: dict[str, str], completes: dict[str, list[str]]) -> None:
    """Une exception qui ne complète plus rien se retire."""
    if inutiles := sorted(set(admis) - set(completes)):
        raise SystemExit(f"❌ SCHEMAS_COMPLETES : {', '.join(inutiles)} ne sert plus — retirer la déclaration")


def autotest() -> None:
    """Un chemin déjà servi, absent ou un schéma qui change de forme sont refusés ; le reste s'ajoute."""
    publie = {"paths": {"/b": {"get": {"r": {"$ref": "#/components/schemas/B"}}}},
              "components": {"schemas": {"B": {"properties": {"c": {"$ref": "#/components/schemas/C"}}},
                                         "C": {"type": "string"}}}}
    base = {"paths": {"/a": {}}, "components": {"schemas": {"C": {"type": "string"}}}}
    if ajouter_routes(base, publie, ["/b"], "t") != ["B"] or "/b" not in base["paths"]:
        raise SystemExit("❌ autotest greffe : une route au-dessus du plancher ne s'ajoute pas")
    for cas, chemins in ((base, ["/b"]), ({"paths": {}}, ["/z"]),
                         ({"paths": {}, "components": {"schemas": {"C": {"type": "integer"}}}}, ["/b"])):
        try:
            ajouter_routes(json.loads(json.dumps(cas)), publie, chemins, "t")
        except SystemExit:
            continue
        raise SystemExit(f"❌ autotest greffe : {chemins} aurait dû être refusé")
    autotest_completes()
    autotest_routes_completees()
    autotest_methodes()


def refuse(geste) -> bool:
    try:
        geste()
    except SystemExit:
        return True
    return False


def autotest_completes() -> None:
    """Un cas admis ; chaque autre changement, refusé (#764)."""
    def contrat(proprietes: dict, requis: list[str], **autres) -> dict:
        return {"paths": {"/b": {"get": {"r": {"$ref": "#/components/schemas/L"}}}},
                "components": {"schemas": {"L": {"type": "object", "properties": proprietes, "required": requis,
                                                 **autres}}}}

    texte, nombre = {"type": "string"}, {"type": "integer"}
    plancher = {"id": nombre, "nom": texte}

    def greffer(publie: dict, admis: dict[str, str]) -> tuple[dict, dict]:
        base = contrat(json.loads(json.dumps(plancher)), ["id"]) | {"paths": {}}
        completes: dict[str, list[str]] = {}
        ajouter_routes(base, publie, ["/b"], "t", admis, completes)
        return base["components"]["schemas"]["L"], completes

    ajout = contrat({**plancher, "nom": {**texte, "title": "Nom"}, "courant": texte}, ["id"])
    lu, completes = greffer(ajout, {"L": "essai"})
    complet = {**plancher, "courant": texte}
    if (lu["properties"], lu["required"], completes) != (complet, ["id"], {"L": ["courant"]}):
        raise SystemExit("❌ autotest greffe : un champ facultatif ajouté devrait compléter le schéma")
    borne = {**plancher, "nom": {**texte, "maxLength": 9}}
    if greffer(contrat({**borne, "courant": texte}, ["id"]), {"L": "essai"})[0]["properties"] != complet:
        raise SystemExit("❌ autotest greffe : une longueur maximale neuve ne change pas le champ du plancher")
    if champs_ajoutes({"properties": borne}, {"properties": {**borne, "nom": {**texte, "maxLength": 5}}}) is not None:
        raise SystemExit("❌ autotest greffe : une longueur maximale CHANGÉE aurait dû être refusée")
    cas = {
        "un ajout non déclaré": (ajout, {}),
        "un champ retiré": (contrat({"id": nombre, "courant": texte}, ["id"]), {"L": "essai"}),
        "un type changé": (contrat({"id": nombre, "nom": nombre}, ["id"]), {"L": "essai"}),
        "un ajout requis": (contrat(complet, ["id", "courant"]), {"L": "essai"}),
        "un champ devenu requis": (contrat(plancher, ["id", "nom"]), {"L": "essai"}),
        "un champ devenu facultatif": (contrat(plancher, []), {"L": "essai"}),
        "une autre règle": (contrat(complet, ["id"], additionalProperties=False), {"L": "essai"}),
    }
    for nom, (publie, admis) in cas.items():
        if not refuse(lambda publie=publie, admis=admis: greffer(publie, admis)):
            raise SystemExit(f"❌ autotest greffe : {nom} aurait dû être refusé")
    if not refuse(lambda: refuser_les_inutiles({"L": "essai"}, {})) or refuse(
            lambda: refuser_les_inutiles({"L": "essai"}, {"L": ["courant"]})):
        raise SystemExit("❌ autotest greffe : une exception qui ne sert plus se refuse, et elle seule")


def autotest_routes_completees() -> None:
    """Un paramètre de requête facultatif s'ajoute ; tout autre changement de la route est refusé (#875)."""
    def contrat(parametres: list[dict], champs: dict | None = None, **autres) -> dict:
        operation = {"parameters": parametres, "r": {"$ref": "#/components/schemas/L"}, **autres}
        return {"paths": {"/a": {"get": operation}},
                "components": {"schemas": {"L": {"properties": champs or {"id": {"type": "integer"}}}}}}

    def param(nom: str, lieu: str = "query", **autres) -> dict:
        return {"name": nom, "in": lieu, "schema": {"type": "boolean"}, **autres}

    def completer(publie: dict, chemin: str = "/a", admis: dict | None = None) -> tuple[dict, list[str]]:
        base = contrat([param("lu")])
        return base, completer_routes(base, publie, [chemin], "t", admis, {})

    lu, dits = completer(contrat([param("session", "cookie"), param("lu"), param("neuf", required=False)]))
    if [p["name"] for p in lu["paths"]["/a"]["get"]["parameters"]] != ["lu", "neuf"] or "`neuf`" not in dits[0]:
        raise SystemExit("❌ autotest greffe : un paramètre facultatif devrait compléter la route")
    ajout = {"id": {"type": "integer"}, "plus": {"type": "string"}}
    lu, _ = completer(contrat([param("lu")], ajout), admis={"L": "essai"})
    if lu["components"]["schemas"]["L"]["properties"] != ajout:
        raise SystemExit("❌ autotest greffe : un champ facultatif devrait compléter le schéma de la route")
    cas = {
        "rien de neuf": (contrat([param("lu")]), "/a"),
        "un paramètre requis": (contrat([param("lu"), param("neuf", required=True)]), "/a"),
        "un en-tête": (contrat([param("lu"), param("neuf", "header")]), "/a"),
        "un paramètre retiré": (contrat([param("neuf")]), "/a"),
        "une réponse changée": (contrat([param("lu"), param("neuf")], autre={}), "/a"),
        "un champ non déclaré": (contrat([param("lu")], ajout), "/a"),
        "une route neuve": (contrat([param("neuf")]), "/z"),
    }
    for nom, (publie, chemin) in cas.items():
        if not refuse(lambda publie=publie, chemin=chemin: completer(publie, chemin)):
            raise SystemExit(f"❌ autotest greffe : {nom} aurait dû être refusé")


def autotest_methodes() -> None:
    """Une méthode s'ajoute à un chemin du plancher ; déjà servie, absente ou sur un chemin neuf, elle est refusée."""
    publie = {"paths": {"/a": {"post": {}, "delete": {"r": {"$ref": "#/components/schemas/D"}}}},
              "components": {"schemas": {"D": {"type": "string"}}}}
    base = {"paths": {"/a": {"post": {}}}, "components": {"schemas": {}}}
    if methodes_servies(base, ["/a:delete"]):
        raise SystemExit("❌ autotest greffe : une méthode absente du plancher n'est pas servie")
    if ajouter_methodes(base, publie, ["/a:delete"], "t") != ["`DELETE /a`"] or "D" not in base["components"]["schemas"]:
        raise SystemExit("❌ autotest greffe : une méthode au-dessus du plancher ne s'ajoute pas")
    if not methodes_servies(base, ["/a:delete"]):
        raise SystemExit("❌ autotest greffe : la méthode ajoutée est servie")
    for declaree in ("/a:delete", "/a:put", "/z:delete"):
        if not refuse(lambda declaree=declaree: ajouter_methodes(base, publie, [declaree], "t")):
            raise SystemExit(f"❌ autotest greffe : {declaree} aurait dû être refusée")
