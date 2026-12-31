# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La fiche de l'App Store ne promet que ce que l'app fait (#343).

Deux promesses avaient survécu au code :

- « avec photos et documents » : l'app les MONTRE, elle ne les joint pas — elle le dit
  elle-même, « Les photos et les documents s'ajoutent depuis le site. » Ce que l'app dit
  s'ajouter au site ne se nomme, dans la description, qu'au fil d'un verbe de lecture
  (« consultez ses photos »). Même règle que la fiche Play (coprofirst-android#318,
  `scripts/test_fiche_play.py`) ;
- la notification générique et l'avis urgent, décrits dans la description et les notes de
  revue alors que l'app tient le relais éteint (`RelaisPush.courant`, #283). Éteint : les
  deux textes disent qu'aucune notification ne part, et ne décrivent ni offre ni charge ;
  allumé : ils ne le disent plus.

Appelé par `verifier-confidentialite.py`, qui lit déjà la fiche. Un texte illisible, ou
des libellés que le contrôle ne retrouve plus : une faute (INCONNU), jamais un vert.
`--autotest` prouve chaque refus, et qu'une fiche juste passe.
"""

from __future__ import annotations

import json
import re
import sys

NOTES = ".claude/skills/publication-app-store/notes-revue.md"
#: La fiche en anglais (depuis la 1.4, #540) : ses descriptions se jugent comme les françaises.
ANGLAIS = ".claude/skills/publication-app-store/fiche-anglaise.md"
RELAIS = "CoproFirst/Fonctions/Notifications/Push/RelaisPush.swift"
DESCRIPTION = re.compile(r"<!-- description -->(.*?)<!-- /description -->", re.S)
#: Chaque plateforme a sa description dans App Store Connect (#320) : toutes se versionnent
#: dans la fiche, et `verifier-confidentialite.py` les lit ici, sans recopier le motif.
DESCRIPTIONS = {
    "iPhone": DESCRIPTION,
    "Apple TV": re.compile(r"<!-- description:tvos -->(.*?)<!-- /description:tvos -->", re.S),
    "iPhone (anglais)": re.compile(r"<!-- description:en -->(.*?)<!-- /description:en -->", re.S),
    "Apple TV (anglais)": re.compile(r"<!-- description:tvos:en -->(.*?)<!-- /description:tvos:en -->", re.S),
}

#: Le champ « Remarques » d'App Store Connect plafonne à 4000 OCTETS, un « é » en compte deux
#: (aide d'Apple relue le 25/12/2026, #813 ; refus constaté le 29/11/2026, #320) : chaque texte à
#: coller des notes de revue se mesure.
PLAFOND_NOTES = 4000
TEXTE_A_COLLER = re.compile(r"^## Texte à coller\s*:?\s*([^\n]*)\n.*?^```text\n(.*?)^```", re.S | re.M)


def textes_a_coller(notes: str) -> dict[str, str]:
    """Chaque texte à coller des notes de revue, par le titre de sa section (« Apple TV »…)."""
    return {titre.strip(): texte.rstrip("\n") for titre, texte in TEXTE_A_COLLER.findall(notes)}

#: Depuis la 1.4 (#540), les notes de revue citent les libellés ANGLAIS de l'app : chaque
#: texte entre guillemets droits est une valeur anglaise du catalogue (« … » y vaut `%@`),
#: sinon le réviseur cherche un bouton qui ne porte plus ce nom.
CATALOGUE = "CoproFirst/Commun/Texte/Localizable.xcstrings"
CITE = re.compile(r'"([^"]+)"')
HORS_CATALOGUE = {"copropriété", "conseil syndical"}  # le mot français, dit au réviseur


def valeurs(en: dict) -> list[str]:
    """Les textes d'une traduction : un seul, ou un par forme d'un pluriel (`catalogue.py traduire`)."""
    formes = [en] if "stringUnit" in en else en["variations"]["plural"].values()
    return [f["stringUnit"]["value"] for f in formes]


def libelles_inconnus(texte: str, catalogue: str | None) -> list[str] | None:
    """Les libellés cités qu'aucune valeur anglaise du catalogue ne porte ; `None` : illisible."""
    try:
        chaines = json.loads(catalogue or "")["strings"].values()
        anglais = {v for c in chaines if "en" in c.get("localizations", {}) for v in valeurs(c["localizations"]["en"])}
    except (ValueError, KeyError, TypeError, AttributeError):
        return None
    cites = {" ".join(c.split()).replace("…", "%@") for c in CITE.findall(texte)}
    return sorted(c for c in cites - HORS_CATALOGUE if c not in anglais) if anglais else None

#: « Les photos et les documents s'ajoutent depuis le site. » → {photos, documents}
AJOUT_AU_SITE = re.compile(r"\b(?:Les?|La|L')\s*(\w+)(?: et (?:les?|la|l')\s*(\w+))? s'ajoutent?\b[^\"\n]*\bsite\b")
LECTURE = re.compile(r"\b(consultez|voyez|retrouvez|lisez|regardez|ouvrez|view|see|read|browse)\b", re.I)
ATTENDUS = {"photos", "documents"}  # ce que l'app dit aujourd'hui ; plus lu = le contrôle ne voit plus rien

ALLUME = re.compile(r"static let courant = RelaisPush\(allume: (true|false)\b")
#: Ce qu'un texte dit d'un relais ALLUMÉ (offre, charge, niveau urgent)…
OFFRE = {
    "description": re.compile(r"nouvelle notification\.|mode Concentration|signalé comme urgent"
                              r"|new notification\.|Focus mode|flagged as urgent", re.I),
    "notes de revue": re.compile(r"requested after the user|notification carries|use the time-sensitive level", re.I),
}
#: … et ce qu'il dit d'un relais ÉTEINT.
AUCUNE = {
    "description": re.compile(r"n'en envoie aucune|sends none", re.I),
    "notes de revue": re.compile(r"sends no push notification", re.I),
}


def ajouts_au_site(code: dict[str, str]) -> set[str]:
    """Les noms que l'app dit s'ajouter au site (photos, documents…)."""
    return {n.lower() for texte in code.values() for m in AJOUT_AU_SITE.finditer(texte) for n in m.groups() if n}


def promesses(description: str, noms: set[str]) -> list[str]:
    """Les propositions de la description qui nomment l'un d'eux sans verbe de lecture."""
    return [p.strip() for p in re.split(r"[,;:.\n•]", description)
            if any(re.search(rf"\b{n}\b", p, re.I) for n in noms) and not LECTURE.search(p)]


def juger(fiche: str, code: dict[str, str], lire) -> list[str]:
    bloc = DESCRIPTION.search(fiche)
    fiche += "\n" + (lire(ANGLAIS) or "")  # un bloc anglais absent : la faute de verifier-confidentialite.py
    notes, relais = lire(NOTES), lire(RELAIS)
    if bloc is None or notes is None or relais is None:
        return [f"fiche du magasin : INCONNU — description, {NOTES} ou {RELAIS} illisible (#343)"]
    fautes = []
    a_coller = list(textes_a_coller(notes).values())
    if not a_coller:
        fautes.append(f"notes de revue : INCONNU — aucun bloc « ## Texte à coller » lisible dans {NOTES} (#320)")
    fautes += [f"notes de revue : un texte à coller fait {len(t.encode())} octets, au-delà des {PLAFOND_NOTES}"
               f" du champ « Remarques » (« {t[:40]}… », #320)" for t in a_coller if len(t.encode()) > PLAFOND_NOTES]
    for titre, texte in textes_a_coller(notes).items():
        inconnus = libelles_inconnus(texte, lire(CATALOGUE))
        if inconnus is None:
            fautes.append(f"notes de revue : INCONNU — catalogue {CATALOGUE} illisible ou sans anglais (#540)")
            break
        fautes += [f"notes de revue « {titre} » : le libellé \"{i}\" n'est pas une valeur anglaise du catalogue (#540)"
                   for i in inconnus]
    noms = ajouts_au_site(code)
    if not ATTENDUS <= noms:
        fautes.append(
            f"fiche du magasin : INCONNU — l'app ne dit plus « {' et '.join(sorted(ATTENDUS))} s'ajoutent depuis le"
            f" site » (lu : {sorted(noms) or 'rien'}) ; revoir ce contrôle avec le geste qui les joint (#343)")
    # Les autres plateformes (l'Apple TV) : jugées si présentes ; leur absence est la faute
    # de `verifier-confidentialite.py`, qui exige chaque bloc.
    autres = {f"description {nom}": b.group(1) for nom, motif in DESCRIPTIONS.items()
              if motif is not DESCRIPTION and (b := motif.search(fiche))}
    for quoi, texte in {"description": bloc.group(1), **autres}.items():
        fautes += [f"{quoi} : « {p} » promet de joindre ce que l'app laisse au site (#343)"
                   for p in promesses(texte, noms)]
    etat = ALLUME.search(relais)
    if etat is None:
        return fautes + [f"fiche du magasin : INCONNU — `RelaisPush.courant` illisible dans {RELAIS} (#343)"]
    allume = etat.group(1) == "true"
    if not allume:
        # L'Apple TV ne reçoit aucune notification poussée : elle n'a rien à en dire, mais
        # elle n'en décrit aucune tant que le relais est éteint.
        fautes += [f"{quoi} : « {m.group(0)} » décrit une notification poussée, le relais est éteint (#343)"
                   for quoi, texte in autres.items() if (m := OFFRE["description"].search(texte))]
    # La description de l'iPhone dit l'état du relais dans CHAQUE langue de la fiche.
    for quoi, texte in autres.items():
        if "iPhone" in quoi and not allume and not AUCUNE["description"].search(texte):
            fautes.append(f"{quoi} : ne dit pas qu'aucune notification ne part (« sends none »), le relais est éteint (#343)")
        if "iPhone" in quoi and allume and (m := AUCUNE["description"].search(texte)):
            fautes.append(f"{quoi} : « {m.group(0)} », alors que le relais est allumé (#318)")
    textes = {"description": bloc.group(1), "notes de revue": notes}
    for quoi, texte in textes.items():
        if not allume and (m := OFFRE[quoi].search(texte)):
            fautes.append(f"{quoi} : « {m.group(0)} » décrit une notification poussée, le relais est éteint (#343)")
        if not allume and not AUCUNE[quoi].search(texte):
            fautes.append(f"{quoi} : ne dit pas qu'aucune notification ne part (« {AUCUNE[quoi].pattern} »), le relais est éteint (#343)")
        if allume and (m := AUCUNE[quoi].search(texte)):
            fautes.append(f"{quoi} : « {m.group(0)} », alors que le relais est allumé (#318)")
    return fautes


def autotest() -> bool:
    code = {"CoproFirst/A.swift": 'let p = "Les photos et les documents s\'ajoutent depuis le site."\n'}
    eteint = "    static let courant = RelaisPush(allume: false, depuis: .plancher)\n"
    juste = ("<!-- description -->\n• Affaires : signalez une panne et suivez-la ; consultez ses photos et ses documents.\n"
             "Les notifications se lisent sous la cloche : cette version n'en envoie aucune.\n<!-- /description -->\n"
             "<!-- description:tvos -->\n• Fil : consultez les affaires et leurs photos.\n<!-- /description:tvos -->")
    notes = ('## Texte à coller : iPhone\n\n```text\n- Notifications: this version sends no push notification.\n'
             '- Blocking: "Hide what … posts", then More > "Hidden\npeople".\n```\n')
    catalogue = json.dumps({"strings": {k: {"localizations": {"en": {"stringUnit": {"value": en}}}} for k, en in {
        "Masquer ce que publie %@": "Hide what %@ posts", "Personnes masquées": "Hidden people"}.items()} | {"%lld accès": {"localizations": {"en": {"variations": {
            "plural": {"one": {"stringUnit": {"value": "%lld item"}}, "other": {"stringUnit": {"value": "%lld items"}}}}}}}}})

    anglaise = ("<!-- description:en -->\n• Cases: report a fault; view its photos and documents.\n"
                "Notifications are read under the bell: this version sends none.\n<!-- /description:en -->\n"
                "<!-- description:tvos:en -->\n• Feed: view the cases and their photos.\n<!-- /description:tvos:en -->")

    def fautes(fiche=juste, code=code, notes=notes, relais=eteint, anglais=anglaise, catalogue=catalogue):
        fichiers = {NOTES: notes, RELAIS: relais, ANGLAIS: anglais, CATALOGUE: catalogue}
        return juger(fiche, code, fichiers.get)

    ruptures = {
        "promet de joindre": dict(fiche=juste.replace("; consultez ses photos et ses documents", ", avec photos et documents")),
        "description Apple TV : « avec photos": dict(fiche=juste.replace("consultez les affaires et leurs photos", "les affaires, avec photos")),
        "description Apple TV : « nouvelle notification.": dict(
            fiche=juste.replace("leurs photos.\n<!-- /description:tvos", "leurs photos. Vous avez une nouvelle notification.\n<!-- /description:tvos")),
        "description iPhone (anglais) : « with photos and documents": dict(
            anglais=anglaise.replace("; view its photos and documents", ", with photos and documents")),
        "description Apple TV (anglais) : « with photos": dict(anglais=anglaise.replace("view the cases and their photos", "the cases, with photos")),
        "description iPhone (anglais) : ne dit pas": dict(anglais=anglaise.replace(": this version sends none", "")),
        "description iPhone (anglais) : « new notification.": dict(anglais=anglaise.replace("sends none.", "sends none. You have a new notification.")),
        "description iPhone (anglais) : « sends none », alors": dict(relais=eteint.replace("false", "true")),
        'le libellé "Personnes masquées"': dict(notes=notes.replace("Hidden\npeople", "Personnes masquées")),
        "catalogue CoproFirst/Commun/Texte/Localizable.xcstrings illisible": dict(catalogue=None),
        "illisible ou sans anglais": dict(catalogue='{"strings": {"A": {}}}'),
        "ne dit plus": dict(code={"CoproFirst/A.swift": "let p = 1\n"}),
        "décrit une notification poussée": dict(fiche=juste.replace("n'en envoie aucune.", "n'en envoie aucune. Le message est toujours « Vous avez une nouvelle notification. »")),
        "notes de revue : « requested after the user": dict(notes=notes + "- Notifications: requested after the user taps the bell.\n"),
        "notes de revue : ne dit pas": dict(notes="- Camera: QR code only.\n"),
        "au-delà des 4000": dict(notes=notes.replace("```\n", "x" * PLAFOND_NOTES + "\n```\n", 1)),
        "octets, au-delà": dict(notes=notes.replace("```\n", "é" * (PLAFOND_NOTES // 2 + 1) + "\n```\n", 1)),
        "aucun bloc « ## Texte à coller »": dict(notes=notes.replace("## Texte à coller", "## Texte")),
        "alors que le relais est allumé": dict(relais=eteint.replace("false", "true")),
        "`RelaisPush.courant` illisible": dict(relais="struct RelaisPush {}\n"),
        "illisible": dict(notes=None),
    }
    ok = fautes() == [] and fautes(anglais=None) == []
    for attendu, changement in ruptures.items():
        ok &= any(attendu in f for f in fautes(**changement))
    return ok and promesses("avec photos et documents", ATTENDUS) == ["avec photos et documents"]


if __name__ == "__main__":
    if sys.argv[1:] != ["--autotest"]:
        print("usage : appelé par verifier-confidentialite.py ; seul, `--autotest`")
        sys.exit(2)
    reussi = autotest()
    print("✅ autotest de la fiche du magasin" if reussi else "❌ autotest de la fiche du magasin en échec")
    sys.exit(0 if reussi else 1)
