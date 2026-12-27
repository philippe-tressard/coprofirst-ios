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
`DELAI_HEURES` PAR CAUSE — le job et son test, son contrôle ou son étape (`causes_ci.py`, standards/07
§3) : une cause neuve, ou illisible, parle tout de suite. Le délai court depuis le dernier signalement
de CETTE cause ; jusqu'au 27/12/2026 il courait depuis la dernière modification du ticket, et un
commentaire à la main taisait tous les rouges (#841). Il se ferme à la main, avec le passage vert qui
le prouve.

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

import json
import os
import pathlib
import re
import subprocess
import sys
import time
from datetime import datetime, timedelta, timezone

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import causes_ci  # noqa: E402  (ce qui est tombé, et ce qui en est déjà dit, #841)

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


def decider(evenement: str, ref: str, workflow: str, tickets: list[dict], causes: list[str],
            maintenant: datetime) -> tuple[str, str]:
    """PURE : ("rien", raison) | ("creer", titre) | ("commenter", numéro).

    tickets : ceux du workflow, ouverts, avec leurs commentaires ; causes : vide, illisible."""
    if evenement != "schedule" and not (evenement in ("push", "workflow_dispatch") and ref == "refs/heads/main"):
        return "rien", f"{evenement} sur {ref} : le rouge se voit là où l'on travaille"
    if not tickets:
        return "creer", titre(workflow)
    numero = str(min(t["number"] for t in tickets))
    if causes and causes_ci.deja_dites(tickets, causes, maintenant, timedelta(hours=DELAI_HEURES)) == causes:
        return "rien", f"déjà signalé au ticket #{numero} il y a moins de {DELAI_HEURES} h"
    return "commenter", numero


def corps(env: dict, causes: list[str], illisible: str = "") -> str:
    adresse = f"{env.get('GITHUB_SERVER_URL', 'https://github.com')}/{env.get('GITHUB_REPOSITORY', '?')}"
    dites = "\n".join(f"- `{c}`" for c in causes) or f"- illisible ({illisible}) : signalé sans délai"
    return (f"❌ « {env.get('GITHUB_WORKFLOW', '?')} », job `{env.get('GITHUB_JOB', '?')}`, rouge "
            f"ou coupé par sa limite de durée ({env.get('GITHUB_EVENT_NAME', '?')}, commit {env.get('GITHUB_SHA', '?')[:7]}) : "
            f"{adresse}/actions/runs/{env.get('GITHUB_RUN_ID', '?')}\n\nCause :\n{dites}\n\n"
            "Un main rouge passe avant tout autre "
            "lot (standards/09 §8 bis). Le même test sur main avant de parler d'instabilité. Signalé par "
            f"`scripts/signaler_rouge.py` (#362), au plus une fois par cause toutes les {DELAI_HEURES} h (#841) ; "
            "fermer au passage vert qui le prouve.\n\n" + "\n".join(map(causes_ci.marque, causes)))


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


def tickets_ouverts(depot: str, workflow: str, gh) -> list[dict]:
    """Les tickets ouverts sous le titre du workflow, chacun avec ses commentaires. Une histoire qui ne
    se lit pas ne prouve aucun signalement : le ticket seul, et l'alerte part."""
    tickets = []
    for t in json.loads(gh(["issue", "list", "-R", depot, "--state", "open", "--limit", "200", "--json", "number,title"])):
        if t.get("title") != titre(workflow):
            continue
        try:
            lu = json.loads(gh(["issue", "view", str(t["number"]), "-R", depot, "--json", "author,body,createdAt,comments"]))
            tickets.append({**lu, "number": t["number"]})
        except (TypeError, ValueError, subprocess.CalledProcessError) as erreur:
            print(f"signaler_rouge : histoire du ticket #{t['number']} illisible ({motif(erreur)}) — l'alerte part")
            tickets.append({"number": t["number"]})
    return tickets


def signaler(env: dict, gh, racine: pathlib.Path = RACINE, dort=time.sleep) -> int:
    depot, workflow = env.get("GITHUB_REPOSITORY", ""), env.get("GITHUB_WORKFLOW", "")
    if not depot or not workflow:
        print("::error::GITHUB_REPOSITORY ou GITHUB_WORKFLOW absent : rien n'a été signalé")
        return 1
    if (suivant := remplace(env, gh)) is not None:
        print(f"signaler_rouge : rien à signaler (annulé par la poussée suivante : le run {suivant} juge "
              "un main qui contient celle-ci, #497)")
        return 0
    causes, illisible = [], ""
    try:
        causes = causes_ci.causes(env, gh, racine, dort)
    except (OSError, causes_ci.CauseIllisible) as erreur:
        illisible = motif(erreur)
    print(f"signaler_rouge : cause — {' ; '.join(causes) or 'illisible, ' + illisible}")
    try:
        geste, valeur = decider(env.get("GITHUB_EVENT_NAME", ""), env.get("GITHUB_REF", ""), workflow,
                                tickets_ouverts(depot, workflow, gh), causes, datetime.now(timezone.utc))
        if geste == "rien":
            print(f"signaler_rouge : rien à signaler ({valeur})")
        elif geste == "commenter":
            gh(["issue", "comment", valeur, "-R", depot, "--body", corps(env, causes, illisible)])
            print(f"signaler_rouge : ticket #{valeur} complété")
        else:
            base = ["issue", "create", "-R", depot, "--title", valeur, "--body", corps(env, causes, illisible)]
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
    if "JOB_ID: ${{ job.check_run_id }}" not in action:
        fautes.append("❌ l'action d'alerte ne passe pas `JOB_ID: ${{ job.check_run_id }}` : aucune cause ne se lirait (#841)")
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


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        import signaler_rouge_autotest

        ok = signaler_rouge_autotest.autotest(sys.modules[__name__])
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
