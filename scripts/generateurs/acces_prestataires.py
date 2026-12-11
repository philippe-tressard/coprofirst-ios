# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Les tables de « Mes lots & accès » et de « Prestataires » (#13).

Le contrat d'API ne sert que des CODES (`StatutAcces`, `StatutBail`,
`TypePrestataire`) : les libellés et les teintes vivent dans le front du site, qui les
publie dans `tables-clients.json` de chaque release (#128) :

- le descriptif des onglets de `mon-lot` et `prestataires` (`pages`) — les onglets
  eux-mêmes sont dans `Charte/OngletsDuSite.swift` (#30) ;
- `statutsAcces` et `typesAcces` (`types-acces.ts`) ;
- l'état d'un bail (`etatsBail`, `ETATS_BAIL` de `bail.ts`) ;
- l'inventaire d'un bail (`typesObjetBail`, `statutsObjetBail` de `bail.ts`) et la
  gravité d'un constat sur un lot (`gravitesConstat` de `constats.ts`), recopiés à la main
  jusqu'à leur publication (#13, #227) ;
- `typesPrestataire` et `filtresContrat` (`prestataires.ts`).

La partie « Prestataires » est passée à l'anglais (#540) : descriptifs, catégories et filtre
« Contrat » sont des textes AFFICHÉS, en `static var` calculés par `Langue.texte` ; les codes
restent littéraux. La partie « Mes lots & accès » reste en `static let`, sa zone n'y est pas
encore passée.

→ `CoproFirst/Fonctions/Acces/Genere/TablesAcces.swift` et
`CoproFirst/Fonctions/Prestataires/Genere/TablesPrestataires.swift`.
"""

from __future__ import annotations

from generateurs._commun import FONCTIONS, chaine, descriptifs, ecrire_table, element, tableau_calcule, texte

SOURCES: list[str] = []  # lu dans tables-clients.json de la release (#128), pas dans les sources


def teintes(nom: str, entrees: list[tuple[str, str, str]], doc: str) -> str:
    lignes = "".join(f"        {chaine(c)}: LibelleTeinte({chaine(l)}, {chaine(b)}),\n" for c, l, b in entrees)
    return f"    /// {doc}\n    static let {nom}: [String: LibelleTeinte] = [\n{lignes}    ]\n"


def acces(ctx) -> str:
    statuts = [(s["val"], s["label"], s["badge"]) for s in ctx.table("statutsAcces")]
    types = "".join(f"        ({chaine(t['val'])}, {chaine(t['label'])}),\n" for t in ctx.table("typesAcces"))
    bail = ctx.table("etatsBail")
    objets = "".join(f"        {chaine(o['val'])}: {chaine(o['label'])},\n" for o in ctx.table("typesObjetBail"))
    gravites = "".join(
        f"        ({chaine(c)}, LibelleTeinte({chaine(v['libelle'])}, {chaine(v['badge'])})),\n"
        for c, v in ctx.table("gravitesConstat").items())
    return (
        descriptifs(ctx, "mon-lot")
        + teintes("statutsAcces", statuts, "L'état d'un badge ou d'une télécommande (`STATUTS_ACCES`).")
        + "    /// Les deux familles d'accès, dans l'ordre du site (`TYPES_ACCES`).\n"
        "    static let typesAcces: [(code: String, libelle: String)] = [\n" + types + "    ]\n"
        + teintes("statutsBail", [(c, v["libelle"], v["badge"]) for c, v in bail.items()],
                  "L'état d'un bail (`ETATS_BAIL`).")
        + "    /// Le type d'un objet remis au locataire (`TYPES_OBJET_BAIL`).\n"
        "    static let typesObjet: [String: String] = [\n" + objets + "    ]\n"
        + teintes("statutsObjet", [(c, v["libelle"], v["badge"]) for c, v in ctx.table("statutsObjetBail").items()],
                  "Le statut d'un objet remis (`STATUTS_OBJET_BAIL`).")
        + "    /// La gravité d'un constat sur un lot, du plus grave au moins grave (`GRAVITES_CONSTAT`).\n"
        "    static let gravites: [(code: String, teinte: LibelleTeinte)] = [\n" + gravites + "    ]\n"
    )


def prestataires(ctx) -> str:
    types = [element("TypePrestataire", ("libelle", "description"), 12, code=t["val"], libelle=t["label"],
                     description=t["desc"]) for t in ctx.table("typesPrestataire")]
    filtres = [f"            ({chaine(f['val'])}, {texte(f['label'])}),\n" for f in ctx.table("filtresContrat")]
    return (
        descriptifs(ctx, "prestataires", traduits=True)
        + "    /// Les catégories de prestataires, dans l'ordre du site (`TYPES_PRESTATAIRE`).\n"
        + tableau_calcule("types", "[TypePrestataire]", types)
        + "    /// Le filtre « Contrat » (`FILTRES_CONTRAT`).\n"
        + tableau_calcule("filtresContrat", "[(code: String, libelle: String)]", filtres)
    )


def generer(ctx) -> str:
    ecrire_table(ctx, FONCTIONS / "Acces" / "Genere" / "TablesAcces.swift",
                 ctx.provenance_tables(
                     "pages", "statutsAcces", "typesAcces", "etatsBail", "typesObjetBail", "statutsObjetBail",
                     "gravitesConstat"), "TablesAcces",
                 "Ce que le site écrit de « Mes lots & accès » et que le contrat ne sert pas.", acces(ctx))
    ecrire_table(ctx, FONCTIONS / "Prestataires" / "Genere" / "TablesPrestataires.swift",
                 ctx.provenance_tables("pages", "typesPrestataire", "filtresContrat"), "TablesPrestataires",
                 "Ce que le site écrit de « Prestataires » et que le contrat ne sert pas.", prestataires(ctx))
    return "accès, baux et prestataires"
