#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le job « Dépôt » rejoué sur l'arbre FUSIONNÉ, à chaque poussée de `main` (#353).

`strict` reste désactivé (décision du 15/11/2026, socle `standards/09` §8 bis : la vitesse
entre les lots, la cohérence à la soumission) : une PR fusionne sur un « Dépôt » joué avant
que `main` bouge. Le 19/11/2026, #303, verte la veille, a porté `verifier-depot.sh` à 502
lignes une fois réunie à trois fusions du matin : `main` rouge neuf heures, et trois PR de
plus fusionnées dessus. Le « Dépôt » ne demande ni Xcode ni macOS (une minute sous Linux) :
`.github/workflows/depot-a-jour.yml` le rejoue, à chaque poussée de `main`, sur `main` et sur
chaque PR armée (fusion automatique, base `main`, même dépôt) réunie à `main`. Ce script est
sa décision, pure et testée :

- `main` verte, une PR dont l'arbre réuni rougit : sa fusion automatique se DÉSARME, avec un
  commentaire — sa session réunit `main`, corrige, et réarme ;
- `main` rouge ou INCONNUE : rien ne se désarme — toutes les PR réunies rougiraient, celle qui
  répare comprise ; le rouge de `main` ouvre son ticket par l'alerte commune de chaque job
  (`scripts/signaler_rouge.py`, #362) ;
- un INCONNU (réseau, outil) ou un conflit ne désarme rien (le conflit bloque déjà la fusion).

Les gestes sont ici aussi (#574). Le 12/12/2026, le premier désarmement réel a été refusé au
jeton (`disablePullRequestAutoMerge` : « Resource not accessible by integration ») : depuis
#353, le workflow n'avait jamais rien eu à désarmer, et la boucle, sous `bash -e`, s'arrêtait
au refus — sans commentaire, les PR suivantes sautées. `agir` désarme CHAQUE PR, la prévient
dans tous les cas — désarmée, ou toujours armée quand le geste échoue — et sort rouge si un
geste a échoué. `--verifier` tient le droit du job dans le workflow : sans `contents: write`,
GitHub refuse au jeton d'armer comme de désarmer.

Entrée (stdin, JSON) : {"main": code, "prs": [{"numero": N, "code": c}]}, codes de
`verifier-depot.sh` (0 vert, 1 rouge, 2 INCONNU) et « conflit ». Les verdicts sortent d'un job
qui exécute le code des PR : un numéro qui n'est pas un entier est écarté, jamais passé à `gh`.
Usage : depot_a_jour.py decider | agir < verdicts.json | --verifier | --autotest
"""

from __future__ import annotations

import json
import os
import pathlib
import re
import subprocess
import sys

WORKFLOW = pathlib.Path(__file__).resolve().parent.parent / ".github" / "workflows" / "depot-a-jour.yml"
#: Ce que le jeton du job « agir » doit pouvoir : désarmer (les deux), commenter, ouvrir le ticket.
DROITS = ("contents: write", "pull-requests: write", "issues: write")
GESTE = "depot_a_jour.py agir"
STDERR_MAX = 300


def numeros(verdicts: dict) -> list[int]:
    """PURE : les PR à désarmer. `main` rouge ou INCONNUE, un INCONNU, un conflit : aucune."""
    if str(verdicts.get("main")) != "0":
        return []
    prs = verdicts.get("prs", [])
    return [int(str(pr.get("numero"))) for pr in prs if isinstance(pr, dict)
            and str(pr.get("code")) == "1" and str(pr.get("numero")).isdecimal()]


def decider(verdicts: dict) -> list[str]:
    return [f"desarmer {n}" for n in numeros(verdicts)]


def gh(*args: str) -> tuple[int, str]:
    fait = subprocess.run(["gh", *args], capture_output=True, text=True, check=False)
    return fait.returncode, fait.stderr.strip()[:STDERR_MAX]


def agir(prs: list[int], env: dict, lancer=gh, dire=print) -> int:
    """Désarme et prévient chaque PR ; 1 dès qu'un geste a échoué, après les avoir TOUS tentés."""
    depot, sha = env.get("GITHUB_REPOSITORY", ""), env.get("GITHUB_SHA", "")
    run = f"{env.get('GITHUB_SERVER_URL', '')}/{depot}/actions/runs/{env.get('GITHUB_RUN_ID', '')}"
    echec = 0
    for n in prs:
        code, erreur = lancer("pr", "merge", str(n), "--repo", depot, "--disable-auto")
        suite = ("fusion automatique désarmée. Réunir `main`, corriger, puis réarmer (#353)." if code == 0 else
                 "le désarmement a ÉCHOUÉ, la fusion automatique est TOUJOURS ARMÉE : la désarmer à la main "
                 f"(`gh pr merge {n} --disable-auto`), réunir `main`, corriger, puis réarmer (#353, #574).\n\n"
                 f"```text\n{erreur}\n```")
        dit, _ = lancer("pr", "comment", str(n), "--repo", depot, "--body",
                        f"⛔ Réunie à `main` ({sha}), cette PR rend le job « Dépôt » rouge ({run}) : {suite}")
        dire(f"#{n} : {'désarmée' if code == 0 else 'TOUJOURS ARMÉE — ' + erreur}"
              f"{'' if dit == 0 else ' ; commentaire refusé'}")
        echec |= int(code != 0 or dit != 0)
    return echec


def ecarts(workflow: str) -> list[str]:
    """Le job qui désarme : ses droits, et le geste passé par `agir` (jamais une boucle en ligne)."""
    job = re.search(r"(?ms)^  agir:\n(.*?)(?=^  \S|\Z)", workflow)
    if not job:
        return ["le job « agir » est introuvable"]
    droits = re.search(r"(?ms)^    permissions:\n((?:      .*\n)+)", job.group(1))
    tenus = [ligne.strip() for ligne in (droits.group(1).splitlines() if droits else [])]
    manque = [f"le job « agir » n'a pas le droit `{d}`" for d in DROITS if d not in tenus]
    if GESTE not in job.group(1) or "--disable-auto" in job.group(1):
        manque.append(f"le job « agir » ne passe pas par `{GESTE}` : un refus du jeton y arrêterait la boucle")
    return manque


def autotest() -> bool:
    cas = [
        ({"main": 0, "prs": []}, []),
        ({"main": 0, "prs": [{"numero": 7, "code": 1}, {"numero": 8, "code": 0}]}, ["desarmer 7"]),
        ({"main": 0, "prs": [{"numero": 7, "code": 2}, {"numero": 8, "code": "conflit"}]}, []),  # INCONNU, conflit
        ({"main": 1, "prs": [{"numero": 7, "code": 1}]}, []),        # main rouge : la réparation passe
        ({"main": 2, "prs": [{"numero": 7, "code": 1}]}, []),        # main INCONNUE : rien
        ({}, []),                                                     # rien de lu
        ({"main": 0, "prs": [{"numero": "--admin", "code": 1}, {"numero": "9", "code": "1"}, 4]}, ["desarmer 9"]),
    ]
    ok = all(decider(entree) == attendu for entree, attendu in cas)

    # Les gestes : un refus du jeton sur la première PR ne tait ni son commentaire ni la suivante.
    env = {"GITHUB_REPOSITORY": "o/d", "GITHUB_SHA": "abc", "GITHUB_SERVER_URL": "https://h", "GITHUB_RUN_ID": "1"}

    def joueur(refus: set[tuple[str, str]], journal: list[tuple[str, ...]]):
        def lancer(*args: str) -> tuple[int, str]:
            journal.append(args)
            return (1, "Resource not accessible by integration") if (args[1], args[2]) in refus else (0, "")
        return lancer

    for refus, attendu, dit in (
        (set(), 0, "fusion automatique désarmée"),
        ({("merge", "7")}, 1, "TOUJOURS ARMÉE"),
        ({("comment", "7")}, 1, "fusion automatique désarmée"),
    ):
        journal: list[tuple[str, ...]] = []
        ok &= agir([7, 8], env, joueur(refus, journal), lambda _: None) == attendu
        ok &= [a[1:3] for a in journal] == [("merge", "7"), ("comment", "7"), ("merge", "8"), ("comment", "8")]
        ok &= dit in journal[1][-1] and "https://h/o/d/actions/runs/1" in journal[1][-1]
        ok &= "fusion automatique désarmée" in journal[3][-1] and "ÉCHOUÉ" not in journal[3][-1]
    journal = []
    ok &= agir([], env, joueur(set(), journal)) == 0 and not journal

    # Le workflow : chaque droit retiré, la boucle en ligne revenue, le job disparu — un écart chacun.
    sain = ("jobs:\n  juger:\n    permissions:\n      contents: read\n  agir:\n    permissions:\n"
            + "".join(f"      {d}\n" for d in DROITS) + f"    steps:\n      - run: python3 -I scripts/{GESTE}\n")
    ok &= ecarts(sain) == []
    ok &= all(len(ecarts(sain.replace(f"      {d}\n", ""))) == 1 for d in DROITS)
    ok &= len(ecarts(sain.replace("contents: write", "contents: read"))) == 1
    ok &= len(ecarts(sain.replace(f"python3 -I scripts/{GESTE}", 'gh pr merge "$n" --disable-auto'))) == 1
    ok &= len(ecarts(sain + '      - run: gh pr merge "$n" --disable-auto\n')) == 1
    ok &= len(ecarts(sain.replace("  agir:", "  autre:"))) == 1
    return ok


def main() -> int:
    args = sys.argv[1:]
    if args == ["--autotest"]:
        ok = autotest()
        print("✅ autotest du Dépôt à jour" if ok else "❌ autotest du Dépôt à jour en échec")
        return 0 if ok else 1
    if args == ["--verifier"]:
        try:
            trouves = ecarts(WORKFLOW.read_text(encoding="utf-8"))
        except OSError as erreur:
            print(f"❓ INCONNU : {WORKFLOW.name} illisible ({erreur})")
            return 2
        for ecart in trouves:
            print(f"❌ {WORKFLOW.name} : {ecart} (#574)")
        return 1 if trouves else 0
    if args in (["decider"], ["agir"]):
        try:
            verdicts = json.load(sys.stdin)
        except json.JSONDecodeError:
            verdicts = {}
        if not isinstance(verdicts, dict):
            verdicts = {}
        if args == ["agir"]:
            return agir(numeros(verdicts), dict(os.environ))
        print("\n".join(decider(verdicts)))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
