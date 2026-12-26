#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Un rouge de `main` ou d'un passage planifié ouvre un ticket « CI rouge : <workflow> » (#362).

Socle `standards/07` §1 bis : le courriel de GitHub n'est pas un destinataire — il n'avait rien
fait voir en sept jours de rouge sur le site (23 au 30/10/2026) ; ici, `main` est restée rouge
neuf heures le 19/11 (#353). Le pas est le DERNIER de chaque job, `if: failure() || cancelled()`,
et il passe par l'action du dépôt, écrite une fois (`.github/actions/alerte-rouge`, #611) :

    - if: failure() || cancelled()
      uses: ./.github/actions/alerte-rouge

L'action porte le jeton et la commande ; un `env:` du pas (`JUGE_ANNULE`) lui parvient. Le pas
recopié en ligne (`run: python3 -I scripts/signaler_rouge.py --signaler`) est refusé : quatorze
copies en cinq workflows jusqu'au 16/12/2026.

Quand : un passage planifié, ou une poussée ou un lancement à la main sur `main` — jamais une
PR ni une autre branche : son auteur voit le rouge là où il travaille. Un ticket ouvert par
workflow, reconnu à son titre exact ; un échec suivant le complète, au plus une fois toutes les
`DELAI_HEURES` (standards/07 §3). Il se ferme à la main, avec le passage vert qui le prouve.

Un job coupé par son `timeout-minutes` finit `cancelled`, pas `failure` : sous `if: failure()`
seul, l'alerte était sautée, et la montre coupée sur main le 25/11/2026 n'a ouvert aucun ticket
(#406). Les pas `cancelled()` jouent encore après la coupure (sonde de #406). Une PR annulée par
sa tête suivante joue l'alerte, qui n'y signale rien ; un job en attente évincé ne joue aucun
pas. Seul un workflow qui annule ses exécutions en cours sur `main` (`cancel-in-progress: true`
littéral, « Dépôt à jour ») garde `failure()` seul : chez lui, une annulation est la règle.

`--verifier` (lancé par `scripts/verifier-ci.py`) refuse un job sans ce pas en dernier, une
coupure muette, et un workflow sans `issues: write`. Un job qui ouvre déjà SON ticket (`gh issue create` : la
concordance, la santé de main) tait l'alerte quand ce pas a réussi — `steps.<id>.outcome !=
'success'` dans sa condition, `<id>` un pas du job : sinon un même rouge fait deux tickets
(#395, doublon de #380 le 25/11/2026). Une seule dispense, déclarée (`DISPENSES`) : un job qui exécute
le code d'une PR au jeton en lecture seule — son rouge est signalé par le job qui le suit.

Une annulation que le dépôt n'a pas demandée ouvre donc un ticket, elle aussi : le lot 1 de main
annulé le 30/11/2026, cause non identifiée (#476). Ce jour-là l'alerte a échoué à son tour,
sans dire pourquoi ; depuis, l'erreur standard d'un `gh` en échec est reprise au message (`motif`).

« Dépôt à jour » annule par dessein le passage de la poussée précédente (`cancel-in-progress`) :
le suivant juge un `main` qui la contient. Son job « agir » passe alors `JUGE_ANNULE=true` ; si un
run PLUS RÉCENT du même workflow existe sur `main`, l'annulation est ce remplacement, et rien ne
se signale — deux faux tickets le 01/12/2026 (#488, #496 ; #497). Sans run plus récent (une
annulation que le dépôt n'a pas demandée, #476), ou si la question échoue, l'alerte part.

Le même silence vaut pour un job arrêté parce qu'on a annulé son run (`ETAT_JOB=cancelled`, posé par
l'action), quand un run plus récent le remplace : le 26/12/2026, une exécution périmée de main, annulée
à la main (51933642340), avait complété #776, et ce faux signalement a TU douze heures durant un vrai
rouge de la suivante (`DELAI_HEURES`). Une coupure par `timeout-minutes` finit `cancelled` elle aussi et
se signale toujours : elle se reconnaît à l'échéance du job (`ECHEANCE_JOB`, `echeance_job.py`). Sans
échéance lisible (les jobs sans la préparation macOS), l'alerte part.

Sortie : 0 signalé ou rien à signaler, 1 envoi impossible ou écart. `--autotest`.
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import pathlib
import re
import subprocess
import sys
import time
from datetime import datetime, timedelta, timezone

RACINE = pathlib.Path(__file__).resolve().parent.parent
WORKFLOWS = RACINE / ".github" / "workflows"
PAS = "python3 -I scripts/signaler_rouge.py --signaler"
#: Le pas d'alerte de chaque job, et l'action qui le porte, écrite une fois (#611).
ACTION = "uses: ./.github/actions/alerte-rouge"
FICHIER_ACTION = RACINE / ".github" / "actions" / "alerte-rouge" / "action.yml"
#: Un workflow qui annule ses exécutions en cours, `main` comprise : l'annulation y est la règle.
ANNULE_EN_COURS = re.compile(r"^  cancel-in-progress: true\s*$", re.M)
#: La condition qui tait l'alerte quand le job a ouvert son propre ticket.
TAIRE = re.compile(r"steps\.([A-Za-z0-9_-]+)\.outcome != 'success'")
ETIQUETTE = "priorité haute"
DELAI_HEURES = 12
#: Ce que `gh` a écrit sur son erreur standard, repris au message : au plus tant de caractères.
STDERR_MAX = 300
#: Un job arrêté à moins de tant de secondes de son échéance l'a atteinte : l'échéance s'écrit quelques
#: secondes APRÈS le début du job, et GitHub coupe donc avant elle.
MARGE_ECHEANCE = 120
#: (workflow, job) → raison. Une dispense sans objet échoue.
DISPENSES = {
    ("ci.yml", "ios"): "l'agrégat requis ne tourne que sur les PR (`if: … pull_request`) : un rouge de PR se voit "
                       "sur la PR, et chaque job de main a sa propre alerte",
    ("ci-a-la-demande.yml", "complete"): "appelle `ci.yml`, dont chaque job porte sa propre alerte ; un job appelant "
                                         "n'a pas de pas (#826)",
    ("depot-a-jour.yml", "juger"): "exécute le code des PR au jeton en lecture seule : sans droit d'écrire "
                                   "un ticket, son rouge est signalé par « agir », qui le suit toujours",
}


def titre(workflow: str) -> str:
    return f"CI rouge : {workflow}"


def decider(evenement: str, ref: str, workflow: str, ouverts: list[dict], maintenant: datetime) -> tuple[str, str]:
    """PURE : ("rien", raison) | ("creer", titre) | ("commenter", numéro)."""
    if evenement != "schedule" and not (evenement in ("push", "workflow_dispatch") and ref == "refs/heads/main"):
        return "rien", f"{evenement} sur {ref} : le rouge se voit là où l'on travaille"
    for ticket in ouverts:
        if ticket.get("title") == titre(workflow):
            vu = datetime.fromisoformat(ticket.get("updatedAt", "1970-01-01T00:00:00Z").replace("Z", "+00:00"))
            if maintenant - vu < timedelta(hours=DELAI_HEURES):
                return "rien", f"déjà signalé au ticket #{ticket['number']} il y a moins de {DELAI_HEURES} h"
            return "commenter", str(ticket["number"])
    return "creer", titre(workflow)


def corps(env: dict) -> str:
    adresse = f"{env.get('GITHUB_SERVER_URL', 'https://github.com')}/{env.get('GITHUB_REPOSITORY', '?')}"
    return (f"❌ « {env.get('GITHUB_WORKFLOW', '?')} », job `{env.get('GITHUB_JOB', '?')}`, rouge "
            f"ou coupé par sa limite de durée ({env.get('GITHUB_EVENT_NAME', '?')}, commit {env.get('GITHUB_SHA', '?')[:7]}) : "
            f"{adresse}/actions/runs/{env.get('GITHUB_RUN_ID', '?')}\n\nUn main rouge passe avant tout autre "
            "lot (standards/09 §8 bis). Le même test sur main avant de parler d'instabilité. Signalé par "
            "`scripts/signaler_rouge.py` (#362) ; fermer au passage vert qui le prouve.")


def motif(erreur: Exception) -> str:
    """L'erreur en UNE ligne ; pour un `gh` en échec, ce qu'il a écrit sur son erreur standard.

    Sans lui, « returned non-zero exit status 1 » seul : délai réseau, 5xx ou jeton refusé, on ne
    le savait pas (main 738b359, le 30/11/2026, #476). Une ligne, tronquée : l'annotation
    `::error::` s'arrête au premier saut, et la suite se lirait comme une commande de workflow.
    """
    texte = str(erreur)
    if isinstance(erreur, subprocess.CalledProcessError):
        dit = " ".join(str(erreur.stderr or "").split())
        dit = dit[:STDERR_MAX] + "…" if len(dit) > STDERR_MAX else dit
        texte += f" — gh : {dit}" if dit else " — gh n'a rien écrit sur son erreur standard"
    return " ".join(texte.split())


def remplacant(run: str, runs: list[dict]) -> int | None:
    """PURE : le premier run de la liste plus récent que `run` (celui qui le remplace) ; sinon None."""
    try:
        plus_recents = [r["id"] for r in runs if int(r["id"]) > int(run)]
    except (KeyError, TypeError, ValueError):
        return None
    return min(plus_recents) if plus_recents else None


def est_annule(env: dict, maintenant: float) -> bool:
    """PURE : ce job, ou le juge qu'il suit (#497), a-t-il été ANNULÉ — et non coupé par sa limite (#406) ?"""
    if env.get("JUGE_ANNULE") == "true":
        return True
    echeance = env.get("ECHEANCE_JOB", "")
    return env.get("ETAT_JOB") == "cancelled" and echeance.isdigit() and maintenant < int(echeance) - MARGE_ECHEANCE


def remplace(env: dict, gh) -> int | None:
    """Le run plus récent du même workflow sur `main` qui remplace celui-ci, quand il a été annulé
    (`est_annule`) ; None sinon, et None si la question échoue (l'alerte part). Hors de `main`, rien ne
    se signale : aucune question."""
    if env.get("GITHUB_REF") != "refs/heads/main" or not est_annule(env, time.time()):
        return None
    depot, run = env.get("GITHUB_REPOSITORY", ""), env.get("GITHUB_RUN_ID", "")
    try:
        lu = json.loads(gh(["api", f"repos/{depot}/actions/runs/{run}"]))
        runs = json.loads(gh(["api", f"repos/{depot}/actions/workflows/{lu['workflow_id']}/runs?branch=main&per_page=10"]))
        return remplacant(run, runs.get("workflow_runs", []))
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as erreur:
        print(f"signaler_rouge : remplaçant illisible ({motif(erreur)}) — l'annulation se signale")
        return None


def signaler(env: dict, gh) -> int:
    depot, workflow = env.get("GITHUB_REPOSITORY", ""), env.get("GITHUB_WORKFLOW", "")
    if not depot or not workflow:
        print("::error::GITHUB_REPOSITORY ou GITHUB_WORKFLOW absent : rien n'a été signalé")
        return 1
    if (suivant := remplace(env, gh)) is not None:
        print(f"signaler_rouge : rien à signaler (annulé par la poussée suivante : le run {suivant} juge "
              "un main qui contient celle-ci, #497)")
        return 0
    try:
        ouverts = json.loads(gh(["issue", "list", "-R", depot, "--state", "open", "--limit", "200",
                                 "--json", "number,title,updatedAt"]))
        geste, valeur = decider(env.get("GITHUB_EVENT_NAME", ""), env.get("GITHUB_REF", ""), workflow, ouverts,
                                datetime.now(timezone.utc))
        if geste == "rien":
            print(f"signaler_rouge : rien à signaler ({valeur})")
        elif geste == "commenter":
            gh(["issue", "comment", valeur, "-R", depot, "--body", corps(env)])
            print(f"signaler_rouge : ticket #{valeur} complété")
        else:
            base = ["issue", "create", "-R", depot, "--title", valeur, "--body", corps(env)]
            try:
                print(gh([*base, "--label", ETIQUETTE]).strip())
            except subprocess.CalledProcessError as refus:
                print(f"signaler_rouge : sans l'étiquette « {ETIQUETTE} » ({motif(refus)})")
                print(gh(base).strip())  # une étiquette renommée ne tait pas l'alerte
        return 0
    except (OSError, ValueError, subprocess.CalledProcessError) as erreur:
        print(f"::error::signaler_rouge : le ticket n'a pas pu s'ouvrir ({motif(erreur)})")
        return 1


def jobs(texte: str) -> dict[str, str]:
    """Les jobs d'un workflow, au texte : de `  <job>:` à la clé suivante au même retrait."""
    bloc = texte.split("\njobs:\n", 1)[1] if "\njobs:\n" in texte else ""
    morceaux = re.split(r"^  ([A-Za-z0-9_-]+):\s*$", bloc, flags=re.M)
    return dict(zip(morceaux[1::2], morceaux[2::2]))


def ecarts_action(action: str | None) -> list[str]:
    """L'action d'alerte : son jeton, et la commande en dernier de ses pas."""
    if action is None:
        return [f"❌ {FICHIER_ACTION.relative_to(RACINE)} absente : aucune alerte ne partirait"]
    fautes = [] if "using: composite" in action else ["❌ l'action d'alerte n'est pas composite"]
    if not action.rstrip().endswith(f"run: {PAS}") or "GH_TOKEN: ${{ github.token }}" not in action:
        fautes.append(f"❌ l'action d'alerte ne finit pas par `{PAS}` sous `GH_TOKEN: ${{{{ github.token }}}}`")
    if "ETAT_JOB: ${{ job.status }}" not in action:
        fautes.append("❌ l'action d'alerte ne passe pas `ETAT_JOB: ${{ job.status }}` : une annulation se lirait en rouge")
    return fautes


def ecarts(fichiers: dict[str, str], action: str | None = "") -> list[str]:
    if not fichiers:
        return ["❓ INCONNU : aucun workflow lu"]
    if action == "":
        action = FICHIER_ACTION.read_text(encoding="utf-8") if FICHIER_ACTION.is_file() else None
    fautes, servies = ecarts_action(action), set()
    for nom, texte in sorted(fichiers.items()):
        lus = jobs(texte)
        if not lus:
            fautes.append(f"❓ INCONNU : {nom} sans job lu")
        coupure = not ANNULE_EN_COURS.search(texte)
        if not re.search(r"^\s+issues: write\b", texte, re.M):
            fautes.append(f"❌ {nom} : aucun `issues: write` — le ticket ne pourrait pas s'ouvrir")
        for job, corps_job in lus.items():
            if (nom, job) in DISPENSES:
                servies.add((nom, job))
                continue
            etapes = re.split(r"^      - ", corps_job, flags=re.M)[1:]
            dernier = etapes[-1] if etapes else ""
            if re.search(rf"^\s*(- )?run: {re.escape(PAS)}", corps_job, re.M):
                fautes.append(f"❌ {nom}, job « {job} » : l'alerte recopiée en ligne — `{ACTION}` (#611)")
            elif ACTION not in dernier or not re.search(r"^\s*if: \(?failure\(\)", dernier, re.M):
                fautes.append(f"❌ {nom}, job « {job} » : son dernier pas n'est pas l'alerte `if: failure()` → {ACTION}")
            elif coupure and not re.search(r"^\s*if: .*\bcancelled\(\)", dernier, re.M):
                fautes.append(f"❌ {nom}, job « {job} » : une coupure par `timeout-minutes` finit `cancelled` et "
                              "tairait l'alerte — `if: failure() || cancelled()` (#406)")
            elif "gh issue create" in corps_job:
                taire = TAIRE.search(dernier)
                if not taire or not re.search(rf"^\s+id: {re.escape(taire.group(1))}\s*$", corps_job, re.M):
                    fautes.append(f"❌ {nom}, job « {job} » : il ouvre son propre ticket — l'alerte se tait quand ce "
                                  "pas a réussi (`steps.<id>.outcome != 'success'`), sinon deux tickets (#395)")
    fautes += [f"❌ dispense {n} « {j} » sans objet — la retirer"
               for n, j in sorted(set(DISPENSES) - servies) if n in fichiers]
    return fautes


def autotest() -> bool:
    t = datetime(2026, 11, 24, 12, tzinfo=timezone.utc)
    ouvert = [{"number": 7, "title": titre("CI"), "updatedAt": "2026-11-23T06:00:00Z"}]
    recent = [{"number": 7, "title": titre("CI"), "updatedAt": "2026-11-24T11:30:00Z"}]
    ok = decider("push", "refs/heads/main", "CI", [], t)[0] == "creer"
    ok &= decider("schedule", "refs/heads/main", "CI", ouvert, t) == ("commenter", "7")
    ok &= decider("schedule", "refs/heads/main", "CI", recent, t)[0] == "rien"
    ok &= decider("pull_request", "refs/pull/3/merge", "CI", [], t)[0] == "rien"
    ok &= decider("push", "refs/heads/claude/x", "CI", [], t)[0] == "rien"
    alerte = f"      - name: Alerte\n        if: failure() || cancelled()\n        {ACTION}\n"
    sain = "permissions:\n  issues: write\njobs:\n  a:\n    steps:\n      - run: x\n" + alerte
    action = (f"runs:\n  using: composite\n  steps:\n    - env:\n        GH_TOKEN: ${{{{ github.token }}}}\n"
              f"        ETAT_JOB: ${{{{ job.status }}}}\n      run: {PAS}\n")
    ok &= ecarts({"w.yml": sain}, action) == []
    ok &= len(ecarts({"w.yml": sain.replace(ACTION, f"run: {PAS}")}, action)) == 1             # recopiée en ligne
    ok &= ecarts({"w.yml": sain.replace("      - run: x\n", f"      # {PAS}\n      - run: x\n")}, action) == []
    ok &= ecarts({"w.yml": sain.replace("- name: Alerte\n        if:", "- if:")}, action) == []  # le pas sans nom
    ok &= len(ecarts({"w.yml": sain.replace("- name: Alerte\n        if: failure() || ", "- if: ")}, action)) == 1
    ok &= len(ecarts({"w.yml": sain}, None)) == 1                                              # action absente
    ok &= len(ecarts({"w.yml": sain}, action.replace("GH_TOKEN", "JETON"))) == 1              # sans le jeton
    ok &= len(ecarts({"w.yml": sain}, action.replace("ETAT_JOB", "ETAT"))) == 1               # sans l'état du job
    ok &= len(ecarts({"w.yml": sain}, action + "    - run: apres\n")) == 1                    # pas en dernier
    ok &= len(ecarts({"w.yml": sain}, action.replace("composite", "node20"))) == 1           # pas composite
    ok &= len(ecarts({"w.yml": sain + "  b:\n    steps:\n      - run: y\n"}, action)) == 1          # un job muet
    ok &= len(ecarts({"w.yml": sain.replace("        if: failure() || cancelled()\n", "")}, action)) == 1  # sans condition
    muet = sain.replace(" || cancelled()", "")
    ok &= len(ecarts({"w.yml": muet}, action)) == 1                                                    # coupure muette
    annule = muet.replace("jobs:\n", "concurrency:\n  group: g\n  cancel-in-progress: true\njobs:\n")
    ok &= ecarts({"w.yml": annule}, action) == []                                                      # annuler est la règle
    ok &= ecarts({"w.yml": sain.replace("|| cancelled()", "|| cancelled() || needs.a.result != 'success'")}, action) == []
    ok &= len(ecarts({"w.yml": sain + "      - run: apres\n"}, action)) == 1                         # pas le dernier
    ok &= len(ecarts({"w.yml": sain.replace("  issues: write\n", "")}, action)) == 1                # sans le droit
    ok &= len(ecarts({"depot-a-jour.yml": sain}, action)) == 1                                         # dispense sans objet
    ok &= ecarts({}, action) != []
    propre = sain.replace("      - run: x\n", "      - name: Ticket\n        id: t\n        run: gh issue create\n")
    ok &= len(ecarts({"w.yml": propre}, action)) == 1                                                  # deux tickets
    taire = "if: (failure() || cancelled()) && steps.%s.outcome != 'success'"
    ok &= ecarts({"w.yml": propre.replace("if: failure() || cancelled()", taire % "t")}, action) == []
    ok &= len(ecarts({"w.yml": propre.replace("if: failure() || cancelled()", taire % "u")}, action)) == 1
    sortie: list[list[str]] = []

    def gh(args: list[str]) -> str:
        sortie.append(args)
        return "[]" if args[:2] == ["issue", "list"] else "https://x/1\n"
    env = {"GITHUB_REPOSITORY": "d/r", "GITHUB_WORKFLOW": "CI", "GITHUB_EVENT_NAME": "push", "GITHUB_REF": "refs/heads/main"}
    with contextlib.redirect_stdout(io.StringIO()):
        ok &= signaler(env, gh) == 0 and sortie[-1][:2] == ["issue", "create"]

    def joue(faux) -> tuple[int, list[str]]:
        dit = io.StringIO()
        with contextlib.redirect_stdout(dit):
            code = signaler(env, faux)
        return code, dit.getvalue().splitlines()

    def refuse(args: list[str], dit: str) -> str:
        raise subprocess.CalledProcessError(1, ["gh", *args], stderr=dit)
    # Un `gh` en échec : ce qu'il a dit est au message, en UNE ligne et tronqué (#476).
    code, lignes = joue(lambda a: refuse(a, "HTTP 502: Bad Gateway\n::warning::x\n" + "y" * 900))
    ok &= code == 1 and len(lignes) == 1 and lignes[0].startswith("::error::")
    ok &= "HTTP 502: Bad Gateway ::warning::x" in "".join(lignes) and len("".join(lignes)) < 700
    code, lignes = joue(lambda a: refuse(a, ""))
    ok &= code == 1 and len(lignes) == 1 and "rien écrit" in lignes[0]                        # un `gh` muet se dit
    # L'étiquette refusée ne tait pas l'alerte, et son refus se lit.
    code, lignes = joue(lambda a: refuse(a, "label not found") if "--label" in a else gh(a))
    ok &= code == 0 and "label not found" in lignes[0] and lignes[-1] == "https://x/1"
    ok &= autotest_remplace(env)
    return bool(ok)


def autotest_remplace(env: dict) -> bool:
    """#497 : annulé et remplacé, rien ; annulé sans remplaçant, ou question en échec, l'alerte."""
    def faux(runs: list[int], appels: list[list[str]]):
        def gh(args: list[str]) -> str:
            appels.append(args)
            if args[:1] == ["api"] and args[1].endswith("/runs/100"):
                return json.dumps({"id": 100, "workflow_id": 9})
            if args[:1] == ["api"]:
                return json.dumps({"workflow_runs": [{"id": r} for r in runs]})
            return "[]" if args[:2] == ["issue", "list"] else "https://x/1\n"
        return gh

    def cree(env_: dict, gh) -> bool:
        appels: list[list[str]] = []
        with contextlib.redirect_stdout(io.StringIO()):
            code = signaler(env_, faux(gh, appels))
        return code == 0 and any(a[:2] == ["issue", "create"] for a in appels)
    juge = {**env, "GITHUB_RUN_ID": "100", "JUGE_ANNULE": "true"}
    ok = not cree(juge, [101, 100, 99])                     # deux poussées rapprochées : rien
    ok &= cree(juge, [100, 99])                             # annulation étrangère : l'alerte
    ok &= cree({**juge, "JUGE_ANNULE": "false"}, [101])     # un rouge, pas une annulation : l'alerte
    ok &= cree({**env, "GITHUB_RUN_ID": "100"}, [101])        # sans la variable : l'alerte

    # Un job annulé en cours de route (26/12/2026, run 51933642340) : remplacé, rien ; coupé par sa limite,
    # sans échéance lisible ou sans remplaçant, l'alerte (#406, #476).
    arrete = {**env, "GITHUB_RUN_ID": "100", "ETAT_JOB": "cancelled"}
    loin, passee = str(int(time.time()) + 3600), str(int(time.time()) - 5)
    ok &= not cree({**arrete, "ECHEANCE_JOB": loin}, [101, 100])
    ok &= cree({**arrete, "ECHEANCE_JOB": loin}, [100, 99])
    ok &= cree({**arrete, "ECHEANCE_JOB": passee}, [101, 100])
    ok &= cree({**arrete, "ECHEANCE_JOB": str(int(time.time()) + 20)}, [101])  # l'échéance s'écrit après le début du job
    ok &= cree(arrete, [101]) and cree({**arrete, "ECHEANCE_JOB": "x"}, [101])
    ok &= cree({**arrete, "ETAT_JOB": "failure", "ECHEANCE_JOB": loin}, [101])  # un vrai rouge, remplacé ou non

    def casse(args: list[str]) -> str:
        if args[:1] == ["api"]:
            raise subprocess.CalledProcessError(1, ["gh", *args], stderr="HTTP 502")
        return "[]" if args[:2] == ["issue", "list"] else "https://x/1\n"
    with contextlib.redirect_stdout(io.StringIO()):
        ok &= signaler(juge, casse) == 0                    # question en échec : l'alerte part quand même
    ok &= remplacant("100", [{"id": "x"}]) is None and remplacant("100", []) is None
    return bool(ok)


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        ok = autotest()
        print("✅ autotest de l'alerte d'un rouge" if ok else "❌ autotest de l'alerte d'un rouge en échec")
        return 0 if ok else 1
    if sys.argv[1:] == ["--signaler"]:
        return signaler(dict(os.environ),
                        lambda a: subprocess.run(["gh", *a], capture_output=True, text=True, check=True).stdout)
    if sys.argv[1:] == ["--verifier"]:
        fichiers = {f.name: f.read_text(encoding="utf-8") for f in sorted(WORKFLOWS.glob("*.yml"))}
        fautes = ecarts(fichiers)
        print("\n".join(fautes) if fautes else f"✅ {len(fichiers)} workflows : chaque job finit par l'alerte d'un rouge")
        return 1 if fautes else 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
