#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Un appel au fil principal depuis ailleurs fait échouer la compilation (#893).

Le compilateur n'en fait qu'un avertissement (`#ActorIsolatedCall`, sur un `static` de vue), et
l'app s'arrête à l'exécution. Ni `-Werror ActorIsolatedCall` ni `-warnings-as-errors` ne le rendent
fatal (essayé sous Swift 6.4) : il se lit au journal du build, sur le Swift du dépôt hors des
dossiers `…Tests` (aucune liste : une cible neuve est lue d'office). Un build incrémental ne redit que ce qu'il recompile : la CI,
qui compile tout, juge. Seuls les APPELS (`#ActorIsolatedCall`), et les chemins sous la racine
résolue : une copie ouverte par un lien symbolique (`/tmp`) n'est pas lue.

Usage : avertissements_isolation.py <journal> [<résumé>]. Sortie : 0 aucun, 1 trouvé, 2 INCONNU
(journal illisible). `--autotest` prouve qu'il refuse.
"""

from __future__ import annotations

import pathlib
import re
import sys
import tempfile

RACINE = pathlib.Path(__file__).resolve().parents[1]
AVERTISSEMENT = re.compile(r"^(/[^:\n]+):(\d+):\d+: warning: (.*)$", re.MULTILINE)
ISOLATION = re.compile(r"#ActorIsolatedCall|actor-isolated .* in a synchronous (nonisolated|\S+-isolated) context")


def du_code(relatif: str) -> bool:
    """Ni un test, ni ce qui se télécharge ou se génère sous un dossier caché (`.build`)."""
    return not any(dossier.startswith(".") or dossier.endswith("Tests") for dossier in relatif.split("/")[:-1])


def trouves(journal: str, racine: pathlib.Path) -> list[str]:
    vus: dict[tuple[str, int], str] = {}
    for chemin, ligne, message in AVERTISSEMENT.findall(journal):
        if not ISOLATION.search(message) or not chemin.startswith(f"{racine}/"):
            continue
        relatif = chemin[len(f"{racine}/"):]
        if du_code(relatif):
            vus[(relatif, int(ligne))] = message
    return [f"{fichier}:{ligne} : {message}" for (fichier, ligne), message in sorted(vus.items())]


def juger(journal: pathlib.Path, resume: pathlib.Path | None, racine: pathlib.Path = RACINE) -> int:
    try:
        texte = journal.read_text(encoding="utf-8", errors="replace")
    except OSError as erreur:
        print(f"❓ INCONNU : journal du build illisible ({erreur})", file=sys.stderr)
        return 2
    lignes = trouves(texte, racine)
    if not lignes:
        return 0
    titre = "Isolation au fil principal (#893) : l'app s'arrêterait à l'exécution — `nonisolated`, ou hors de la vue"
    detail = "\n".join(f"- {ligne}" for ligne in lignes)
    print(f"❌ {titre}\n{detail}", file=sys.stderr)
    if resume:
        with resume.open("a", encoding="utf-8") as sortie:
            sortie.write(f"**{titre}**\n\n{detail}\n")
    return 1


def autotest() -> int:
    racine = pathlib.Path("/depot")
    appel = "call to main actor-isolated static method 'f()' in a synchronous nonisolated context"
    cas = {
        f"/depot/CoproFirst/A.swift:4:2: warning: {appel} [#ActorIsolatedCall]": 1,
        f"/depot/CoproFirstTV/A.swift:4:2: warning: {appel}": 1,
        "/depot/CoproFirstWatch/A.swift:4:2: warning: autre message [#ActorIsolatedCall]": 1,
        f"/depot/CoproFirstTests/A.swift:4:2: warning: {appel} [#ActorIsolatedCall]": 0,
        f"/depot/Paquets/ClientAPI/Tests/ClientAPITests/A.swift:4:2: warning: {appel}": 0,
        f"/depot/.build/checkouts/x/A.swift:4:2: warning: {appel} [#ActorIsolatedCall]": 0,
        "/depot/CoproFirst/A.swift:4:2: warning: variable 'x' was never used": 0,
    }
    rates = [ligne for ligne, attendu in cas.items() if len(trouves(ligne + "\n", racine)) != attendu]
    with tempfile.TemporaryDirectory() as dossier:
        journal = pathlib.Path(dossier, "j.log")
        journal.write_text(next(iter(cas)) + "\n", encoding="utf-8")
        resume = pathlib.Path(dossier, "r.md")
        if juger(journal, resume, racine) != 1 or "CoproFirst/A.swift:4" not in resume.read_text(encoding="utf-8"):
            rates.append("un avertissement ne fait pas échouer, ou ne se dit pas au résumé")
        if juger(pathlib.Path(dossier, "absent"), None, racine) != 2:
            rates.append("un journal absent n'est pas INCONNU")
    for rate in rates:
        print(f"❌ autotest : {rate}", file=sys.stderr)
    return 1 if rates else 0


if __name__ == "__main__":
    if sys.argv[1:] == ["--autotest"]:
        sys.exit(autotest())
    if len(sys.argv) not in (2, 3):
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(juger(pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]) if len(sys.argv) == 3 else None))
