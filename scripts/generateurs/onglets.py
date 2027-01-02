# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Les PAGES et leurs ONGLETS, lus dans `tables-clients.json` de la release (#128) :

- `pages` (`PAGES` de `front/src/lib/pages.ts`, `PAGES_ROLES` étalées à leur place,
  libellés résolus) : l'ordre par défaut des pages, que `pages_order` de GET /config
  réordonne — chacune avec son public (`acces`), que `PagesOuvertes` croise avec `acces_menu` servi (#355)
  → `CoproFirst/Navigation/PagesParDefaut.swift` ;
- `titreFil` (`TITRE_FIL` de `flux.ts`) : le TITRE du fil d'activité, la section du
  tableau de bord que l'app ouvre en premier → `PagesParDefaut.titreDuFil` ;
- chaque onglet, une ligne, que la table de parité doit classer
  → `Parite/ONGLETS-DU-SITE.md` (scripts/verifier-parite.py) ;
- chaque onglet, sa RUBRIQUE (`groupe` : l'Espace CS et l'administration rangent leurs onglets en rubriques,
  coprofirst#4363, #905 — le nom sans son pictogramme, comme un libellé d'onglet), sa RÉSERVE, et qui porte chaque droit : `rolesDuDroit`
  (`ROLES_DU_DROIT` de `roles.ts`, que lisent les dérivées de `stores/auth.ts`),
  `statutsDuProfil` (`STATUTS_DU_PROFIL`) → `CoproFirst/Charte/OngletsDuSite.swift` (#29).

Le modérateur (conseil syndical ou administration) n'est plus une liste de rôles : le
serveur le SERT (`est_moderateur`, coprofirst#2633), et `isProprioOuCS` du site est
« un rôle de `proprietaire`, ou modérateur servi ». L'app le lit de même.

La règle qui combine réserves et droits (`reserveAdmise`, `ongletsOuverts` de
`#lib/onglets-ouverts.ts`) est du code : elle vit, écrite une fois, dans
`CoproFirst/Navigation/OngletsOuverts.swift`. Une réserve que l'app ne connaît pas fait
échouer la génération — jamais un onglet ouvert par défaut.
"""

from __future__ import annotations

import pathlib
import re

from generateurs import _plancher
from generateurs._commun import (
    CHARTE, NAVIGATION, SIGNATURE, chaine, garder_au_plancher, marque_code, tableau_calcule, texte,
)

SOURCES: list[str] = []  # lu dans tables-clients.json de la release (#128), pas dans les sources

RESERVES = ("proprioOuCS", "nonLocataire", "operateur", "nonGestionnaire")


def _pages(ctx) -> list[dict]:
    """`pages` publiée : une liste de pages, chacune avec son `id`."""
    pages = ctx.table("pages")
    if not isinstance(pages, list) or not all(isinstance(p, dict) and "id" in p for p in pages):
        raise SystemExit("❌ tables-clients.json : « pages » n'est pas une liste de pages — l'app doit l'apprendre")
    return pages


def _liste(ctx, table: str, cle: str) -> list[str]:
    """`table[cle]` publiée, une liste de chaînes non vide."""
    valeur = ctx.table(table)
    liste = valeur.get(cle) if isinstance(valeur, dict) else None
    if not isinstance(liste, list) or not liste or not all(isinstance(v, str) for v in liste):
        raise SystemExit(f"❌ tables-clients.json : {table}.{cle} absente ou de forme inattendue — l'app doit l'apprendre")
    return liste


def _sans_picto(label: str | None) -> str:
    """Le libellé d'un onglet sans son pictogramme de tête."""
    return re.sub(r"^[^\w«(]+", "", label or "").strip()


def _ensemble(nom: str, valeurs: list[str]) -> str:
    """`static let nom: Set<String> = [...]` : des CODES servis, marqués s'ils portent un accent."""
    return f"    static let {nom}: Set<String> = [" + ", ".join(chaine(v) for v in valeurs) + f"]{marque_code(*valeurs)}\n"


def _sous_onglets(page: str, onglet: dict) -> str:
    """Les sous-onglets d'un onglet (`sous` : « actif », « archives »), dont la route prolonge la sienne —
    l'app y mène depuis une alerte (#872) ; une route d'une autre forme arrête la génération."""
    ids = []
    for sous in onglet.get("sous") or []:
        if sous["route"] not in (onglet["route"], f"{onglet['route']}/{sous['id']}"):
            raise SystemExit(f"❌ sous-onglet {page}/{onglet['id']}/{sous['id']} : route {sous['route']} inattendue — l'app doit l'apprendre")
        ids.append(chaine(sous["id"]))
    return f", sous: [{', '.join(ids)}]" if ids else ""


def _rubriques(page: str, onglets: list[dict]) -> dict[str, str]:
    """La rubrique de chaque onglet qui en a une (`groupe`, pictogramme retiré). Les onglets d'une rubrique se
    SUIVENT : le site, et l'app après lui, en font une rangée par suite — une rubrique en deux morceaux, ou un nom
    réduit à son pictogramme, arrête la génération."""
    rubriques, closes, courante = {}, set(), None
    for o in onglets:
        nom = _sans_picto(o.get("groupe")) if o.get("groupe") is not None else None
        if nom == "" or nom in closes:
            raise SystemExit(f"❌ rubrique {o.get('groupe')!r} ({page}/{o['id']}) : sans nom, ou en deux morceaux — "
                             "l'app doit l'apprendre")
        if nom != courante and courante is not None:
            closes.add(courante)
        courante = nom
        if nom is not None:
            rubriques[o["id"]] = nom
    return rubriques


def _swift(ctx, pages: list[dict]) -> tuple[str, int]:
    """Le corps Swift (sans en-tête) et le nombre d'onglets."""
    lignes, reservees, n = [], [], 0
    for page in pages:
        if page.get("reserveeAdmin"):
            reservees.append(page["id"])
        onglets = page.get("onglets") or []
        if not onglets:
            continue
        lignes.append(f'            "{page["id"]}": [\n')
        rubriques = _rubriques(page["id"], onglets)
        for o in onglets:
            reserve = o.get("reserve")
            if reserve is not None and reserve not in RESERVES:
                raise SystemExit(f"❌ réserve inconnue « {reserve} » ({page['id']}/{o['id']}) — l'app doit l'apprendre")
            r = f".{reserve}" if reserve else "nil"
            sous = _sous_onglets(page["id"], o)
            if o["id"] in rubriques:
                sous += f", rubrique: {texte(rubriques[o['id']])}"
            lignes.append(
                f'                OngletDuSite(id: "{o["id"]}", libelle: {texte(_sans_picto(o.get("label")))}, '
                f"reserve: {r}, ouvertOperateur: {'true' if o.get('ouvertOperateur') else 'false'}{sous}),\n"
            )
            n += 1
        lignes.append("            ],\n")
    corps = "\n/// Les onglets de chaque page du site, dans leur ordre, avec leur réserve (#29).\n"
    corps += "/// La règle qui en décide l'ouverture : `OngletsDuSite.ouverts` (Navigation/OngletsOuverts.swift).\n"
    corps += "enum OngletsDuSite {\n"
    corps += tableau_calcule("parPage", "[String: [OngletDuSite]]", lignes) + "\n"
    corps += "    /// Les pages de l'administration : un non-administrateur n'y ouvre que les onglets\n"
    corps += "    /// `ouvertOperateur`, s'il est opérateur.\n"
    corps += _ensemble("pagesReserveesAdmin", reservees) + "\n"
    corps += "    /// Qui porte chaque droit : rôles (`ROLES_DU_DROIT`, que lit `aRole` de `stores/auth.ts`),\n"
    corps += "    /// statuts (`STATUTS_DU_PROFIL` de `roles.ts`). Le modérateur n'y est pas : il est servi\n"
    corps += "    /// (`est_moderateur`) ; `isProprioOuCS` = un de `rolesProprietaire`, ou modérateur.\n"
    corps += _ensemble("rolesAdministrateur", _liste(ctx, "rolesDuDroit", "admin"))
    corps += _ensemble("rolesOperateur", _liste(ctx, "rolesDuDroit", "operateur"))
    corps += _ensemble("rolesProprietaire", _liste(ctx, "rolesDuDroit", "proprietaire"))
    corps += _ensemble("statutsLocataire", _liste(ctx, "statutsDuProfil", "locataire"))
    corps += _ensemble("statutsGestionnaire", _liste(ctx, "statutsDuProfil", "gestionnaire"))
    corps += "}\n"
    return corps, n


def titre_du_fil(ctx) -> str:
    """« Fil d'activité » : le titre de la section du fil, au tableau de bord du site."""
    titre = ctx.table("titreFil")
    if not isinstance(titre, str) or not titre.strip():
        raise SystemExit(f"❌ tables-clients.json : titreFil n'est pas un titre : {titre!r}")
    return titre.strip()


def pages(ctx) -> int:
    lignes = []
    for p in _pages(ctx):
        if p.get("href") is None:
            continue  # sans entrée de navigation : ni ordonnée, ni dans la barre
        # Le PUBLIC de la page (`acces`, #355) : elle s'affiche si `acces_menu` de GET /auth/me
        # le sert. Une page du menu sans public ne s'afficherait jamais : la génération s'arrête.
        if not isinstance(p.get("acces"), str) or not p["acces"]:
            raise SystemExit(f"❌ tables-clients.json : la page {p['id']!r} du menu n'a pas de public (acces)")
        lignes.append(
            f'            PageDeNavigation(id: "{p["id"]}", route: "{p["href"]}", '
            f'libelle: {texte(p["navLabel"])}, titre: {texte(p["titre"])}, icone: "{p["icone"]}", acces: "{p["acces"]}"),\n'
        )
    corps = ctx.entete(f"{ctx.source_table('pages')} et {ctx.source_table('titreFil')} (tables-clients.json)")
    corps += "\n/// Les pages de navigation du site, dans l'ordre par défaut ; `pages_order` le remplace.\n"
    corps += "enum PagesParDefaut {\n" + tableau_calcule("toutes", "[PageDeNavigation]", lignes)
    corps += "    /// Le titre de la section du tableau de bord que le fil de l'app reprend (`.titre-fil`).\n"
    corps += f"    static var titreDuFil: String {{ {texte(titre_du_fil(ctx))} }}\n}}\n"
    ctx.ecrire(NAVIGATION / "PagesParDefaut.swift", corps)
    return len(lignes)


# REUSE-IgnoreStart
def parite(ctx) -> int:
    """Chaque onglet de chaque page du site, une ligne : ce que la table de parité classe."""
    lignes = []
    for p in _pages(ctx):
        onglets = p.get("onglets") or []
        if not onglets:
            lignes.append(f"| `{p['id']}` | — | {p.get('titre') or p.get('nom')} |\n")
        for o in onglets:
            lignes.append(f"| `{p['id']}` | `{o['id']}` | {_sans_picto(o.get('label'))} |\n")
    corps = (
        "<!--\nSPDX-FileCopyrightText: 2026 Philippe TRESSARD\n"
        "SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore\n-->\n\n"
        "# Les onglets du site\n\n"
        f"{SIGNATURE}\n"
        f"Source : {ctx.provenance}, `{ctx.source_table('pages')}` (tables-clients.json).\n\n"
        "Chaque ligne doit être classée dans [PARITE.md](PARITE.md) — "
        "`scripts/verifier-parite.py` refuse sinon. « — » : une page sans onglets.\n\n"
        "| Page | Onglet | Libellé sur le site |\n|---|---|---|\n" + "".join(lignes)
    )
    ctx.ecrire(pathlib.Path("Parite") / "ONGLETS-DU-SITE.md", corps)
    return len(lignes)
# REUSE-IgnoreEnd


def onglets_du_site(ctx) -> int:
    corps, n = _swift(ctx, _pages(ctx))
    source = ", ".join(ctx.source_table(t) for t in ("pages", "rolesDuDroit", "statutsDuProfil"))
    ctx.ecrire(CHARTE / "OngletsDuSite.swift", ctx.entete(f"{source} (tables-clients.json)") + corps)
    return n


def autotest() -> None:
    """La garde au plancher reprend l'ancienne valeur et elle seule, et s'arrête quand elle ne sert plus."""
    avant = [{"id": "a", "descriptif": "avant", "titre": "A"}]
    apres = [{"id": "a", "descriptif": "après", "titre": "A2"}]
    garde = (("a", "descriptif"),)
    if (garder_au_plancher("t", avant, apres, garde) != [{"id": "a", "descriptif": "avant", "titre": "A2"}]
            or apres[0]["descriptif"] != "après"):
        raise SystemExit("❌ autotest : garde au plancher mal appliquée")
    for inutile in ((("a", "absente"),), (("b", "descriptif"),), (("a", "titre"),)):
        try:
            garder_au_plancher("t", avant, [dict(apres[0], titre="A")], inutile)
        except SystemExit:
            continue
        raise SystemExit(f"❌ autotest : la garde {inutile} ne sert pas et devait arrêter")
    baux = {"id": "baux", "route": "/p/baux", "sous": [{"id": "actif", "route": "/p/baux"},
                                                       {"id": "archives", "route": "/p/baux/archives"}]}
    if _sous_onglets("p", baux) != ', sous: ["actif", "archives"]' or _sous_onglets("p", {"id": "x"}) != "":
        raise SystemExit("❌ autotest : sous-onglets mal lus")
    try:
        _sous_onglets("p", dict(baux, sous=[{"id": "archives", "route": "/ailleurs"}]))
    except SystemExit:
        pass
    else:
        raise SystemExit("❌ autotest : un sous-onglet hors de la route de son onglet devait arrêter")
    if not set(_plancher.GARDES_AU_PLANCHER) <= set(_plancher.TABLES_AU_DESSUS):
        raise SystemExit("❌ _plancher.GARDES_AU_PLANCHER : une table absente de TABLES_AU_DESSUS")
    _autotest_rubriques()


def generer(ctx) -> str:
    return f"{pages(ctx)} pages ; {parite(ctx)} onglets à classer ; {onglets_du_site(ctx)} onglets et leurs réserves"


def _autotest_rubriques() -> None:
    """Les rubriques se lisent, une rubrique en deux morceaux ou sans nom arrête."""
    lus = _rubriques("p", [{"id": "a", "groupe": "📥 À traiter"}, {"id": "b", "groupe": "📥 À traiter"}, {"id": "c"}])
    if lus != {"a": "À traiter", "b": "À traiter"}:
        raise SystemExit(f"❌ autotest : rubriques mal lues : {lus}")
    for fautive in ([{"id": "a", "groupe": "X"}, {"id": "b", "groupe": "Y"}, {"id": "c", "groupe": "X"}],
                    [{"id": "a", "groupe": "📥"}]):
        try:
            _rubriques("p", fautive)
        except SystemExit:
            continue
        raise SystemExit(f"❌ autotest : la rubrique de {fautive} devait arrêter")
