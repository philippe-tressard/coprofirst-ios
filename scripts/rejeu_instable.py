#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le test d'interface tombé se rejoue seul, une fois, et cela s'écrit (#856).

Décision de Philippe, 27/12/2026. Hors des causes déclarées du runner (`bilan_tests_ui.CAUSES_RELANCE`), un
test instable faisait relancer un lot entier, à la main, une heure plus tard. `tests-simulateur.sh` demande
ici si les tests tombés se rejouent, sur le simulateur encore démarré, eux seuls. Passés, le job est vert et
chaque test se CONSIGNE ; tombés encore, il reste rouge.

Ne se rejoue pas, et reste rouge :
- plus de `REJOUABLES` tests tombés, ou un test qui n'est pas d'interface : ce n'est plus un test instable ;
- un test déjà consigné `SEUIL - 1` fois en `JOURS` jours : à sa troisième chute il se répare ;
- un registre illisible (au poste, sans jeton ; en CI, API muette) : le compte est INCONNU, donc rien ne se rejoue.

Le registre : un artefact `instable-<Classe>.<méthode>` par test, gardé `JOURS` jours, qui porte le résultat
de la chute (captures, arbre d'accessibilité). Il se dépose par l'action `consigner-instables`, et se compte
par l'API. Un échec que le rejeu ne lève pas n'y entre pas : c'est un vrai rouge. Jumeau de
`rejeu_instable.py` de coprofirst-android (#755).

Usage : rejeu_instable.py decider <résumé.json>                (un `-only-testing:` par test, sortie 0 ;
                                                               sinon le motif sur l'erreur standard, sortie 1)
        rejeu_instable.py consigner <résumé.json> <résultat>…  (les tests rejoués verts)
        rejeu_instable.py --noms                               (les tests consignés, pour GITHUB_OUTPUT)
        rejeu_instable.py --autotest
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import pathlib
import shutil
import sys
import tempfile
import urllib.parse
from collections.abc import Callable
from datetime import datetime, timedelta, timezone

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))  # `python3 -I` ne l'y met pas
import api_github  # noqa: E402
import bilan_tests_ui as bilan  # noqa: E402

REJOUABLES, SEUIL, JOURS = 2, 3, 14
CONSIGNES = pathlib.Path(os.environ.get("INSTABLES", ".build/instables"))


def tombes(resume: dict) -> list[str] | None:
    """Les tests tombés (« Classe.méthode ») ; None si ce n'est pas l'affaire de tests d'interface isolés."""
    try:
        lus = {(e["targetName"], e["testIdentifierString"]) for e in resume["testFailures"]}
        nombre = int(resume["failedTests"])
    except (KeyError, TypeError, ValueError):
        return None
    if not 0 < len(lus) == nombre <= REJOUABLES:
        return None
    if any(cible != bilan.CIBLE_INTERFACE or not bilan.IDENTIFIANT.match(ident) for cible, ident in lus):
        return None
    return sorted(ident.removesuffix("()").replace("/", ".") for _, ident in lus)


def chutes(test: str, depot: str, lire: Callable[[str], dict], maintenant: datetime) -> int:
    nom = urllib.parse.quote(f"instable-{test}", safe="")
    artefacts = lire(f"repos/{depot}/actions/artifacts?name={nom}&per_page=100")["artifacts"]
    return sum(maintenant - datetime.fromisoformat(a["created_at"].replace("Z", "+00:00")) < timedelta(days=JOURS)
               for a in artefacts)


def refus(tests: list[str] | None, env: dict, lire: Callable[[str], dict], maintenant: datetime) -> str | None:
    """Pourquoi ces tests ne se rejouent pas ; None s'ils se rejouent."""
    if tests is None:
        return f"plus de {REJOUABLES} tests tombés, ou une suite interrompue"
    if not env.get("GH_TOKEN") or not env.get("GITHUB_REPOSITORY"):
        return "registre des tests instables INCONNU (ni jeton ni dépôt)"
    try:
        comptes = {t: chutes(t, env["GITHUB_REPOSITORY"], lire, maintenant) for t in tests}
    except api_github.ILLISIBLE as e:
        return f"registre des tests instables INCONNU ({type(e).__name__} : {e})"
    uses = [f"{t} ({n + 1}e chute en {JOURS} jours)" for t, n in comptes.items() if n >= SEUIL - 1]
    return f"à réparer, plus à rejouer : {', '.join(uses)}" if uses else None


def decider(resume: dict, env: dict, lire: Callable[[str], dict]) -> tuple[int, str, list[str]]:
    """(sortie, motif, `-only-testing:`)."""
    tests = tombes(resume)
    motif = refus(tests, env, lire, datetime.now(timezone.utc))
    if motif:
        return 1, f"rejeu du test tombé : non — {motif}", []
    return 0, f"tombé, aucune cause du runner : {', '.join(tests)}", \
        [f"-only-testing:{bilan.CIBLE_INTERFACE}/{t.replace('.', '/')}" for t in tests]


def consigner(tests: list[str], resultats: list[pathlib.Path], env: dict) -> None:
    for test in tests:
        dossier = CONSIGNES / f"instable-{test}"
        dossier.mkdir(parents=True, exist_ok=True)
        for r in filter(pathlib.Path.exists, resultats):
            if r.is_dir():
                shutil.copytree(r, dossier / r.name, dirs_exist_ok=True)
            else:
                shutil.copy2(r, dossier / r.name)
        print(f"::warning::{test} : tombé, puis passé seul au rejeu — consigné, à réparer à la {SEUIL}e chute en {JOURS} jours (#856)")
    if env.get("GITHUB_STEP_SUMMARY"):
        with open(env["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as resume:
            resume.write("### Tests instables, passés au rejeu\n" + "".join(f"- `{t}`\n" for t in tests) + "\n")


def noms() -> list[str]:
    """`un=` et `deux=` : les dossiers à déposer, un artefact par test (`consigner-instables`)."""
    trouves = sorted(d.name for d in CONSIGNES.glob("instable-*")) if CONSIGNES.is_dir() else []
    return [f"{cle}={nom}" for cle, nom in zip(("un", "deux"), trouves + ["", ""])]


def autotest() -> bool:
    env = {"GH_TOKEN": "x", "GITHUB_REPOSITORY": "x/y"}
    maintenant = datetime.now(timezone.utc)
    rates: list[str] = []

    def cas(nom: str, obtenu, attendu) -> None:
        if obtenu != attendu:
            rates.append(nom)
            print(f"❌ {nom} : {obtenu!r} (attendu {attendu!r})")

    def resume(*idents: str, cible="CoproFirstUITests", nombre=None) -> dict:
        return {"result": "Failed", "failedTests": len(set(idents)) if nombre is None else nombre,
                "testFailures": [{"targetName": cible, "testIdentifierString": i, "failureText": "x"} for i in idents]}

    def registre(*ages: int) -> Callable[[str], dict]:
        dates = [(maintenant - timedelta(days=j, hours=1)).isoformat().replace("+00:00", "Z") for j in ages]
        return lambda _: {"artifacts": [{"created_at": d} for d in dates]}

    def muet(_: str) -> dict:
        raise OSError("502")

    un, deux = "AUITests/testA()", "BUITests/testB()"
    filtre = ["-only-testing:CoproFirstUITests/AUITests/testA"]
    for nom, r, lire, jeton, attendu in (
        ("un test tombé", resume(un), registre(), env, filtre),
        ("deux échecs du même test", resume(un, un), registre(), env, filtre),
        ("deux tests", resume(un, deux), registre(), env, [*filtre, "-only-testing:CoproFirstUITests/BUITests/testB"]),
        ("trois tests", resume(un, deux, "CUITests/testC()"), registre(), env, []),
        ("un test unitaire", resume(un, cible="CoproFirstTests"), registre(), env, []),
        ("un identifiant inattendu", resume("testLibre()"), registre(), env, []),
        ("un résumé qui se contredit", resume(un, nombre=2), registre(), env, []),
        ("un résumé sans échec", resume(), registre(), env, []),
        ("un résumé illisible", {}, registre(), env, []),
        ("deuxième chute", resume(un), registre(3), env, filtre),
        ("troisième chute", resume(un), registre(3, 9), env, []),
        ("chutes de plus de 14 jours", resume(un), registre(15, 20), env, filtre),
        ("registre illisible", resume(un), muet, env, []),
        ("sans jeton (au poste)", resume(un), registre(), {}, []),
    ):
        code, _, filtres = decider(r, jeton, lire)
        cas(nom, (code, filtres), (0 if attendu else 1, attendu))
    with tempfile.TemporaryDirectory() as d, contextlib.chdir(d), contextlib.redirect_stdout(io.StringIO()) as dit:
        paquet, journal = pathlib.Path("tests.xcresult"), pathlib.Path("tests.log")
        paquet.mkdir()
        (paquet / "Info.plist").write_text("x", encoding="utf-8")
        journal.write_text("x", encoding="utf-8")
        vides = noms()
        consigner(tombes(resume(un, deux)), [paquet, journal], {})
        consignes, faits = noms(), sorted(str(f.relative_to(CONSIGNES)) for f in CONSIGNES.rglob("*") if f.is_file())
        avertis = dit.getvalue().count("::warning::")
    cas("rien à consigner", vides, ["un=", "deux="])
    cas("deux tests consignés", consignes, ["un=instable-AUITests.testA", "deux=instable-BUITests.testB"])
    cas("le résultat de la chute gardé", faits, [f"instable-{t}/{f}" for t in ("AUITests.testA", "BUITests.testB")
                                                 for f in ("tests.log", "tests.xcresult/Info.plist")])
    cas("chaque test consigné se dit", avertis, 2)
    print("✅ rejeu_instable : autotest" if not rates else f"❌ rejeu_instable : {len(rates)} cas en échec")
    return not rates


def main(args: list[str]) -> int:
    if args == ["--autotest"]:
        return 0 if autotest() else 1
    if args == ["--noms"]:
        print("\n".join(noms()))
        return 0
    if len(args) >= 2 and args[0] in ("decider", "consigner"):
        try:
            resume = json.loads(pathlib.Path(args[1]).read_text(encoding="utf-8"))
        except (OSError, ValueError) as e:
            print(f"rejeu du test tombé : non — résumé illisible ({e})", file=sys.stderr)
            return 1
        if args[0] == "consigner":
            consigner(tombes(resume) or [], [pathlib.Path(a) for a in args[2:]], dict(os.environ))
            return 0
        code, motif, filtres = decider(resume, dict(os.environ), api_github.lire)
        print(motif, file=sys.stderr)
        print("\n".join(filtres), end="\n" if filtres else "")
        return code
    print("usage : rejeu_instable.py decider <résumé> | consigner <résumé> <résultat>… | --noms | --autotest", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
