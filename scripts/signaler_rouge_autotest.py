# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'autotest de `signaler_rouge.py` : il reçoit l'alerte (`s`) et n'en recopie rien (#841)."""

from __future__ import annotations

import contextlib
import io
import json
import pathlib
import subprocess
import tempfile
import time
from datetime import datetime, timedelta, timezone

from causes_ci_autotest import deposer, etape, job, resume


def autotest(s) -> bool:
    t = datetime(2026, 11, 24, 12, tzinfo=timezone.utc)
    ici = ["j / a"]
    hier = [{"number": 7, "author": {"login": "app/github-actions"}, "createdAt": "2026-11-23T06:00:00Z",
             "body": s.causes_ci.marque("j / a"), "comments": []}]
    recent = [{**hier[0], "createdAt": "2026-11-24T11:30:00Z"}]
    ok = s.decider("push", "refs/heads/main", "CI", [], ici, t)[0] == "creer"
    ok &= s.decider("schedule", "refs/heads/main", "CI", hier, ici, t) == ("commenter", "7")
    ok &= s.decider("schedule", "refs/heads/main", "CI", recent, ici, t)[0] == "rien"
    ok &= s.decider("pull_request", "refs/pull/3/merge", "CI", [], ici, t)[0] == "rien"
    ok &= s.decider("push", "refs/heads/claude/x", "CI", [], ici, t)[0] == "rien"
    alerte = f"      - name: Alerte\n        if: failure() || cancelled()\n        {s.ACTION}\n"
    sain = "permissions:\n  issues: write\njobs:\n  a:\n    steps:\n      - run: x\n" + alerte
    action = (f"runs:\n  using: composite\n  steps:\n    - env:\n        GH_TOKEN: ${{{{ github.token }}}}\n"
              f"        ETAT_JOB: ${{{{ job.status }}}}\n        JOB_ID: ${{{{ job.check_run_id }}}}\n      run: {s.PAS}\n")
    ok &= s.ecarts({"w.yml": sain}, action) == []
    ok &= len(s.ecarts({"w.yml": sain.replace(s.ACTION, f"run: {s.PAS}")}, action)) == 1             # recopiée en ligne
    ok &= s.ecarts({"w.yml": sain.replace("      - run: x\n", f"      # {s.PAS}\n      - run: x\n")}, action) == []
    ok &= s.ecarts({"w.yml": sain.replace("- name: Alerte\n        if:", "- if:")}, action) == []  # le pas sans nom
    ok &= len(s.ecarts({"w.yml": sain.replace("- name: Alerte\n        if: failure() || ", "- if: ")}, action)) == 1
    ok &= len(s.ecarts({"w.yml": sain}, None)) == 1                                              # action absente
    ok &= len(s.ecarts({"w.yml": sain}, action.replace("GH_TOKEN", "JETON"))) == 1              # sans le jeton
    ok &= len(s.ecarts({"w.yml": sain}, action.replace("ETAT_JOB", "ETAT"))) == 1               # sans l'état du job
    ok &= len(s.ecarts({"w.yml": sain}, action.replace("JOB_ID", "JOB"))) == 1                  # sans le job
    ok &= len(s.ecarts({"w.yml": sain}, action + "    - run: apres\n")) == 1                    # pas en dernier
    ok &= len(s.ecarts({"w.yml": sain}, action.replace("composite", "node20"))) == 1           # pas composite
    ok &= len(s.ecarts({"w.yml": sain + "  b:\n    steps:\n      - run: y\n"}, action)) == 1          # un job muet
    ok &= len(s.ecarts({"w.yml": sain.replace("        if: failure() || cancelled()\n", "")}, action)) == 1  # sans condition
    muet = sain.replace(" || cancelled()", "")
    ok &= len(s.ecarts({"w.yml": muet}, action)) == 1                                                    # coupure muette
    annule = muet.replace("jobs:\n", "concurrency:\n  group: g\n  cancel-in-progress: true\njobs:\n")
    ok &= s.ecarts({"w.yml": annule}, action) == []                                                      # annuler est la règle
    ok &= s.ecarts({"w.yml": sain.replace("|| cancelled()", "|| cancelled() || needs.a.result != 'success'")}, action) == []
    ok &= len(s.ecarts({"w.yml": sain + "      - run: apres\n"}, action)) == 1                         # pas le dernier
    ok &= len(s.ecarts({"w.yml": sain.replace("  issues: write\n", "")}, action)) == 1                # sans le droit
    ok &= len(s.ecarts({"depot-a-jour.yml": sain}, action)) == 1                                         # dispense sans objet
    ok &= s.ecarts({}, action) != []
    propre = sain.replace("      - run: x\n", "      - name: Ticket\n        id: t\n        run: gh issue create\n")
    ok &= len(s.ecarts({"w.yml": propre}, action)) == 1                                                  # deux tickets
    taire = "if: (failure() || cancelled()) && steps.%s.outcome != 'success'"
    ok &= s.ecarts({"w.yml": propre.replace("if: failure() || cancelled()", taire % "t")}, action) == []
    ok &= len(s.ecarts({"w.yml": propre.replace("if: failure() || cancelled()", taire % "u")}, action)) == 1
    sortie: list[list[str]] = []

    def gh(args: list[str]) -> str:
        sortie.append(args)
        return "[]" if args[:2] == ["issue", "list"] else "https://x/1\n"
    env = {"GITHUB_REPOSITORY": "d/r", "GITHUB_WORKFLOW": "CI", "GITHUB_EVENT_NAME": "push", "GITHUB_REF": "refs/heads/main"}
    with contextlib.redirect_stdout(io.StringIO()):
        ok &= s.signaler(env, gh) == 0 and sortie[-1][:2] == ["issue", "create"]

    def joue(faux) -> tuple[int, list[str]]:
        dit = io.StringIO()
        with contextlib.redirect_stdout(dit):
            code = s.signaler(env, faux)
        return code, [x for x in dit.getvalue().splitlines() if not x.startswith("signaler_rouge : cause — ")]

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
    ok &= autotest_remplace(s, env)
    return autotest_silence(s, env) and bool(ok)


def autotest_remplace(s, env: dict) -> bool:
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
            code = s.signaler(env_, faux(gh, appels))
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
        ok &= s.signaler(juge, casse) == 0                    # question en échec : l'alerte part quand même
    ok &= s.remplacant("100", [{"id": "x"}]) is None and s.remplacant("100", []) is None
    return bool(ok)


def autotest_silence(s, env: dict) -> bool:
    """#841 : le silence vaut pour une cause. Un GitHub simulé garde ses tickets d'un rouge à l'autre."""
    rouges = []

    def deroule(*suite) -> int:
        """Les écritures de l'alerte (création comprise) au fil de la suite : un job tombé (dict), des
        heures (int), ou un commentaire à la main (str ; « recopie » reprend le signalement)."""
        tickets: list[dict] = []
        ecritures = 0
        servi: dict = {}

        def instant() -> str:
            return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

        def gh(args: list[str]) -> str:
            nonlocal ecritures
            if args[0] == "api":
                return json.dumps(servi["job"])
            if args[1] == "list":
                return json.dumps([{k: t[k] for k in ("number", "title", "updatedAt")} for t in tickets])
            if args[1] == "view":
                if servi.get("muet"):
                    raise subprocess.CalledProcessError(1, "gh", stderr="HTTP 502")
                return json.dumps(next(t for t in tickets if str(t["number"]) == args[2]))
            ecritures += 1
            ecrit = {"body": args[args.index("--body") + 1], "createdAt": instant()}
            if args[1] == "create":
                tickets.append({**ecrit, "number": 1, "title": args[args.index("--title") + 1], "comments": [],
                                "author": {"login": "app/github-actions"}, "updatedAt": instant()})
            else:
                tickets[0]["comments"].append({**ecrit, "author": {"login": "github-actions"}})
                tickets[0]["updatedAt"] = instant()
            return "https://x/1\n"

        with tempfile.TemporaryDirectory() as d:
            for geste in suite:
                if isinstance(geste, int):
                    for objet in [*tickets, *(c for t in tickets for c in t["comments"])]:
                        for cle in {"createdAt", "updatedAt"} & objet.keys():
                            date = datetime.fromisoformat(objet[cle].replace("Z", "+00:00")) - timedelta(hours=geste)
                            objet[cle] = date.strftime("%Y-%m-%dT%H:%M:%SZ")
                elif isinstance(geste, str):
                    texte = tickets[0]["body"] if geste == "recopie" else geste
                    tickets[0]["comments"].append({"body": texte, "createdAt": instant(), "author": {"login": "philippe"}})
                    tickets[0]["updatedAt"] = instant()
                else:
                    servi = geste
                    temp = pathlib.Path(d) / "temp"
                    temp.mkdir(exist_ok=True)
                    for vieux in temp.iterdir():
                        vieux.unlink()
                    deposer(pathlib.Path(d), geste.get("fichiers", {}))
                    ici = {**env, "GITHUB_RUN_ID": "100", "JOB_ID": "7", "RUNNER_TEMP": str(temp)}
                    for note in geste.get("notes", ()):
                        s.causes_ci.noter(ici, *note)
                    with contextlib.redirect_stdout(io.StringIO()):
                        s.signaler(ici, gh, pathlib.Path(d), lambda _: None)
        return ecritures

    def cas(libelle: str, obtenu: int, attendu: int) -> None:
        if obtenu != attendu:
            rouges.append(f"❌ {libelle} : {obtenu} écriture(s), attendu {attendu}")

    def tombe(*etapes: str, nom: str = "Interface (1/7)", **reste) -> dict:
        return {"job": job(*(etape(e, "failure") for e in etapes), nom=nom), **reste}

    def test(*noms: str, nom: str = "Interface (1/7)") -> dict:
        return tombe("Tests", nom=nom, fichiers={"resume.json": resume(*noms)})

    a, b, panne = tombe("a"), tombe("b"), ("panne",)
    cas("deux tests différents en une heure", deroule(test("F/un()"), 1, test("F/deux()")), 2)
    cas("deux fois le même test", deroule(test("F/un()"), 1, test("F/un()")), 1)
    cas("un test neuf avec le connu", deroule(test("F/un()"), 1, test("F/deux()", "F/un()"), 1, test("F/deux()")), 2)
    cas("le même test dans un autre lot", deroule(test("F/un()"), 1, test("F/un()", nom="Interface (2/7)")), 2)
    cas("deux étapes en une heure", deroule(a, 1, b), 2)
    cas("deux fois la même étape", deroule(a, 1, a), 1)
    cas("la même étape d'un autre job", deroule(a, 1, tombe("a", nom="Unitaires")), 2)
    cas("la même, 13 h après", deroule(a, 13, a), 2)
    cas("un commentaire à la main ne prolonge rien", deroule(a, 13, "on regarde", a), 2)
    cas("… même s'il recopie le signalement", deroule(a, 13, "recopie", a), 2)
    cas("un commentaire à la main ne coupe rien non plus", deroule(a, 1, "on regarde", a), 1)
    cas("a, b, puis a", deroule(a, 1, b, 1, a), 2)
    cas("b ne prolonge pas le silence de a", deroule(a, 7, b, 6, a), 3)
    cas("deux étapes, dont une neuve", deroule(a, 1, tombe("a", "b"), 1, b), 2)
    cas("même étape, un autre contrôle", deroule(tombe("a", notes=[("ecart", "x")]), 1, tombe("a", notes=[("ecart", "y")])), 2)
    cas("cause illisible : à chaque fois", deroule(tombe(), 1, tombe()), 2)
    cas("histoire illisible : l'alerte part", deroule(a, 1, tombe("a", muet=True)), 2)
    cas("panne distante sur trois jobs",
        deroule(*(x for n in "123" for x in (tombe("Outillage", nom=f"Interface ({n}/7)", notes=[panne]), 1))), 1)
    cas("un écart pendant la panne", deroule(tombe("a", notes=[panne]), 1, tombe("a", notes=[panne, ("ecart", "x")])), 2)
    print("\n".join(rouges), end="\n" if rouges else "")
    return not rouges
