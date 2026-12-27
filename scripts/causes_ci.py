#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La CAUSE d'un rouge de la CI : le job, puis le test tombé, le contrôle nommé, ou l'étape (#841).

L'alerte (`signaler_rouge.py`) se tait `DELAI_HEURES` par cause, pas par ticket (standards/07 §3) :
le 26/12/2026, un signalement a tu douze heures un rouge qui n'avait rien à voir.

    python3 -I scripts/causes_ci.py noter panne | ecart <texte>   une étape dit ce qui l'arrête
    python3 -I scripts/causes_ci.py --autotest

- L'ÉTAPE se lit chez GitHub, par l'identifiant du job (`JOB_ID`, posé par l'action d'alerte) : aucun
  `id` à écrire dans les workflows. Sondes du 27/12/2026 (runs 52039322481, 52040819674) : l'étape tombée se lit
  pendant que le job tourne, parfois quelques secondes APRÈS sa chute — on relit, au plus `LECTURES`
  fois. Toujours rien : la cause est ILLISIBLE, et l'alerte parle ; jamais « rien n'est tombé ».
- Le TEST se lit dans `.build/Resultats*` (`tests-simulateur.sh`) : le résumé de la relance s'il
  existe, sinon celui du passage ; le dernier test commencé si xcodebuild s'est tu (#457). Au-delà de
  `NOMMES_MAX`, une seule cause : l'app entière est en cause, pas trente tests.
- Une étape qui joue plusieurs contrôles, ou qui lit un serveur distant, le NOTE (`noter`). Une panne
  distante est la même cause dans tous les jobs, sauf si l'étape a aussi trouvé un écart.

Ce qui est noté ou lu d'un test explique la PREMIÈRE étape tombée : celles d'après n'ont joué que sous
leur propre condition, et gardent leur cause. Un job qui alerte pour celui qu'il suit (`JUGE_ANNULE`
posé : « agir » de « Dépôt à jour ») lit d'abord les autres jobs de son run.

Règle reprise de coprofirst-site (`signaler-echec-ci.py`) ; rien n'en est recopié. Limite connue :
une étape neuve ou un lot renommé est une cause neuve, et parle une fois de plus.
"""

from __future__ import annotations

import hashlib
import json
import os
import pathlib
import subprocess
import sys
import time
from datetime import datetime, timedelta

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from bilan_tests_ui import DEBUT_TEST  # noqa: E402  (le même repère de début de test)

RACINE = pathlib.Path(__file__).resolve().parent.parent
PANNE = "panne d'un serveur distant"
#: Conclusion d'une étape tombée → ce qui s'ajoute à sa cause. `cancelled` : coupée par la limite du
#: job (#406), ou annulée à la main.
TOMBEES = {"failure": "", "timed_out": " (coupée)", "cancelled": " (coupée)"}
LECTURES, PAUSE = 6, 4
NOMMES_MAX = 20
#: Les auteurs que `gh` nomme pour le robot : celui d'un commentaire, celui d'un ticket (lus sur #776).
ROBOT = ("github-actions", "app/github-actions")


class CauseIllisible(Exception):
    """Ce qui est tombé ne se lit pas : l'alerte parle, et dit pourquoi."""


def bornees(causes: list[str], quoi: str) -> list[str]:
    """PURE : ces causes, ou une seule au-delà de `NOMMES_MAX`."""
    return causes if len(causes) <= NOMMES_MAX else [f"plus de {NOMMES_MAX} {quoi}"]


# ── L'étape ────────────────────────────────────────────────────────────────────────


def etapes_tombees(job: dict) -> list[str]:
    """PURE : « étape » ou « étape (coupée) », dans l'ordre du job ; à défaut, la chute du job seul."""
    lues = [e["name"] + TOMBEES[e["conclusion"]] for e in job.get("steps") or [] if e.get("conclusion") in TOMBEES]
    seul = job.get("conclusion")
    return lues or ([f"sans étape tombée ({seul})"] if seul in TOMBEES else [])


def lire_jobs(env: dict, gh, dort) -> list[tuple[str, list[str], bool]]:
    """(job, ses étapes tombées, est-ce le nôtre) ; `CauseIllisible` si rien de tombé ne se lit."""
    depot, numero = env.get("GITHUB_REPOSITORY", ""), env.get("JOB_ID", "")
    if not numero.isdigit():
        raise CauseIllisible("identifiant du job absent")
    try:
        suivis = []
        if "JUGE_ANNULE" in env:
            essai = f"{env.get('GITHUB_RUN_ID', '')}/attempts/{env.get('GITHUB_RUN_ATTEMPT', '1')}"
            jobs = json.loads(gh(["api", f"repos/{depot}/actions/runs/{essai}/jobs?per_page=100"]))["jobs"]
            suivis = [(j["name"], t, False) for j in jobs if str(j["id"]) != numero and (t := etapes_tombees(j))]
        for lecture in range(LECTURES):
            if lecture:
                dort(PAUSE)
            job = json.loads(gh(["api", f"repos/{depot}/actions/jobs/{numero}"]))
            if (tombees := etapes_tombees(job)) or suivis:
                return suivis + ([(job["name"], tombees, True)] if tombees else [])
    except (AttributeError, KeyError, TypeError, ValueError, OSError, subprocess.SubprocessError) as erreur:
        raise CauseIllisible(f"étapes du job illisibles ({type(erreur).__name__})") from erreur
    raise CauseIllisible(f"aucune étape tombée après {LECTURES} lectures")


# ── Le test, et ce qu'une étape a noté ─────────────────────────────────────────────


def tests_tombes(racine: pathlib.Path) -> list[str]:
    """Les tests en échec du passage de ce job, ou celui sur lequel xcodebuild s'est tu."""
    tombes: set[str] = set()
    for dossier in sorted((racine / ".build").glob("Resultats*")):
        coupe = dossier / "coupe"
        if coupe.exists():
            if coupe.read_text(encoding="utf-8").strip() == "silence":
                relance = dossier / "relance.log"
                journal = (relance if relance.exists() else dossier / "tests.log").read_text(encoding="utf-8", errors="replace")
                if debuts := list(DEBUT_TEST.finditer(journal)):
                    tombes.add("{cible}/{classe}/{methode}() muet".format(**debuts[-1].groupdict()))
            continue
        # Le résumé de la relance ne s'écrit que si elle sort en 0 ; rouge, elle a rejoué ceux du passage.
        resume = next((f for n in ("relance.json", "resume.json") if (f := dossier / n).exists()), dossier / "resume.json")
        if not resume.exists():
            continue  # rien n'a joué jusqu'au résumé (build, runner) : l'étape le dit
        try:
            lu = json.loads(resume.read_text(encoding="utf-8"))
            tombes |= {f"{t['targetName']}/{t['testIdentifierString']}" for t in lu["testFailures"]} if int(lu["failedTests"]) else set()
            if int(lu["failedTests"]) and not lu["testFailures"]:
                raise CauseIllisible(f"{resume.name} : {lu['failedTests']} test(s) tombé(s), aucun nommé")
        except (KeyError, TypeError, ValueError) as erreur:
            raise CauseIllisible(f"{resume.name} illisible ({type(erreur).__name__})") from erreur
    return bornees(sorted(tombes), "tests")


def carnet(env: dict) -> pathlib.Path | None:
    """Le fichier où les étapes d'UN job notent ce qui les arrête ; None hors de la CI."""
    return pathlib.Path(env["RUNNER_TEMP"]) / "causes-ci.jsonl" if env.get("RUNNER_TEMP") else None


def noter(env: dict, genre: str, texte: str = "") -> None:
    if fichier := carnet(env):
        with fichier.open("a", encoding="utf-8") as f:
            f.write(json.dumps({"genre": genre, "texte": " ".join(texte.split())}, ensure_ascii=False) + "\n")


def notees(env: dict) -> tuple[list[str], bool]:
    """(les écarts notés, une panne distante l'a été)."""
    fichier = carnet(env)
    if fichier is None or not fichier.exists():
        return [], False
    try:
        lues = [json.loads(ligne) for ligne in fichier.read_text(encoding="utf-8").splitlines()]
        ecarts = sorted({n["texte"] for n in lues if n["genre"] == "ecart"})
        return bornees(ecarts, "écarts"), any(n["genre"] == "panne" for n in lues)
    except (KeyError, TypeError, ValueError) as erreur:
        raise CauseIllisible(f"{fichier.name} illisible ({type(erreur).__name__})") from erreur


def causes(env: dict, gh, racine: pathlib.Path = RACINE, dort=time.sleep) -> list[str]:
    """Les causes de ce rouge, triées ; jamais une liste vide : `CauseIllisible` à la place."""
    trouvees: set[str] = set()
    for job, etapes, ici in lire_jobs(env, gh, dort):
        if ici:
            ecarts, panne = notees(env)
            if details := tests_tombes(racine) + ecarts:
                trouvees |= {f"{job} / {d}" for d in details}
            elif panne:
                trouvees.add(PANNE)
            etapes = etapes[1:] if details or panne else etapes
        trouvees |= {f"{job} / {e}" for e in etapes}
    return sorted(c.replace("`", "") for c in trouvees)


# ── La marque, dans le ticket ──────────────────────────────────────────────────────


def marque(cause: str) -> str:
    """Ce qui fait reconnaître une cause dans un signalement : une empreinte, que rien n'y casse."""
    return f"<!-- alerte-ci {hashlib.sha256(cause.encode()).hexdigest()[:16]} -->"


def deja_dites(tickets: list[dict], lesquelles: list[str], maintenant: datetime, delai: timedelta) -> list[str]:
    """PURE : celles que l'alerte a signalées depuis moins de `delai`. Seuls comptent SES écrits, à leur
    date : ni la dernière modification du ticket, ni un commentaire à la main, même recopié du sien."""
    recents = ""
    for ecrit in [e for t in tickets for e in (t, *(t.get("comments") or []))]:
        date = datetime.fromisoformat(ecrit.get("createdAt", "1970-01-01T00:00:00Z").replace("Z", "+00:00"))
        if (ecrit.get("author") or {}).get("login") in ROBOT and maintenant - date < delai:
            recents += ecrit.get("body", "")
    return [c for c in lesquelles if marque(c) in recents]


def main(argv: list[str]) -> int:
    if argv == ["--autotest"]:
        import causes_ci_autotest

        return causes_ci_autotest.autotest(sys.modules[__name__])
    if argv[:1] == ["noter"] and (argv[1:] == ["panne"] or (len(argv) == 3 and argv[1] == "ecart")):
        noter(dict(os.environ), *argv[1:])
        return 0
    print("usage : causes_ci.py noter panne | noter ecart <texte> | --autotest", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
