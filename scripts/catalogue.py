# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le CATALOGUE de traduction de l'app (#540) : `Localizable.xcstrings`, clés en français
(la langue source, `standards/11` §8), valeurs en anglais.

Les clés ne s'écrivent pas à la main : le compilateur les extrait de chaque texte
localisable (`SWIFT_EMIT_LOC_STRINGS`, des `.stringsdata` dans les produits du build) ;
`extraire` les reporte au catalogue — une clé neuve s'y ajoute sans traduction, une clé
que plus aucun code n'emploie s'en retire. Les traductions se versent par `traduire`.

    python3 scripts/catalogue.py extraire <dossier de build>   # les .stringsdata des quatre apps
    python3 scripts/catalogue.py extraire <dossier> --verifier [cible…] # la CI : rien à reporter
    python3 scripts/catalogue.py cles <dossier> <sortie.json>  # la CI : les clés de chaque app construite
    python3 scripts/catalogue.py perimees <cles.json>…         # la CI : aucune clé morte, les quatre réunies
    python3 scripts/catalogue.py manquantes                    # les clés sans anglais (JSON)
    python3 scripts/catalogue.py traduire <traductions.json>   # {clé: anglais | {one, other}}
    python3 scripts/catalogue.py verifier                      # le garde-fou, sans build

`verifier` (lancé par `verifier-depot.sh`) refuse : un catalogue illisible ou hors de sa
forme ; une traduction dont les jetons de format (`%@`, `%lld`…) diffèrent de sa clé ; une
traduction qui emploie un terme du glossaire du serveur sans sa traduction servie
(`Langue/Glossaire.json`, la règle de `lint:catalogue` du site, `regles_glossaire.py`), hors des
exceptions déclarées avec leur raison (`HORS_GLOSSAIRE`) ; une traduction qui emploie une forme
RETIRÉE du glossaire (« council » seul, « GM », #552), hors `RETIREES_HORS_NOTION` ; une exception
qui ne sert plus ; plus de clés sans anglais
que le plafond, qui ne fait que descendre ; une invite de permission d'`Info.plist`
(`project.yml`) sans son anglais dans `InfoPlist.xcstrings`.

Les quatre apps (`CIBLES`) partagent le catalogue. `extraire` n'écrit qu'avec les quatre
construites — une clé de la TV ou de la montre ne se retire pas parce que seul l'iPhone est
construit. `--verifier` juge les cibles nommées (toutes par défaut) : chacune doit avoir été
construite, sinon INCONNU ; une clé à retirer ne se juge qu'avec les quatre. Aucun job de CI
ne les construit ensemble : chacun écrit les clés des siennes (`cles`), et l'agrégat les réunit
pour refuser une clé que plus aucune app n'emploie (`perimees`) — INCONNU, dit, s'il en manque.
"""

from __future__ import annotations

import json
import pathlib
import re
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))  # sous `python3 -I` aussi
import projet_entier  # noqa: E402
import regles_glossaire  # noqa: E402
from regles_glossaire import admis, formes_retirees, termes_employes  # noqa: E402

RACINE = pathlib.Path(__file__).resolve().parents[1]
CATALOGUE = RACINE / "CoproFirst" / "Commun" / "Texte" / "Localizable.xcstrings"
GLOSSAIRE = RACINE / "Langue" / "Glossaire.json"
INVITES = RACINE / "CoproFirst" / "Ressources" / "InfoPlist.xcstrings"
TABLE = "Localizable"

#: Les clés sans anglais, au plus — un plafond qui ne fait que DESCENDRE, jusqu'à 0 : l'app
#: ne s'ouvre à l'anglais qu'à zéro (#540).
PLAFOND_SANS_ANGLAIS = 0

#: Les clés où un terme du glossaire n'est PAS employé dans son sens : (clé, code du terme) →
#: raison. La traduction n'y doit pas la traduction servie du terme ; une exception dont la clé
#: a disparu, ou qui n'emploie plus le terme, est une faute — elle masquerait un retour.
#: La source des exceptions reprises du site : même clé, même raison.
SITE_HORS_NOTION = ("GLOSSAIRE_HORS_NOTION du site (front/scripts/catalogue-hors-notion.mjs "
                    "de v3.149.0, 12/12/2026)")

HORS_GLOSSAIRE: dict[tuple[str, str], str] = {
    ("Gestion des accès délégués pour les proches aidants : un proche peut consulter à votre place ce qui vous "
     "est adressé, sans pouvoir agir en votre nom ni que cela constitue une procuration d'assemblée générale.",
     "pouvoir"):
        "le verbe « pouvoir », pas un pouvoir d'AG — la même clé, la même raison que GLOSSAIRE_HORS_NOTION du "
        "site (front/scripts/check-catalogue.mjs de v3.144.0, 11/12/2026)",
    #  Les notions de coprofirst#3358 et #3362, au glossaire 1.2.0 (#558, #559) : la clé et la raison
    #  de GLOSSAIRE_HORS_NOTION du site, `SITE_HORS_NOTION`.
    ("(sans objet)",
     "sans_objet"):
        f"l’objet vide d’un courriel (« no subject ») — {SITE_HORS_NOTION}",
    ("Achetez, vendez ou donnez des objets entre résidents.",
     "objet_remis"):
        f"l’objet d’une annonce (« item »), pas un objet remis — {SITE_HORS_NOTION}",
    ("L'objet",
     "objet_remis"):
        f"l’objet d’une annonce (« item »), pas un objet remis — {SITE_HORS_NOTION}",
    ("Décrivez l'objet, son état, conditions de remise…",
     "objet_remis"):
        f"l’objet d’une annonce (« item »), pas un objet remis — {SITE_HORS_NOTION}",
    ("Les %@ derniers messages reçus à l'adresse des dossiers, du plus récent au plus ancien. Un "
     "message refusé n'est pas perdu : corrigez ce que le motif indique (le plus souvent le numéro"
     " de dossier dans l'objet), puis transférez-le de nouveau.",
     "objet_remis"):
        f"l’objet d’un courriel (« subject »), pas un objet remis ; le site écrit `{{limite}}` et poursuit la "
        f"phrase dans sa clé — {SITE_HORS_NOTION}",
    ("Signaler perdu",
     "signaler"):
        f"un accès déclaré perdu (« report lost »), pas la modération — {SITE_HORS_NOTION}",
    ("Signaler cet accès comme perdu ?",
     "signaler"):
        f"un accès déclaré perdu (« report lost »), pas la modération — {SITE_HORS_NOTION}",
    ("Signalement enregistré",
     "signalement"):
        f"un accès déclaré perdu (« report lost »), pas la modération — {SITE_HORS_NOTION}",
    ("Vos badges Vigik : ceux que vous détenez (tableau ci-dessous), vos demandes (bouton « + "
     "Nouvel accès », en haut à droite, pour obtenir un badge supplémentaire) et vos déclarations "
     "(bouton « + Déclarer un accès », pour signaler un badge que vous détenez déjà). <a "
     "href=\"/faq#badge-prix\" style=\"font-size:.85rem\">Quel prix pour un badge ou une télécommande "
     "?</a>",
     "signaler"):
        f"déclarer un accès détenu, pas la modération — {SITE_HORS_NOTION}",
    ("Vos télécommandes de parking : celles que vous détenez (tableau ci-dessous), vos demandes "
     "(bouton « + Nouvel accès », en haut à droite, pour obtenir une télécommande supplémentaire) "
     "et vos déclarations (bouton « + Déclarer un accès », pour signaler une télécommande que vous"
     " détenez déjà). <a href=\"/faq#badge-prix\" style=\"font-size:.85rem\">Quel prix pour un badge "
     "ou une télécommande ?</a>",
     "signaler"):
        f"déclarer un accès détenu, pas la modération — {SITE_HORS_NOTION}",
}

#: Les clés dont la traduction emploie une forme RETIRÉE du glossaire hors de sa notion (« report »
#: d'un rapport qui n'est pas une enquête…) : clé → raison. Vide : aucune n'est admise (#552).
RETIREES_HORS_NOTION: dict[str, str] = {}

#: Les clés que le SERVEUR nomme, qu'aucun code de l'app n'emploie : clé → raison. iOS les cherche au
#: catalogue de l'app embarquée (la `loc-key` d'une bannière APNs) ; `extraire` les garde, `perimees`
#: ne les compte pas mortes. Une déclaration absente du catalogue est refusée.
CLES_DU_SERVEUR: dict[str, str] = {
    "Vous avez une nouvelle notification.":
        "`loc-key` de `aps.alert` (coprofirst#3320, v3.150.0, #584) : iOS traduit la bannière par elle ; "
        "sans elle, il affiche la clé, le français",
}


def employees(cles: set[str]) -> set[str]:
    """Les clés qu'emploie l'app : celles du code, et celles que nomme le serveur (`CLES_DU_SERVEUR`)."""
    return set(cles) | set(CLES_DU_SERVEUR)

JETON = re.compile(r"%(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?(?:hh|h|ll|l|q|z|t|j)?[@dDiuUxXoOfeEgGcCsSpaA]")


# ── Lecture et écriture, à la forme d'Xcode ─────────────────────────────────────────


def lire(chemin: pathlib.Path = CATALOGUE) -> dict:
    if not chemin.exists():
        return {"sourceLanguage": "fr", "strings": {}, "version": "1.0"}
    return json.loads(chemin.read_text(encoding="utf-8"))


def ecrire(catalogue: dict, chemin: pathlib.Path = CATALOGUE) -> None:
    """La forme qu'Xcode écrit lui-même (`"clé" : valeur`, clés triées) : l'ouvrir dans
    Xcode ne réécrit pas le fichier."""
    texte = json.dumps(catalogue, ensure_ascii=False, indent=2, sort_keys=True, separators=(",", " : "))
    chemin.parent.mkdir(parents=True, exist_ok=True)
    chemin.write_text(texte + "\n", encoding="utf-8", newline="\n")


def anglais(entree: dict) -> dict | str | None:
    """La traduction anglaise d'une entrée : une chaîne, `{forme: chaîne}` pour un pluriel,
    ou `None` si elle manque ou n'est pas « translated »."""
    locale = (entree.get("localizations") or {}).get("en") or {}
    if "stringUnit" in locale:
        unite = locale["stringUnit"]
        return unite.get("value") if unite.get("state") == "translated" else None
    pluriel = (locale.get("variations") or {}).get("plural")
    if isinstance(pluriel, dict) and pluriel:
        formes = {f: v.get("stringUnit", {}) for f, v in pluriel.items()}
        if all(u.get("state") == "translated" for u in formes.values()):
            return {f: u.get("value", "") for f, u in formes.items()}
    return None


def entree_anglaise(valeur: str | dict) -> dict:
    """L'entrée `en` d'une traduction : une chaîne, ou les formes d'un pluriel."""
    if isinstance(valeur, str):
        return {"stringUnit": {"state": "translated", "value": valeur}}
    return {"variations": {"plural": {forme: {"stringUnit": {"state": "translated", "value": texte}}
                                      for forme, texte in valeur.items()}}}


# ── Extraire, traduire ──────────────────────────────────────────────────────────────


#: Les cibles dont les textes entrent au catalogue — pas celles des tests : les quatre apps.
CIBLES = ("CoproFirst", "CoproFirstTV", "CoproFirstWatch", "CoproFirstWatchWidget")


def de_cible(fichier: pathlib.Path) -> str | None:
    """La cible d'un `.stringsdata` s'il est d'une des `CIBLES` : sous `<cible>.build`, le
    dossier de la CIBLE (celui du projet, qui porte le même nom, est l'enfant direct
    d'`Intermediates.noindex`)."""
    parties = fichier.parts
    return next((c for i, p in enumerate(parties) for c in CIBLES
                 if p == f"{c}.build" and i > 0 and parties[i - 1] != "Intermediates.noindex"), None)


def cles_extraites(dossier: pathlib.Path) -> dict[str, set[str]]:
    """Par cible construite sous `dossier`, les clés de la table `Localizable` de ses
    `.stringsdata`."""
    cles: dict[str, set[str]] = {}
    for fichier in dossier.rglob("*.stringsdata"):
        if cible := de_cible(fichier):
            donnees = json.loads(fichier.read_text(encoding="utf-8"))
            cles.setdefault(cible, set()).update(e["key"] for e in donnees.get("tables", {}).get(TABLE, []))
    if not cles:
        raise SystemExit(f"❓ INCONNU : aucun .stringsdata sous {dossier} — le build l'a-t-il produit ?")
    return cles


def ecart(catalogue: dict, par_cible: dict[str, set[str]], jugees: tuple[str, ...]) -> tuple[list, list, str]:
    """(clés à ajouter, clés à retirer, réserve) des cibles `jugees` : à retirer ne se juge
    qu'avec les quatre apps construites, sinon la réserve le dit."""
    absentes = [c for c in jugees if c not in par_cible]
    if absentes:
        raise SystemExit(f"❓ INCONNU : cible(s) non construite(s) sous le dossier : {', '.join(absentes)}")
    chaines = set(catalogue["strings"])
    neuves = sorted(set().union(*(par_cible[c] for c in jugees)) - chaines)
    if set(CIBLES) <= set(par_cible):
        return neuves, sorted(chaines - employees(set().union(*par_cible.values()))), ""
    return neuves, [], " — clés à retirer non jugées ici (les quatre apps ne sont pas construites)"


def cles_mortes(catalogue: dict, fichiers: list[pathlib.Path]) -> tuple[int, str]:
    """(code, message) : les clés du catalogue qu'aucune app n'emploie, d'après les clés que
    chaque job a écrites (`cles`) ; INCONNU (2) s'il manque une des quatre apps."""
    par_cible: dict[str, set[str]] = {}
    for fichier in fichiers:
        for cible, cles in json.loads(fichier.read_text(encoding="utf-8")).items():
            par_cible.setdefault(cible, set()).update(cles)
    if absentes := [c for c in CIBLES if c not in par_cible]:
        return 2, f"❓ INCONNU : clés à retirer non jugées — clés absentes pour {', '.join(absentes)} (job sauté ?)"
    mortes = sorted(set(catalogue["strings"]) - employees(set().union(*par_cible.values())))
    if mortes:
        return 1, (f"❌ {len(mortes)} clé(s) que plus aucune app n'emploie ({mortes[:5]}) — "
                   "`catalogue.py extraire` après le build des trois schémas")
    return 0, f"✅ aucune clé morte au catalogue ({len(par_cible)} apps réunies)"


def invites_sans_anglais(projet: str, invites: dict) -> list[str]:
    """Les invites de permission d'Info.plist (`NS…UsageDescription` de project.yml) sans
    anglais dans `InfoPlist.xcstrings`, et celles qu'il traduit sans qu'elles existent. Les
    invites s'écrivent toutes dans project.yml (l'iPhone seul en demande) : une invite posée
    ailleurs échapperait à ce juge."""
    declarees = dict(re.findall(r'^\s*(NS\w+UsageDescription):\s*"(.*)"\s*$', projet, re.M))
    entrees = invites.get("strings", {})
    traduites = {c for c, e in entrees.items() if anglais(e) is not None}
    # Une invite au catalogue SANS valeur française se lirait par sa clé (« NSCameraUsageDescription »)
    # à un iPhone en français : le français s'y recopie, égal à celui de project.yml.
    francais = {c: ((e.get("localizations") or {}).get("fr") or {}).get("stringUnit", {}).get("value")
                for c, e in entrees.items()}
    return [f"❌ invite {c} sans anglais (CoproFirst/Ressources/InfoPlist.xcstrings)"
            for c in sorted(set(declarees) - traduites)] + [
        f"❌ invite {c} traduite mais absente de project.yml" for c in sorted(traduites - set(declarees))] + [
        f"❌ invite {c} : son français au catalogue n'est pas celui de project.yml (une clé brute s'afficherait)"
        for c in sorted(set(declarees) & set(entrees)) if francais.get(c) != declarees[c]]


def reporter(catalogue: dict, cles: set[str]) -> tuple[int, int]:
    """Ajoute les clés neuves, retire celles que plus rien n'emploie ; rend (ajoutées, retirées)."""
    chaines = catalogue.setdefault("strings", {})
    neuves = employees(cles) - set(chaines)
    perimees = set(chaines) - employees(cles)
    for cle in neuves:
        # Une clé sans mot (« %@ %@ », « — ») ne se traduit pas : Xcode la marque ainsi.
        chaines[cle] = {} if a_traduire(cle) else {"shouldTranslate": False}
    for cle in perimees:
        del chaines[cle]
    return len(neuves), len(perimees)


def a_traduire(cle: str) -> bool:
    """Une clé qui porte au moins un mot ; les jetons de format n'en sont pas."""
    return bool(re.search(r"[^\W\d_]{2}", JETON.sub("", cle)))


def traduire(catalogue: dict, traductions: dict) -> list[str]:
    """Verse `{clé: anglais}` ; rend les clés inconnues du catalogue (rien n'est versé alors)."""
    chaines = catalogue["strings"]
    inconnues = [c for c in traductions if c not in chaines]
    if inconnues:
        return inconnues
    for cle, valeur in traductions.items():
        chaines[cle].setdefault("localizations", {})["en"] = entree_anglaise(valeur)
    return []


# ── Vérifier ────────────────────────────────────────────────────────────────────────


def jetons(texte: str) -> list[str]:
    """Les jetons de format, sans leur position (`%1$@` → `%@`), triés."""
    return sorted(re.sub(r"^%\d+\$", "%", j) for j in JETON.findall(texte.replace("%%", "")))


def _formes(catalogue: dict, cle: str) -> list[str]:
    """Les traductions d'une clé (ses formes du pluriel comprises) ; aucune si elle n'y est pas."""
    valeur = anglais(catalogue.get("strings", {}).get(cle, {}))
    return [] if valeur is None else list(valeur.values()) if isinstance(valeur, dict) else [valeur]


def _exception_sert(catalogue: dict, glossaire: dict, cle: str, code: str) -> bool:
    """La clé emploie encore le terme, et une de ses traductions ne le dit pas comme le glossaire."""
    termes = [t for t in termes_employes(cle, glossaire) if t["code"] == code]
    return bool(termes) and any(not admis(texte, termes[0]) for texte in _formes(catalogue, cle))


def fautes(catalogue: dict, glossaire: dict, plafond: int = PLAFOND_SANS_ANGLAIS,
           exceptions: dict | None = None, retirees_admises: dict | None = None) -> list[str]:
    exceptions = HORS_GLOSSAIRE if exceptions is None else exceptions
    retirees_admises = RETIREES_HORS_NOTION if retirees_admises is None else retirees_admises
    erreurs = [f"❌ « {cle} » : l'exception au glossaire ({code}) ne sert plus — la retirer de HORS_GLOSSAIRE"
               for cle, code in exceptions
               if not _exception_sert(catalogue, glossaire, cle, code)]
    erreurs += [f"❌ « {cle} » : l'exception aux formes retirées ne sert plus — la retirer de RETIREES_HORS_NOTION"
                for cle in retirees_admises
                if not any(formes_retirees(t, glossaire) for t in _formes(catalogue, cle))]
    if catalogue.get("sourceLanguage") != "fr" or not isinstance(catalogue.get("strings"), dict):
        return ["❌ catalogue : la langue source doit être le français, et `strings` une table"]
    erreurs += regles_glossaire.fautes_francaises(catalogue["strings"], glossaire)
    sans_anglais = []
    for cle, entree in catalogue["strings"].items():
        if entree.get("shouldTranslate") is False:
            if a_traduire(cle):
                erreurs.append(f"❌ « {cle} » porte des mots : elle se traduit (shouldTranslate)")
            continue
        valeur = anglais(entree)
        if valeur is None:
            sans_anglais.append(cle)
            continue
        formes = valeur.values() if isinstance(valeur, dict) else [valeur]
        for texte in formes:
            if jetons(texte) != jetons(cle):
                erreurs.append(f"❌ « {cle} » → « {texte} » : jetons de format différents")
            for terme in termes_employes(cle, glossaire):
                if not admis(texte, terme) and (cle, terme["code"]) not in exceptions:
                    erreurs.append(f"❌ « {cle} » → « {texte} » : « {terme['fr']} » se traduit "
                                   f"« {' » ou « '.join(terme['admises'])} » (glossaire du serveur, {terme['code']})")
            if cle not in retirees_admises:
                erreurs += [f"❌ « {cle} » → « {texte} » : « {forme} » est une traduction retirée du glossaire"
                            for forme in formes_retirees(texte, glossaire)]
    if len(sans_anglais) > plafond:
        exemples = ", ".join(f"« {c} »" for c in sorted(sans_anglais)[:5])
        erreurs.append(f"❌ {len(sans_anglais)} clés sans anglais (plafond {plafond}) : {exemples}…")
    elif len(sans_anglais) < plafond:
        erreurs.append(f"❌ {len(sans_anglais)} clés sans anglais : descendre PLAFOND_SANS_ANGLAIS à "
                       f"{len(sans_anglais)} (scripts/catalogue.py)")
    return erreurs


def autotest() -> None:
    """Les cas, sans les clés que nomme le serveur aujourd'hui, puis celles-ci sur une clé fictive."""
    reelles = dict(CLES_DU_SERVEUR)
    CLES_DU_SERVEUR.clear()
    try:
        _autotest_cas()
        CLES_DU_SERVEUR["Bannière"] = "autotest"
        cat3 = {"strings": {"A": {}}}
        assert reporter(cat3, {"A"}) == (1, 0) and "Bannière" in cat3["strings"], "une clé du serveur s'ajoute"
        assert reporter(cat3, {"A"}) == (0, 0), "et ne se retire pas, sans code qui l'emploie"
        assert ecart(cat3, {c: {"A"} for c in CIBLES}, CIBLES)[:2] == ([], []), "ni morte"
    finally:
        CLES_DU_SERVEUR.clear()
        CLES_DU_SERVEUR.update(reelles)


def _autotest_cas() -> None:
    regles_glossaire.autotest()
    glossaire = {"lot": {"fr": "lot", "en": "unit"}, "ag": {"fr": "AG", "en": "general meeting"},
                 "copropriete": {"fr": "copropriété", "en": "co-owned building"},
                 "reglement": {"fr": "règlement de copropriété", "en": "co-ownership rules"}}
    assert [t["code"] for t in termes_employes("Le règlement de copropriété", glossaire)] == ["reglement"]
    assert jetons("%1$@ a %lld lots") == jetons("%lld units for %@")
    cat = {"sourceLanguage": "fr", "strings": {}}
    assert reporter(cat, {"Mes lots", "%lld lots"}) == (2, 0)
    assert traduire(cat, {"Inconnue": "x"}) == ["Inconnue"]
    assert traduire(cat, {"Mes lots": "My lots", "%lld lots": {"one": "%lld unit", "other": "%lld units"}}) == []
    assert any("glossaire" in f for f in fautes(cat, glossaire, 0, {})), "un terme retraduit doit être refusé"
    traduire(cat, {"Mes lots": "My units"})
    assert fautes(cat, glossaire, 0, {}) == []
    traduire(cat, {"Mes lots": "My %@ units"})
    assert any("jetons" in f for f in fautes(cat, glossaire, 0, {})), "un jeton ajouté doit être refusé"
    g2 = {**glossaire, "cs": {"fr": "CS", "en": "co-owners' council", "retirees": ["council"]}}
    cs = {"sourceLanguage": "fr", "strings": {"Le conseil": {}}}
    traduire(cs, {"Le conseil": "The council"})
    assert any("retirée" in f for f in fautes(cs, g2, 0, {}, {})), "une forme retirée doit être refusée"
    assert fautes(cs, g2, 0, {}, {"Le conseil": "x"}) == []
    traduire(cs, {"Le conseil": "The co-owners' council"})
    assert any("RETIREES_HORS_NOTION" in f for f in fautes(cs, g2, 0, {}, {"Le conseil": "x"})), "qui ne sert plus"
    cs["strings"]["Le CS"] = {}
    traduire(cs, {"Le CS": "The co-owners' council"})
    assert any("HORS_GLOSSAIRE" in f for f in fautes(cs, g2, 0, {("Le CS", "cs"): "x"}, {})), "admise : ne sert plus"
    traduire(cs, {"Le CS": "The board"})
    assert fautes(cs, g2, 0, {("Le CS", "cs"): "x"}, {}) == [], "une exception qui sert"
    cat["strings"]["Neuve"] = {}
    traduire(cat, {"Mes lots": "My units"})
    assert any("sans anglais (plafond 0)" in f for f in fautes(cat, glossaire, 0, {}))
    assert any("descendre" in f for f in fautes(cat, glossaire, 2, {}))
    assert reporter(cat, {"Mes lots"}) == (0, 2)
    assert reporter(cat, {"Mes lots", "%@ %@"}) == (1, 0) and cat["strings"]["%@ %@"] == {"shouldTranslate": False}
    racine = pathlib.Path("/D/Build/Intermediates.noindex")
    assert de_cible(racine / "CoproFirst.build/Debug-iphonesimulator/CoproFirst.build/o/a.stringsdata") == "CoproFirst"
    assert not de_cible(racine / "CoproFirst.build/Debug-iphonesimulator/CoproFirstUITests.build/o/a.stringsdata")
    assert not de_cible(racine / "CoproFirst.build/Debug-appletvsimulator/CoproFirstTVTests.build/o/a.stringsdata")
    assert de_cible(racine / "CoproFirst.build/Debug-watchsimulator/CoproFirstWatchWidget.build/a.stringsdata") \
        == "CoproFirstWatchWidget"
    cat2 = {"strings": {"A": {}, "T": {}, "Morte": {}}}
    assert ecart(cat2, {"CoproFirst": {"A", "N"}}, ("CoproFirst",)) == (["N"], [], ecart(
        cat2, {"CoproFirst": {"A"}}, ("CoproFirst",))[2]), "seul l'iPhone : rien ne se retire"
    assert ecart(cat2, {c: {"A", "T"} for c in CIBLES}, CIBLES)[:2] == ([], ["Morte"])
    try:
        ecart(cat2, {"CoproFirst": {"A"}}, ("CoproFirstTV",))
        raise AssertionError("une cible jugée non construite doit être INCONNU")
    except SystemExit:
        pass
    with tempfile.TemporaryDirectory() as dossier:
        a, b = pathlib.Path(dossier, "a.json"), pathlib.Path(dossier, "b.json")
        a.write_text(json.dumps({"CoproFirst": ["A"], "CoproFirstTV": ["T"]}), encoding="utf-8")
        b.write_text(json.dumps({"CoproFirstWatch": [], "CoproFirstWatchWidget": []}), encoding="utf-8")
        assert cles_mortes(cat2, [a])[0] == 2, "une app sans ses clés : INCONNU"
        assert cles_mortes(cat2, [a, b])[0] == 1 and "Morte" in cles_mortes(cat2, [a, b])[1]
        assert cles_mortes({"strings": {"A": {}, "T": {}}}, [a, b])[0] == 0
    projet = "  NSCameraUsageDescription: \"x\"\n  NSFaceIDUsageDescription: \"y\"\n"
    invites = {"strings": {"NSCameraUsageDescription": {"localizations": {
        "en": {"stringUnit": {"state": "translated", "value": "c"}}, "fr": {"stringUnit": {"value": "x"}}}}}}
    assert invites_sans_anglais(projet, invites) == [
        "❌ invite NSFaceIDUsageDescription sans anglais (CoproFirst/Ressources/InfoPlist.xcstrings)"]
    del invites["strings"]["NSCameraUsageDescription"]["localizations"]["fr"]
    assert any("clé brute" in f for f in invites_sans_anglais(projet, invites)), "sans français : refusé"
    assert fautes(cat, glossaire, 0, {}) == [] and not a_traduire("%lld — %@") and a_traduire("%lld lots")
    traduire(cat, {"Mes lots": "My plots"})
    assert any("glossaire" in f for f in fautes(cat, glossaire, 0, {}))
    assert fautes(cat, glossaire, 0, {("Mes lots", "lot"): "raison"}) == [], "une exception déclarée vaut"
    assert any("ne sert plus" in f for f in fautes(cat, glossaire, 0, {("Mes lots", "ag"): "raison"}))
    assert any("ne sert plus" in f for f in fautes(cat, glossaire, 0, {("Disparue", "lot"): "raison"}))


def main(arguments: list[str]) -> int:
    autotest()
    commande = arguments[0] if arguments else "verifier"
    catalogue = lire()
    if commande == "extraire" and len(arguments) >= 3 and arguments[2] == "--verifier":
        jugees = tuple(arguments[3:]) or CIBLES
        if inconnues := [c for c in jugees if c not in CIBLES]:
            print(f"❌ cible(s) inconnue(s) : {', '.join(inconnues)} — CIBLES : {', '.join(CIBLES)}")
            return 2
        neuves, perimees, reserve = ecart(catalogue, cles_extraites(pathlib.Path(arguments[1])), jugees)
        if neuves or perimees:
            print(f"❌ catalogue en retard sur le code : {len(neuves)} clés à ajouter ({neuves[:5]}), "
                  f"{len(perimees)} à retirer ({perimees[:5]}) — `catalogue.py extraire` après un build")
            return 1
        print(f"✅ catalogue à jour du code ({', '.join(jugees)}) : {len(catalogue['strings'])} clés{reserve}")
        return 0
    if commande == "extraire" and len(arguments) == 2:
        par_cible = cles_extraites(pathlib.Path(arguments[1]))
        if absentes := [c for c in CIBLES if c not in par_cible]:
            print(f"❓ INCONNU : {', '.join(absentes)} non construite(s) — rien n'est écrit, une clé de "
                  "ces apps se retirerait. Construire les trois schémas dans ce dossier d'abord.")
            return 2
        ajoutees, retirees = reporter(catalogue, set().union(*par_cible.values()))
        ecrire(catalogue)
        print(f"✅ catalogue : {ajoutees} clés ajoutées, {retirees} retirées, {len(catalogue['strings'])} en tout")
        return 0
    if commande == "cles" and len(arguments) == 3:
        par_cible = cles_extraites(pathlib.Path(arguments[1]))
        pathlib.Path(arguments[2]).write_text(
            json.dumps({c: sorted(k) for c, k in par_cible.items()}, ensure_ascii=False), encoding="utf-8")
        print(f"✅ clés écrites : {', '.join(f'{c} ({len(k)})' for c, k in sorted(par_cible.items()))}")
        return 0
    if commande == "perimees" and len(arguments) >= 2:
        code, message = cles_mortes(catalogue, [pathlib.Path(f) for f in arguments[1:]])
        print(message)
        return code
    if commande == "manquantes":
        manquantes = sorted(c for c, e in catalogue["strings"].items() if anglais(e) is None)
        print(json.dumps(manquantes, ensure_ascii=False, indent=1))
        return 0
    if commande == "traduire" and len(arguments) == 2:
        inconnues = traduire(catalogue, json.loads(pathlib.Path(arguments[1]).read_text(encoding="utf-8")))
        if inconnues:
            print("❌ clés absentes du catalogue (extraire d'abord) : " + ", ".join(inconnues[:10]))
            return 1
        ecrire(catalogue)
        print("✅ traductions versées")
        return 0
    if commande == "verifier":
        glossaire = json.loads(GLOSSAIRE.read_text(encoding="utf-8"))["termes"]
        erreurs = fautes(catalogue, glossaire) + [
            f"❌ « {cle} » : clé nommée par le serveur (CLES_DU_SERVEUR) absente du catalogue, ou sans anglais — "
            "l'y ajouter, traduite : sinon la bannière reste en français"
            for cle in CLES_DU_SERVEUR if anglais(catalogue["strings"].get(cle, {})) is None] + invites_sans_anglais(
            projet_entier.texte_ou_inconnu(), lire(INVITES))
        traduites = sum(anglais(e) is not None for e in catalogue["strings"].values())
        print("\n".join(erreurs) or f"✅ catalogue : {len(catalogue['strings'])} clés, {traduites} traduites, "
              f"glossaire respecté")
        return 1 if erreurs else 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
