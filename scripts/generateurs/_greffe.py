# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La GREFFE d'une route servie au-dessus du plancher (#286) : ses chemins et les schémas qu'elle nomme
s'ajoutent au contrat du plancher, sans rien y changer. Une exception, déclarée par schéma et avec sa
raison (`contrat.SCHEMAS_COMPLETES`, #764) : un schéma du plancher peut y gagner des champs FACULTATIFS —
une réponse du plancher, qui ne les sert pas, se lit toujours. Règles pures, éprouvées par `autotest`."""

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
    if any(c not in apres or _forme(apres[c]) != _forme(avant[c]) for c in avant):
        return None
    return [c for c in apres if c not in avant]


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
        for nom in sorted(schemas_nommes(publie["paths"][chemin], schemas)):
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
