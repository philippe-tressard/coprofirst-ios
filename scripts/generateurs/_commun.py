# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Ce que les générateurs partagent : le contexte d'une génération, et les lectures
et écritures communes à plusieurs domaines."""

from __future__ import annotations

import copy
import pathlib
import re
from dataclasses import dataclass, field

from generateurs import _plancher
from generateurs._source import DEPOT, DEPOT_SITE, Version, fichier_du_site

CHARTE = pathlib.Path("CoproFirst/Charte")
NAVIGATION = pathlib.Path("CoproFirst/Navigation")
FONCTIONS = pathlib.Path("CoproFirst/Fonctions")
# La 1re ligne de tout fichier généré : `verifier-depot.sh` l'exige dans `Genere/`, et la
# concordance (#20) reconnaît ainsi un fichier généré que plus aucun module n'écrit.
SIGNATURE = "GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN."
# Ce que l'en-tête dit de la source ; la concordance l'ignore face à une autre version.
PROVENANCE = re.compile(r"philippe-tressard/coprofirst (v\d+\.\d+\.\d+) \(commit ([0-9a-f]{40})\)")


def _cle(etiquette: str) -> tuple[int, ...]:
    """`v3.144.0` → (3, 144, 0) : l'ordre des versions publiées."""
    return tuple(int(n) for n in etiquette.lstrip("v").split("."))


def refuser_au_plancher(quoi: str, etiquette: str, registre: str) -> None:
    """Une déclaration AU-DESSUS du plancher (pièce, table, porte) que le plancher atteint ne sert
    plus : la génération s'arrête, et dit où la retirer. Une porte sans route y échappait (#569)."""
    if _cle(etiquette) <= _cle(_plancher.VERSION):
        raise SystemExit(f"❌ {quoi} : déclarée à {etiquette}, au plancher ou au-dessous — la retirer de {registre}")


@dataclass(frozen=True)
class Contexte:
    """Une génération : l'arbre de coprofirst extrait de la version, la racine écrite."""

    racine: pathlib.Path
    sortie: pathlib.Path
    version: Version
    commit: str
    ecrits: list[pathlib.Path] = field(default_factory=list)

    @property
    def front(self) -> pathlib.Path:
        return self.racine / "front"

    @property
    def provenance(self) -> str:
        return f"{DEPOT} {self.version.etiquette} (commit {self.commit})"

    def piece(self, nom: str) -> tuple[bytes, str]:
        """Une pièce jointe et sa provenance : celle de la version générée, ou celle que
        `_plancher.PIECES_AU_DESSUS` déclare quand elle la dépasse. Une déclaration au plancher
        ou au-dessous arrête la génération : elle ne sert plus."""
        declaree = _plancher.PIECES_AU_DESSUS.get(nom)
        if declaree is not None:
            refuser_au_plancher(nom, declaree[0], "_plancher.PIECES_AU_DESSUS")
        if declaree is None or _cle(declaree[0]) <= _cle(self.version.etiquette):
            return self.version.piece_jointe(nom), self.provenance
        return _version(declaree[0]).piece_jointe(nom), (
            f"{DEPOT} {declaree[0]} (pièce au-dessus du plancher {self.version.etiquette}, "
            "_plancher.PIECES_AU_DESSUS)")

    # L'en-tête que le script ÉCRIT dans chaque fichier généré : une chaîne, pas la
    # déclaration de ce module — REUSE ne doit pas la lire.
    # REUSE-IgnoreStart
    def entete(self, source: str, provenance: str | None = None) -> str:
        """`provenance` : une autre source que la version de coprofirst (`provenance_site`)."""
        return (
            f"// {SIGNATURE}\n"
            "// SPDX-FileCopyrightText: 2026 Philippe TRESSARD\n"
            "// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore\n"
            "//\n"
            "// swift-format-ignore-file\n"
            f"// Source : {provenance or self.provenance}, {source}.\n"
        )
    # REUSE-IgnoreEnd

    def ecrire(self, relatif: pathlib.Path, texte: str) -> None:
        """Écrit un fichier de l'app (chemin relatif à sa racine), en UTF-8 et fins LF."""
        chemin = self.sortie / relatif
        chemin.parent.mkdir(parents=True, exist_ok=True)
        with open(chemin, "w", encoding="utf-8", newline="\n") as f:
            f.write(texte)
        self.ecrits.append(pathlib.Path(relatif))

    @staticmethod
    def provenance_site(commit: str) -> str:
        return f"{DEPOT_SITE} (commit {commit})"

    @staticmethod
    def lire_site(commit: str, chemin: str) -> bytes:
        """Un fichier de coprofirst-site, au commit que le générateur épingle (#51)."""
        return fichier_du_site(commit, chemin)

    def lire(self, relatif: str) -> str:
        """Un fichier de coprofirst, relatif à sa racine (`front/src/lib/tickets.ts`) — jamais
        un fichier dont la release publie les constantes : `ctx.constante` (#237)."""
        if self.version.joint("constantes-clients.json"):
            publiees = [n for n, c in _constantes_clients(self.version).items()
                        if str(c.get("source", "")).split("#")[0] == relatif]
            if publiees:
                raise SystemExit(f"❌ {relatif} : ses constantes sont publiées ({', '.join(publiees)}) — ctx.constante")
        return (self.racine / relatif).read_text(encoding="utf-8")

    def table(self, nom: str):
        """Une table que coprofirst PUBLIE pour ses clients (`tables-clients.json`, jointe à
        chaque release depuis v3.88.0, coprofirst#2634) : sa `valeur`, telle que servie.

        Aucun générateur ne lit plus le front par motif (#356) : `INTERDITS` de `generer.py`
        refuse `front/src/lib/` et `front/src/styles/`. Une table absente, ou un format que
        ce script ne connaît pas, arrête la génération : la source a changé de forme."""
        tables, etiquette = self._tables_de(nom)
        if nom not in tables:
            raise SystemExit(f"❌ tables-clients.json de {etiquette} : table « {nom} » absente")
        return tables[nom]["valeur"]

    def _tables_de(self, nom: str) -> tuple[dict, str]:
        """Les tables où lire `nom`, et leur version : celle que `_plancher.TABLES_AU_DESSUS`
        déclare quand elle dépasse la version générée — si la table n'y fait qu'ajouter."""
        de_build = nom in _plancher.TABLES_DE_BUILD_AU_DESSUS
        if de_build and nom in _plancher.TABLES_AU_DESSUS:
            raise SystemExit(f"❌ table {nom} : déclarée deux fois — TABLES_AU_DESSUS ou TABLES_DE_BUILD_AU_DESSUS")
        registre = "TABLES_DE_BUILD_AU_DESSUS" if de_build else "TABLES_AU_DESSUS"
        declaree = getattr(_plancher, registre).get(nom)
        if declaree is not None:
            refuser_au_plancher(f"table {nom}", declaree[0], f"_plancher.{registre}")
        bas = _tables_clients(self.version)
        if declaree is None or _cle(declaree[0]) <= _cle(self.version.etiquette):
            return bas, self.version.etiquette
        haut = _tables_clients(_version(declaree[0]))
        avant, apres = (bas.get(nom) or {}).get("valeur"), (haut.get(nom) or {}).get("valeur")
        gardes = _plancher.GARDES_AU_PLANCHER.get(nom)
        if gardes:
            apres = garder_au_plancher(nom, avant, apres, gardes)
            haut = {**haut, nom: {**haut[nom], "valeur": apres}}
        # Une table de build n'est lue que par un juge : sa valeur peut changer (#584).
        if not de_build and avant is not None and not _ne_fait_qu_ajouter(
                avant, apres, _plancher.LISTES_ALLONGEES.get(nom, ())):
            raise SystemExit(f"❌ table {nom} : à {declaree[0]}, elle ne fait pas qu'ajouter à celle de "
                             f"{self.version.etiquette} — l'app ne peut la lire au-dessus du plancher")
        return haut, declaree[0]

    def source_table(self, nom: str) -> str:
        """Le fichier du site dont la table est tirée (`front/src/lib/bail.ts#ETATS_BAIL`)."""
        self.table(nom)
        tables, etiquette = self._tables_de(nom)
        source = tables[nom].get("source")
        if etiquette != self.version.etiquette:  # une table au-dessus du plancher se dit telle
            return f"{self.provenance_brute(source)} (de {etiquette}, au-dessus du plancher)"
        return self.provenance_brute(source)

    @staticmethod
    def provenance_brute(source) -> str:
        if isinstance(source, dict) and source and all(isinstance(v, str) for v in source.values()):
            return ", ".join(source.values())  # une table à plusieurs colonnes (`notations`)
        return source if isinstance(source, str) else "tables-clients.json"

    def provenance_tables(self, *noms: str) -> str:
        """L'en-tête « Source : » d'une table générée : le fichier du site de chaque table
        publiée lue, puis « (tables-clients.json) »."""
        return ", ".join(self.source_table(n) for n in noms) + " (tables-clients.json)"

    def constante(self, nom: str):
        """Une constante du SERVEUR que coprofirst publie (`constantes-clients.json`, jointe à
        chaque release depuis v3.102.0, coprofirst#2755) : sa `valeur`. Les sources de l'API ne
        se lisent plus (#237) — une constante absente arrête la génération."""
        constantes = _constantes_clients(self.version)
        if nom not in constantes:
            raise SystemExit(f"❌ constantes-clients.json de {self.version.etiquette} : constante « {nom} » absente")
        return constantes[nom]["valeur"]

    def provenance_constantes(self, *noms: str) -> str:
        """L'en-tête « Source : » de constantes lues : le fichier du serveur de chacune
        (`api/app/utils/avis.py#NOTE_MIN`), puis « (constantes-clients.json) »."""
        sources = []
        for nom in noms:
            self.constante(nom)
            source = _constantes_clients(self.version)[nom].get("source")
            sources.append(source if isinstance(source, str) else nom)
        return ", ".join(sources) + " (constantes-clients.json)"


#: La version MAJEURE des pièces publiées que ces générateurs savent lire : une majeure de
#: plus annonce une entrée retirée ou une forme qui recule (`RETRAITS` côté serveur).
FORMAT_TABLES = 1
_PIECES: dict[tuple[str, str], dict] = {}


def _piece_publiee(version: Version, piece: str, cle: str) -> dict:
    """Le dictionnaire `cle` d'une pièce JSON de la release (`tables-clients.json`,
    `constantes-clients.json`) — même enveloppe pour les deux : `format`, `version`, `cle`."""
    if (version.etiquette, piece) not in _PIECES:
        import json

        try:
            lu = json.loads(version.piece_jointe(piece))
            majeure = int(str(lu["version"]).split(".")[0])
            contenu = lu[cle]
        except (ValueError, KeyError, TypeError) as erreur:
            raise SystemExit(f"❌ {piece} de {version.etiquette} illisible ({erreur})") from erreur
        if lu.get("format") != FORMAT_TABLES or majeure != FORMAT_TABLES or not isinstance(contenu, dict):
            raise SystemExit(
                f"❌ {piece} de {version.etiquette} : format {lu.get('format')}, version {lu['version']} "
                f"— ces générateurs lisent le format {FORMAT_TABLES}, version {FORMAT_TABLES}.x")
        _PIECES[(version.etiquette, piece)] = contenu
    return _PIECES[(version.etiquette, piece)]


_VERSIONS: dict[str, Version] = {}


def _version(etiquette: str) -> Version:
    """Une version publiée, lue une fois par génération."""
    if etiquette not in _VERSIONS:
        _VERSIONS[etiquette] = Version(etiquette)
    return _VERSIONS[etiquette]


def garder_au_plancher(nom: str, avant: list, apres: list, gardes: tuple) -> list:
    """`apres`, où chaque (id, clé) de `gardes` reprend sa valeur au plancher (`_plancher.GARDES_AU_PLANCHER`)."""
    copie = copy.deepcopy(apres)
    for identifiant, cle in gardes:
        bas = next((e for e in avant if e.get("id") == identifiant), {})
        haut = next((e for e in copie if e.get("id") == identifiant), {})
        if cle not in bas or cle not in haut or haut[cle] == bas[cle]:
            raise SystemExit(f"❌ _plancher.GARDES_AU_PLANCHER : {nom}/{identifiant}.{cle} ne sert plus — la retirer")
        haut[cle] = bas[cle]
    return copie


def _ne_fait_qu_ajouter(avant, apres, allongees: tuple[str, ...] = ()) -> bool:
    """La table publiée au-dessus garde tout ce qu'avait celle du plancher. Une table dict : chaque
    clé garde sa valeur. Une table LISTE d'éléments à `id` (`pages`, #744) ou à `value` (`statutsTicket`,
    #881) : chaque élément reste, dans le même ordre, chacune de ses clés à sa valeur — sauf une liste
    d'éléments à `id` en dessous (les onglets d'une page), qui suit la même règle, et une liste de codes
    que `_plancher.LISTES_ALLONGEES` nomme. Rien d'autre ne s'admet."""
    if isinstance(avant, dict) and isinstance(apres, dict):
        return all(apres.get(cle) == valeur for cle, valeur in avant.items())
    return _liste_qui_ajoute(avant, apres, allongees)


def _liste_qui_ajoute(avant, apres, allongees: tuple[str, ...] = ()) -> bool:
    def a_cle(liste, cle):
        return isinstance(liste, list) and all(isinstance(e, dict) and cle in e for e in liste)

    def garde(cle, valeur, neuve) -> bool:
        if neuve == valeur or _liste_qui_ajoute(valeur, neuve, allongees):
            return True
        codes = all(isinstance(v, list) and all(isinstance(c, str) for c in v) for v in (valeur, neuve))
        return cle in allongees and codes and [c for c in neuve if c in valeur] == valeur

    nom = next((c for c in ("id", "value") if a_cle(avant, c) and a_cle(apres, c)), None)
    if nom is None:
        return False
    ids_avant = [e[nom] for e in avant]
    par_id = {e[nom]: e for e in apres}
    if len(par_id) != len(apres) or [e[nom] for e in apres if e[nom] in ids_avant] != ids_avant:
        return False
    return all(cle in par_id[e[nom]] and garde(cle, valeur, par_id[e[nom]][cle])
               for e in avant for cle, valeur in e.items())


def autotest_ajouts() -> None:
    """La règle des ajouts, sur des tables fictives : ce qui s'admet, et ce qui doit arrêter la génération."""
    bas = [{"value": "a", "badge": "x", "codes": ["u", "v"]}, {"value": "b", "badge": "y", "codes": []}]

    def haut(**premier):
        return [{**bas[0], **premier}, {"value": "neuf", "badge": "z", "codes": []}, bas[1]]
    admis = [haut(), haut(codes=["u", "neuf", "v"])]
    refuses = [haut(badge="autre"), haut(codes=["u"]), haut(codes=["v", "u"]), [bas[1], bas[0]], [bas[0]],
               [{"value": "a", "codes": ["u", "v"]}, bas[1]]]
    if not all(_ne_fait_qu_ajouter(bas, h, ("codes",)) for h in admis):
        raise SystemExit("❌ autotest tables : un ajout (élément, code d'une liste déclarée) est refusé à tort")
    if any(_ne_fait_qu_ajouter(bas, h, ("codes",)) for h in refuses) or _ne_fait_qu_ajouter(bas, admis[1]):
        raise SystemExit("❌ autotest tables : un retrait, un ordre ou une valeur changés, une liste de codes non "
                         "déclarée auraient dû être refusés")


def _tables_clients(version: Version) -> dict:
    return _piece_publiee(version, "tables-clients.json", "tables")


def _constantes_clients(version: Version) -> dict:
    return _piece_publiee(version, "constantes-clients.json", "constantes")


def ecrire_table(ctx: Contexte, relatif: pathlib.Path, source: str, nom: str, doc: str, corps: str,
                 *, swiftui: bool = False, provenance: str | None = None) -> None:
    """Une table d'un menu (`Fonctions/<Menu>/Genere/`) : un `enum` de constantes.

    Une entrée par ligne, sans retour : si une ligne dépasse 120 colonnes, la longueur de
    ligne de SwiftLint est suspendue pour le fichier — et seulement alors, car
    `superfluous_disable_command` refuse une suspension qui ne sert à rien."""
    lignes_longues = any(len(ligne) > 120 for ligne in corps.splitlines())
    texte = ctx.entete(source, provenance)
    if lignes_longues:
        texte += "// swiftlint:disable line_length\n"
    texte += "\n" + ("import SwiftUI\n\n" if swiftui else "")
    texte += f"/// {doc}\nenum {nom} {{\n{corps}}}\n"
    if lignes_longues:
        texte += "// swiftlint:enable line_length\n"
    ctx.ecrire(relatif, texte)


def descriptifs(ctx: Contexte, identifiant: str, *, traduits: bool = False) -> str:
    """Le descriptif de chaque onglet d'une page (`pages`), écrit une fois pour chaque table qui
    les porte (#402, #441). Les onglets eux-mêmes — libellé, ordre, réserve — sont générés une
    fois pour toute l'app : `Charte/OngletsDuSite.swift` (#30). Ce qu'un écran en affiche passe
    par `DescriptifsRelus.affiches` (`scripts/verifier-descriptifs.py`).

    `traduits` : des textes AFFICHÉS, un `static var` calculé par `Langue.texte` (#540) — la
    page dont la zone est passée à l'anglais ; les autres restent un `static let` d'ici là."""
    page = next(p for p in ctx.table("pages") if p["id"] == identifiant)
    doc = f"    /// Le descriptif de chaque onglet de la page `{identifiant}` (texte du site, parfois HTML).\n"
    if traduits:
        return doc + tableau_calcule("descriptifs", "[String: String]", [
            f"            {chaine(o['id'])}: {texte(o.get('descriptif', ''))},\n" for o in page["onglets"]])
    lignes = "".join(f"        {chaine(o['id'])}: {chaine(o.get('descriptif', ''))},\n" for o in page["onglets"])
    return doc + "    static let descriptifs: [String: String] = [\n" + lignes + "    ]\n"


def chaine(valeur) -> str:
    """Un littéral de chaîne Swift."""
    texte = str(valeur).replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    return f'"{texte}"'


def texte(valeur) -> str:
    """Un texte AFFICHÉ (#540) : la clé française du catalogue, résolue dans la langue
    appliquée à chaque lecture — `Langue.texte("…")`. La table qui en porte est un
    `static var` calculé (`tableau_calcule`) : un `static let` figerait la première langue."""
    return f"Langue.texte({chaine(valeur)})"


def marque_code(*codes: str) -> str:
    """La marque de fin de ligne d'un CODE servi qui porte un accent (`"résident"`,
    `"résolu"`) : `verifier-langue.py` le prendrait pour un texte affiché (#540). Rien
    pour un code sans accent."""
    return "  // langue : code servi, pas un texte" if any(re.search(r"[À-ÿ]", c) for c in codes) else ""


def tableau_calcule(nom: str, type_: str, elements: list[str]) -> str:
    """`static var nom: type_ { [ … ] }` : un tableau ou un dictionnaire (`type_` entier,
    `[OptionTheme]`, `[String: String]`) dont les éléments portent des textes affichés,
    recalculé à chaque lecture. `elements` : une ligne chacun, retrait de 12."""
    return f"    static var {nom}: {type_} {{\n        [\n" + "".join(elements) + "        ]\n    }\n"


def element(type_: str, traduits: tuple[str, ...] = (), retrait: int = 8, **champs) -> str:
    """Un élément de tableau Swift ; au-delà de 120 colonnes, un argument par ligne. Les
    champs `traduits` sont des textes affichés (`texte`, #540)."""
    arguments = [f"{nom}: {texte(valeur) if nom in traduits else chaine(valeur)}" for nom, valeur in champs.items()]
    marge = " " * retrait
    ligne = f"{marge}{type_}({', '.join(arguments)}),\n"
    if len(ligne) <= 121:
        return ligne
    return f"{marge}{type_}(\n" + "".join(f"{marge}    {a},\n" for a in arguments[:-1]) + (
        f"{marge}    {arguments[-1]}),\n")


def libelle(valeur: str) -> str:
    """Un libellé AFFICHÉ (`texte`), sauf s'il ne porte aucun mot (« A4 ») : rien à traduire."""
    return texte(valeur) if re.search(r"[^\W\d_]{2}", valeur) else chaine(valeur)


def teintes(nom: str, doc: str, entrees: list[tuple[str, str, str]]) -> str:
    """Un libellé teinté par code servi ; le libellé est affiché, recalculé à chaque lecture."""
    return f"    /// {doc}\n" + tableau_calcule(nom, "[String: LibelleTeinte]", [
        f"            {chaine(c)}: LibelleTeinte({libelle(l)}, {chaine(b)}),\n" for c, l, b in entrees])


def couples(nom: str, doc: str, entrees: list[tuple[str, str]]) -> str:
    """Des (code, libellé affiché), dans l'ordre du site, recalculés à chaque lecture."""
    return f"    /// {doc}\n" + tableau_calcule(nom, "[(code: String, libelle: String)]", [
        f"            ({chaine(c)}, {libelle(l)}),\n" for c, l in entrees])


def dictionnaire(nom: str, doc: str, entrees: dict, traduits: bool = False) -> str:
    """Une valeur par code servi ; `traduits` : des textes affichés, recalculés à chaque lecture."""
    if traduits:
        return f"    /// {doc}\n" + tableau_calcule(nom, "[String: String]", [
            f"            {chaine(c)}: {texte(v)},{marque_code(c)}\n" for c, v in entrees.items()])
    lignes = "".join(f"        {chaine(c)}: {chaine(v)},\n" for c, v in entrees.items())
    return f"    /// {doc}\n    static let {nom}: [String: String] = [\n{lignes}    ]\n"


def booleen(valeur) -> str:
    return "true" if valeur else "false"


def sans_pictogramme(libelle: str) -> str:
    """Un libellé du site sans l'émoji qui le précède."""
    return re.sub(r"^[^\w«(]+", "", libelle).strip()


def camel(nom: str) -> str:
    morceaux = nom.split("-")
    return morceaux[0] + "".join(m.capitalize() for m in morceaux[1:])


def propriete(jeton: str) -> str:
    """`color-primary` → `primary`, `fil-rouge-fond` → `filRougeFond`, `kanban-ag` → `kanbanAg`."""
    return camel(jeton[len("color-"):]) if jeton.startswith("color-") else camel(jeton)


