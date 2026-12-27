#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'équilibre des lots d'interface (#610) : leurs durées sur les dernières exécutions vertes.

Les lots de `ci.yml` se répartissent à la main sur la médiane de chaque classe, et la même
notion s'est défaite quatre fois (#243, #301, #492, #610) : une classe neuve tombe d'office au
dernier lot, une classe grossit, et rien ne le dit tant qu'un lot n'est pas coupé. Ce juge, joué
chaque jour par `.github/workflows/sante-main.yml`, lit la durée de l'étape de tests de chaque
lot (`Interface (n/N)`) sur les `FENETRE` dernières exécutions vertes de `ci.yml` sur `main` qui ont JOUÉ
l'interface — une fusion ne la rejoue pas quand sa PR l'a jugée verte sur le même arbre (#856) —, et
décide, sur une fonction pure :

- la médiane d'un lot au-delà de `PART_BUDGET` de `BUDGET_LOT` (lu dans `ci.yml`, jamais
  recopié), ou un écart de plus de `ECART_MAX` minutes entre la médiane la plus haute et la plus
  basse : ticket ouvert, ou tenu à jour ;
- sinon : le ticket ouvert se ferme ;
- moins de `MINIMUM` exécutions mesurées, un lot sans mesure, ou un budget illisible : INCONNU —
  rien ne se ferme. Sauf RODAGE (#781) : le nombre de lots vient de changer, et les mesures
  s'accumulent. Ni vert ni alerte, rien ne se ferme ; au-delà de `RODAGE_JOURS`, INCONNU de nouveau.

Usage :
  (pour chaque exécution : gh run view ID --json databaseId,headSha,createdAt,jobs) | jq -s . \\
      | equilibre_lots.py decider N_TICKET [--rapport FICHIER]   (sortie `cle=valeur`)
  gh issue list --label equilibre-lots --json number,title | equilibre_lots.py choisir
  equilibre_lots.py titre
  equilibre_lots.py --autotest
"""

from __future__ import annotations

import json
import os
import re
import statistics
import sys
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path

FENETRE = 10
MINIMUM = 6
PART_BUDGET = 0.8
ECART_MAX = 10.0
RODAGE_JOURS = 7
ETIQUETTE = "equilibre-lots"
TITRE = "ci : les lots de tests d'interface ne sont plus équilibrés"
JOB = re.compile(r"^Interface \((\d+)/(\d+)\)$")
ETAPE = "Tests d'interface au simulateur"
CI = Path(__file__).resolve().parent.parent / ".github" / "workflows" / "ci.yml"


@dataclass(frozen=True)
class Bilan:
    verdict: str  # vert | rouge | rodage | inconnu
    ticket: str  # ouvrir | mettre-a-jour | fermer | rien
    medianes: dict[int, float]
    maximums: dict[int, float]
    budget: int | None
    mesurees: int
    raison: str


def budget_lu(texte: str) -> int | None:
    trouve = re.findall(r"^\s*BUDGET_LOT:\s*(\d+)\s*$", texte, re.M)
    return int(trouve[0]) if len(trouve) == 1 else None


def minutes(etape: dict) -> float | None:
    try:
        debut = datetime.fromisoformat(etape["startedAt"].replace("Z", "+00:00"))
        fin = datetime.fromisoformat(etape["completedAt"].replace("Z", "+00:00"))
    except (KeyError, AttributeError, ValueError):
        return None
    return (fin - debut).total_seconds() / 60 if fin > debut else None


def durees(executions: list[dict]) -> tuple[dict[int, list[float]], int | None, dict | None]:
    """Les minutes de l'étape de tests par lot, le nombre de lots déclaré par les noms, et la première
    exécution de cette répartition — `None` si la fenêtre ne montre pas la précédente.

    Les exécutions vont de la plus récente à la plus ancienne : au premier changement du nombre de lots
    (six puis sept, #770), les plus anciennes ne se comparent plus et ne comptent pas."""
    par_lot: dict[int, list[float]] = {}
    total = premiere = None
    jouees = [e for e in executions if any(JOB.match(j.get("name", "")) and j.get("conclusion") == "success"
                                           for j in e.get("jobs", []))]
    for execution in jouees[:FENETRE]:
        for job in execution.get("jobs", []):
            nom = JOB.match(job.get("name", ""))
            if not nom or job.get("conclusion") != "success":
                continue
            total = total or int(nom.group(2))
            if int(nom.group(2)) != total:
                return par_lot, total, premiere
            premiere = execution
            etape = next((e for e in job.get("steps", []) if e.get("name", "").startswith(ETAPE)), None)
            duree = minutes(etape) if etape else None
            if duree is not None:
                par_lot.setdefault(int(nom.group(1)), []).append(duree)
    return par_lot, total, None


def en_rodage(premiere: dict | None, mesurees: int, maintenant: datetime) -> str | None:
    """La phrase du rodage, ou `None` : répartition pas neuve, trop vieille, ou date illisible."""
    try:
        debut = datetime.fromisoformat(premiere["createdAt"].replace("Z", "+00:00"))
        commit = premiere["headSha"][:8]
    except (TypeError, KeyError, AttributeError, ValueError):
        return None
    if maintenant - debut > timedelta(days=RODAGE_JOURS):
        return None
    return (f"rodage : {mesurees} mesure(s) sur {MINIMUM} depuis {commit} "
            f"(nouvelle répartition ; alerte après {RODAGE_JOURS} jours)")


def bilan(executions: list[dict], budget: int | None, ticket_ouvert: bool,
          maintenant: datetime | None = None) -> Bilan:
    par_lot, total, premiere = durees(executions)
    mesurees = min((len(v) for v in par_lot.values()), default=0)
    medianes = {lot: round(statistics.median(v), 1) for lot, v in sorted(par_lot.items())}
    maximums = {lot: round(max(v), 1) for lot, v in sorted(par_lot.items())}
    if budget is None:
        return Bilan("inconnu", "rien", medianes, maximums, budget, mesurees, "BUDGET_LOT illisible dans ci.yml")
    complets = total is not None and set(medianes) == set(range(1, total + 1))
    if complets and mesurees < MINIMUM:
        rodage = en_rodage(premiere, mesurees, maintenant or datetime.now(timezone.utc))
        if rodage:
            return Bilan("rodage", "rien", medianes, maximums, budget, mesurees, rodage)
    if not complets or mesurees < MINIMUM:
        raison = f"{mesurees} exécution(s) mesurée(s) pour le lot le moins vu, {MINIMUM} au moins"
        return Bilan("inconnu", "rien", medianes, maximums, budget, mesurees, raison)
    lourds = [lot for lot, m in medianes.items() if m > PART_BUDGET * budget]
    ecart = max(medianes.values()) - min(medianes.values())
    raisons = [f"lot {lot} : {medianes[lot]} min > {PART_BUDGET:.0%} de {budget}" for lot in lourds]
    if ecart > ECART_MAX:
        raisons.append(f"écart des médianes : {ecart:.1f} min > {ECART_MAX:.0f}")
    if raisons:
        return Bilan("rouge", "mettre-a-jour" if ticket_ouvert else "ouvrir", medianes, maximums, budget,
                     mesurees, " ; ".join(raisons))
    return Bilan("vert", "fermer" if ticket_ouvert else "rien", medianes, maximums, budget, mesurees,
                 f"écart des médianes : {ecart:.1f} min")


def rapport(b: Bilan) -> str:
    lignes = [f"Étape de tests de chaque lot d'interface, sur les {b.mesurees} dernière(s) exécution(s) "
              f"vertes de `ci.yml` sur `main` (budget {b.budget} min) — verdict : {b.verdict}.", "",
              f"{b.raison}.", "", "| Lot | Médiane (min) | Pire (min) |", "|---|---|---|"]
    lignes += [f"| {lot} | {b.medianes[lot]} | {b.maximums[lot]} |" for lot in b.medianes]
    lignes += ["", "Rééquilibrer les `LOT_` de `ci.yml` sur la médiane de chaque classe, lue dans les "
               "journaux de dix exécutions vertes, et redater le commentaire de répartition (#243, #610)."]
    return "\n".join(lignes) + "\n"


def choisir(tickets: list[dict]) -> str:
    return next((str(t["number"]) for t in tickets if t.get("title") == TITRE), "")


def autotest() -> bool:
    def execution(*durees_lots: float, conclusion: str = "success", jour: int = 13) -> dict:
        jobs = [{"name": f"Interface ({i}/{len(durees_lots)})", "conclusion": conclusion,
                 "steps": [{"name": f"{ETAPE}, sans build (lot {i})", "startedAt": "2026-12-13T10:00:00Z",
                            "completedAt": f"2026-12-13T10:{int(d):02d}:00Z"}]}
                for i, d in enumerate(durees_lots, 1)]
        return {"databaseId": 1, "headSha": f"{jour:02d}abcdef0123", "createdAt": f"2026-12-{jour:02d}T09:00:00Z",
                "jobs": jobs + [{"name": "Dépôt", "conclusion": "success", "steps": []}]}
    def le(jour: int) -> datetime:
        return datetime(2026, 12, jour, 12, tzinfo=timezone.utc)
    egal = [execution(30, 32, 31, 33, 30, 34)] * 10
    neuves = [execution(30, 31, 30, 31, 30, 31, 30, jour=j) for j in (19, 14)]
    cas = [
        (bilan(egal, 62, False), ("vert", "rien")),
        (bilan(egal, 62, True), ("vert", "fermer")),
        # Un lot de plus (#770) : les exécutions d'avant ne se mêlent pas aux nouvelles, ni pour juger
        # ni pour atteindre le minimum.
        (bilan([execution(30, 31, 30, 31, 30, 31, 30)] * 6 + [execution(9, 9, 9, 9, 9, 46)] * 4, 62, True),
         ("vert", "fermer")),
        # Une répartition neuve (#781) : rodage tant que sa PREMIÈRE exécution a 7 jours au plus, même si
        # la dernière est d'hier ; INCONNU au-delà, sans date, ou avec un lot sans mesure.
        (bilan(neuves + egal[:8], 62, True, le(20)), ("rodage", "rien")),
        (bilan(neuves + egal[:8], 62, True, le(21)), ("inconnu", "rien")),
        (bilan([{**e, "createdAt": None} for e in neuves] + egal[:8], 62, True, le(20)), ("inconnu", "rien")),
        (bilan([{**e, "jobs": e["jobs"][1:]} for e in neuves] + egal[:8], 62, True, le(20)), ("inconnu", "rien")),
        # Assez de mesures : le déséquilibre se dit, le rodage ne le couvre pas ; l'équilibre ferme.
        (bilan([execution(20, 31, 30, 31, 30, 31, 45, jour=14)] * 6 + egal[:4], 62, False, le(15)),
         ("rouge", "ouvrir")),
        (bilan([execution(30, 31, 30, 31, 30, 31, 30, jour=14)] * 6 + egal[:4], 62, True, le(15)),
         ("vert", "fermer")),
        (bilan([execution(22, 30, 38, 39, 26, 35)] * 10, 62, False), ("rouge", "ouvrir")),  # #610 : écart
        (bilan([execution(50, 50, 50, 50, 50, 51)] * 10, 62, True), ("rouge", "mettre-a-jour")),  # trop lourd
        (bilan(egal[:5], 62, True), ("inconnu", "rien")),                                     # trop peu
        (bilan(egal, None, True), ("inconnu", "rien")),                                       # budget illisible
        (bilan([execution(30, 32, 31, 33, 30, 34, conclusion="failure")] * 10, 62, True), ("inconnu", "rien")),
        (bilan(egal + [execution(10, 50, 10, 50, 10, 50)] * 5, 62, False), ("vert", "rien")),  # hors fenêtre
        # Dix fusions qui n'ont pas rejoué l'interface (#856) ne prennent la place d'aucune mesure.
        (bilan([execution(30, 32, 31, 33, 30, 34, conclusion="skipped")] * 10 + egal, 62, True), ("vert", "fermer")),
    ]
    ok = all((b.verdict, b.ticket) == attendu for b, attendu in cas)
    ok = ok and budget_lu("env:\n      BUDGET_LOT: 62\n") == 62 and budget_lu("BUDGET_LOT: 6\nBUDGET_LOT: 7") is None
    ok = ok and "rodage : 2 mesure(s) sur 6 depuis 14abcdef" in rapport(cas[3][0])
    ecarte = next(b for b, _ in cas if b.medianes.get(3) == 38.0)
    ok = ok and "| 3 | 38.0 | 38.0 |" in rapport(ecarte) and budget_lu(CI.read_text(encoding="utf-8")) is not None
    return ok and choisir([{"number": 5, "title": "autre"}, {"number": 9, "title": TITRE}]) == "9"


def main() -> int:
    args = sys.argv[1:]
    if args == ["--autotest"]:
        ok = autotest()
        print("✅ autotest de l'équilibre des lots" if ok else "❌ autotest de l'équilibre des lots en échec")
        return 0 if ok else 1
    if args == ["titre"]:
        print(TITRE)
        return 0
    if args == ["choisir"]:
        print(choisir(json.load(sys.stdin)))
        return 0
    if args[:1] == ["decider"] and len(args) in (2, 4) and (len(args) == 2 or args[2] == "--rapport"):
        try:
            executions = json.load(sys.stdin)
        except json.JSONDecodeError:
            executions = []
        b = bilan(executions if isinstance(executions, list) else [], budget_lu(CI.read_text(encoding="utf-8")),
                  bool(args[1]))
        if len(args) == 4:
            Path(args[3]).write_text(rapport(b), encoding="utf-8")
        print(f"verdict={b.verdict}\nticket={b.ticket}")
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
