# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Les règles du GLOSSAIRE sur une traduction anglaise — celles de `lint:catalogue` du site
(`front/scripts/lib-catalogue.mjs` de coprofirst v3.144.0, #3344), portées à l'identique :

- `termes_employes` : les termes qu'une clé française emploie, les plus longs d'abord ; un
  terme trouvé retire son passage ; un sigle (AG, CS) à la casse près ; le pluriel français,
  mot à mot, est le même terme ; un même mot qui porte deux notions (« mandataire »,
  « compte rendu ») admet les formes de chacune ;
- `formes_admises` : la traduction d'un terme, et sa forme courte (`court`) ;
- `formes_retirees` : les traductions RETIRÉES (`retirees`) qu'un texte anglais emploie encore,
  une forme admise qui les contient (« co-owners' council » pour « council ») masquée d'abord.

`python3 scripts/regles_glossaire.py` joue l'autotest.
"""

from __future__ import annotations

import re
import unicodedata

SPECIAUX = re.compile(r"([.*+?^${}()|\[\]\\])")

#: Les mots FRANÇAIS que le serveur a retirés de son vocabulaire : code du glossaire → (mot retiré,
#: décision). Un texte affiché (une clé du catalogue) qui l'emploie encore est refusé (#667). La
#: déclaration ne sert plus si le glossaire redit ce mot : elle se retire.
FRANCAIS_RETIRES: dict[str, tuple[str, str]] = {
    "affaire": ("affaire", "« Dossier » à la place d'« Affaire » (coprofirst#3643, v3.155.0)"),
}


def normal(texte: str) -> str:
    """Minuscules, apostrophe droite, espaces simples : la forme sous laquelle on compare."""
    return re.sub(r"\s+", " ", unicodedata.normalize("NFC", texte).replace("’", "'").replace("ʼ", "'")).lower()


def formes_admises(terme: dict) -> list[str]:
    return [terme["en"], *([terme["court"]] if terme.get("court") else [])]


def termes_employes(cle: str, glossaire: dict) -> list[dict]:
    """`[{code, fr, admises}]` : `code` joint par `|` les notions d'un même mot français."""
    groupes: dict[str, dict] = {}
    for code, terme in glossaire.items():
        groupe = groupes.setdefault(terme["fr"], {"codes": [], "fr": terme["fr"], "admises": []})
        groupe["codes"].append(code)
        groupe["admises"] += formes_admises(terme)
    reste = unicodedata.normalize("NFC", cle).replace("’", "'").replace("ʼ", "'")
    trouves = []
    for groupe in sorted(groupes.values(), key=lambda g: -len(g["fr"])):
        francais = groupe["fr"]
        corps = SPECIAUX.sub(r"\\\1", francais).replace("'", "['’]").replace(" ", "[sx]? ")
        drapeaux = 0 if francais == francais.upper() else re.IGNORECASE
        m = re.search(rf"(?<![^\W_]){corps}[sx]?(?![^\W_])", reste, drapeaux)
        if not m:
            continue
        trouves.append({"code": "|".join(groupe["codes"]), "fr": francais, "admises": groupe["admises"]})
        reste = reste[: m.start()] + " " * (m.end() - m.start()) + reste[m.end():]
    return trouves


def admis(texte: str, terme: dict) -> bool:
    """Le texte anglais dit-il une des formes admises du terme (son pluriel compris) ?"""
    return any(re.sub(r"s$", "", normal(a)) in normal(texte) for a in terme["admises"])


def motif_anglais(forme: str) -> re.Pattern:
    """Une forme anglaise, mots entiers, au pluriel ; un sigle (GM) à la casse près."""
    sigle = forme == forme.upper()
    corps = r"\s+".join(SPECIAUX.sub(r"\\\1", mot) for mot in (forme if sigle else normal(forme)).split(" "))
    return re.compile(rf"(?<![^\W_])(?<!-){corps}(?:s|es)?(?![^\W_])(?!-)", 0 if sigle else re.IGNORECASE)


def _retirees(glossaire: dict) -> list[tuple[str, bool, re.Pattern, list[re.Pattern]]]:
    admises = sorted({a for t in glossaire.values() for a in formes_admises(t)}, key=lambda a: -len(a))
    regles = []
    for terme in glossaire.values():
        for forme in terme.get("retirees", []):
            motif = motif_anglais(forme)
            masques = [motif_anglais(a) for a in admises if normal(a) != normal(forme) and motif.search(normal(a))]
            regles.append((forme, forme == forme.upper(), motif, masques))
    return regles


def formes_retirees(en: str, glossaire: dict) -> list[str]:
    trouvees = set()
    for forme, sigle, motif, masques in _retirees(glossaire):
        texte = en.replace("’", "'").replace("ʼ", "'") if sigle else normal(en)
        for masque in masques:
            texte = masque.sub(" ", texte)
        if motif.search(texte):
            trouvees.add(forme)
    return sorted(trouvees)


def fautes_francaises(cles, glossaire: dict, retires: dict | None = None) -> list[str]:
    """Les clés qui emploient un mot français retiré, et les retraits que le glossaire dément."""
    retires = FRANCAIS_RETIRES if retires is None else retires
    erreurs = [f"❌ {code} : le glossaire dit encore « {mot} » — retirer ce mot de FRANCAIS_RETIRES"
               for code, (mot, _) in retires.items() if normal(glossaire.get(code, {}).get("fr", "")) == mot]
    for code, (mot, decision) in retires.items():
        motif = re.compile(rf"(?<![\w-]){SPECIAUX.sub(r'\\\1', mot)}s?(?![\w-])")
        erreurs += [f"❌ « {cle} » : « {mot} » est retiré du vocabulaire du serveur — {decision}"
                    for cle in cles if motif.search(normal(cle))]
    return erreurs


def autotest() -> None:
    g = {"lot": {"fr": "lot", "en": "unit"},
         "ag": {"fr": "AG", "en": "general meeting", "court": "Meeting", "retirees": ["GM", "AGM"]},
         "cs": {"fr": "CS", "en": "co-owners' council", "retirees": ["council"]},
         "badge": {"fr": "badge", "en": "access fob", "retirees": ["fob"]},
         "cr": {"fr": "compte rendu", "en": "minutes"},
         "cr_exec": {"fr": "compte rendu", "en": "run report", "court": "report"},
         "co_occ": {"fr": "copropriétaire occupant", "en": "owner-occupier"}}
    assert [t["code"] for t in termes_employes("Mes lots", g)] == ["lot"]
    assert [t["code"] for t in termes_employes("Le compte rendu", g)] == ["cr|cr_exec"], "deux notions, un mot"
    assert [t["code"] for t in termes_employes("Les copropriétaires occupants", g)] == ["co_occ"], "pluriel mot à mot"
    assert termes_employes("Une ag", g) == [], "un sigle à la casse près"
    [cr] = termes_employes("Son compte rendu", g)
    assert admis("Its run report", cr) and admis("Its minutes", cr) and admis("Its report", cr)
    assert not admis("Its summary", cr)
    [ag] = termes_employes("L'AG", g)
    assert admis("Meeting", ag) and admis("The general meetings", ag)
    assert formes_retirees("The co-owners' council meets", g) == [], "la forme admise masque « council »"
    assert formes_retirees("The council meets", g) == ["council"]
    assert formes_retirees("Councils", g) == ["council"], "au pluriel"
    assert formes_retirees("Lost access fob", g) == [] and formes_retirees("Lost fob", g) == ["fob"]
    assert formes_retirees("Next GM", g) == ["GM"] and formes_retirees("Next gm", g) == [], "un sigle à la casse"
    assert formes_retirees("The AGM", g) == ["AGM"]
    assert formes_retirees("Fobbing off", g) == [], "un mot entier"
    assert formes_retirees("Co-council", g) == [], "un trait d'union lie le mot"
    g["affaire"] = {"fr": "dossier", "en": "case"}
    r = {"affaire": ("affaire", "test")}
    assert len(fautes_francaises(["Mes affaires", "L'affaire close", "Affaire"], g, r)) == 3, "pluriel, élision, casse"
    assert fautes_francaises(["Mes dossiers", "affaire_suivie", "Les affairés"], g, r) == [], "un mot entier"
    g["affaire"]["fr"] = "affaire"
    assert any("FRANCAIS_RETIRES" in f for f in fautes_francaises([], g, r)), "un retrait démenti ne sert plus"


if __name__ == "__main__":
    autotest()
    print("✅ regles_glossaire : autotest vert")
