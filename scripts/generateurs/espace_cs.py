# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Ce que le site écrit de l'Espace conseil syndical et que le contrat ne sert pas (#15),
lu dans `tables-clients.json` de la release (#128) :

- le descriptif de chaque onglet de la page `espace-cs` (table `pages`) — les onglets
  eux-mêmes, leur ordre et leur réserve sont dans `Charte/OngletsDuSite.swift` ;
- l'adresse de chaque onglet sur le site, pour le compte qui n'a pas la page dans l'app (#750) ;
- les civilités d'une fiche de l'annuaire (table `civilites`) ;
- le libellé de chaque lien d'une personne à un lot (table `typesLien`), que dit le filtre « Lien » des
  fiches (#771).

Les descriptifs sont des textes AFFICHÉS : un `static var` calculé par `Langue.texte`
(#540). Les civilités, elles, sont une VALEUR enregistrée de la fiche (`genre`, choisie
puis envoyée au serveur, relue dans le nom servi) : elles ne se traduisent pas.

→ `CoproFirst/Fonctions/EspaceCS/Genere/TablesEspaceCS.swift`.
"""

from __future__ import annotations

from generateurs._commun import FONCTIONS, chaine, dictionnaire, ecrire_table, tableau_calcule, texte

SOURCES: list[str] = []  # lu dans tables-clients.json de la release (#128), pas dans les sources


def generer(ctx) -> str:
    page = next((p for p in ctx.table("pages") if p.get("id") == "espace-cs"), None)
    if page is None:
        raise SystemExit("❌ la page espace-cs a disparu de la table pages")
    onglets = page.get("onglets") or []
    if any(not o.get("route") for o in onglets):
        raise SystemExit("❌ un onglet de la page espace-cs n'a plus d'adresse (`route`) — l'app doit l'apprendre")
    descriptifs = [(o["id"], o["descriptif"]) for o in onglets if o.get("descriptif")]
    civilites = ctx.table("civilites")
    if not isinstance(civilites, list) or not all(isinstance(c, str) and c for c in civilites):
        raise SystemExit(f"❌ la table civilites change de forme : {civilites!r}")
    liens = ctx.table("typesLien")
    if not isinstance(liens, list) or not liens or not all(lien.get("value") and lien.get("libelle") for lien in liens):
        raise SystemExit(f"❌ la table typesLien change de forme : {liens!r}")
    corps = (
        "    /// Le descriptif de chaque onglet de la page `espace-cs` (texte du site).\n"
        + tableau_calcule("descriptifs", "[String: String]",
                          [f"            {chaine(i)}: {texte(d)},\n" for i, d in descriptifs])
        + dictionnaire("routes", "L'adresse de chaque onglet sur le site, sous celle de la résidence.",
                       {o["id"]: o["route"] for o in onglets})
        + "    /// Les civilités d'une fiche de l'annuaire, dans l'ordre du site (`CIVILITES`).\n"
        f"    static let civilites: [String] = [{', '.join(chaine(c) for c in civilites)}]"
        "  // langue : valeur enregistrée de la fiche, pas un texte\n"
        + dictionnaire("liens", "Le libellé de chaque lien d'une personne à un lot, par son code (`TYPES_LIEN`).",
                       {lien["value"]: lien["libelle"] for lien in liens}, traduits=True)
    )
    ecrire_table(ctx, FONCTIONS / "EspaceCS" / "Genere" / "TablesEspaceCS.swift",
                 ctx.provenance_tables("pages", "civilites", "typesLien"),
                 "TablesEspaceCS",
                 "Ce que le site écrit de l'Espace conseil syndical et que le contrat ne sert pas.", corps)
    return f"{len(descriptifs)} descriptifs d'onglets ; {len(civilites)} civilités ; {len(liens)} liens à un lot"
