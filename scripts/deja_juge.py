#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Une fusion ne rejoue pas ce que sa PR vient de juger vert, sur le même code (#856).

Sur les 40 fusions d'avant le 27/12/2026, 22 portaient exactement l'arbre que la PR venait de juger ;
chacune rejouait sur `main` ses ~360 minutes de Mac, sur cinq places, pour le même verdict.

Le job « Portée de la PR » passe par ce script la liste que rend `portee_cibles.py` :
- **une PR** la garde telle quelle et dit l'arbre qu'elle juge (celui de la fusion que GitHub éprouve, pas
  celui de la branche) ; le pas suivant en dépose la marque, un artefact `arbre-juge-<arbre>`. La marque est
  un INDEX, jamais une preuve ;
- **un push de `main`** retrouve par elle l'exécution, puis relit à l'API les jobs macOS qui y sont VERTS,
  chaque lot d'une matrice compris. Eux seuls sortent de la liste ; l'exécution doit être celle de CE
  workflow, d'une PR de CE dépôt (une PR venue d'ailleurs peut déposer n'importe quel nom).

Tout joue dans tous les autres cas : le passage de chaque nuit, une relance (`gh run rerun <n>` rejoue tout
sur ce commit : c'est le geste d'avant soumission, `avant_soumission.py` exigeant une CI jouée sur le commit
exact), un arbre jamais jugé, un job que la portée avait sauté sur la PR, une API illisible. Jamais un saut
sur une PR. Un job attendu par un autre qui joue (`construire`) joue avec lui, et tous ceux qui prennent
son produit rejouent dessus : un vert ne vaut que pour le build qu'il a éprouvé.

Les noms des jobs se lisent dans `ci.yml` : même arbre, donc mêmes noms. `fautes_ci`, que `verifier-ci.py`
appelle, tient les workflows à cette règle. Jumeau de `deja_juge.py` de coprofirst-android (#755).

Usage : portee_cibles.py < fichiers | deja_juge.py    (rend `jouer=` et `arbre=` pour GITHUB_OUTPUT)
        deja_juge.py --autotest
"""

from __future__ import annotations

import json
import os
import pathlib
import re
import subprocess
import sys
from collections.abc import Callable

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))  # `python3 -I` ne l'y met pas
import api_github  # noqa: E402
import portee_cibles  # noqa: E402  (les jobs macOS, #459)
import signaler_rouge  # noqa: E402  (les jobs d'un workflow, au texte)

WORKFLOW = ".github/workflows/ci.yml"
APPELANT = ".github/workflows/ci-a-la-demande.yml"
LIRE_LES_EXECUTIONS = re.compile(r"^  actions: read\b", re.M)


def blocs() -> dict[str, str]:
    return signaler_rouge.jobs((portee_cibles.RACINE / WORKFLOW).read_text(encoding="utf-8"))


def marque(arbre: str) -> str:
    return f"arbre-juge-{arbre}"


def passage_eligible(env: dict) -> bool:
    """Un push de `main`, à son premier passage : seul cas où un job s'épargne."""
    return (env.get("GITHUB_EVENT_NAME"), env.get("GITHUB_REF"), env.get("GITHUB_RUN_ATTEMPT")) == \
        ("push", "refs/heads/main", "1")


def execution_recevable(execution: dict, depot: str) -> bool:
    return (execution.get("path") == WORKFLOW and execution.get("event") == "pull_request"
            and (execution.get("head_repository") or {}).get("full_name") == depot)


def nom_attendu(bloc: str) -> re.Pattern[str]:
    """Le nom que l'API rend pour ce job : `Interface (${{ … }}/${{ … }})` se lit « Interface (3/8) »."""
    nom = re.search(r"(?m)^    name: (.+)$", bloc)
    morceaux = re.split(r"\$\{\{.*?\}\}", nom.group(1)) if nom else ["(sans nom)"]
    return re.compile(r"(\d+)".join(map(re.escape, morceaux)))


def verts(jobs: list[dict]) -> list[str]:
    """Les jobs macOS verts : chacun lu, vert chaque fois, et TOUS les lots de sa matrice (n/N, de 1 à N)."""
    trouves = []
    for cle, bloc in blocs().items():
        attendu = nom_attendu(bloc)
        lus = [(m, j.get("conclusion")) for j in jobs if (m := attendu.fullmatch(j.get("name") or ""))]
        lots = {tuple(map(int, m.groups())) for m, _ in lus}
        complet = lots == {()} or lots == {(k, len(lots)) for k in range(1, len(lots) + 1)}
        if cle in portee_cibles.TOUS and lus and complet and {c for _, c in lus} == {"success"}:
            trouves.append(cle)
    return trouves


def juger(arbre: str, depot: str, lire: Callable[[str], dict]) -> tuple[list[str], str]:
    """(jobs épargnés, pourquoi). `lire` lève une exception sur une API illisible : tout joue."""
    artefacts = lire(f"repos/{depot}/actions/artifacts?name={marque(arbre)}&per_page=20").get("artifacts", [])
    passages = sorted({a["workflow_run"]["id"] for a in artefacts if a.get("workflow_run")}, reverse=True)
    for passage in passages:
        if not execution_recevable(lire(f"repos/{depot}/actions/runs/{passage}"), depot):
            continue
        epargnes = verts(lire(f"repos/{depot}/actions/runs/{passage}/jobs?filter=latest&per_page=100").get("jobs", []))
        if epargnes:
            return epargnes, f"déjà verts sur cet arbre dans l'exécution {passage}"
    return [], "aucune PR n'a jugé cet arbre vert"


def reste(jouer: list[str], epargnes: list[str]) -> list[str]:
    """Ce qui joue : la liste sans les épargnés, plus ce que ces jobs-là attendent et tout ce qui l'attend."""
    lus = {cle: re.search(r"(?m)^    needs: (.*)$", bloc) for cle, bloc in blocs().items()}
    besoins = {cle: set(re.findall(r"[\w-]+", m.group(1))) & set(jouer) for cle, m in lus.items() if m and cle in jouer}
    joues, avant = {j for j in jouer if j not in epargnes}, None
    while joues != avant:
        avant = set(joues)
        joues |= {b for cle in avant for b in besoins.get(cle, ())} | {cle for cle, bs in besoins.items() if bs & avant}
    return [j for j in jouer if j in joues]


def principal(env: dict, arbre: str, lue: str, lire: Callable[[str], dict]) -> dict[str, str]:
    jouer = json.loads(lue.strip().removeprefix("jouer="))
    epargnes, raison = [], "ce passage joue toute sa portée"
    if passage_eligible(env):
        try:
            epargnes, raison = juger(arbre, env["GITHUB_REPOSITORY"], lire)
        except api_github.ILLISIBLE as e:
            epargnes, raison = [], f"INCONNU ({type(e).__name__} : {e}) — tout joue"
    print(f"Arbre {arbre[:12]} : {', '.join(epargnes) or 'aucun job'} épargné — {raison}", file=sys.stderr)
    return {"jouer": json.dumps(reste(jouer, epargnes)), "arbre": arbre}


def fautes_ci(ci: str, appelant: str) -> list[str]:
    """Règle 10 de `verifier-ci.py` : la nuit joue tout, la marque se dépose, et un test tombé qui passe au
    rejeu se consigne (`rejeu_instable.py`)."""
    lus = signaler_rouge.jobs(ci)
    detection = lus.get("detection", "")
    fautes = [f"❌ {quoi} (#856)" for tenu, quoi in (
        (re.search(r"(?m)^  schedule:\n    - cron: ", ci), "ci.yml : aucun passage de nuit — un job épargné ne se rejouerait plus sur main"),
        (LIRE_LES_EXECUTIONS.search(ci), "ci.yml : « actions: read » absent — ni l'arbre jugé ni les tests instables ne se liraient"),
        (LIRE_LES_EXECUTIONS.search(appelant), "ci-a-la-demande.yml : « actions: read » absent — GitHub refuserait l'appel de ci.yml"),
        ("| python3 -I scripts/deja_juge.py" in detection, "ci.yml, « detection » : la liste ne passe pas par scripts/deja_juge.py"),
        ("name: arbre-juge-${{ steps.lue.outputs.arbre }}" in detection, "ci.yml, « detection » : la marque de l'arbre jugé n'est pas déposée"),
    ) if not tenu]
    for cle, bloc in lus.items():
        joue_l_interface = "tests-simulateur.sh" in bloc and "CONSTRUIRE_SEUL" not in bloc \
            and not re.search(r"(?m)^\s+APPAREIL: (tv|montre)$", bloc)
        if joue_l_interface and not ("GH_TOKEN: ${{ github.token }}" in bloc and "uses: ./.github/actions/consigner-instables" in bloc):
            fautes.append(f"❌ ci.yml, job « {cle} » : joue des tests d'interface sans GH_TOKEN ou sans consigner-instables — "
                          "le test tombé ne se rejouerait pas, ou se tairait (#856)")
    return fautes


def autotest() -> bool:
    depot, tous = "x/y", list(portee_cibles.TOUS)
    run = {"path": WORKFLOW, "event": "pull_request", "head_repository": {"full_name": depot}}
    push = {"GITHUB_EVENT_NAME": "push", "GITHUB_REF": "refs/heads/main", "GITHUB_RUN_ATTEMPT": "1", "GITHUB_REPOSITORY": depot}
    lus = blocs()
    jobs = {}
    for cle in tous:
        nom = re.search(r"(?m)^    name: (.+)$", lus[cle]).group(1)
        lots = range(1, 4) if "${{" in nom else (1,)
        jobs[cle] = [{"name": re.sub(r"\$\{\{.*?\}\}", "3", re.sub(r"\$\{\{.*?\}\}", str(k), nom, count=1)), "conclusion": "success"} for k in lots]

    def liste(**remplaces) -> list[dict]:
        return [j for cle, js in {**jobs, **{c.replace("_", "-"): v for c, v in remplaces.items()}}.items() for j in js]

    def rendu(env=push, execution=run, les_jobs=None, marques=(7,), jouer=tous, lire=None) -> list[str]:
        def api(chemin: str) -> dict:
            if "/artifacts?" in chemin:
                assert chemin.count("name=arbre-juge-abc&") == 1, chemin
                return {"artifacts": [{"workflow_run": {"id": i}} for i in marques]}
            return {"jobs": liste() if les_jobs is None else les_jobs} if "/jobs?" in chemin else execution
        return json.loads(principal(env, "abc", f"jouer={json.dumps(jouer)}\n", lire or api)["jouer"])

    def illisible(_: str) -> dict:
        raise OSError("403")

    def un(cle: str, conclusion: str | None) -> list[dict]:
        return [{**jobs[cle][0], "conclusion": conclusion}, *jobs[cle][1:]]

    ci = (portee_cibles.RACINE / WORKFLOW).read_text(encoding="utf-8")
    appelant = (portee_cibles.RACINE / APPELANT).read_text(encoding="utf-8")
    du_build = [j for j in tous if j in ("unitaires", "construire", "interface", "echantillons")]
    cas = {
        "la PR a tout jugé vert": (rendu(), []),
        "une PR garde sa portée": (rendu({**push, "GITHUB_EVENT_NAME": "pull_request"}, jouer=["montre"]), ["montre"]),
        "la nuit joue tout": (rendu({**push, "GITHUB_EVENT_NAME": "schedule"}), tous),
        "une relance joue tout": (rendu({**push, "GITHUB_RUN_ATTEMPT": "2"}), tous),
        "une autre branche joue tout": (rendu({**push, "GITHUB_REF": "refs/heads/x"}), tous),
        "arbre jamais jugé": (rendu(marques=()), tous),
        "marque d'un autre dépôt": (rendu(execution={**run, "head_repository": {"full_name": "z/y"}}), tous),
        "marque d'un autre workflow": (rendu(execution={**run, "path": APPELANT}), tous),
        "la montre rouge joue seule": (rendu(les_jobs=liste(montre=un("montre", "failure"))), ["montre"]),
        "un job sauté sur la PR joue": (rendu(les_jobs=liste(ecran_de_hall=un("ecran-de-hall", "skipped"))), ["ecran-de-hall"]),
        "un lot rouge : le build et tout ce qui le prend": (rendu(les_jobs=liste(interface=un("interface", "failure"))), du_build),
        "un lot manquant : de même": (rendu(les_jobs=liste(interface=jobs["interface"][1:])), du_build),
        "un lot en cours : de même": (rendu(les_jobs=liste(interface=un("interface", None))), du_build),
        "le build rouge : tout ce qui le prend": (rendu(les_jobs=liste(construire=un("construire", "failure"))), du_build),
        "API illisible : tout joue": (rendu(lire=illisible), tous),
        "règle : le dépôt": (fautes_ci(ci, appelant), []),
        "règle : sans passage de nuit": (len(fautes_ci(ci.replace("  schedule:\n", "  x:\n"), appelant)), 1),
        "règle : sans actions: read": (len(fautes_ci(ci.replace("  actions: read", "  x: read"), appelant)), 1),
        "règle : appelant sans actions: read": (len(fautes_ci(ci, appelant.replace("  actions: read", "  x: read"))), 1),
        "règle : liste non filtrée": (len(fautes_ci(ci.replace("| python3 -I scripts/deja_juge.py", ""), appelant)), 1),
        "règle : marque absente": (len(fautes_ci(ci.replace("name: arbre-juge-", "name: x-"), appelant)), 1),
        "règle : rejeu tu": (len(fautes_ci(ci.replace("actions/consigner-instables", "actions/x"), appelant)), 3),
    }
    for nom, (obtenu, attendu) in cas.items():
        if obtenu != attendu:
            print(f"❌ {nom} : {obtenu} (attendu {attendu})")
    return all(o == a for o, a in cas.values())


if __name__ == "__main__":
    if sys.argv[1:] == ["--autotest"]:
        bon = autotest()
        print("✅ deja_juge : autotest" if bon else "❌ deja_juge : autotest en échec")
        sys.exit(0 if bon else 1)
    juge = subprocess.run(["git", "rev-parse", "HEAD^{tree}"], capture_output=True, text=True, check=True).stdout.strip()
    for cle, valeur in principal(dict(os.environ), juge, sys.stdin.read(), api_github.lire).items():
        print(f"{cle}={valeur}")
