#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'anglais de l'app dit ce que dit le site, pour la même source française (#568).

`python3 -I scripts/traductions_site.py` (joué par verifier-depot.sh ; `--autotest` seul pour les
cas ; `--aligner` récrit le catalogue sur le site, sauf les divergences déclarées). Le pendant de
`catalogue.py verifier` (le glossaire) pour le reste du texte : le site traduit ses écrans par
`catalogueAnglais` (`Langue/CatalogueDuSite.json`, généré à la version de
`_plancher.TABLES_AU_DESSUS`). Un texte du catalogue de l'app dont le français est une clé de ce
catalogue se dit en anglais comme le site le dit — le modèle est coprofirst-android#495.

Le français d'une entrée est sa valeur `fr` quand elle en a une (« Titre (rubrique) » se lit
« Titre »), sa clé sinon. Les deux côtés se comparent à la forme près : NFC, apostrophes et
guillemets droits, espaces insécables ordinaires. Les paramètres se comparent par leur RANG dans
le français : `{nom}` au site, `%@` / `%lld` / `%2$@` ici — une anglaise qui en inverse deux est une
faute. Un pluriel (`variations`) n'est pas jugé : l'app le traduit à la main, sans garde-fou.

Un mot français à deux notions a, au site, une CLÉ À CONTEXTE pour la notion minoritaire
(`Titre|rubrique` → Heading, la clé nue « Titre » → Title ; coprofirst#3382, #3333, tables 1.22.0) :
`|mot` en minuscules collé à la fin, jamais affiché (`CONTEXTE`, le `MOTIF` de
`front/src/lib/i18n/contexte.ts`). Un texte de l'app qui porte cette notion se déclare dans
`CONTEXTES` (clé du catalogue → contexte) et se confronte à la clé `français|contexte`. Refusés : une
clé à contexte absente du site, une déclaration qui ne sert plus, et un contexte dans le catalogue
de l'app (clé, français ou anglais) — il s'afficherait tel quel.

Une divergence VOULUE se déclare dans `DIVERGENCES` (clé du catalogue → raison) : la même source
française qui porte ici une autre notion, une place comptée, une décision datée. Une déclaration
qui ne sert plus est refusée. Catalogue illisible ou aucun texte confronté : INCONNU (sortie 2).
"""

from __future__ import annotations

import json
import pathlib
import re
import sys
import unicodedata

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import catalogue as cat  # noqa: E402

DU_SITE = cat.RACINE / "Langue" / "CatalogueDuSite.json"

#: Clé du catalogue de l'app → raison : la traduction diffère de celle du site, voulue.
DIVERGENCES: dict[str, str] = {
    "AG": "l'abrégé d'une gouttière du fil (« MEETING », la forme courte du glossaire en capitales) : "
          "le site traduit « AG » en entier (« General meeting »), qui n'y tient pas — comme "
          "coprofirst-android#495",
}

#: Clé du catalogue de l'app → contexte de la clé du site (`Titre|rubrique`) : la notion minoritaire.
CONTEXTES: dict[str, str] = {
    "Titre (rubrique)": "rubrique",  # le titre d'une affiche de hall, comme FormulaireAnnonceHall.svelte
    "Note (fiche)": "fiche",  # la note d'une clé ou d'un matériel, pas la note d'un avis (coprofirst#4379, #910)
}

#: Un contexte de clé : `|mot` en minuscules, collé à la fin (`MOTIF` de front/src/lib/i18n/contexte.ts).
CONTEXTE = re.compile(r"\|[a-zà-ÿ]+$")

NOMME = re.compile(r"\{[^{}]+\}")
_FORMES = str.maketrans({"’": "'", "ʼ": "'", "‘": "'", "“": '"', "”": '"', " ": " ", " ": " "})


def forme(texte: str) -> str:
    """La forme comparée : NFC, apostrophes et guillemets droits, espaces ordinaires."""
    return unicodedata.normalize("NFC", texte).translate(_FORMES)


def rangs_app(texte: str) -> str:
    """`%@`, `%lld`, `%2$@` → `⟨rang⟩` : le rang explicite, sinon l'ordre d'apparition."""
    suivant = iter(range(1000))

    def rang(jeton: re.Match) -> str:
        explicite = re.match(r"%(\d+)\$", jeton.group())
        return f"⟨{int(explicite.group(1)) - 1 if explicite else next(suivant)}⟩"
    return cat.JETON.sub(rang, forme(texte))


def rangs_site(fr: str, en: str) -> tuple[str, str] | None:
    """`{nom}` → `⟨rang de nom dans le français⟩`, des deux côtés ; un nom absent du français : None."""
    rangs: dict[str, int] = {}
    for nom in NOMME.findall(fr):
        rangs.setdefault(nom, len(rangs))
    if any(nom not in rangs for nom in NOMME.findall(en)):
        return None
    vers = lambda texte: NOMME.sub(lambda m: f"⟨{rangs[m.group()]}⟩", forme(texte))  # noqa: E731
    return vers(fr), vers(en)


def index(du_site: dict[str, str]) -> dict[str, dict[str, str]]:
    """Français (rangé) → {anglais rangé : anglais servi}. Deux clés qui ne diffèrent que par la forme
    peuvent avoir deux traductions admises."""
    sortie: dict[str, dict[str, str]] = {}
    for fr, en in du_site.items():
        rangees = rangs_site(fr, en)
        if rangees:
            sortie.setdefault(rangees[0], {})[rangees[1]] = en
    return sortie


def francais(cle: str, entree: dict) -> str:
    unite = ((entree.get("localizations") or {}).get("fr") or {}).get("stringUnit") or {}
    return unite.get("value") or cle


def confrontes(catalogue: dict, du_site: dict[str, str], contextes: dict[str, str] | None = None):
    """(clé, anglais de l'app, {anglais rangé : anglais servi}) de chaque texte simple que le site traduit ;
    un texte de `contextes` se confronte à la clé `français|contexte`."""
    idx, contextes = index(du_site), CONTEXTES if contextes is None else contextes
    for cle, entree in sorted(catalogue.get("strings", {}).items()):
        en = cat.anglais(entree)
        suffixe = f"|{contextes[cle]}" if cle in contextes else ""
        admises = idx.get(rangs_app(francais(cle, entree)) + suffixe)
        if isinstance(en, str) and admises:
            yield cle, en, admises


def fautes_de_contexte(catalogue: dict, du_site: dict[str, str], contextes: dict[str, str]) -> list[str]:
    """Une clé à contexte absente du site, une déclaration morte, un contexte qui s'afficherait. PURE."""
    sortie, textes, idx = [], catalogue.get("strings", {}), index(du_site)
    for cle, contexte in contextes.items():
        if cle not in textes:
            sortie.append(f"CONTEXTES : « {cle} » ne sert plus — absent du catalogue de l'app")
        elif rangs_app(francais(cle, textes[cle])) + f"|{contexte}" not in idx:  # rangée, comme `confrontes`
            sortie.append(f"CONTEXTES : « {francais(cle, textes[cle])}|{contexte} » absente du catalogue du site")
    for cle, entree in textes.items():
        if any(isinstance(t, str) and CONTEXTE.search(t) for t in (cle, francais(cle, entree), cat.anglais(entree))):
            sortie.append(f"« {cle} » porte un contexte de clé (`|mot`) : il s'afficherait tel quel")
    return sortie


def fautes(catalogue: dict, du_site: dict[str, str], divergences: dict[str, str],
           contextes: dict[str, str] | None = None) -> tuple[int, list[str]]:
    """→ (textes confrontés au site, fautes). PURE."""
    contextes = CONTEXTES if contextes is None else contextes
    sortie, servies, nombre = fautes_de_contexte(catalogue, du_site, contextes), set(), 0
    for cle, en, admises in confrontes(catalogue, du_site, contextes):
        nombre += 1
        if rangs_app(en) in admises:
            if cle in divergences:
                servies.add(cle)
                sortie.append(f"DIVERGENCES : « {cle} » dit désormais ce que dit le site — retirer la déclaration")
            continue
        if cle in divergences:
            servies.add(cle)
            continue
        attendu = " » ou « ".join(sorted(admises.values()))
        sortie.append(f"« {cle} » → « {en} » : le site dit « {attendu} » (catalogueAnglais) — aligner "
                      "(--aligner), ou déclarer la divergence dans DIVERGENCES avec sa raison")
    sortie += [f"DIVERGENCES : « {c} » ne sert plus" for c in divergences if c not in servies]
    return nombre, sortie


def vers_app(fr_app: str, en_site: str, fr_site: str) -> str:
    """L'anglais du site aux jetons de l'app : chacun à son rang, positionnel si l'ordre change."""
    jetons = cat.JETON.findall(fr_app)
    rangs = {nom: i for i, nom in enumerate(dict.fromkeys(NOMME.findall(fr_site)))}
    ordre = [rangs[m] for m in NOMME.findall(en_site)]
    positionnel = ordre != list(range(len(ordre)))
    def jeton(m: re.Match) -> str:
        brut = jetons[rangs[m.group()]]
        return brut.replace("%", f"%{rangs[m.group()] + 1}$", 1) if positionnel and "$" not in brut else brut
    return NOMME.sub(jeton, en_site)


def aligner(catalogue: dict, du_site: dict[str, str], divergences: dict[str, str]) -> list[str]:
    """Récrit chaque texte divergent sur l'anglais servi par le site, aux jetons de l'app."""
    par_rang = {rangs_site(fr, en): fr for fr, en in du_site.items() if rangs_site(fr, en)}
    alignes = []
    for cle, en, admises in list(confrontes(catalogue, du_site)):
        if cle in divergences or rangs_app(en) in admises:
            continue
        servi = sorted(admises.values())[0]
        fr_app = francais(cle, catalogue["strings"][cle])
        fr_site = next(fr for (frr, enr), fr in par_rang.items() if frr == rangs_app(fr_app) and du_site[fr] == servi)
        nouveau = vers_app(fr_app, servi, fr_site)
        catalogue["strings"][cle].setdefault("localizations", {})["en"] = cat.entree_anglaise(nouveau)
        alignes.append(f"{cle} : {en} → {nouveau}")
    return alignes


def lire_du_site(chemin: pathlib.Path = DU_SITE) -> dict[str, str] | None:
    try:
        valeur = json.loads(chemin.read_text(encoding="utf-8"))["catalogue"]
        return valeur if isinstance(valeur, dict) and valeur else None
    except (OSError, ValueError, KeyError, TypeError):
        return None


def juger(catalogue: dict, du_site: dict[str, str] | None) -> tuple[int, list[str]]:
    if du_site is None:
        return 2, [f"❓ INCONNU : {DU_SITE.relative_to(cat.RACINE)} illisible — python3 scripts/generer.py"]
    nombre, erreurs = fautes(catalogue, du_site, DIVERGENCES)
    if not nombre:
        return 2, ["❓ INCONNU : aucun texte du catalogue n'est une clé du site — le juge ne lit plus rien"]
    return (1 if erreurs else 0), erreurs + ([] if erreurs else [f"{nombre} textes confrontés au site"])


def _entree(fr_valeur: str | None, en: str) -> dict:
    loc = {"en": cat.entree_anglaise(en)}
    if fr_valeur:
        loc["fr"] = {"stringUnit": {"state": "translated", "value": fr_valeur}}
    return {"localizations": loc}


def autotest() -> None:
    site = {"Aucune annonce": "No ads", "L’accès": "Access", "Titre": "Heading", "Objet|courriel": "Subject",
            "Rôle {role} ajouté à {nom}.": "Role {role} added to {nom}.",
            "De {a} à {b}": "To {b} from {a}"}
    def un(cle, en, fr=None, div=None):
        return len(fautes({"strings": {cle: _entree(fr, en)}}, site, div or {}, {})[1])
    assert un("Aucune annonce", "No ads") == 0, "aligné"
    assert un("Aucune annonce", "No listings") == 1, "divergent"
    assert un("L'accès", "Access") == 0, "apostrophe"
    assert un("Bonjour", "Hello") == 0, "hors du site"
    assert un("Titre (rubrique)", "Heading", fr="Titre") == 0, "le français d'une entrée prime sa clé"
    assert un("Titre (rubrique)", "Title", fr="Titre") == 1, "le français d'une entrée prime sa clé"
    assert un("Rôle %@ ajouté à %@.", "Role %@ added to %@.") == 0, "paramètres à leur rang"
    assert un("Rôle %@ ajouté à %@.", "Role %2$@ added to %1$@.") == 1, "paramètres inversés"
    assert un("De %@ à %@", "To %2$@ from %1$@") == 0, "ordre changé, rangs gardés"
    assert un("Titre", "Title", div={"Titre": "r"}) == 0, "déclaré"
    assert un("Titre", "Heading", div={"Titre": "r"}) == 1, "déclaré mais aligné"
    assert un("Bonjour", "Hello", div={"Autre": "r"}) == 1, "déclaration morte"
    assert vers_app("De %@ à %lld", "To {b} from {a}", "De {a} à {b}") == "To %2$lld from %1$@"
    assert vers_app("De %1$@ à %2$@", "To {b} from {a}", "De {a} à {b}") == "To %2$@ from %1$@"
    assert vers_app("Rôle %@ ajouté à %@.", "Role {role} added to {nom}.", "Rôle {role} ajouté à {nom}.") \
        == "Role %@ added to %@."
    catalogue = {"strings": {"Aucune annonce": _entree(None, "No posts"), "De %@ à %@": _entree(None, "x")}}
    assert len(aligner(catalogue, site, {})) == 2 and not fautes(catalogue, site, {}, {})[1], "aligner aligne"
    def ctx(cle, en, fr=None, contextes=None):
        return len(fautes({"strings": {cle: _entree(fr, en)}}, site, {}, contextes or {})[1])
    assert ctx("Objet (courriel)", "Subject", fr="Objet", contextes={"Objet (courriel)": "courriel"}) == 0, "contexte"
    site["L’objet|courriel"] = "The subject"
    assert ctx("L'objet (c)", "The subject", fr="L'objet", contextes={"L'objet (c)": "courriel"}) == 0, "rangée"
    del site["L’objet|courriel"]
    assert ctx("Objet (courriel)", "Object", fr="Objet", contextes={"Objet (courriel)": "courriel"}) == 1, "faux"
    assert ctx("Titre (r)", "Title", fr="Titre", contextes={"Titre (r)": "rubrique"}) == 1, "contexte absent du site"
    assert ctx("Bonjour", "Hello", contextes={"Objet (courriel)": "courriel"}) == 1, "déclaration de contexte morte"
    assert ctx("Objet|courriel", "Subject") == 1, "une clé à contexte s'afficherait"
    assert ctx("Objet (courriel)", "Subject|courriel", fr="Objet") == 1, "un contexte dans l'anglais"
    assert ctx("Copropriétaire | Locataire", "Co-owner | Tenant") == 0, "une barre entre deux mots n'est pas un contexte"
    assert juger({"strings": {}}, site)[0] == 2, "un juge qui ne lit rien ne prouve rien"
    assert juger({"strings": {}}, None)[0] == 2, "un catalogue du site illisible ne prouve rien"


def main(arguments: list[str]) -> int:
    autotest()
    if "--autotest" in arguments:
        print("✅ traductions_site --autotest : divergence au site, paramètres inversés, déclaration morte et "
              "contexte de clé refusés")
        return 0
    catalogue, du_site = cat.lire(), lire_du_site()
    if "--aligner" in arguments and du_site:
        alignes = aligner(catalogue, du_site, DIVERGENCES)
        cat.ecrire(catalogue)
        print("\n".join(alignes) + f"\n{len(alignes)} textes alignés sur le site")
    code, messages = juger(catalogue, du_site)
    for message in (messages if code else []):
        print(("❌ " if code == 1 else "") + message, file=sys.stderr)
    if code == 0:
        print(f"✅ traductions du site : le catalogue dit ce que dit le site ({messages[-1]}), "
              f"{len(DIVERGENCES)} divergences et {len(CONTEXTES)} clé(s) à contexte déclarées")
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
