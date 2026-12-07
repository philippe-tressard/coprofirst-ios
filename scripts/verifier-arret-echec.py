#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Un test d'interface s'arrête à son PREMIER échec, posé en un seul lieu (#523).

Le 06/12/2026 (run 47708027596, job iPad 146269458322), un toucher perdu à l'ouverture du
sondage a laissé `SondageUITests` sans `continueAfterFailure = false` : chaque assertion
suivante a attendu à son tour, 40 min, jusqu'à la limite par test — et GitHub a coupé le job
36 s plus tard, sans un mot. 25 classes sur 38 ne le posaient pas ; les 13 autres le
recopiaient chacune dans leur `setUp`.

Le principal des paquets de tests d'interface (`EmpreinteDesTests`, `NSPrincipalClass` de
project.yml, que `empreinte_tests.py verifier-projet` exige de chaque paquet) observe chaque
test et le pose avant son `setUp` : toute classe, présente ou à venir, sur l'iPhone, l'Apple TV
et la montre. `ArretAuPremierEchecUITests` prouve qu'il est en vigueur dans le corps d'un test.

Ce juge refuse :
  1. un principal qui ne s'enregistre plus comme observateur, ou ne pose plus le drapeau ;
  2. une écriture de `continueAfterFailure` ailleurs, dans les dossiers de tests d'interface
     de `portee.TESTS` : une recopie (le lieu unique suffit) ou un `= true` qui le défait ;
  3. une exception déclarée (`EXCEPTIONS`) qui ne sert plus.

Sortie : 0 conforme, 1 refus. `--autotest` prouve qu'il refuse et laisse passer.
"""

from __future__ import annotations

import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import portee  # noqa: E402  (la liste des dossiers, #341)

RACINE = pathlib.Path(__file__).resolve().parent.parent
PRINCIPAL = "CoproFirstUITests/EmpreinteDesTests.swift"

#: fichier relatif à la racine → la raison, datée. Une exception sans écriture est refusée.
EXCEPTIONS: dict[str, str] = {}

ECRITURE = re.compile(r"\bcontinueAfterFailure\s*=")
OBSERVATEUR = re.compile(r"XCTestObservationCenter\.shared\.addTestObserver\(\s*self\s*\)")
POSE = re.compile(r"func\s+testCaseWillStart\([^)]*\)\s*\{[^}]*\.continueAfterFailure\s*=\s*false", re.DOTALL)


def dossiers_interface() -> tuple[str, ...]:
    return tuple(d for d in portee.TESTS if d.endswith("UITests"))


def refus(principal: str, fichiers: dict[str, str]) -> list[str]:
    fautes = []
    if not OBSERVATEUR.search(principal):
        fautes.append(f"{PRINCIPAL} : le principal ne s'enregistre plus comme observateur des tests")
    if not POSE.search(principal):
        fautes.append(f"{PRINCIPAL} : testCaseWillStart ne pose plus continueAfterFailure = false")
    ecrivent = {chemin for chemin, texte in fichiers.items() if chemin != PRINCIPAL and ECRITURE.search(texte)}
    fautes += [f"{chemin}:{numero} : continueAfterFailure écrit hors du principal ({PRINCIPAL}, #523)"
               for chemin in sorted(ecrivent - set(EXCEPTIONS))
               for numero, ligne in enumerate(fichiers[chemin].splitlines(), 1) if ECRITURE.search(ligne)]
    fautes += [f"exception {chemin} : n'écrit plus continueAfterFailure — la retirer"
               for chemin in sorted(set(EXCEPTIONS) - ecrivent)]
    return fautes


def autotest() -> bool:
    sain = ("XCTestObservationCenter.shared.addTestObserver(self)\n"
            "func testCaseWillStart(_ testCase: XCTestCase) {\n    testCase.continueAfterFailure = false\n}\n")
    classe = "final class AUITests: XCTestCase {\n    func testA() {}\n}\n"
    recopie = "override func setUp() {\n    continueAfterFailure = false\n}\n"
    cas = [
        (refus(sain, {PRINCIPAL: sain, "CoproFirstUITests/AUITests.swift": classe}), False),
        (refus(sain, {"CoproFirstUITests/AUITests.swift": recopie}), True),                     # recopie
        (refus(sain, {"CoproFirstTVUITests/B.swift": "self.continueAfterFailure = true"}), True),  # défait
        (refus(sain.replace("addTestObserver(self)", "addTestObserver(autre)"), {}), True),
        (refus(sain.replace("= false", "= true"), {}), True),
        (refus("", {}), True),
    ]
    ok = all(bool(fautes) == attendu for fautes, attendu in cas)
    EXCEPTIONS["CoproFirstUITests/X.swift"] = "essai"
    try:
        ok = ok and not refus(sain, {"CoproFirstUITests/X.swift": recopie})                    # déclarée
        ok = ok and bool(refus(sain, {"CoproFirstUITests/X.swift": classe}))                   # sans objet
    finally:
        del EXCEPTIONS["CoproFirstUITests/X.swift"]
    return ok and "CoproFirstWatchUITests" in dossiers_interface() and "CoproFirstTests" not in dossiers_interface()


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        ok = autotest()
        print("✅ autotest de l'arrêt au premier échec" if ok else "❌ autotest de l'arrêt au premier échec en échec")
        return 0 if ok else 1
    fichiers = {f.relative_to(RACINE).as_posix(): f.read_text(encoding="utf-8")
                for f in portee.fichiers(RACINE, dossiers_interface())}
    if PRINCIPAL not in fichiers:
        print(f"❓ INCONNU : {PRINCIPAL} introuvable")
        return 2
    fautes = refus(fichiers[PRINCIPAL], fichiers)
    for faute in fautes:
        print(f"❌ {faute}")
    if fautes:
        return 1
    print(f"✅ arrêt au premier échec : posé par le principal, {len(fichiers)} fichiers de tests d'interface sans recopie")
    return 0


if __name__ == "__main__":
    sys.exit(main())
