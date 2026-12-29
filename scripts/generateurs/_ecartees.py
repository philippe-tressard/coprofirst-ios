# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Les routes ÉCARTÉES du client généré (`_plancher.ECARTEES`, #727) : dépréciées, et que l'app n'appelle pas.

Sans ce retrait, l'app les compilerait tant que le contrat publié les porte, et le serveur
ne les retirerait jamais : il attend qu'aucune version en circulation ne les compile
(coprofirst#3271). Il lit le même tuple à l'étiquette de la version.
"""

from __future__ import annotations

import pathlib
import re

import portee

METHODES = ("get", "put", "post", "delete", "patch", "head", "options", "trace")


def code_de_l_app(racine: pathlib.Path = portee.RACINE) -> str:
    """Tout le Swift des cibles et de leurs tests, d'un bloc : on y cherche les appels."""
    return "\n".join(
        source.read_text(encoding="utf-8")
        for dossier in (*portee.CODE, *portee.TESTS)
        for source in sorted((racine / dossier).rglob("*.swift")))


def nom_d_appel(operation: str) -> str:
    """Le nom que swift-openapi-generator donne à l'opération (`namingStrategy: idiomatic`)."""
    premier, *suite = operation.split("_")
    return premier + "".join(mot[:1].upper() + mot[1:] for mot in suite)


def ecarter(schema: dict, chemins: tuple[str, ...], code: str, exiger: bool = True) -> dict:
    """Retire `chemins` du contrat du client. Refusé : un chemin absent (au plancher), une
    méthode qui n'est pas dépréciée, ou une route que l'app appelle encore."""
    routes = schema.get("paths", {})
    for chemin in chemins:
        if chemin not in routes:
            if exiger:
                raise SystemExit(f"❌ ECARTEES : {chemin} n'est pas au plancher — retirer la ligne")
            continue
        operations = [o for methode, o in routes[chemin].items() if methode in METHODES]
        if not all(o.get("deprecated") is True for o in operations):
            raise SystemExit(f"❌ ECARTEES : {chemin} n'est pas entièrement déprécié au plancher")
        for operation in operations:
            appel = nom_d_appel(operation["operationId"])
            if re.search(rf"\b{appel}\b", code):
                raise SystemExit(f"❌ ECARTEES : {chemin} est encore appelé ({appel})")
        del routes[chemin]
    return schema


def autotest() -> None:
    """Un chemin déprécié et muet s'écarte ; absent, vivant ou appelé, la génération s'arrête."""
    def essai() -> dict:
        ancien = {"deprecated": True, "operationId": "get_ancien_csv"}
        return {"paths": {"/ancien": {"get": ancien}, "/vif": {"get": ancien, "post": {"operationId": "post_vif"}}}}

    if "/ancien" in ecarter(essai(), ("/ancien",), "getAncienCsvBis()")["paths"]:
        raise SystemExit("❌ autotest écartées : un chemin déprécié et non appelé reste au client")
    if ecarter(essai(), ("/parti",), "", exiger=False) != essai():
        raise SystemExit("❌ autotest écartées : un chemin déjà parti d'une version plus récente change le contrat")
    for chemins, code in ((("/parti",), ""), (("/vif",), ""), (("/ancien",), "try await c.getAncienCsv()")):
        try:
            ecarter(essai(), chemins, code)
        except SystemExit:
            continue
        raise SystemExit(f"❌ autotest écartées : {chemins[0]} aurait dû arrêter la génération")
