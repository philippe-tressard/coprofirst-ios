#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'écran de l'iPhone pliable OUVERT, jugé avant chaque soumission (#852).

Jusqu'à la 1.4, le menu du Duo ouvert prenait une seconde colonne à côté de celle de l'heure, et
rien ne le disait : la CI n'a pas ce simulateur (iOS 27.1 au moins), `CarnetDuPliableUITests` s'y
saute, et un test sauté ne rougit rien. Il se joue donc ici, au poste, par
`avant_soumission.py` : sur l'« iPhone Duo » d'usine (un simulateur renommé ferait sauter les
tests), charnière OUVERTE. Pas de Duo, un test sauté, un résumé illisible : INCONNU, donc un refus.

Usage : python3 scripts/ecran_pliable.py [--autotest]
Sortie : 0 vert, 1 rouge, 2 INCONNU.
"""

from __future__ import annotations

import json
import os
import pathlib
import subprocess
import sys

RACINE = pathlib.Path(__file__).resolve().parents[1]
OK, ROUGE, INCONNU = "✅", "❌", "❓"
CLASSE = "CarnetDuPliableUITests"
NOM, TYPE = "iPhone Duo", "com.apple.CoreSimulator.SimDeviceType.iPhone-Duo"
RESUME = RACINE / ".build" / "Resultats" / "resume.json"


def pliable(liste: object) -> str | None:
    """L'udid de l'iPhone Duo d'usine dans `simctl list devices available -j`, sinon None."""
    try:
        trouves = [a["udid"] for appareils in liste["devices"].values() for a in appareils
                   if a.get("name") == NOM and a.get("deviceTypeIdentifier") == TYPE and a.get("isAvailable", True)]
    except (KeyError, TypeError, AttributeError):
        return None
    return min(trouves, default=None)


def juger(code: int, resume: object) -> tuple[str, str]:
    """Vert seulement si le passage est vert ET que chaque test a joué, sans un seul sauté."""
    if code != 0:
        return (INCONNU if code == 2 else ROUGE), f"{CLASSE} : sortie {code} (charnière ouverte ? .build/Resultats)"
    try:
        passes, sautes = int(resume["passedTests"]), int(resume["skippedTests"])
    except (KeyError, TypeError, ValueError):
        return INCONNU, "résumé du passage illisible"
    if sautes or not passes:
        return INCONNU, f"{CLASSE} : {passes} joué(s), {sautes} sauté(s) — un test sauté ne prouve rien"
    return OK, f"{CLASSE} : {passes} joué(s), aucun sauté ; captures dans .build/Soumission, à REGARDER"


def ecran_du_pliable() -> tuple[str, str]:
    """(état, ce qui se dit) : le menu du pliable ouvert, joué sur l'iPhone Duo."""
    if not (RACINE / "CoproFirstUITests" / f"{CLASSE}.swift").is_file():
        return INCONNU, f"{CLASSE} absent : rien ne juge l'écran du pliable"
    try:
        lue = subprocess.run(["xcrun", "simctl", "list", "devices", "available", "-j"], cwd=RACINE,
                             capture_output=True, text=True, check=False, timeout=600)
        udid = pliable(json.loads(lue.stdout))
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return INCONNU, "simctl ne liste pas les simulateurs"
    if not udid:
        return INCONNU, f"aucun simulateur « {NOM} » d'usine : en créer un (Xcode › Devices and Simulators)"
    fini = subprocess.run(
        ["bash", "scripts/tests-simulateur.sh", f"-only-testing:CoproFirstUITests/{CLASSE}"], cwd=RACINE, check=False,
        capture_output=True, env={**os.environ, "DESTINATION": f"platform=iOS Simulator,id={udid}",
                                  "TEST_RUNNER_CAPTURES": ".build/Soumission"})
    try:
        resume = json.loads(RESUME.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        resume = None
    return juger(fini.returncode, resume)


def autotest() -> int:
    """Chaque refus dans les deux sens : un contrôle qui ne refuse rien ne prouve rien."""
    def appareils(*lus: tuple[str, str, str]) -> dict:
        return {"devices": {"r": [{"name": n, "udid": u, "deviceTypeIdentifier": t} for n, u, t in lus]}}
    rate = [f"{cas} : {attendu} attendu, {pliable(cas)}" for cas, attendu in [
        (appareils(("Captures iPhone Duo", "A", TYPE), (NOM, "B", TYPE)), "B"),
        (appareils(("Captures iPhone Duo", "A", TYPE)), None),
        (appareils((NOM, "A", TYPE.replace("Duo", "18-Pro"))), None),
        ({"devices": {"r": [{"name": NOM, "udid": "A", "deviceTypeIdentifier": TYPE, "isAvailable": False}]}}, None),
        ({}, None), (None, None)] if pliable(cas) != attendu]
    rate += [f"{code} {resume} : {attendu} attendu" for code, resume, attendu in [
        (0, {"passedTests": 5, "skippedTests": 0}, OK), (0, {"passedTests": 4, "skippedTests": 1}, INCONNU),
        (0, {"passedTests": 0, "skippedTests": 5}, INCONNU), (0, {"passedTests": 5}, INCONNU), (0, None, INCONNU),
        (1, {"passedTests": 4, "skippedTests": 0}, ROUGE), (2, None, INCONNU)] if juger(code, resume)[0] != attendu]
    for r in rate:
        print(f"❌ autotest : {r}")
    print("✅ ecran_pliable : autotest" if not rate else f"── {len(rate)} cas en échec")
    return 1 if rate else 0


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        return autotest()
    if sys.argv[1:]:
        print(__doc__)
        return 2
    etat, dit = ecran_du_pliable()
    print(f"{etat} {dit}")
    return {OK: 0, ROUGE: 1}.get(etat, 2)


if __name__ == "__main__":
    sys.exit(main())
