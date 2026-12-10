# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La LANGUE de l'app passe par une porte (#540) — lu dans le code, sans build.

Refusés dans les sources des apps (`portee.py`) :
1. une locale écrite en dur (`Locale(identifier: "fr_FR")`) hors de `Langue.swift` : les
   formats suivent la langue appliquée (`Langue.courante.locale`) ; une exception se
   déclare dans `LOCALES_ADMISES`, avec sa raison ;
2. `String(localized:` hors de `Langue.swift` : il suivrait l'appareil, jamais le choix
   du compte — `Langue.texte(_:)` est la porte ;
3. un texte RÉSOLU gardé dans une constante (`static let x = Langue.texte(…)`) : il
   figerait la première langue ; un `static var` calculé se relit à chaque affichage ;
4. plus de LITTÉRAUX AFFICHÉS hors d'une position traduite que le plafond — une phrase
   française passée en `String` à `Text(variable)` ne se traduit pas. Le plafond ne fait
   que descendre, jusqu'à 0 (`PLAFOND_LITTERAUX`) ; `--detail` les liste par dossier.

Une position traduite : le premier argument de `Text(`, `Button(`, `Label(`… (une
`LocalizedStringKey`), de `Langue.texte(` ou d'une `LocalizedStringResource`. Ne comptent
pas : les données simulées et les aperçus (le contenu d'une copropriété reste dans sa
langue), les identifiants, les noms de symboles, et une ligne marquée `// langue : <raison>`.
"""

from __future__ import annotations

import pathlib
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
    "CoproFirst/Donnees/ElementDuFil.swift":
        "le calendrier du fil (`Chronologie`) : la semaine de Paris, du lundi, quelle que soit la langue (#522)",
    "CoproFirst/Fonctions/Admin/Utilisateurs/EtatUtilisateursAdmin.swift":
        "l'ordre des comptes (`comparerParNom` du site, `localeCompare(…, 'fr')`) : le même dans les deux langues",
}

#: Les littéraux affichés hors d'une position traduite, au plus — il ne fait que DESCENDRE.
PLAFOND_LITTERAUX = 1449

#: Les fichiers de données simulées et d'aperçus : ce qu'une copropriété aurait saisi.
SIMULATION = re.compile(r"(Fixtures|Simule|Simulee|Apercus?|LancementSimule|ApercusDeSaisie)[^/]*\.swift$")

LOCALISANTS = re.compile(
    r"(?:\b(?:Text|Button|Label|Section|Toggle|Picker|TextField|SecureField|LabeledContent|Link|Menu|"
    r"ContentUnavailableView|ShareLink|Stepper|DatePicker|Tab|LocalizedStringResource|LocalizedStringKey)"
    r"|\.(?:navigationTitle|navigationSubtitle|alert|confirmationDialog|accessibilityLabel|accessibilityHint|"
    r"accessibilityValue|help|badge)|Langue\.texte)\s*\(\s*(?:\w+:\s*)?"
    # un ternaire de littéraux s'y traduit aussi : `Text(envoi ? "Envoi…" : "Envoyer")`
    r"(?:[^()\"\n]*\?\s*(?:\"[^\"\n]*\"\s*:\s*)?)?$"
    r"|\bprompt:\s*$|:\s*Localized(?:StringResource|StringKey)\??\s*=\s*$")

HORS_AFFICHAGE = re.compile(
    r"(accessibilityIdentifier|systemImage|systemName|Image|forKey|print|Logger|fatalError|assert|"
    r"precondition|verbatim|URL|named|NSPredicate|dateFormat|Regex|#Preview|bundle|forResource|"
    r"withExtension|identifier|suiteName|appendingPathComponent|appending|font|Font)\b[^\"]*$")

LOCALE_EN_DUR = re.compile(r'Locale\(identifier:\s*"(?!en_US_POSIX)[^"]+"\)')
RESOLU_GARDE = re.compile(r"\bstatic\s+let\s+\w+\s*(?::[^=]+)?=\s*[^\n]*\bLangue\.texte\(")
MARQUE = "// langue :"


def litteraux(source: str):
    """Chaque littéral de chaîne : (ligne, texte sans interpolation, code qui le précède).

    Ignore les commentaires ; lit `"…"`, `\"\"\"…\"\"\"` et les chaînes brutes `#"…"#` ;
    une interpolation `\\(…)` peut contenir ses propres littéraux, lus à leur tour."""
    i, n, ligne = 0, len(source), 1
    while i < n:
        c = source[i]
        if c == "\n":
            ligne += 1
            i += 1
        elif source.startswith("//", i):
            fin = source.find("\n", i)
            i = n if fin < 0 else fin
        elif source.startswith("/*", i):
            fin = source.find("*/", i)
            fin = n if fin < 0 else fin + 2
            ligne += source.count("\n", i, fin)
            i = fin
        elif c == '"' or (c == "#" and source.startswith('#"', i)):
            debut_ligne = ligne
            brut = c == "#"
            ouverture = '#"""' if source.startswith('#"""', i) else '"""' if source.startswith('"""', i) else (
                '#"' if brut else '"')
            fermeture = ouverture[1:] + "#" if brut else ouverture
            avant = source[max(0, i - 200):i]
            j, texte, profondeur = i + len(ouverture), [], 0
            while j < n and not source.startswith(fermeture, j):
                if not brut and source.startswith("\\(", j):
                    k, profondeur = j + 2, 1
                    while k < n and profondeur:
                        profondeur += {"(": 1, ")": -1}.get(source[k], 0)
                        k += 1
                    for interieur in litteraux(source[j + 2:k - 1]):
                        yield (debut_ligne + interieur[0] - 1, interieur[1], interieur[2])
                    texte.append(" ")
                    ligne += source.count("\n", j, k)
                    j = k
                    continue
                if not brut and source[j] == "\\":
                    texte.append(source[j:j + 2])
                    j += 2
                    continue
                if source[j] == "\n":
                    ligne += 1
                texte.append(source[j])
                j += 1
            yield (debut_ligne, "".join(texte), avant)
            i = j + len(fermeture)
        else:
            i += 1


def affiche(texte: str) -> bool:
    """Une phrase, un mot accentué ou un mot capitalisé pour un lecteur — pas un code, une
    clé, un chemin (`essentielle`, `profil.langue`, `bell.badge`)."""
    propre = texte.strip()
    if not re.search(r"[A-Za-zÀ-ÿ]{2}", propre) or re.fullmatch(r"[^\s]*_[^\s]*", propre):
        return False  # sans lettres, ou un code servi (`copropriétaire_résident`)
    return bool(re.search(r"\s|[À-ÿ]", propre) or re.fullmatch(r"[A-ZÀ-Ý][a-zà-ÿ]+[.!?…]?", propre))


def hors_position(source: str, chemin: str) -> list[tuple[int, str]]:
    lignes = source.split("\n")
    trouves = []
    for ligne, texte, avant in litteraux(source):
        code = avant.split("\n")[-1] if avant.split("\n")[-1].strip() else "\n".join(avant.split("\n")[-2:])
        if (not affiche(texte) or LOCALISANTS.search(avant) or HORS_AFFICHAGE.search(code)
                or MARQUE in lignes[ligne - 1] or re.search(r"\bcase\s*$", code)):
            continue
        trouves.append((ligne, texte.strip()[:60]))
    return trouves


def fichiers() -> list[pathlib.Path]:
    """Le code des apps (`portee.CODE`), hors du client d'API, qui n'affiche rien."""
    return portee.fichiers(RACINE, tuple(d for d in portee.CODE if not d.startswith("Paquets/")))


def verifier(detail: bool = False) -> list[str]:
    fautes, compte, par_dossier = [], 0, {}
    for fichier in fichiers():
        relatif = fichier.relative_to(RACINE).as_posix()
        source = fichier.read_text(encoding="utf-8")
        if relatif != PORTE:
            if LOCALE_EN_DUR.search(source) and relatif not in LOCALES_ADMISES:
                fautes.append(f"❌ {relatif} : locale écrite en dur — `Langue.courante.locale` (#540)")
            if "String(localized:" in source:
                fautes.append(f"❌ {relatif} : String(localized:) suit l'appareil — `Langue.texte(_:)` (#540)")
        for m in RESOLU_GARDE.finditer(source):
            fautes.append(f"❌ {relatif}:{source.count(chr(10), 0, m.start()) + 1} : texte résolu gardé dans un "
                          "`static let` — un `static var` calculé (#540)")
        if SIMULATION.search(relatif):
            continue
        trouves = hors_position(source, relatif)
        compte += len(trouves)
        if trouves:
            dossier = "/".join(relatif.split("/")[:3])
            par_dossier[dossier] = par_dossier.get(dossier, 0) + len(trouves)
            if detail:
                fautes.extend(f"   {relatif}:{ligne} « {texte} »" for ligne, texte in trouves)
    fautes += [f"❌ {f} : n'existe plus — retirer l'exception de LOCALES_ADMISES"
               for f in LOCALES_ADMISES if not (RACINE / f).exists()]
    if compte > PLAFOND_LITTERAUX:
        repartition = ", ".join(f"{d} {n}" for d, n in sorted(par_dossier.items(), key=lambda x: -x[1])[:6])
        fautes.append(f"❌ {compte} littéraux affichés hors d'une position traduite (plafond "
                      f"{PLAFOND_LITTERAUX}) : {repartition}… — `--detail` les liste")
    elif compte < PLAFOND_LITTERAUX:
        fautes.append(f"❌ {compte} littéraux affichés non traduits : descendre PLAFOND_LITTERAUX à {compte}")
    return fautes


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
    )
    trouves = [t for _, t in hors_position(source, "x.swift")]
    assert trouves == ["Mes lots", "Oui", "Non"], trouves
    assert RESOLU_GARDE.search('static let x: String = Langue.texte("A")')
    assert not RESOLU_GARDE.search('static var x: String { Langue.texte("A") }')
    assert LOCALE_EN_DUR.search('Locale(identifier: "fr_FR")') and not LOCALE_EN_DUR.search(
        'Locale(identifier: "en_US_POSIX")')


def main() -> int:
    autotest()
    detail = "--detail" in sys.argv
    fautes = verifier(detail)
    print("\n".join(fautes) or f"✅ langue : une porte (Langue.swift), aucune locale en dur, aucun texte résolu "
                                f"gardé, littéraux non traduits au plafond ({PLAFOND_LITTERAUX})")
    return 1 if any(f.startswith("❌") for f in fautes) else 0


if __name__ == "__main__":
    sys.exit(main())
