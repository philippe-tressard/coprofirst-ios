# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Un code servi que l'app ne connaît pas se dit par une phrase, jamais tel quel (#449).

Depuis #444, une valeur d'énumération qu'une installation plus récente ajoute se lit au
lieu de faire tomber la réponse ; une table de libellés qui la rendrait TELLE QUELLE
montrerait « en_revue » à un résident. La phrase de repli est écrite une fois,
`ReplisServis` (`CoproFirst/Commun/Texte/ReplisServis.swift`), à la règle de l'Android
(« État à voir sur le site », coprofirst-android#424).

Ce juge refuse, dans le code de l'app :

- `table[code] ?? code` — le code rendu par la table qui ne le connaît pas ;
- `.first { $0.code == code }?.libelle ?? code` — la même chose sur une liste ;
- `.brut(x)` hors d'une phrase de repli (`.brut(ReplisServis.…)`).

Restent permis les fichiers générés, la simulation (`Fixtures*`, `Apercu+*`,
`ServiceSimule*`), les tests, et les EXCEPTIONS ci-dessous, chacune avec sa raison.

Sortie : 0 conforme, 1 refus, 2 INCONNU. `--autotest` prouve que le juge refuse et laisse passer.
"""

from __future__ import annotations

import pathlib
import re
import sys
import tempfile

RACINE = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "scripts"))
import portee  # noqa: E402  (la liste des dossiers, #341)

FORMES = (
    re.compile(r"\[([\w.$]+)\]\s*\?\?\s*\1(?![\w.(\[])"),
    re.compile(r"\.first\s*\{\s*\$0\.code\s*==\s*([\w.$]+)\s*\}\?\.\w+\s*\?\?\s*\1(?![\w.(\[])"),
    re.compile(r"\.brut\((?!ReplisServis\.)"),
)
COMMENTAIRE = re.compile(r"^\s*//")
DISPENSES = (re.compile(r"/Genere/"), re.compile(r"/(?:Fixtures|Apercu\+|ServiceSimule)[^/]*\.swift$"))
#: (fichier, extrait) : un code LISIBLE par nature, ou une valeur de l'app, jamais servie.
EXCEPTIONS = {
    ("CoproFirst/Commun/Session/Fichiers.swift", "FichiersDuSite.familles[ext] ?? ext"):
        "l'extension d'un fichier (« PDF ») se lit telle quelle, comme sur le site",
    ("CoproFirst/Fonctions/Affaires/Nouvelle/FormeDeSaisie.swift", "TablesSaisie.libellesMode[rawValue] ?? rawValue"):
        "un mode de saisie de l'app (énumération locale), jamais servi",
    ("CoproFirst/Fonctions/Residence/ModelesResidence.swift", "libellesEquipements[$0] ?? $0"):
        "un équipement de la résidence : son code nomme son groupe au carnet, deux inconnus ne se "
        "confondent pas sous une même phrase",
    ("CoproFirst/Fonctions/Prestataires/PrestatairesView.swift", "?.libelle ?? code }"):
        "un équipement de la résidence, nommé par son code comme au carnet",
    ("CoproFirst/Commun/Composants/PastilleTeinte.swift", "static func brut("):
        "la déclaration de `.brut`",
}


def refus(chemin: str, texte: str) -> list[str]:
    if not chemin.endswith(".swift") or any(d.search(chemin) for d in DISPENSES):
        return []
    fautes = []
    for numero, ligne in enumerate(texte.splitlines(), 1):
        if COMMENTAIRE.match(ligne) or not any(f.search(ligne) for f in FORMES):
            continue
        if any(c == chemin and extrait in ligne for c, extrait in EXCEPTIONS):
            continue
        fautes.append(f"{chemin}:{numero} : code servi rendu tel quel — {ligne.strip()[:90]}")
    return fautes


def juger(racine: pathlib.Path) -> list[str]:
    fautes = []
    for f in portee.fichiers(racine, portee.CODE):
        fautes += refus(f.relative_to(racine).as_posix(), f.read_text(encoding="utf-8"))
    return fautes


def autotest() -> bool:
    cas = {
        ("CoproFirst/A.swift", "Text(Self.etats[demande.etat] ?? demande.etat)"): True,
        ("CoproFirst/A.swift", "table.first { $0.code == code }?.libelle ?? code"): True,
        ("CoproFirst/A.swift", "TablesAcces.statutsAcces[code] ?? .brut(code)"): True,
        ("CoproFirst/A.swift", "TablesAcces.statutsAcces[code] ?? .brut(ReplisServis.etat)"): False,
        ("CoproFirst/A.swift", "ReplisServis.libelle(code, dans: table, repli: ReplisServis.type)"): False,
        ("CoproFirst/A.swift", "table[code] ?? codeParDefaut"): False,
        ("CoproFirst/A.swift", "    // table[code] ?? code"): False,
        ("CoproFirst/M/Genere/T.swift", "t[c] ?? c"): False,
        ("CoproFirst/M/FixturesM.swift", "t[c] ?? c"): False,
        ("CoproFirst/Commun/Session/Fichiers.swift", 'return ext.isEmpty ? "F" : FichiersDuSite.familles[ext] ?? ext'): False,
    }
    ok = all(bool(refus(chemin, texte)) == attendu for (chemin, texte), attendu in cas.items())
    with tempfile.TemporaryDirectory() as d:
        (pathlib.Path(d) / "CoproFirst").mkdir()
        (pathlib.Path(d) / "CoproFirst" / "V.swift").write_text("let l = t[c] ?? c\n", encoding="utf-8")
        ok = ok and len(juger(pathlib.Path(d))) == 1
    return ok


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        if autotest():
            print("✅ autotest des replis")
            return 0
        print("❌ autotest des replis en échec")
        return 1
    if not (RACINE / "CoproFirst").is_dir():
        print("❓ CoproFirst/ introuvable : replis INCONNUS")
        return 2
    fautes = juger(RACINE)
    for faute in fautes:
        print(f"❌ {faute} → ReplisServis.libelle(_:dans:repli:) ou .brut(ReplisServis.…)")
    if fautes:
        return 1
    print("✅ aucun code servi rendu tel quel")
    return 0


if __name__ == "__main__":
    sys.exit(main())
