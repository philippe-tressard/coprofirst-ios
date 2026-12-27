#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'écran de l'iPhone pliable OUVERT, jugé avant chaque soumission (#852).

Jusqu'à la 1.4, le menu du Duo ouvert prenait une seconde colonne à côté de celle de l'heure, et
rien ne le disait : la CI n'a pas ce simulateur (iOS 27.1 au moins), `CarnetDuPliableUITests` s'y
saute, et un test sauté ne rougit rien. Il se joue donc ici, au poste, par
`avant_soumission.py` : sur l'« iPhone Duo » d'usine (un simulateur renommé ferait sauter les
tests), charnière OUVERTE : ce script ne l'ouvre pas, fermée la classe échoue en le disant. Pas de Duo, un
test sauté, un résumé illisible ou que ce passage n'a pas écrit : INCONNU, donc un refus.

Usage : python3 scripts/ecran_pliable.py [--autotest]
Sortie : 0 vert, 1 rouge, 2 INCONNU.
"""

from __future__ import annotations

import json
import os
import pathlib
import subprocess
import sys
import tempfile

RACINE = pathlib.Path(__file__).resolve().parents[1]
OK, ROUGE, INCONNU = "✅", "❌", "❓"
CLASSE = "CarnetDuPliableUITests"
NOM, TYPE = "iPhone Duo", "com.apple.CoreSimulator.SimDeviceType.iPhone-Duo"
RESUME = RACINE / ".build" / "Resultats" / "resume.json"
CAPTURES = RACINE / ".build" / "Soumission"


def dossier_des_captures() -> str:
    """`TEST_RUNNER_CAPTURES` : ABSOLU et créé d'avance. Le runner ne part pas du dépôt, et son écriture
    rate en silence : « .build/Soumission » n'a rien reçu jusqu'au 27/12/2026."""
    CAPTURES.mkdir(parents=True, exist_ok=True)
    return str(CAPTURES)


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
    return OK, f"{CLASSE} : {passes} joué(s), aucun sauté"


def avec_captures(verdict: tuple[str, str], dossier: pathlib.Path) -> tuple[str, str]:
    """Un vert dont aucune capture n'est écrite n'a rien à faire REGARDER : INCONNU."""
    if verdict[0] != OK:
        return verdict
    ecrites = len(list(dossier.glob("duo-*.png")))
    if not ecrites:
        return INCONNU, f"{verdict[1]}, mais aucune capture dans {dossier}"
    return OK, f"{verdict[1]} ; {ecrites} captures dans .build/Soumission, à REGARDER"


def passage(commande: list[str], chemin: pathlib.Path = RESUME, env: dict[str, str] | None = None) -> tuple[str, str]:
    """Joue `commande` et juge le résumé qu'ELLE a écrit : l'ancien s'efface d'abord, il serait cru."""
    try:
        chemin.unlink(missing_ok=True)
        fini = subprocess.run(commande, cwd=RACINE, check=False, capture_output=True, env=env)
    except OSError as erreur:
        return INCONNU, f"le passage n'a pas pu partir : {erreur}"
    try:
        resume = json.loads(chemin.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        resume = None
    return juger(fini.returncode, resume)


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
    dossier = dossier_des_captures()
    for ancienne in CAPTURES.glob("duo-*.png"):
        ancienne.unlink()
    return avec_captures(
        passage(["bash", "scripts/tests-simulateur.sh", f"-only-testing:CoproFirstUITests/{CLASSE}"],
                env={**os.environ, "DESTINATION": f"platform=iOS Simulator,id={udid}",
                     "TEST_RUNNER_CAPTURES": dossier}), CAPTURES)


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
    vert = json.dumps({"passedTests": 5, "skippedTests": 0})
    ecrit = "import pathlib, sys; pathlib.Path(sys.argv[1]).write_text(sys.argv[2])"
    with tempfile.TemporaryDirectory() as dossier:
        chemin = pathlib.Path(dossier) / "resume.json"
        for cas, commande, attendu in [
                ("résumé réécrit", [sys.executable, "-I", "-c", ecrit, str(chemin), vert], OK),
                ("ancien résumé vert, passage muet sorti en 0", [sys.executable, "-I", "-c", ""], INCONNU),
                ("commande introuvable", [str(chemin) + ".absente"], INCONNU)]:
            chemin.write_text(vert, encoding="utf-8")
            if (rendu := passage(commande, chemin))[0] != attendu:
                rate.append(f"{cas} : {attendu} attendu, {rendu}")
        for cas, attendu in [("vert sans capture", INCONNU), ("vert avec capture", OK)]:
            if (rendu := avec_captures((OK, "x"), pathlib.Path(dossier)))[0] != attendu:
                rate.append(f"{cas} : {attendu} attendu, {rendu}")
            pathlib.Path(dossier, "duo-x.png").touch()
        if avec_captures((ROUGE, "x"), pathlib.Path(dossier))[0] != ROUGE:
            rate.append("un rouge reste rouge, captures ou non")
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
