#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le CONTRÔLE AVANT SOUMISSION à l'App Store (#205 ; socle standards/09 §8 bis) : entre
les lots, la vitesse ; à la soumission, la cohérence maximale. Une commande, qui refuse
de continuer sur le moindre rouge — et un INCONNU est un refus, jamais un vert.

Ce qu'elle juge, sur le commit EXACT qui sera soumis (le `HEAD`, égal à `origin/main`) :
1. le clone : propre, `HEAD` = `origin/main` — ou, pour une archive déjà faite pendant que `main`
   avançait (#482), `HEAD` = le commit DONNÉ par `--commit-archive`, ancêtre de `origin/main`, et
   l'archive (`--archive`, le `.xcarchive`) porte la version et le build de son `project.yml`,
   sans la trace des builds de test (`trace_focus.py archive`, #736) ;
2. la version : `MARKETING_VERSION` et `CURRENT_PROJECT_VERSION` de `project.yml` ;
   l'étiquette `vX.Y.Z` n'est sur aucun AUTRE commit, et le build monte depuis la
   dernière version étiquetée (App Store Connect refuse un build déjà envoyé) ;
3. la CI complète de CE commit : le run de `ci.yml` au push de `main` ou de la nuit, ou `ci-a-la-demande.yml` lancé
   sur sa branche — jamais le run d'une PR, qui juge sa réunion avec `main` ; terminée, chaque job vert,
   tests d'interface compris — une CI « documentation seule » qui les a sautés ne suffit pas ;
4. la concordance avec le contrat SERVI en production (`concordance.py --plancher`, qui
   mesure chaque installation connue) ;
5. le contrôle du dépôt (`verifier-depot.sh` : confidentialité déclarée = code, licences…) ;
6. aucun ticket ouvert marqué `bloque-soumission` (le label manquant : INCONNU) ;
7. la version DÉCLARÉE dans coprofirst, sur `main` : entrée, plancher et commit annoncé
   (`declaration_coprofirst.py`, #789) — sans elle, le compte rendu dit quoi déclarer ;
8. les écrans principaux en SOMBRE et en très grand texte (`GrandTexteUITests`, au
   simulateur, captures dans `.build/Soumission/`), puis le menu de l'iPhone pliable OUVERT, que la CI
   saute faute de simulateur (`ecran_pliable.py`, #852) ;
9. ce que seul Philippe voit — captures déposées (iPhone ; iPad 13 pouces), notes de
   version, étiquette App Privacy saisie, rendu validé — se CONFIRME par `--confirme`,
   nommément ; sans confirmation : INCONNU.

La parité avec l'Android (matrice coprofirst-android#12) n'est PAS une condition : sortir
ensemble est une occasion, plus une règle (décision de Philippe, 18/11/2026). Le compte
rendu la rappelle, sans rien juger.

`--etiqueter` pose et pousse l'étiquette annotée `vX.Y.Z` sur ce commit, et seulement si
tout est vert — la déclaration relue juste avant : déclarer, puis étiqueter, puis soumettre
(la CI du serveur refuse toute étiquette de l'app qu'il ne déclare pas, coprofirst#4008).
Une poussée refusée ne laisse pas d'étiquette au poste : celle de ce passage se retire (#796).
Rien ne se soumet ici : la soumission reste le geste de Philippe (skill
`publication-app-store`).

Usage : python3 scripts/avant_soumission.py [--confirme a,b,…] [--etiqueter] [--rapport F.md]
                 [--commit-archive SHA --archive CHEMIN.xcarchive]
        python3 scripts/avant_soumission.py --autotest
Sortie : 0 tout vert, 1 un rouge, 2 un INCONNU.
"""

from __future__ import annotations

import argparse
import datetime
import functools
import json
import os
import plistlib
import pathlib
import re
import subprocess
import sys
import tempfile

RACINE = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "scripts"))
import declaration_coprofirst as coprofirst  # noqa: E402  (déclarée avant d'être étiquetée, #789)
import ecran_pliable  # noqa: E402  (l'iPhone pliable ouvert, que la CI ne joue pas, #852)
import portee_cibles  # noqa: E402  (le nom de l'agrégat, joué ou sauté, #856)
import trace_focus  # noqa: E402  (la trace des builds de test, refusée dans l'archive, #736)
from generateurs import _plancher  # noqa: E402  (la version sur laquelle l'app se génère)
OK, ROUGE, INCONNU = "✅", "❌", "❓"
LABEL = "bloque-soumission"
#: Ce que seul Philippe peut voir : il le confirme, nommément (`--confirme`).
CONFIRMATIONS = {
    "captures": "captures déposées dans App Store Connect (iPhone ; iPhone Duo OUVERT ; iPad 13 pouces ; Apple Watch depuis "
                "la 1.2 ; Apple TV sur la version tvOS quand la version l'embarque, #426), dans CHAQUE "
                "langue de la fiche (français ; anglais R.-U. et É.-U. depuis la 1.4)",
    "rattachement": "build de CETTE version rattaché à la version iOS (et tvOS quand elle l'embarque) "
                    "d'App Store Connect, et la publication choisie, manuelle ou automatique (#426)",
    "notes": "notes de version saisies, et description à jour, en français et en anglais (fiche de la "
             "skill : confidentialite.md §9, son annexe Apple TV et fiche-anglaise.md)",
    "confidentialite": "étiquette App Privacy saisie, égale à la fiche (confidentialite.md)",
    "rendu": "rendu validé par Philippe pour CETTE version (simulateur, iPhone, TestFlight interne)",
}


def lancer(*commande: str, ou: pathlib.Path = RACINE, env: dict[str, str] | None = None) -> tuple[int, str]:
    """(code, sortie) ; une commande introuvable : code 127."""
    try:
        fini = subprocess.run(commande, cwd=ou, env=env, capture_output=True, text=True, check=False)
    except OSError as erreur:
        return 127, str(erreur)
    return fini.returncode, (fini.stdout + fini.stderr).strip()


def version(project_yml: str) -> tuple[str, str] | None:
    """(« 1.1.0 », « 2 ») lus dans project.yml ; `None` s'ils manquent."""
    marketing = re.search(r'^\s*MARKETING_VERSION:\s*"?([0-9]+(?:\.[0-9]+){0,2})"?\s*$', project_yml, re.M)
    build = re.search(r'^\s*CURRENT_PROJECT_VERSION:\s*"?([0-9]+)"?\s*$', project_yml, re.M)
    if not marketing or not build:
        return None
    nombres = marketing[1].split(".")
    return ".".join(nombres + ["0"] * (3 - len(nombres))), build[1]


LOT_INTERFACE = re.compile(r"^Interface \((\d+)/(\d+)\)$")
#: Les runs qui récupèrent le commit lui-même. Celui d'une PR porte le même `headSha`, mais construit
#: la réunion de sa tête et de `main` : vert, il ne dit rien du commit qu'on archive (#829).
DU_COMMIT = frozenset({"push", "workflow_dispatch", "schedule"})
#: Le job de `ci-a-la-demande.yml` qui appelle ci.yml : GitHub préfixe de son nom chaque job appelé.
APPELANT = "Complète / "


def runs_du_commit(runs: list[dict]) -> list[dict]:
    """Les runs qui jugent le commit exact, le plus récent d'abord."""
    return sorted((r for r in runs if r.get("event") in DU_COMMIT), key=lambda r: r["databaseId"], reverse=True)


def juger_ci(runs: list[dict], jobs: list[dict]) -> tuple[str, str]:
    """Le dernier run du commit exact, et ses jobs : tous verts, CHAQUE lot d'interface
    compris (k/N, de 1 à N) — un lot remplacé dans sa file (#235) n'a pas joué."""
    du_commit = runs_du_commit(runs)
    if not du_commit:
        return INCONNU, (("seule la CI d'une PR a joué, sur sa réunion avec main" if runs else "aucune CI sur ce commit")
                         + " : gh workflow run ci-a-la-demande.yml --ref <branche du commit>")
    dernier = du_commit[0]
    jobs = [{**j, "name": j["name"].removeprefix(APPELANT)} for j in jobs]
    if dernier.get("status") != "completed":
        return INCONNU, f"run {dernier.get('databaseId')} pas terminé ({dernier.get('status')})"
    if dernier.get("conclusion") != "success":
        return ROUGE, f"run {dernier.get('databaseId')} : {dernier.get('conclusion')}"
    rouges = [j["name"] for j in jobs if j.get("conclusion") not in ("success", "skipped")]
    if rouges:
        return ROUGE, f"jobs non verts : {', '.join(rouges)} — relancer le run (gh run rerun)"
    # L'agrégat (`ios`) ne tourne que sur une PR : sur main, chaque job parle pour lui-même, et lui seul se
    # saute. Tout autre job sauté n'a pas joué sur ce commit : INCONNU (#856).
    if sautes := [j["name"] for j in jobs if j.get("conclusion") == "skipped" and not portee_cibles.est_l_agregat(j["name"])]:
        # Une fusion ne rejoue pas ce que sa PR a jugé vert (#856) ; une relance joue tout, sur ce commit.
        return INCONNU, f"jobs pas joués sur ce commit : {', '.join(sautes)} — gh run rerun {dernier['databaseId']}"
    lots = [LOT_INTERFACE.match(j["name"]) for j in jobs]
    lots = [(int(m[1]), int(m[2])) for m in lots if m]
    if not lots:
        return ROUGE, "aucun lot d'interface joué (CI « documentation seule ») : la CI complète manque"
    total = lots[0][1]
    if sorted(lots) != [(k, total) for k in range(1, total + 1)]:
        return ROUGE, f"lots d'interface incomplets : {sorted(k for k, _ in lots)} sur {total}"
    return OK, f"run {dernier['databaseId']} vert, {len(jobs)} jobs dont les {total} lots d'interface"


def juger_version(lue: tuple[str, str], etiquette: str, ailleurs: str | None, precedente: str,
                  avant: tuple[str, str] | None) -> tuple[str, str]:
    """L'étiquette libre, et le build au-dessus de celui de la dernière version étiquetée."""
    if ailleurs:
        return ROUGE, f"{etiquette} déjà posée sur {ailleurs} : monter MARKETING_VERSION"
    if avant is None:
        return INCONNU, "build de la dernière version étiquetée illisible"
    if int(lue[1]) <= int(avant[1]):
        return ROUGE, f"build {lue[1]} ≤ build {avant[1]} de {precedente} : monter CURRENT_PROJECT_VERSION"
    return OK, f"{lue[0]} (build {lue[1]}, après {precedente} build {avant[1]})"


def juger_clone(sha: str, distant: str, sale: str, fetch_ok: bool, archive: str | None,
                ancetre: bool) -> tuple[str, str]:
    """Le commit jugé : `origin/main`, ou le commit de l'archive DONNÉ, ancêtre de `origin/main` (#482)."""
    if not fetch_ok:
        return INCONNU, "origin injoignable"
    if sale:
        return ROUGE, "copie modifiée : on soumet un commit, pas un arbre de travail"
    if archive is None:
        return ((OK, f"HEAD = origin/main = {sha[:7]}, propre") if sha == distant
                else (ROUGE, "HEAD ≠ origin/main : on soumet le commit publié (ou --commit-archive, #482)"))
    if sha != archive:
        return ROUGE, f"HEAD {sha[:7]} ≠ commit de l'archive {archive[:7]} (--commit-archive)"
    if not ancetre:
        return ROUGE, f"le commit de l'archive {sha[:7]} n'est pas dans origin/main : il n'est pas publié"
    return OK, f"HEAD = commit de l'archive {sha[:7]}, ancêtre de origin/main ({distant[:7]}), propre (#482)"


def juger_archive(proprietes: dict | None, lue: tuple[str, str] | None) -> tuple[str, str]:
    """L'archive porte la version et le build du `project.yml` de son commit (#482)."""
    if proprietes is None or lue is None:
        return INCONNU, "Info.plist de l'archive, ou project.yml, illisible"
    porte = (proprietes.get("CFBundleShortVersionString", "?"), str(proprietes.get("CFBundleVersion", "?")))
    marketing = porte[0] + ".0" * (2 - porte[0].count(".")) if re.fullmatch(r"\d+(\.\d+){0,2}", porte[0]) else porte[0]
    if (marketing, porte[1]) != lue:
        return ROUGE, f"l'archive porte {porte[0]} (build {porte[1]}), le commit {lue[0]} (build {lue[1]}) : pas la même"
    return OK, f"l'archive porte {porte[0]} (build {porte[1]}), comme project.yml à ce commit"


def lire_archive(chemin: pathlib.Path) -> dict | None:
    """`ApplicationProperties` de l'Info.plist d'un `.xcarchive` ; None s'il ne se lit pas."""
    try:
        with (chemin / "Info.plist").open("rb") as f:
            return plistlib.load(f).get("ApplicationProperties")
    except (OSError, plistlib.InvalidFileException, AttributeError):
        return None


def porteur(etiquette: str) -> str | None:
    """Le commit qui porte déjà l'étiquette (après `git fetch --tags`), ou None."""
    code, porte = lancer("git", "rev-list", "-n", "1", etiquette)
    return porte if code == 0 else None


def juger_declaration(etiquette: str, sha: str) -> tuple[str, str]:
    """Relu à chaque appel : `main` de coprofirst, et l'étiquette locale."""
    return coprofirst.juger(*coprofirst.lire(), etiquette, _plancher.VERSION, sha, porteur(etiquette),
                            datetime.date.today())


def etiqueter(etiquette: str, sha: str, relire=juger_declaration, faire=lancer) -> tuple[int, str]:
    """Pose et pousse l'étiquette, la déclaration RELUE juste avant : le simulateur a joué depuis.
    Poussée refusée : l'étiquette posée ici se retire du poste, sinon la relance échouerait dessus (#796).
    Une étiquette d'avant ce passage ne se touche pas : `git tag -a` la refuse, et l'on s'arrête là."""
    etat, detail = relire(etiquette, sha)
    if etat != OK:
        return (1 if etat == ROUGE else 2), f"{etat} étiquette {etiquette} non posée : {detail}"
    code, texte = faire("git", "tag", "-a", etiquette, sha, "-m", f"Version {etiquette[1:]} soumise (contrôle #205)")
    if code != 0:
        return 1, f"❌ étiquette : {texte}"
    code, texte = faire("git", "push", "origin", etiquette)
    if code == 0:
        return 0, f"Étiquette {etiquette} posée et poussée."
    retrait, erreur = faire("git", "tag", "-d", etiquette)
    suite = (f"{etiquette} retirée du poste : relancer `--etiqueter` une fois le refus levé." if retrait == 0 else
             f"{etiquette} reste au poste ({erreur}) : `git tag -d {etiquette}` avant de relancer.")
    return 1, f"❌ étiquette non poussée : {texte}\n{suite}"


def verdict(etapes: list[tuple[str, str, str]]) -> int:
    """0 tout vert ; 1 dès un rouge ; 2 sinon dès un INCONNU."""
    etats = {etat for _, etat, _ in etapes}
    return 1 if ROUGE in etats else 2 if INCONNU in etats or not etapes else 0


def etapes(confirmees: set[str], commit_archive: str | None = None,
           archive: pathlib.Path | None = None) -> tuple[list[tuple[str, str, str]], str | None, str]:
    """Les dix jugements (douze avec l'archive), le numéro de version (s'il se lit) et le commit."""
    faites: list[tuple[str, str, str]] = []
    _, sha = lancer("git", "rev-parse", "HEAD")
    code_f, _ = lancer("git", "fetch", "--quiet", "--tags", "origin", "main")
    _, distant = lancer("git", "rev-parse", "origin/main")
    _, sale = lancer("git", "status", "--porcelain")
    complet = lancer("git", "rev-parse", "--verify", f"{commit_archive}^{{commit}}")[1] if commit_archive else None
    ancetre = bool(complet) and lancer("git", "merge-base", "--is-ancestor", sha, "origin/main")[0] == 0
    faites.append(("clone", *juger_clone(sha, distant, sale, code_f == 0, complet, ancetre)))

    lue = version((RACINE / "project.yml").read_text(encoding="utf-8"))
    if commit_archive:
        faites.append(("archive", *juger_archive(lire_archive(archive) if archive else None, lue)))
        code, phrase = trace_focus.archive(archive / "Products") if archive else (2, "archive non donnée")
        faites.append(("trace des builds de test (#736)", {0: OK, 1: ROUGE}.get(code, INCONNU), phrase))
    etiquette = f"v{lue[0]}" if lue else None
    if not lue:
        faites.append(("version", INCONNU, "MARKETING_VERSION ou CURRENT_PROJECT_VERSION illisible"))
    else:
        _, porte = lancer("git", "rev-list", "-n", "1", etiquette)
        ailleurs = porte and not porte.startswith("fatal") and porte != sha
        code_t, precedente = lancer("git", "describe", "--tags", "--abbrev=0", "--match", "v[0-9]*", f"{sha}^")
        _, ancien_yml = lancer("git", "show", f"{precedente}:project.yml") if code_t == 0 else (1, "")
        avant = version(ancien_yml) if code_t == 0 else None
        faites.append(("version", *juger_version(lue, etiquette, porte[:7] if ailleurs else None, precedente, avant)))

    lectures = [lancer("gh", "run", "list", "--workflow", workflow, "--commit", sha,
                       "--json", "databaseId,event,status,conclusion", "--limit", "20")
                for workflow in ("ci.yml", "ci-a-la-demande.yml")]
    try:
        illisible = next((sortie for code, sortie in lectures if code != 0), None)
        runs = [] if illisible is not None else [r for _, sortie in lectures for r in json.loads(sortie)]
        jobs = []
        if juges := runs_du_commit(runs):
            code_j, sortie_j = lancer("gh", "run", "view", str(juges[0]["databaseId"]), "--json", "jobs")
            jobs = json.loads(sortie_j)["jobs"] if code_j == 0 else []
        faites.append(("CI complète", *juger_ci(runs, jobs)) if illisible is None
                      else ("CI complète", INCONNU, f"gh illisible : {illisible[:120]}"))
    except (ValueError, KeyError) as erreur:
        faites.append(("CI complète", INCONNU, f"réponse de gh illisible ({erreur!r})"))

    for nom, commande in [("concordance avec la production", ("python3", "-I", "scripts/concordance.py", "--plancher")),
                          ("contrôle du dépôt", ("bash", "scripts/verifier-depot.sh"))]:
        code, sortie = lancer(*commande)
        derniere = sortie.splitlines()[-1][:160] if sortie else ""
        faites.append((nom, OK if code == 0 else INCONNU if code == 2 else ROUGE, derniere))

    code, sortie = lancer("gh", "label", "list", "--search", LABEL, "--json", "name")
    code_i, ouverts = lancer("gh", "issue", "list", "--state", "open", "--label", LABEL, "--json", "number")
    try:
        existe = code == 0 and any(l["name"] == LABEL for l in json.loads(sortie))
        bloquants = [i["number"] for i in json.loads(ouverts)] if code_i == 0 else None
    except ValueError:
        existe, bloquants = False, None
    faites.append(("tickets bloquants", INCONNU if not existe or bloquants is None else ROUGE if bloquants else OK,
                   f"label {LABEL} absent ou gh illisible" if not existe or bloquants is None
                   else f"ouverts : {', '.join(f'#{n}' for n in bloquants)}" if bloquants else "aucun"))

    captures = f"TEST_RUNNER_CAPTURES={ecran_pliable.dossier_des_captures()}"
    code, sortie = lancer("env", "TEST_RUNNER_THEME=sombre", captures, "bash", "scripts/tests-simulateur.sh",
                          "-only-testing:CoproFirstUITests/GrandTexteUITests")
    faites.append(("sombre et très grand texte", OK if code == 0 else INCONNU if code == 2 else ROUGE,
                   "GrandTexteUITests vert, captures dans .build/Soumission" if code == 0 else sortie[-160:]))
    faites.append(("iPhone pliable ouvert (#852)", *ecran_pliable.ecran_du_pliable()))

    faites.append(("déclaration coprofirst", *juger_declaration(etiquette, sha)) if etiquette
                  else ("déclaration coprofirst", INCONNU, "version illisible"))

    manquantes = [c for c in CONFIRMATIONS if c not in confirmees]
    faites.append(("vu par Philippe", OK if not manquantes else INCONNU,
                   "tout confirmé" if not manquantes
                   else "à confirmer (--confirme) : " + " ; ".join(f"{c} — {CONFIRMATIONS[c]}" for c in manquantes)))
    return faites, etiquette, sha


def autotest_poussee() -> list[str]:
    """Une poussée refusée, dans un dépôt jetable et son distant, par les vraies commandes git (#796)."""
    rate, nom, accord = [], "v9.9.9", lambda *_: (OK, "x")
    # Sous le hook de commit, GIT_DIR et GIT_INDEX_FILE désignent CE dépôt : rien n'en passe.
    env = {c: v for c, v in os.environ.items() if not c.startswith("GIT_")}
    env |= {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}
    env |= {f"GIT_{qui}_{quoi}": v for qui in ("AUTHOR", "COMMITTER")
            for quoi, v in (("NAME", "autotest"), ("EMAIL", "autotest@example.com"))}
    with tempfile.TemporaryDirectory() as dossier:
        distant, clone = pathlib.Path(dossier, "distant.git"), pathlib.Path(dossier, "clone")
        faire = functools.partial(lancer, ou=clone, env=env)

        def git(*mots: str) -> str:
            code, texte = faire("git", *mots)
            if code != 0:
                rate.append(f"dépôt jetable : git {' '.join(mots)} → {texte}")
            return texte

        def lues() -> tuple[str, str]:
            return git("tag", "-l"), git("ls-remote", "--tags", "--refs", "origin")

        clone.mkdir()
        git("init", "-q", "--bare", str(distant))
        git("init", "-q")
        git("remote", "add", "origin", str(distant))
        for sujet in ("un", "deux"):
            git("commit", "-q", "--allow-empty", "-m", sujet)
        ancien, sha = git("rev-parse", "HEAD~1"), git("rev-parse", "HEAD")
        git("tag", "-a", "v9.9.8", ancien, "-m", "posée avant")
        crochet = distant / "hooks" / "pre-receive"
        crochet.parent.mkdir(exist_ok=True)
        crochet.write_text("#!/bin/sh\necho 'refus du distant' >&2\nexit 1\n", encoding="utf-8")
        crochet.chmod(0o755)

        code, texte = etiqueter(nom, sha, accord, faire)
        if code != 1 or "refus du distant" not in texte or "retirée" not in texte:
            rate.append(f"poussée refusée : le refus et le retrait se disent, {code} {texte}")
        if lues() != ("v9.9.8", ""):
            rate.append(f"poussée refusée : l'étiquette posée part, elle seule — {lues()}")
        # Une étiquette d'avant ce passage reste, sur son commit, que la poussée soit refusée ou non.
        avant = git("rev-parse", "v9.9.8")
        code, texte = etiqueter("v9.9.8", sha, accord, faire)
        if code != 1 or "retirée" in texte or git("rev-parse", "v9.9.8") != avant:
            rate.append(f"étiquette d'avant : elle ne se touche pas, {code} {texte}")
        crochet.unlink()
        code, texte = etiqueter(nom, sha, accord, faire)
        if code != 0 or f"refs/tags/{nom}" not in lues()[1] or git("rev-list", "-n", "1", nom) != sha:
            rate.append(f"refus levé : la relance pose et pousse, {code} {texte}")
    return rate


def autotest() -> int:
    """Un contrôle qui ne refuse rien ne prouve rien : chaque cas dans les deux sens."""
    rate = []
    if version('    MARKETING_VERSION: "1.1"\n    CURRENT_PROJECT_VERSION: "2"\n') != ("1.1.0", "2"):
        rate.append("version 1.1 / build 2")
    if version("    MARKETING_VERSION: \n") is not None:
        rate.append("version absente : None")
    interface = {"name": "Interface (1/1)", "conclusion": "success"}
    vert = {"databaseId": 1, "status": "completed", "conclusion": "success", "event": "push"}
    demande = {**vert, "databaseId": 2, "event": "workflow_dispatch"}
    appele = {"name": "Complète / Interface (1/1)", "conclusion": "success"}
    brut = "Build, tests, SwiftLint${{ ((github.event.pull_request.draft && ', brouillon non joué') || '') }}"  # rendu par l'API
    saute = {"name": f"Complète / {brut}", "conclusion": "skipped"}
    cas = [
        ([], [], INCONNU), ([{**vert, "status": "in_progress"}], [], INCONNU),
        ([{**vert, "conclusion": "failure"}], [], ROUGE),
        ([vert], [{"name": "Unitaires", "conclusion": "success"}], ROUGE),
        ([vert], [interface, {"name": "Unitaires", "conclusion": "failure"}], ROUGE),
        ([vert], [interface, {"name": "Documentation seule ?", "conclusion": "skipped"}], INCONNU),
        ([{**vert, "event": "schedule"}], [interface], OK),
        *(([vert], [interface, {"name": nom, "conclusion": "skipped"}], attendu) for nom, attendu in (
            ("Build, tests, SwiftLint", OK), (brut, OK), ("Build, tests, SwiftLint et montre", INCONNU))),
        ([vert], [interface, {"name": "Interface (2/2)", "conclusion": "success"}], ROUGE),
        ([vert], [{"name": "Interface (1/2)", "conclusion": "success"},
                  {"name": "Interface (2/2)", "conclusion": "cancelled"}], ROUGE),
        ([vert], [{"name": "Interface (2/2)", "conclusion": "success"},
                  {"name": "Interface (1/2)", "conclusion": "success"}], OK),
        # Le run d'une PR juge la réunion de sa tête et de `main`, pas le commit : il ne prouve rien ici.
        ([{**vert, "event": "pull_request"}], [interface], INCONNU),
        ([{**vert, "databaseId": 3, "event": "pull_request"}, vert], [interface], OK),
        ([{**vert, "databaseId": 3, "event": "pull_request"}, {**vert, "conclusion": "failure"}], [interface], ROUGE),
        ([{c: v for c, v in vert.items() if c != "event"}], [interface], INCONNU),
        # La CI à la demande (#826) juge le commit exact : ses jobs portent le nom de celui qui l'appelle.
        ([demande], [appele, saute], OK), ([demande], [saute], ROUGE),
        ([demande], [appele, {**appele, "name": "Complète / Unitaires", "conclusion": "failure"}], ROUGE),
        ([{**demande, "status": "queued"}], [], INCONNU),
        # Deux preuves du même commit : la plus récente parle, dans quelque ordre que gh les rende.
        ([{**vert, "conclusion": "cancelled"}, demande], [appele, saute], OK),
        ([vert, {**demande, "conclusion": "failure"}], [appele], ROUGE),
    ]
    for runs, jobs, attendu in cas:
        if juger_ci(runs, jobs)[0] != attendu:
            rate.append(f"CI {runs} {jobs} : {attendu} attendu")
    appel = (RACINE / ".github/workflows/ci-a-la-demande.yml").read_text(encoding="utf-8")
    if f"    name: {APPELANT.removesuffix(' / ')}\n    uses: ./.github/workflows/ci.yml\n" not in appel:
        rate.append(f"ci-a-la-demande.yml : le job qui appelle ci.yml ne se nomme plus « {APPELANT.removesuffix(' / ')} »")
    a, b = "a" * 40, "b" * 40
    for args, attendu in [((a, a, "", True, None, False), OK), ((a, b, "", True, None, False), ROUGE),
                          ((a, a, " M x", True, None, False), ROUGE), ((a, a, "", False, None, False), INCONNU),
                          ((a, b, "", True, a, True), OK),            # l'archive, en retard sur main (#482)
                          ((a, b, "", True, b, True), ROUGE),         # HEAD n'est pas le commit donné
                          ((a, b, "", True, a, False), ROUGE),        # le commit donné n'est pas publié
                          ((a, b, " M x", True, a, True), ROUGE)]:
        if juger_clone(*args)[0] != attendu:
            rate.append(f"clone {args[1][:1]} {args[4] and args[4][:1]} {args[5]} : {attendu} attendu")
    for proprietes, attendu in [({"CFBundleShortVersionString": "1.3", "CFBundleVersion": "4"}, OK),
                                ({"CFBundleShortVersionString": "1.3.0", "CFBundleVersion": "4"}, OK),
                                ({"CFBundleShortVersionString": "1.3", "CFBundleVersion": "5"}, ROUGE),
                                ({"CFBundleShortVersionString": "1.2", "CFBundleVersion": "4"}, ROUGE),
                                (None, INCONNU)]:
        if juger_archive(proprietes, ("1.3.0", "4"))[0] != attendu:
            rate.append(f"archive {proprietes} : {attendu} attendu")
    for args, attendu in [((("1.2.0", "3"), "v1.2.0", None, "v1.1.0", ("1.1.0", "2")), OK),
                          ((("1.2.0", "2"), "v1.2.0", None, "v1.1.0", ("1.1.0", "2")), ROUGE),
                          ((("1.1.0", "3"), "v1.1.0", "4a3ffa7", "v1.1.0", ("1.1.0", "2")), ROUGE),
                          ((("1.2.0", "3"), "v1.2.0", None, "v1.1.0", None), INCONNU)]:
        if juger_version(*args)[0] != attendu:
            rate.append(f"version {args} : {attendu} attendu")
    # Sans déclaration (rouge ou INCONNU), AUCUNE commande git : ni posée, ni poussée (#789).
    for etat, attendu, commandes in [(ROUGE, 1, 0), (INCONNU, 2, 0), (OK, 0, 2)]:
        jouees: list[tuple] = []
        code, _ = etiqueter("v1.5.0", a, lambda *_: (etat, "x"), lambda *c: (jouees.append(c), (0, ""))[1])
        if (code, len(jouees)) != (attendu, commandes):
            rate.append(f"étiquette sur {etat} : sortie {code}, {len(jouees)} commandes")
    rate += autotest_poussee()
    code, texte = etiqueter("v1.5.0", a, lambda *_: (OK, "x"),
                            lambda *c: (0, "") if "-a" in c else (1, f"refus de {c[1]}"))
    if code != 1 or "refus de push" not in texte or "refus de tag" not in texte or "retirée" in texte:
        rate.append(f"retrait refusé : les deux erreurs sont attendues, {code} {texte}")
    for etats, attendu in [([OK, OK], 0), ([OK, INCONNU], 2), ([INCONNU, ROUGE], 1), ([], 2)]:
        if verdict([("x", e, "") for e in etats]) != attendu:
            rate.append(f"verdict {etats} : {attendu} attendu")
    for r in rate:
        print(f"❌ autotest : {r}")
    print("✅ avant_soumission : autotest" if not rate else f"── {len(rate)} cas en échec")
    return 1 if rate else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--autotest", action="store_true")
    parser.add_argument("--confirme", default="", help=f"ce que Philippe a vu : {','.join(CONFIRMATIONS)}")
    parser.add_argument("--etiqueter", action="store_true", help="tout vert : pose et pousse vX.Y.Z")
    parser.add_argument("--rapport", type=pathlib.Path, help="écrit le compte rendu (Markdown) dans ce fichier")
    parser.add_argument("--commit-archive", help="le commit de l'archive, en retard sur origin/main (#482)")
    parser.add_argument("--archive", type=pathlib.Path, help="le .xcarchive de ce commit (avec --commit-archive)")
    args = parser.parse_args()
    if args.autotest:
        return autotest()
    if bool(args.commit_archive) != bool(args.archive):
        print("❓ --commit-archive et --archive vont ensemble : le commit, et l'archive qui le prouve (#482)")
        return 2
    inconnues = {c for c in args.confirme.split(",") if c} - set(CONFIRMATIONS)
    if inconnues:
        print(f"❓ --confirme : {', '.join(sorted(inconnues))} inconnu(s) ; permis : {', '.join(CONFIRMATIONS)}")
        return 2
    faites, etiquette, sha = etapes({c for c in args.confirme.split(",") if c}, args.commit_archive, args.archive)
    sortie = verdict(faites)
    lignes = [f"## Contrôle avant soumission — {etiquette or '?'} sur {sha[:7]}", "", "| Étape | État | Détail |",
              "|---|---|---|", *(f"| {n} | {e} | {d.replace('|', '/')} |" for n, e, d in faites), ""]
    if sortie == 0 and args.etiqueter and etiquette:
        sortie, compte_rendu = etiqueter(etiquette, sha)
        lignes.append(compte_rendu)
    etats = {n: e for n, e, _ in faites}
    if etiquette and coprofirst.a_proposer(etats.get("déclaration coprofirst"), etats.get("clone"),
                                           porteur(etiquette), sha):
        lignes.append(coprofirst.a_declarer(etiquette, _plancher.VERSION, sha))
    lignes.append("Parité avec l'Android : une occasion de sortir ensemble, pas une condition (18/11/2026) — "
                  "matrice coprofirst-android#12.")
    lignes.append({0: "✅ tout est vert : la soumission peut être proposée à Philippe.",
                   1: "❌ un rouge : rien ne se soumet.", 2: "❓ un INCONNU : rien ne se soumet."}[sortie])
    print("\n".join(lignes))
    if args.rapport:
        args.rapport.write_text("\n".join(lignes) + "\n", encoding="utf-8")
    return sortie


if __name__ == "__main__":
    sys.exit(main())
