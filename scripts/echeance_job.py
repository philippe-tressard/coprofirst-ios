#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'échéance du job : un passage de tests se coupe AVANT que GitHub coupe le job (#523).

Le 06/12/2026 (run 47708027596, job iPad 146269458322, `timeout-minutes: 85`), un test commencé
à 44 min du début du job a atteint sa limite par test (`LIMITE_TEST`, 40 min) à 84 min 42 s ;
XCTest recueillait encore ses diagnostics quand GitHub a coupé le job, 36 s plus tard : ni
INCONNU, ni le test nommé au résumé. Une limite PAR TEST ne tient pas sous la limite du job un
test qui commence tard : c'est le passage entier qu'il faut borner, par ce qui reste du job.

    python3 -I scripts/echeance_job.py ecrire     # au début du job : ECHEANCE_JOB=<epoch>
    python3 -I scripts/echeance_job.py restant    # avant chaque xcodebuild : secondes permises
    python3 -I scripts/echeance_job.py verifier   # chaque job qui joue les tests a son échéance

`ecrire` (préparation commune des jobs macOS, `.github/actions/preparer-macos`) lit le
`timeout-minutes` du job dans son workflow — la seule source de la limite, jamais recopiée —
et écrit l'échéance pour `$GITHUB_ENV`. `restant` rend ce qui reste avant elle, moins `MARGE`
(le résumé, l'artefact du lot rouge, l'alerte de `signaler_rouge.py`, et les secondes du job
avant la préparation, qui l'écrit : 4 s mesurées) ; au poste, sans
échéance, un jour (`borne.py` l'exige). En CI sans échéance : INCONNU, jamais une borne d'un
jour qui laisserait GitHub couper sans un mot. `verifier` refuse un job de `ci.yml` qui joue
`tests-simulateur.sh` sans la préparation qui écrit l'échéance, ou avec une limite illisible.

Sortie : 0, 1 refus (`verifier`), 2 INCONNU. `--autotest` prouve la lecture et les refus.
"""

from __future__ import annotations

import os
import pathlib
import re
import sys
import time

RACINE = pathlib.Path(__file__).resolve().parent.parent
CI = ".github/workflows/ci.yml"
A_LA_DEMANDE = ".github/workflows/ci-a-la-demande.yml"
#: Un job qui appelle un workflow du dépôt (`workflow_call`).
APPELLE = re.compile(r"^    uses:[ \t]*\./(\.github/workflows/\S+\.yml)[ \t]*$", re.MULTILINE)
#: Après la coupure : le résumé du passage, l'artefact du lot rouge, l'alerte (19 s mesurées).
MARGE = 300
#: Au poste, sans échéance.
UN_JOUR = 86400
#: La limite d'un job qui n'en déclare pas (documentation de GitHub Actions).
DEFAUT_GITHUB = 360
PREPARATION = "uses: ./.github/actions/preparer-macos"
JOUE_LES_TESTS = "scripts/tests-simulateur.sh"


def jobs(workflow: str) -> dict[str, str]:
    """Le texte de chaque job de `jobs:`, par identifiant (indentation de deux espaces)."""
    bloc = re.search(r"^jobs:\n(.*)", workflow, re.MULTILINE | re.DOTALL)
    if not bloc:
        return {}
    morceaux = re.split(r"^  ([A-Za-z0-9_-]+):[ \t]*\n", bloc.group(1), flags=re.MULTILINE)
    return dict(zip(morceaux[1::2], morceaux[2::2]))


def limite_minutes(texte_job: str) -> int | None:
    """Le `timeout-minutes` du job (pas celui d'une étape, plus indentée) ; `None` s'il est illisible."""
    trouve = re.findall(r"^    timeout-minutes:[ \t]*(.+?)[ \t]*$", texte_job, re.MULTILINE)
    if not trouve:
        return DEFAUT_GITHUB
    return int(trouve[0]) if len(trouve) == 1 and trouve[0].isdigit() else None


def refus(workflow: str) -> list[str]:
    fautes = []
    for nom, texte in jobs(workflow).items():
        if JOUE_LES_TESTS not in texte:
            continue
        if PREPARATION not in texte:
            fautes.append(f"{nom} : joue {JOUE_LES_TESTS} sans {PREPARATION}, qui écrit l'échéance (#523)")
        limite = limite_minutes(texte)
        if limite is None or limite * 60 <= MARGE:
            fautes.append(f"{nom} : timeout-minutes illisible, ou pas plus long que la marge ({MARGE} s)")
    return fautes


def texte_du_job(chemin: str, job: str) -> str | None:
    """Le job dans son workflow, ou dans un workflow du dépôt que celui-ci appelle : dans un
    workflow appelé, `GITHUB_WORKFLOW_REF` nomme l'APPELANT, et `GITHUB_JOB` le job appelé (#826)."""
    lu = (RACINE / chemin).read_text(encoding="utf-8")
    for candidat in [lu, *((RACINE / c).read_text(encoding="utf-8") for c in APPELLE.findall(lu) if (RACINE / c).is_file())]:
        if (texte := jobs(candidat).get(job)) is not None:
            return texte
    return None


def ecrire(environnement: dict[str, str], maintenant: float) -> tuple[int, str]:
    job = environnement.get("GITHUB_JOB", "")
    ref = environnement.get("GITHUB_WORKFLOW_REF", "")
    chemin = re.search(r"(\.github/workflows/[^@]+)@", ref)
    if not job or not chemin or not (RACINE / chemin.group(1)).is_file():
        return 2, f"❓ INCONNU : job ou workflow illisible (GITHUB_JOB={job!r}, GITHUB_WORKFLOW_REF={ref!r})"
    texte = texte_du_job(chemin.group(1), job)
    limite = limite_minutes(texte) if texte is not None else None
    if limite is None:
        return 2, f"❓ INCONNU : timeout-minutes du job {job} illisible dans {chemin.group(1)}"
    return 0, f"ECHEANCE_JOB={int(maintenant) + limite * 60}"


def restant(environnement: dict[str, str], maintenant: float) -> tuple[int, str]:
    echeance = environnement.get("ECHEANCE_JOB", "")
    if not echeance:
        if environnement.get("GITHUB_ACTIONS") == "true":
            return 2, "❓ INCONNU : ECHEANCE_JOB absente en CI — la préparation du job ne l'a pas écrite (#523)"
        return 0, str(UN_JOUR)
    if not echeance.isdigit():
        return 2, f"❓ INCONNU : ECHEANCE_JOB illisible ({echeance!r})"
    marge = environnement.get("MARGE_JOB", str(MARGE))
    if not marge.isdigit():
        return 2, f"❓ INCONNU : MARGE_JOB illisible ({marge!r})"
    marge = int(marge)
    return 0, str(max(1, min(UN_JOUR, int(echeance) - int(maintenant) - marge)))


def autotest() -> bool:
    ci = (RACINE / CI).read_text(encoding="utf-8")
    sain = ("on: push\njobs:\n  a:\n    timeout-minutes: 85\n    steps:\n      - uses: ./.github/actions/preparer-macos\n"
            "      - run: bash scripts/tests-simulateur.sh\n        timeout-minutes: 3\n  b:\n    steps:\n      - run: ls\n")
    cas = [
        jobs(sain).keys() == {"a", "b"} and limite_minutes(jobs(sain)["a"]) == 85,
        limite_minutes(jobs(sain)["b"]) == DEFAUT_GITHUB,
        limite_minutes("    timeout-minutes: ${{ matrix.t }}\n") is None,
        not refus(sain),
        bool(refus(sain.replace("      - uses: ./.github/actions/preparer-macos\n", ""))),   # sans préparation
        bool(refus(sain.replace("timeout-minutes: 85", "timeout-minutes: 5"))),              # sous la marge
        not refus(ci) and limite_minutes(jobs(ci)["echantillons"]) is not None,
        restant({}, 0) == (0, str(UN_JOUR)),
        restant({"GITHUB_ACTIONS": "true"}, 0)[0] == 2,
        restant({"ECHEANCE_JOB": "x"}, 0)[0] == 2,
        restant({"ECHEANCE_JOB": "10000"}, 1000) == (0, str(10000 - 1000 - MARGE)),
        restant({"ECHEANCE_JOB": "1000"}, 1000) == (0, "1"),                                # échue : 1 s
        restant({"ECHEANCE_JOB": "1000", "MARGE_JOB": "x"}, 0)[0] == 2,
        ecrire({"GITHUB_JOB": "echantillons", "GITHUB_WORKFLOW_REF": f"o/d/{CI}@refs/heads/main"}, 100)
        == (0, f"ECHEANCE_JOB={100 + limite_minutes(jobs(ci)['echantillons']) * 60}"),
        ecrire({"GITHUB_JOB": "absent", "GITHUB_WORKFLOW_REF": f"o/d/{CI}@refs/heads/main"}, 0)[0] == 2,
        # ci.yml APPELÉ : GITHUB_WORKFLOW_REF nomme l'appelant, le job se lit dans l'appelé (#826).
        ecrire({"GITHUB_JOB": "echantillons", "GITHUB_WORKFLOW_REF": f"o/d/{A_LA_DEMANDE}@refs/heads/x"}, 100)
        == (0, f"ECHEANCE_JOB={100 + limite_minutes(jobs(ci)['echantillons']) * 60}"),
        ecrire({"GITHUB_JOB": "absent", "GITHUB_WORKFLOW_REF": f"o/d/{A_LA_DEMANDE}@refs/heads/x"}, 0)[0] == 2,
        ecrire({}, 0)[0] == 2,
    ]
    for numero, ok in enumerate(cas, 1):
        if not ok:
            print(f"❌ cas {numero}")
    return all(cas)


def main(argv: list[str]) -> int:
    if argv == ["--autotest"]:
        ok = autotest()
        print("✅ autotest de l'échéance du job" if ok else "❌ autotest de l'échéance du job en échec")
        return 0 if ok else 1
    if argv == ["verifier"]:
        fautes = refus((RACINE / CI).read_text(encoding="utf-8"))
        for faute in fautes:
            print(f"❌ {faute}")
        return 1 if fautes else 0
    if argv in (["ecrire"], ["restant"]):
        code, texte = (ecrire if argv[0] == "ecrire" else restant)(dict(os.environ), time.time())
        # `ecrire` va dans $GITHUB_ENV : son refus, à l'erreur ; `restant` est lu en entier par `lancer`.
        print(texte, file=sys.stderr if code and argv[0] == "ecrire" else sys.stdout)
        return code
    print("usage : echeance_job.py ecrire | restant | verifier | --autotest", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
