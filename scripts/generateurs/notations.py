# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La notation d'un prestataire, telle que le site l'écrit (#207).

Le serveur sert l'ÉTAT d'un avis (`etat` : `mauvais`, `neutre`, `excellent`) et la
moyenne d'un prestataire (`note_moyenne`) ; le site en tient le libellé, la teinte et
les seuils qui disent l'état d'une moyenne (`etatDeMoyenne`) — cette table est « la
SEULE du front ». Depuis v3.106.0, elle se lit dans `tables-clients.json` (`notations`,
coprofirst#2775) — plus par motif dans `front/src/lib/notations.ts` :

- `etats` : l'ordre du site (`ETATS`) ;
- `libelles`, `teintes` : `PAR_ETAT` ;
- `seuilsDeMoyenne` et `etatAuDela` : `SEUILS_DE_MOYENNE`, dans l'ordre, puis `ETAT_AU_DELA`.

Depuis v3.109.0, la saisie guidée d'un avis se lit aussi dans `tables-clients.json`
(`commentaireAvis`, coprofirst#2816) :

- `pointsForts`, `pointsFaibles` : les motifs à cocher (`POINTS_FORTS`, `POINTS_FAIBLES`) ;
- la forme de la phrase générée et du commentaire (`FORME_COMMENTAIRE`) : le début de
  chaque groupe (`phraseForts`, `phraseFaibles`), et les quatre séparateurs que
  `AvisSaisi` compose et décompose — aucun ne s'écrit dans l'app.

Le libellé d'un état est un texte AFFICHÉ : un `static var` calculé par `Langue.texte`
(#540). Les motifs et les débuts de phrase, eux, COMPOSENT le commentaire enregistré, que
`AvisSaisi` relit pour recocher les cases : ils restent la valeur du site, en français, quelle
que soit la langue de qui note. Seule la case qui porte un motif se traduit
(`libellesMotifs`, la clé est le motif enregistré).

Depuis v3.145.0 (tables 1.16.0, coprofirst#3343), `rendu` (`RENDU_COMMENTAIRE`) dit comment la
phrase générée se REND dans la langue du lecteur : ce qui s'en traduit (`traduits`), le début
de groupe traduit sans son espace finale (`prefixeSansEspaceFinale`), le texte libre rendu tel
qu'enregistré (`libreTelQuel`). La table se lit à cette version (`_plancher.TABLES_AU_DESSUS`,
#553) ; sans `rendu`, rien ne se traduit — le commentaire se lit tel qu'enregistré.

→ `CoproFirst/Fonctions/Prestataires/Genere/TablesNotations.swift`.
"""

from __future__ import annotations

from generateurs._commun import FONCTIONS, chaine, ecrire_table, tableau_calcule, texte

SOURCES: list[str] = []  # lu dans tables-clients.json de la release (#128), pas dans les sources
#: La marque des valeurs qui composent le commentaire enregistré (#540).
COMPOSE = "  // langue : compose le commentaire enregistré, pas un texte traduit\n"
#: La forme du commentaire (`FORME_COMMENTAIRE`), clé publiée → constante générée.
FORME = {"prefixeForts": "phraseForts", "prefixeFaibles": "phraseFaibles", "entreMotifs": "entreMotifs",
         "finDeGroupe": "finDeGroupe", "entreGroupes": "entreGroupes", "avantLibre": "avantLibre"}


def _notations(ctx) -> tuple[list[str], dict, list[tuple[int | float, str]], str]:
    """La table publiée, vérifiée : une forme inattendue arrête la génération."""
    t = ctx.table("notations")
    etats, par_etat = t.get("etats"), t.get("parEtat")
    seuils, au_dela = t.get("seuilsDeMoyenne"), t.get("etatAuDela")
    lisible = (isinstance(etats, list) and etats and isinstance(par_etat, dict)
               and set(par_etat) == set(etats)
               and all(isinstance(v, dict) and {"libelle", "badge"} <= set(v) for v in par_etat.values())
               and isinstance(seuils, list) and seuils
               and all(isinstance(x, dict) and isinstance(x.get("borne"), (int, float))
                       and x.get("etat") in etats for x in seuils)
               and au_dela in etats)
    if not lisible:
        raise SystemExit(f"❌ notations : forme inattendue ({t!r}) — l'app doit l'apprendre")
    return etats, par_etat, [(x["borne"], x["etat"]) for x in seuils], au_dela


def _des_motifs(liste) -> bool:
    return isinstance(liste, list) and bool(liste) and all(isinstance(m, str) and m for m in liste)


#: Ce que `rendu.traduits` peut nommer : les débuts de groupe et les motifs.
TRADUISIBLES = {"prefixeForts", "prefixeFaibles", "pointsForts", "pointsFaibles"}


def _rendu(rendu) -> tuple[list[str], bool]:
    """`rendu` publié → (ce qui se traduit, préfixe sans espace finale). Absent : rien."""
    if rendu is None:
        return [], True
    traduits = rendu.get("traduits") if isinstance(rendu, dict) else None
    if (not isinstance(traduits, list) or not set(traduits) <= TRADUISIBLES or set(rendu) != {
            "traduits", "prefixeSansEspaceFinale", "libreTelQuel"} or rendu["libreTelQuel"] is not True
            or not isinstance(rendu["prefixeSansEspaceFinale"], bool)):
        raise SystemExit(f"❌ commentaireAvis.rendu : forme inattendue ({rendu!r}) — l'app doit l'apprendre")
    return sorted(traduits), rendu["prefixeSansEspaceFinale"]


def _rendu_genere(rendu, forme: dict[str, str]) -> str:
    traduits, sans_espace = _rendu(rendu)
    prefixes = [forme[c] for c in ("prefixeForts", "prefixeFaibles") if c in traduits]
    return (
        "    /// `RENDU_COMMENTAIRE` (#553) : ce que le rendu d'un avis traduit — la phrase reste\n"
        "    /// enregistrée en français ; le texte libre se rend tel qu'il est écrit.\n"
        f"    static let renduTraduits: Set<String> = [{', '.join(chaine(c) for c in traduits)}]"
        "  // langue : les champs de la règle, pas des textes\n"
        "    /// Le début de chaque groupe rendu dans la langue appliquée"
        + (" (sa clé : sans son espace finale)" if sans_espace else "") + ".\n"
        + (tableau_calcule("prefixesRendus", "[String: String]", [
            f"            {chaine(p)}: {texte(p.rstrip() if sans_espace else p)},  // langue : la clé est le début "
            "enregistré\n" for p in prefixes])
           if prefixes else "    static var prefixesRendus: [String: String] { [:] }\n")
    )


def _commentaire(ctx) -> tuple[list[str], list[str], dict[str, str], str]:
    """Les motifs à cocher, la forme du commentaire, et d'où ils viennent."""
    t = ctx.table("commentaireAvis")
    forts, faibles, forme = t.get("pointsForts"), t.get("pointsFaibles"), t.get("forme")
    if not (_des_motifs(forts) and _des_motifs(faibles) and isinstance(forme, dict) and set(forme) == set(FORME)
            and all(isinstance(v, str) and v for v in forme.values())):
        raise SystemExit(f"❌ commentaireAvis : forme inattendue ({t!r}) — l'app doit l'apprendre")
    return forts, faibles, forme, ctx.provenance_tables("commentaireAvis")


def generer(ctx) -> str:
    etats, table, seuils, au_dela = _notations(ctx)
    forts, faibles, forme, provenance = _commentaire(ctx)
    corps = (
        "    /// Les états d'un avis, dans l'ordre du site (`ETATS`).\n"
        f"    static let etats = [{', '.join(chaine(e) for e in etats)}]\n"
        "    /// Le libellé de chaque état (`PAR_ETAT`).\n"
        + tableau_calcule("libelles", "[String: String]",
                          [f"            {chaine(e)}: {texte(table[e]['libelle'])},\n" for e in etats])
        + "    /// La classe de teinte de chaque état (`PAR_ETAT`).\n"
        "    static let teintes: [String: String] = [\n"
        + "".join(f"        {chaine(e)}: {chaine(table[e]['badge'])},\n" for e in etats)
        + "    ]\n"
        "    /// L'état d'une moyenne (`etatDeMoyenne`) : sous la borne, l'état — dans l'ordre.\n"
        "    static let seuilsDeMoyenne: [(borne: Double, etat: String)] = [\n"
        + "".join(f"        ({borne}, {chaine(etat)}),\n" for borne, etat in seuils)
        + "    ]\n"
        "    /// Au-delà de la dernière borne.\n"
        f"    static let etatAuDela = {chaine(au_dela)}\n"
        "    /// Les motifs à cocher, par nature (`POINTS_FORTS`, `POINTS_FAIBLES`) : la valeur enregistrée.\n"
        f"    static let pointsForts = [{', '.join(chaine(m) for m in forts)}]{COMPOSE}"
        f"    static let pointsFaibles = [{', '.join(chaine(m) for m in faibles)}]{COMPOSE}"
        "    /// Ce que la case de chaque motif affiche, dans la langue appliquée (#540).\n"
        + tableau_calcule("libellesMotifs", "[String: String]", [
            f"            {chaine(m)}: {texte(m)},  // langue : la clé est le motif enregistré\n"
            for m in forts + faibles])
        + "    /// La forme de la phrase générée et du commentaire (`FORME_COMMENTAIRE`) : le début\n"
        "    /// de chaque groupe, puis ses motifs joints par `entreMotifs`, puis `finDeGroupe` ;\n"
        "    /// les groupes, joints par `entreGroupes` ; le texte libre suit après `avantLibre`.\n"
        + "".join(f"    static let {nom} = {chaine(forme[cle])}{COMPOSE if nom.startswith('phrase') else chr(10)}"
                  for cle, nom in FORME.items())
        + _rendu_genere(ctx.table("commentaireAvis").get("rendu"), forme)
    )
    ecrire_table(ctx, FONCTIONS / "Prestataires" / "Genere" / "TablesNotations.swift",
                 f"{ctx.provenance_tables('notations')}, {provenance}", "TablesNotations",
                 "La notation d'un prestataire, telle que le site l'écrit.", corps)
    return f"{len(etats)} états d'un avis, {len(seuils)} seuils de moyenne, {len(forts) + len(faibles)} motifs"


def autotest() -> None:
    publie = {"traduits": ["prefixeForts", "pointsForts"], "prefixeSansEspaceFinale": True, "libreTelQuel": True}
    assert _rendu(publie) == (["pointsForts", "prefixeForts"], True)
    assert _rendu(None) == ([], True), "sans règle : rien ne se traduit"
    for mauvais in ({**publie, "libreTelQuel": False}, {**publie, "traduits": ["entreMotifs"]},
                    {**publie, "nouveau": 1}, {"traduits": "prefixeForts"}):
        try:
            _rendu(mauvais)
        except SystemExit:
            continue
        raise AssertionError(f"notations : règle de rendu acceptée à tort — {mauvais}")
    forme = {"prefixeForts": "Points forts : ", "prefixeFaibles": "Points faibles : "}
    assert 'Langue.texte("Points forts :")' in _rendu_genere(publie, forme)
    assert "prefixesRendus: [String: String] { [:] }" in _rendu_genere(None, forme)
    _autotest_table_au_dessus()


def _autotest_table_au_dessus() -> None:
    """Une table déclarée au-dessus du plancher : lue à sa version si elle n'y fait qu'ajouter."""
    import pathlib
    import types

    from generateurs import _commun, _plancher

    def tables(valeur):
        return {"commentaireAvis": {"valeur": valeur, "source": "s"}}
    bas = types.SimpleNamespace(etiquette=_plancher.VERSION)
    # Une déclaration FICTIVE au-dessus du plancher : la table réelle y est arrivée (#569).
    majeure, mineure, _ = _commun._cle(_plancher.VERSION)
    etiquette = f"v{majeure}.{mineure + 1}.0"
    declarees = dict(_plancher.TABLES_AU_DESSUS)
    _plancher.TABLES_AU_DESSUS["commentaireAvis"] = (etiquette, "autotest")
    ctx = _commun.Contexte(racine=pathlib.Path("."), sortie=pathlib.Path("."), version=bas, commit="0" * 40)
    lues = {_plancher.VERSION: tables({"forme": 1}), etiquette: tables({"forme": 1, "rendu": 2})}
    reel, _commun._tables_clients = _commun._tables_clients, lambda v: lues[v.etiquette]
    reelle, _commun._version = _commun._version, lambda e: types.SimpleNamespace(etiquette=e)
    try:
        assert ctx.table("commentaireAvis") == {"forme": 1, "rendu": 2}, "un ajout : lu au-dessus"
        assert "au-dessus du plancher" in ctx.source_table("commentaireAvis")
        lues[etiquette] = tables({"forme": 9, "rendu": 2})
        try:
            ctx.table("commentaireAvis")
            raise AssertionError("une table qui change une valeur du plancher doit être refusée")
        except SystemExit:
            pass
        # Une table LISTE d'éléments à `id` (`pages`, #744) : un onglet ajouté se lit au-dessus ;
        # un élément retiré, une valeur changée ou un ordre changé ne sont pas des ajouts.
        page = {"id": "p", "titre": "P", "onglets": [{"id": "a", "libelle": "A"}]}
        lues[_plancher.VERSION] = tables([page, {"id": "q", "titre": "Q"}])
        ajout = {**page, "onglets": [{"id": "a", "libelle": "A"}, {"id": "b", "libelle": "B"}]}
        lues[etiquette] = tables([ajout, {"id": "q", "titre": "Q"}, {"id": "r", "titre": "R"}])
        assert ctx.table("commentaireAvis")[0]["onglets"][1]["id"] == "b", "un onglet ajouté : lu au-dessus"
        for refus, haut in (
            ("un élément retiré", [ajout]),
            ("un libellé changé", [{**page, "onglets": [{"id": "a", "libelle": "Z"}]}, {"id": "q", "titre": "Q"}]),
            ("un ordre changé", [{"id": "q", "titre": "Q"}, ajout]),
            ("un onglet retiré", [{**page, "onglets": []}, {"id": "q", "titre": "Q"}]),
        ):
            lues[etiquette] = tables(haut)
            try:
                ctx.table("commentaireAvis")
                raise AssertionError(f"une table liste avec {refus} doit être refusée")
            except SystemExit:
                pass
    finally:
        _commun._tables_clients, _commun._version = reel, reelle
        _plancher.TABLES_AU_DESSUS.clear()
        _plancher.TABLES_AU_DESSUS.update(declarees)
