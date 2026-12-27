# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La LANGUE de l'app passe par une porte (#540) — lu dans le code, sans build.

Refusés dans les sources des apps (`portee.py`) :
1. une locale écrite en dur (`Locale(identifier: "fr_FR")`) hors de `Langue.swift` : les
   formats suivent la langue appliquée (`Langue.courante.locale`) ; une exception se
   déclare dans `LOCALES_ADMISES`, avec sa raison ;
2. `String(localized:` hors de `Langue.swift` : il suivrait l'appareil, jamais le choix
   du compte — `Langue.texte(_:)` est la porte ;
3. un texte RÉSOLU gardé dans un membre STOCKÉ (`static let`, `static var x = …`), évalué
   une seule fois : il figerait la première langue. Que l'initialiseur, sur une ligne ou
   plusieurs, appelle `Langue.texte(` lui-même ou qu'il compose un texte CALCULÉ — un membre
   `static` (var calculée, func) dont le corps atteint `Langue.texte(`, ou un autre de ces
   membres, sur tout le code (`"\\(Textes.a) …"`, `Onglet(libelle: Textes.a)`, `[a]`). Un
   `static var` calculé se relit à chaque affichage ;
4. plus de LITTÉRAUX AFFICHÉS hors d'une position traduite que le plafond — une phrase
   française passée en `String` à `Text(variable)` ne se traduit pas. Le plafond ne fait
   que descendre, jusqu'à 0 (`PLAFOND_LITTERAUX`) ; `--detail` les liste par dossier ;
5. une PHRASE COUPÉE autour d'une mise en valeur : `"**\\(a)** \\(b)"` assemble deux morceaux
   traduits chacun de son côté, et l'anglais n'a pas l'ordre du français. Une clé par phrase,
   le mot en valeur nommé par une variable (`PhraseBalisee` du site, coprofirst#3422, #624).
   Deux phrases ENTIÈRES qui se suivent se déclarent dans `PHRASES_ASSEMBLEES`, avec leur
   raison ; une déclaration qui ne sert plus est refusée.
6. une clé du CATALOGUE (`Localizable.xcstrings`) qui dit encore le vocabulaire que le site a
   RETIRÉ (`VOCABULAIRE_RETIRE`) : « affaire » est devenu « dossier », « AFF. » « DOSS. » — le
   carnet disait encore « AFF. » (#695). Toutes les clés comptent, celles d'un écran comme celles
   d'une donnée ; un mot à garder se déclare dans `VOCABULAIRE_RETIRE` avec sa raison.

Une position traduite : le premier argument de `Text(`, `Button(`, `Label(`… (une
`LocalizedStringKey`), de `Langue.texte(` ou d'une `LocalizedStringResource` — un ternaire
y compris, si TOUTES ses branches sont littérales : `Text(urgent ? "Urgent" : nature.libelle)`
est une `String`, affichée telle quelle, et son littéral compte. Ne comptent pas : les données
simulées et les aperçus (le contenu d'une copropriété reste dans sa langue), les
identifiants, les noms de symboles, et une ligne marquée `// langue : <raison>`.

Ce que la lecture, sans build, ne suit pas (point 3) : une propriété d'INSTANCE calculée
(`static let x = Nature.avis.libelle`, `Role.allCases.map(\\.libelle)`), une variable globale,
un homonyme de type imbriqué lu par son dernier composant (`A.Textes` et `B.Textes` se
confondent — vers le refus, jamais vers le silence), une expression continuée à la ligne
suivante par un opérateur. Le point 4 ne lit un ternaire que sur une ligne. Le point 5 lit une
ligne : ni un littéral multiligne (à triples guillemets), ni une interpolation qui porte elle-même un littéral
(`\\(a ? "x" : "y")`) ; un séparateur interpolé avant un gras s'y lirait comme un morceau.
"""

from __future__ import annotations

import pathlib
import json
import re
import sys

RACINE = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "scripts"))
import portee  # noqa: E402

PORTE = "CoproFirst/Commun/Texte/Langue.swift"

#: Les locales écrites en dur admises : fichier → raison.
LOCALES_ADMISES: dict[str, str] = {
    "CoproFirst/Commun/Texte/Recherche.swift":
        "le repli sans accents ni casse de la recherche (`contientTousLesMots` du site) : une règle "
        "de comparaison, pas un affichage — la même dans les deux langues",
    "CoproFirst/Commun/Texte/Chronologie.swift":
        "le calendrier du fil (`Chronologie`) : la semaine de Paris, du lundi, quelle que soit la langue (#522)",
    "CoproFirst/Fonctions/Admin/Utilisateurs/EtatUtilisateursAdmin.swift":
        "l'ordre des comptes (`comparerParNom` du site, `localeCompare(…, 'fr')`) : le même dans les deux langues",
}

#: Les textes qui assemblent, autour d'une mise en valeur, deux phrases ENTIÈRES : fichier → raison.
PHRASES_ASSEMBLEES: dict[str, str] = {
    "CoproFirst/Commun/Composants/BandeauInstallation.swift":
        "le titre du bandeau, en gras, puis sa phrase : deux phrases entières du site, générées "
        "(`TexteBandeauSuspendue`), comme `BandeauInstallation.svelte`",
}

#: Le vocabulaire que le site a retiré de ses textes affichés : motif → ce qu'il dit désormais.
VOCABULAIRE_RETIRE: dict[str, str] = {
    r"(?i)\baffaires?\b": "« dossier » : le site a renommé « affaire » (#695)",
    r"\bAFF\.": "« DOSS. », l'abrégé du site (`tickets-categories.ts`, #695)",
}
CATALOGUE = "CoproFirst/Commun/Texte/Localizable.xcstrings"


def vocabulaire_retire(cles) -> list[str]:
    """Les clés du catalogue qui disent un mot retiré, avec ce que le site dit à la place."""
    return [f"❌ {CATALOGUE} : « {cle} » — {conseil}" for cle in cles
            for motif, conseil in VOCABULAIRE_RETIRE.items() if re.search(motif, cle)]


#: Un morceau en valeur collé à un autre morceau interpolé, dans un même littéral (point 5).
PHRASE_COUPEE = re.compile(r'\*\*\\\([^"\n]*?\)\*\*[^"\n\\]*\\\(|\\\([^"\n]*?\)[^"\n\\*]*\*\*\\\(')

#: Les littéraux affichés hors d'une position traduite, au plus — il ne fait que DESCENDRE.
PLAFOND_LITTERAUX = 6

#: Les fichiers de données simulées et d'aperçus : ce qu'une copropriété aurait saisi.
SIMULATION = re.compile(r"(Fixtures|Simule|Simulee|Apercus?|LancementSimule|ApercusDeSaisie)[^/]*\.swift$")

LOCALISANTS = re.compile(
    r"(?:\b(?:Text|Button|Label|Section|Toggle|Picker|TextField|SecureField|LabeledContent|Link|Menu|"
    r"ContentUnavailableView|ShareLink|Stepper|DatePicker|Tab|LocalizedStringResource|LocalizedStringKey)"
    r"|\.(?:navigationTitle|navigationSubtitle|alert|confirmationDialog|accessibilityLabel|accessibilityHint|"
    r"accessibilityValue|help|badge)|Langue\.texte)\s*\(\s*(?:\w+:\s*)?"
    # un ternaire de littéraux s'y traduit aussi : `Text(envoi ? "Envoi…" : "Envoyer")`, chaîné
    # compris ; une branche `?` n'y est une clé que si ce qui suit est littéral (`TERNAIRE_LITTERAL`)
    # (pas de `\s*` après le `:` d'une branche : la classe qui suit lit déjà les blancs, et deux
    # façons de les lire rendaient le retour arrière exponentiel — CodeQL, #548)
    r"(?:(?:[^()\"\n:]*\?\s*\"[^\"\n]*\"\s*:)*[^()\"\n:]*\?\s*(?:\"[^\"\n]*\"\s*:\s*)?)?$"
    r"|\bprompt:\s*$|:\s*Localized(?:StringResource|StringKey)\??\s*=\s*$")

HORS_AFFICHAGE = re.compile(
    r"(accessibilityIdentifier|systemImage|systemName|Image|forKey|print|Logger|fatalError|assert|"
    r"precondition|verbatim|URL|named|NSPredicate|dateFormat|Regex|#Preview|bundle|forResource|"
    r"withExtension|identifier|suiteName|appendingPathComponent|appending|font|Font)\b[^\"]*$")

LOCALE_EN_DUR = re.compile(r'Locale\(identifier:\s*"(?!en_US_POSIX)[^"]+"\)')
#: Ce qui suit un littéral en branche `?` d'un ternaire, quand TOUTES les autres branches sont
#: littérales : sinon le ternaire est une `String` (`Text(urgent ? "Urgent" : nature.libelle)`),
#: affichée telle quelle — le littéral compte.
TERNAIRE_LITTERAL = re.compile(r'\s*:(?:[^()"\n:]*\?\s*"[^"\n]*"\s*:)*\s*"[^"\n]*"\s*[,)]')
MARQUE = "// langue :"


def _jetons(source: str, i: int = 0, n: int | None = None):
    """Les commentaires et les littéraux de chaîne de `source[i:n]`, positions absolues :
    `("commentaire", début, fin)` et `("chaine", début, fin, texte sans interpolation, trous)`
    — `trous` : les interpolations `\\(…)`, du code, dont les littéraux viennent avant le leur.

    Lit `"…"`, `\"\"\"…\"\"\"` et les chaînes brutes `#"…"#`."""
    n = len(source) if n is None else n
    while i < n:
        c = source[i]
        if source.startswith("//", i) or source.startswith("/*", i):
            fin = source.find("\n" if source[i + 1] == "/" else "*/", i)
            fin = n if fin < 0 else min(n, fin if source[i + 1] == "/" else fin + 2)
            yield ("commentaire", i, fin)
            i = fin
        elif c == '"' or (c == "#" and source.startswith('#"', i)):
            brut = c == "#"
            ouverture = '#"""' if source.startswith('#"""', i) else '"""' if source.startswith('"""', i) else (
                '#"' if brut else '"')
            fermeture = ouverture[1:] + "#" if brut else ouverture
            j, texte, trous = i + len(ouverture), [], []
            while j < n and not source.startswith(fermeture, j):
                if not brut and source.startswith("\\(", j):
                    k, profondeur = j + 2, 1
                    while k < n and profondeur:
                        profondeur += {"(": 1, ")": -1}.get(source[k], 0)
                        k += 1
                    yield from _jetons(source, j + 2, k - 1)
                    trous.append((j + 2, k - 1))
                    texte.append(" ")
                    j = k
                    continue
                pas = 2 if not brut and source[j] == "\\" else 1
                texte.append(source[j:j + pas])
                j += pas
            yield ("chaine", i, min(n, j + len(fermeture)), "".join(texte), trous)
            i = j + len(fermeture)
        else:
            i += 1


def litteraux(source: str):
    """Chaque littéral de chaîne : (ligne, texte sans interpolation, code qui le précède, code
    qui le suit) — hors des commentaires ; ceux d'une interpolation `\\(…)` aussi."""
    for jeton in _jetons(source):
        if jeton[0] == "chaine":
            _, debut, fin, texte, _ = jeton
            yield (source.count("\n", 0, debut) + 1, texte, source[max(0, debut - 200):debut], source[fin:fin + 200])


def squelette(source: str) -> str:
    """Le code seul, à la même place : commentaires blanchis, texte des chaînes en `~` (une
    chaîne reste une valeur), lignes et interpolations gardées — pour lire accolades,
    déclarations et initialiseurs."""
    masque = bytearray(len(source))  # 0 : gardé ; sinon le caractère qui le remplace
    # du dehors vers le dedans (`_jetons` rend le dedans d'abord) : une interpolation rouverte,
    # puis ses propres chaînes remasquées
    for jeton in reversed(list(_jetons(source))):
        masque[jeton[1]:jeton[2]] = (b" " if jeton[0] == "commentaire" else b"~") * (jeton[2] - jeton[1])
        for debut, fin in (jeton[4] if jeton[0] == "chaine" else ()):
            masque[debut:fin] = bytes(fin - debut)
    return "".join(chr(m) if m and c != "\n" else c for c, m in zip(source, masque))


def document_json(texte: str) -> bool:
    """Un document JSON entier (`{…}`, `[…]`) : une donnée que l'app LIT — la copie embarquée de la
    vitrine (#592) —, jamais un texte qu'elle affiche tel quel."""
    propre = texte.strip()
    if propre[:1] not in ("{", "["):
        return False
    try:
        json.loads(propre)
    except ValueError:
        return False
    return True


def affiche(texte: str) -> bool:
    """Une phrase, un mot accentué ou un mot capitalisé pour un lecteur — pas un code, une
    clé, un chemin (`essentielle`, `profil.langue`, `bell.badge`), ni un document JSON."""
    propre = texte.strip()
    if document_json(propre):
        return False
    if not re.search(r"[A-Za-zÀ-ÿ]{2}", propre) or re.fullmatch(r"[^\s]*_[^\s]*", propre):
        return False  # sans lettres, ou un code servi (`copropriétaire_résident`)
    return bool(re.search(r"\s|[À-ÿ]", propre) or re.fullmatch(r"[A-ZÀ-Ý][a-zà-ÿ]+[.!?…]?", propre))


def hors_position(source: str, chemin: str) -> list[tuple[int, str]]:
    lignes = source.split("\n")
    trouves = []
    for ligne, texte, avant, apres in litteraux(source):
        code = avant.split("\n")[-1] if avant.split("\n")[-1].strip() else "\n".join(avant.split("\n")[-2:])
        traduit = LOCALISANTS.search(avant) and (not re.search(r"\?\s*$", avant) or TERNAIRE_LITTERAL.match(apres))
        if (not affiche(texte) or traduit or HORS_AFFICHAGE.search(code)
                or MARQUE in lignes[ligne - 1] or re.search(r"\bcase\s*$", code)):
            continue
        trouves.append((ligne, texte.strip()[:60]))
    return trouves


def phrases_coupees(source: str) -> list[int]:
    """Les lignes (hors commentaires) dont un littéral colle un morceau en valeur à un autre."""
    return [n for n, ligne in enumerate(source.splitlines(), 1)
            if not ligne.lstrip().startswith("//") and PHRASE_COUPEE.search(ligne)]


def fichiers() -> list[pathlib.Path]:
    """Le code des apps (`portee.CODE`), hors du client d'API, qui n'affiche rien."""
    return portee.fichiers(RACINE, tuple(d for d in portee.CODE if not d.startswith("Paquets/")))


def verifier(detail: bool = False) -> list[str]:
    fautes, compte, par_dossier, assemblees = [], 0, {}, set()
    sources = {f.relative_to(RACINE).as_posix(): f.read_text(encoding="utf-8") for f in fichiers()}
    resolus = calcules(sources)
    for relatif, source in sources.items():
        if relatif != PORTE:
            if LOCALE_EN_DUR.search(source) and relatif not in LOCALES_ADMISES:
                fautes.append(f"❌ {relatif} : locale écrite en dur — `Langue.courante.locale` (#540)")
            if "String(localized:" in source:
                fautes.append(f"❌ {relatif} : String(localized:) suit l'appareil — `Langue.texte(_:)` (#540)")
        fautes.extend(f"❌ {relatif}:{ligne} : `{nom}` garde un texte résolu (Langue.texte, ou un texte calculé "
                      "qu'il compose) — évalué une fois, il fige la langue : un `static var` calculé (#540)"
                      for ligne, nom in figes(source, resolus))
        if SIMULATION.search(relatif):
            continue
        coupees = phrases_coupees(source)
        if coupees and relatif in PHRASES_ASSEMBLEES:
            assemblees.add(relatif)
        elif coupees:
            fautes.extend(f"❌ {relatif}:{ligne} : phrase coupée autour d'une mise en valeur — une clé par "
                          "phrase, le mot en valeur par une variable (#624)" for ligne in coupees)
        trouves = hors_position(source, relatif)
        compte += len(trouves)
        if trouves:
            dossier = "/".join(relatif.split("/")[:3])
            par_dossier[dossier] = par_dossier.get(dossier, 0) + len(trouves)
            if detail:
                fautes.extend(f"   {relatif}:{ligne} « {texte} »" for ligne, texte in trouves)
    fautes += vocabulaire_retire(json.loads((RACINE / CATALOGUE).read_text(encoding="utf-8"))["strings"])
    fautes += [f"❌ {f} : n'existe plus — retirer l'exception de LOCALES_ADMISES"
               for f in LOCALES_ADMISES if not (RACINE / f).exists()]
    fautes += [f"❌ {f} : n'assemble plus de phrases — retirer l'exception de PHRASES_ASSEMBLEES"
               for f in PHRASES_ASSEMBLEES if f not in assemblees]
    if compte > PLAFOND_LITTERAUX:
        repartition = ", ".join(f"{d} {n}" for d, n in sorted(par_dossier.items(), key=lambda x: -x[1])[:6])
        fautes.append(f"❌ {compte} littéraux affichés hors d'une position traduite (plafond "
                      f"{PLAFOND_LITTERAUX}) : {repartition}… — `--detail` les liste")
    elif compte < PLAFOND_LITTERAUX:
        fautes.append(f"❌ {compte} littéraux affichés non traduits : descendre PLAFOND_LITTERAUX à {compte}")
    return fautes


TYPE = re.compile(r"\b(?:enum|struct|class|actor|extension)\s+(?!(?:var|func|let)\b)([\w.]+)[^{};=]*\{")
MEMBRE = re.compile(r"\bstatic\s+(?:nonisolated(?:\(unsafe\))?\s+)?(let|var|func)\s+(\w+)")


def _fin_expression(code: str, i: int) -> int:
    """La fin de l'expression qui commence en `i` : la fin de ligne hors de toute parenthèse,
    crochet ou accolade ouverte depuis `i`, ou la fermeture de ce qui l'entoure."""
    profondeur = 0
    while i < len(code):
        c = code[i]
        if c in "([{":
            profondeur += 1
        elif c in ")]}":
            profondeur -= 1
            if profondeur < 0:
                return i
        elif (c == "\n" or c == ";") and profondeur == 0:
            return i
        i += 1
    return i


def _membres(source: str):
    """Les membres `static` : (type englobant, nom, genre, corps, ligne) — `genre` : « stocké »
    (`static let`, `static var x = …`, le corps est l'initialiseur, évalué UNE fois) ou
    « calculé » (`static var x: T { … }`, `static func`, le corps est relu à chaque appel)."""
    code = squelette(source)
    types, pile, accolades = [], [], {m.end() - 1: m.group(1).split(".")[-1] for m in TYPE.finditer(code)}
    for i, c in enumerate(code):
        if c == "{":
            pile.append((i, accolades.get(i)))
        elif c == "}" and pile:
            debut, nom = pile.pop()
            if nom:
                types.append((debut, i, nom))
    for m in MEMBRE.finditer(code):
        englobant = min((t for t in types if t[0] < m.start() < t[1]), key=lambda t: t[1] - t[0], default=None)
        i, profondeur = m.end(), 0
        while i < len(code) and not (profondeur == 0 and code[i] in "={"):
            profondeur += {"(": 1, "[": 1, ")": -1, "]": -1}.get(code[i], 0)
            i += 1
        if i >= len(code):
            continue
        if code[i] == "=" and m.group(1) != "func":
            debut = i + 1 + len(code[i + 1:]) - len(code[i + 1:].lstrip())  # `=` en fin de ligne compris
            genre, corps = "stocké", code[debut:_fin_expression(code, debut)]
        else:
            genre, corps = "calculé", code[i:_fin_expression(code, i)]
        yield (englobant[2] if englobant else "", m.group(2), genre, corps, source.count("\n", 0, m.start()) + 1)


def _references(type_: str, corps: str) -> set[tuple[str, str]]:
    """Les membres que lit `corps` : `Type.nom` (le dernier composant du type), `Self.nom`, et
    `nom` nu, du type englobant — pas un libellé d'argument (`libelle:`)."""
    refs = {(t, n) for t, n in re.findall(r"(?=\b([A-Z]\w*)\.(\w+))", corps)}
    refs |= {(type_, n) for n in re.findall(r"\bSelf\.(\w+)", corps)}
    refs |= {(type_, n) for n in re.findall(r"(?<![.\w])(\w+)\b(?!:)", corps)}
    return refs


def calcules(sources: dict[str, str]) -> set[tuple[str, str]]:
    """Les membres `static` qui RÉSOLVENT un texte dans la langue appliquée : leur corps atteint
    `Langue.texte(`, ou un autre de ces membres — jusqu'au point fixe, sur tout le code."""
    membres = [(t, n, corps) for source in sources.values() for t, n, _, corps, _ in _membres(source)]
    trouves = {(t, n) for t, n, corps in membres if "Langue.texte(" in corps}
    while True:
        neufs = {(t, n) for t, n, corps in membres if (t, n) not in trouves and _references(t, corps) & trouves}
        if not neufs:
            return trouves
        trouves |= neufs


def figes(source: str, calcules_: set[tuple[str, str]]) -> list[tuple[int, str]]:
    """Les membres STOCKÉS (`static let`, `static var x = …`) dont l'initialiseur résout un
    texte — directement ou par un membre de `calcules_` : évalué une fois, il fige la langue."""
    return [(ligne, nom) for type_, nom, genre, corps, ligne in _membres(source)
            if genre == "stocké" and ("Langue.texte(" in corps or _references(type_, corps) & calcules_)]


def autotest() -> None:
    source = (
        'Text("Mes lots")\n'
        'let titre = "Mes lots"\n'
        '.accessibilityIdentifier("profil.langue")\n'
        'Image(systemName: "bell.badge")\n'
        'static var t: String { Langue.texte("Bonjour \\(nom) !") }\n'
        'Button(\n    "Enregistrer"\n)\n'
        'let code = "essentielle"\n'
        'let marque = "Réglages" // langue : nom d\'un écran d\'iOS\n'
        '// Text("Commentaire ignoré")\n'
        'let s = "\\(a ? "Oui" : "Non")"\n'
        'Text(envoi ? "Envoi…" : "Envoyer")\n'
        'static let json = #"""\n{"titre": "Une phrase lue, pas affichée"}\n"""#\n'
        'let faux = "{ Une accolade, puis une phrase"\n'
    )
    trouves = [t for _, t in hors_position(source, "x.swift")]
    assert trouves == ["Mes lots", "Oui", "Non", "{ Une accolade, puis une phrase"], trouves
    # un ternaire MIXTE n'est pas une clé : `Text(String)` affiche tel quel (#540)
    ternaires = (
        'Text(urgent ? "Urgent" : nature.libelle)\n'
        'Text(urgent ? nature.libelle : "Normal")\n'
        'Text(a ? "Envoi en cours" : "Envoyer")\n'
        'Text(a ? "Premier choix" : b ? "Second choix" : "Dernier choix")\n'
    )
    trouves = [t for _, t in hors_position(ternaires, "x.swift")]
    assert trouves == ["Urgent", "Normal"], trouves
    # un texte résolu GARDÉ, directement ou en composant un texte calculé (#540)
    textes = (
        'enum Textes {\n'
        '    static var a: String { Langue.texte("A") }\n'
        '    static func b(_ n: String) -> String { Langue.texte("B \\(n)") }\n'
        '    static var c: String { "\\(a) !" }\n'
        '    static let d = "\\(Textes.a) …"\n'
        '    static let e = "\\(c) …"\n'
        '    static let f = Onglet(\n        id: "x", libelle: Langue.texte("Sur le site"))\n'
        '    static let g = Textes.b("x")\n'
        '    nonisolated(unsafe) static var h = Langue.texte("H")\n'
        '    static let i: String = Langue.texte("I")\n'
        '    static let j = Separateur.tiret\n'
        '    static let k: LocalizedStringKey = "Clé"\n'
        '    static let l = Autre.a\n'
        '    static let m = Onglet(id: "y", c: 1)\n'
        '    static var n: Onglet {\n        Onglet(id: "z", libelle: Langue.texte("N"))\n    }\n'
        '    static let o = [n]\n'
        '    static let p =\n        Textes.a\n'
        '    static let q = "eye.slash"\n'
        '    static let r = cond ? a : "b"\n'
        '}\n'
        'enum Autre { static let a = "A" }\n'
    )
    noms = [nom for _, nom in figes(textes, calcules({"x.swift": textes}))]
    assert noms == ["d", "e", "f", "g", "h", "i", "o", "p", "r"], noms
    # une phrase coupée autour d'une mise en valeur (#624) ; une phrase entière à variable passe
    coupees = (
        'Text("⚠️ **\\(Textes.visites(n))** \\(Textes.echeance)")\n'
        'Text("\\(Textes.debut) **\\(nom)**")\n'
        'Text("**\\(titre)** : \\(suite)")\n'
        '// Text("**\\(a)** \\(b)")\n'
        'Text(Textes.alerte(n))\n'
        'Text("**\\(titre)**")\n'
        'Text("• \\(libelle)\\(Separateur.tiret)\\(alerte)")\n'
    )
    assert phrases_coupees(coupees) == [1, 2, 3], phrases_coupees(coupees)
    retires = vocabulaire_retire(["AFF.", "Nouvelle affaire", "Mes affaires", "DOSS.", "Dossiers", "affairé"])
    assert len(retires) == 3 and "AFF." in retires[0], retires
    assert LOCALE_EN_DUR.search('Locale(identifier: "fr_FR")') and not LOCALE_EN_DUR.search(
        'Locale(identifier: "en_US_POSIX")')


def main() -> int:
    autotest()
    detail = "--detail" in sys.argv
    fautes = verifier(detail)
    print("\n".join(fautes) or f"✅ langue : une porte (Langue.swift), aucune locale en dur, aucun texte résolu "
                                f"gardé (ni composé), aucune phrase coupée autour d'une mise en valeur, aucun mot retiré au catalogue, littéraux non traduits au plafond ({PLAFOND_LITTERAUX})")
    return 1 if any(f.startswith("❌") for f in fautes) else 0


if __name__ == "__main__":
    sys.exit(main())
