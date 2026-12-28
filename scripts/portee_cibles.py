#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La portée PAR CIBLE d'une PR : quels jobs macOS de `ci.yml` elle joue (#459).

Le compte n'a que 5 places macOS ; un run complet en prend 12 jobs, 340 à 400 minutes-macOS.
Une PR de l'Apple TV seule jouait les six lots d'interface de l'iPhone (~220 min) et l'iPad ;
une PR de l'iPhone seul, l'Apple TV et la montre. Ce script lit la liste des fichiers changés
(un chemin par ligne, sur l'entrée standard) et écrit, seule ligne de la sortie standard,
`jouer=<liste JSON des jobs>` ; chaque job macOS de `ci.yml` se garde par
`if: contains(fromJSON(needs.detection.outputs.jouer), '<job>')`.

La carte « fichier → cibles » se DÉRIVE de `project.yml` : chaque valeur du bloc d'une cible qui
désigne un fichier ou un dossier existant (sources, Info.plist, entitlements…) appartient à cette
cible ; un fichier partagé relance TOUTES les cibles qui le lisent. Les `excludes` ne retirent
rien (sur-approximation : une PR joue trop, jamais trop peu). Chaque cible a sa FAMILLE
(`famille_de_cible`), chaque famille ses jobs (`JOBS`) ; une cible sans famille rend
`--verifier` rouge.

Composé avec `HORS_BUILD` (#486) : un fichier de documentation ou d'outillage hors build
(`ci_documentation_seule.hors_macos`) n'entre dans aucune famille — une PR qui ne touche qu'eux
ne joue aucun job macOS, comme avant.

Défaut fermé : une liste vide ou illisible, un push sur `main` (la liste vide), un fichier que
ni la carte ni la liste hors build ne classent (`project.yml`, `Paquets/`, un script, le
workflow, `outillage.env`…) jouent TOUT.

Ce qui suit toute famille, déclaré (`SOCLE`) : `unitaires` porte SwiftLint `--strict`, seul en
CI à lire le Swift de TOUTES les cibles (`scripts/portee.py`) — une PR de la montre ne fusionne
pas sans lui ; il attend `construire`, qui le suit donc. L'archive (`archive-montre`) est le seul
build Release de l'iPhone : elle suit l'iPhone ET la montre (#406).

Une PR en BROUILLON (`BROUILLON=true` dans l'environnement) ne joue aucun job macOS (#826) : l'agrégat
s'y saute sous un AUTRE nom, gris, et le check requis n'est jamais rapporté (#856) — il était rouge jusqu'au
27/12/2026 ; tout part quand elle devient « prête ».

Sur `main`, chaque job parle pour lui-même : la portée ne vaut que pour les PR.

`--autotest` : un fichier de la TV, de la montre, partagé, inconnu, une liste vide, la
documentation seule. `--verifier` : chaque cible de `project.yml` a sa famille, et la carte se
lit (au moins un chemin par cible).
"""

from __future__ import annotations

import json
import os
import pathlib
import re
import sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "scripts"))
import ci_documentation_seule  # noqa: E402  (la documentation et la liste « hors build », #204, #486)
import projet_entier  # noqa: E402  (project.yml et ses inclusions, en un texte, #675)
import signaler_rouge  # noqa: E402  (les jobs d'un workflow, au texte)

#: Les jobs macOS de `ci.yml` par famille de cibles.
JOBS = {
    "iphone": ("construire", "unitaires", "interface", "echantillons", "archive-montre"),
    "tv": ("ecran-de-hall",),
    "montre": ("montre", "archive-montre"),
}
#: Joués dès qu'une famille l'est : SwiftLint (dans `unitaires`) lit le Swift de toutes les
#: cibles, et `unitaires` attend le build commun (`construire`).
SOCLE = ("construire", "unitaires")
TOUS = tuple(sorted({j for jobs in JOBS.values() for j in jobs} | set(SOCLE)))
#: Une clé de cible, au retrait 2 sous `targets:`.
CIBLE = re.compile(r"^  ([A-Za-z0-9_]+):\s*$")


def famille_de_cible(nom: str) -> str | None:
    """La famille d'une cible de `project.yml`, ou None (une cible neuve à déclarer)."""
    if nom.startswith("CoproFirstTV"):
        return "tv"
    if nom.startswith("CoproFirstWatch"):
        return "montre"
    return "iphone" if nom in ("CoproFirst", "CoproFirstAvertissement", "CoproFirstTests", "CoproFirstUITests") else None


def blocs_des_cibles(projet: str) -> dict[str, list[str]]:
    """PURE : les lignes de chaque cible du bloc `targets:` de `project.yml`."""
    if "\ntargets:\n" not in projet:
        return {}
    bloc = projet.split("\ntargets:\n", 1)[1]
    bloc = re.split(r"(?m)^\S", bloc, maxsplit=1)[0]  # jusqu'à la clé suivante du premier niveau
    cibles: dict[str, list[str]] = {}
    courante = None
    for ligne in bloc.splitlines():
        if m := CIBLE.match(ligne):
            courante = m.group(1)
            cibles[courante] = []
        elif courante:
            cibles[courante].append(ligne)
    return cibles


def chemins_cites(lignes: list[str]) -> list[str]:
    """PURE : les valeurs du bloc d'une cible qui DÉSIGNENT un chemin — `path:`, un réglage
    `…FILE`, `…PATH` ou `…ENTITLEMENTS`, un élément nu de `sources:`. Jamais `- target: X` ni
    `TEST_TARGET_NAME: X` : le nom d'une cible n'est pas son dossier."""
    valeurs, parents = [], []  # parents : (retrait, clé)
    for brute in lignes:
        ligne = brute.split(" #", 1)[0].rstrip()
        if not ligne.strip() or ligne.lstrip().startswith("#"):
            continue
        retrait = len(ligne) - len(ligne.lstrip(" -"))
        while parents and parents[-1][0] >= retrait:
            parents.pop()
        m = re.match(r"^\s*(-\s+)?([\w.-]+):\s*(.*)$", ligne)
        if m:
            cle, valeur = m.group(2), m.group(3).strip().strip('"')
            if not valeur:
                parents.append((retrait, cle))
            elif cle == "path" or re.search(r"(?:FILE|PATH|ENTITLEMENTS)$", cle):
                valeurs.append(valeur)
        elif (n := re.match(r"^\s*-\s+\"?([^\"]+?)\"?\s*$", ligne)) and parents and parents[-1][1] == "sources":
            valeurs.append(n.group(1))
    return valeurs


def carte(projet: str, existe) -> dict[str, list[str]]:
    """PURE (`existe` : chemin → bool) : chaque cible → les chemins existants que son bloc cite."""
    return {cible: sorted({v.rstrip("/") for v in chemins_cites(lignes) if not v.startswith("$") and existe(v.rstrip("/"))})
            for cible, lignes in blocs_des_cibles(projet).items()}


def cibles_de(chemin: str, lue: dict[str, list[str]]) -> set[str]:
    """Les cibles qui lisent ce fichier : il est un de leurs chemins, ou sous l'un d'eux."""
    return {c for c, chemins in lue.items() if any(chemin == p or chemin.startswith(p + "/") for p in chemins)}


def jouer(chemins: list[str], lue: dict[str, list[str]], brouillon: bool = False) -> tuple[list[str], str]:
    """PURE : (jobs à jouer, motif). Défaut fermé : TOUS."""
    if brouillon:
        return [], "PR en brouillon : aucun job macOS avant « prête », le check requis manque (#826, #856)"
    chemins = [c.strip() for c in chemins if c.strip()]
    if not chemins:
        return list(TOUS), "liste vide (push sur main, ou illisible) : tout se joue"
    if not lue:
        return list(TOUS), "carte des cibles illisible (project.yml) : tout se joue"
    familles: set[str] = set()
    for chemin in chemins:
        if ci_documentation_seule.hors_macos(chemin):
            continue
        cibles = cibles_de(chemin, lue)
        sans = sorted(c for c in cibles if famille_de_cible(c) is None)
        if not cibles or sans:
            return list(TOUS), f"{chemin} : {'cible sans famille ' + ', '.join(sans) if sans else 'hors de toute cible'} — tout se joue"
        familles |= {famille_de_cible(c) for c in cibles}
    if not familles:
        return [], f"{len(chemins)} fichier(s), tous hors du build et des tests : macOS sauté (#204, #486)"
    jobs = sorted(set(SOCLE) | {j for f in familles for j in JOBS[f]})
    return jobs, f"familles {', '.join(sorted(familles))} : {len(jobs)} job(s) macOS sur {len(TOUS)}"


def ecarts(projet: str, existe) -> list[str]:
    """`--verifier` : chaque cible a sa famille, et la carte se lit."""
    lue = carte(projet, existe)
    if not lue:
        return ["❓ INCONNU : aucune cible lue dans project.yml"]
    fautes = [f"❌ project.yml, cible « {c} » : aucune famille (famille_de_cible, scripts/portee_cibles.py) — "
              "la déclarer, et ses jobs dans JOBS (#459)" for c in sorted(lue) if famille_de_cible(c) is None]
    fautes += [f"❓ INCONNU : project.yml, cible « {c} » : aucun chemin lu — sa portée ne se dérive pas"
               for c, chemins in sorted(lue.items()) if not chemins]
    return fautes


#: L'état de brouillon, lu par la détection ET par l'agrégat (#826) : `false` hors d'une PR.
BROUILLON = "BROUILLON: ${{ github.event.pull_request.draft == true }}"
#: Les trois types par défaut de GitHub, qu'une liste écrite REMPLACE, et le passage à « prête ».
TYPES = {"opened", "synchronize", "reopened", "ready_for_review"}
#: Le check que la protection de main exige ; un brouillon ne le rapporte pas, même sauté (#856).
REQUIS = "Build, tests, SwiftLint"
#: Le nom de l'agrégat dans ci.yml. Joué, il s'évalue en `REQUIS` ; sauté, voir `est_l_agregat`.
NOM_AGREGAT = REQUIS + "${{ github.event.pull_request.draft && ', brouillon non joué' || '' }}"
AGREGAT_D_UN_BROUILLON = (
    f"    name: {NOM_AGREGAT}\n",
    "    if: always() && github.event_name == 'pull_request' && !github.event.pull_request.draft\n",
)


def est_l_agregat(nom: str) -> bool:
    """Le nom que l'API rend pour l'agrégat. SAUTÉ (brouillon, push de main), l'expression n'est pas évaluée, et
    GitHub la réécrit à sa façon (parenthèses ajoutées, run 52183994150) : seul son début se compare."""
    return nom == REQUIS or nom.startswith(REQUIS + "${{")


#: La garde d'un job macOS : la liste servie par la détection le nomme.
def garde(job: str) -> str:
    return f"contains(fromJSON(needs.detection.outputs.jouer), '{job}')"


def ecarts_workflow(ci: str) -> list[str]:
    """PURE : le workflow tient la carte des jobs. Chaque job de `JOBS` existe, gardé par la liste
    servie ; tout job macOS ou gardé par la détection y est déclaré ; aucun job joué n'attend un
    job que le même scénario saute (GitHub sauterait en cascade) ; l'agrégat lit la liste."""
    lus = signaler_rouge.jobs(ci)
    if not lus:
        return ["❓ INCONNU : aucun job lu dans ci.yml"]
    fautes = []
    for job in TOUS:
        corps = lus.get(job)
        si = re.search(r"(?m)^    if: (.*)$", corps or "")
        if corps is None:
            fautes.append(f"❌ ci.yml : le job « {job} » de JOBS (scripts/portee_cibles.py) est absent")
        elif not si or si.group(1).strip() != garde(job):
            fautes.append(f"❌ ci.yml, job « {job} » : sa garde n'est pas `if: {garde(job)}` (#459)")
    for job, corps in lus.items():
        if job not in TOUS and ("runs-on: macos" in corps or re.search(r"(?m)^    if: .*needs\.detection\.outputs", corps)):
            fautes.append(f"❌ ci.yml, job « {job} » : macOS ou gardé par la détection, mais dans aucune famille de "
                          "JOBS (scripts/portee_cibles.py) — l'y déclarer (#459)")
    for famille, propres in JOBS.items():
        joues = set(SOCLE) | set(propres)
        for job in sorted(joues & set(lus)):
            besoins = re.search(r"(?m)^    needs: \[?([^\]\n]*)\]?$", lus[job])
            manquants = set(re.findall(r"[\w-]+", besoins.group(1) if besoins else "")) - joues - {"detection"}
            if manquants:
                fautes.append(f"❌ ci.yml, job « {job} » : attend {', '.join(sorted(manquants))}, que la famille "
                              f"« {famille} » saute — il serait sauté en cascade (#459)")
    types = re.search(r"(?m)^  pull_request:\n    types: \[([^\]\n]*)\]$", ci)
    if manquants := TYPES - set(re.findall(r"\w+", types.group(1) if types else "")):
        fautes.append(f"❌ ci.yml, pull_request : types sans {', '.join(sorted(manquants))} — une PR ne serait pas "
                      "jugée, ou un brouillon devenu « prêt » ne jouerait rien (#826)")
    fautes += [f"❌ ci.yml, job « {job} » : ne lit pas `{BROUILLON}` (#826)"
               for job in ("detection", "ios") if BROUILLON not in lus.get(job, "")]
    agregat = lus.get("ios", "")
    if "needs.detection.outputs.jouer" not in agregat:
        fautes.append("❌ ci.yml, job « ios » : l'agrégat ne lit pas la liste servie (needs.detection.outputs.jouer) — "
                      "il ne distinguerait pas un saut justifié d'un saut en cascade (#459)")
    fautes += [f"❌ ci.yml, job « ios » : sans `{attendu.strip()}` — un brouillon serait rouge, ou sauté sous le nom "
               "du check requis, qui vaudrait un vert (#856)" for attendu in AGREGAT_D_UN_BROUILLON if attendu not in agregat]
    if "outputs.jouer" not in lus.get("detection", "") or "scripts/portee_cibles.py" not in lus.get("detection", ""):
        fautes.append("❌ ci.yml, job « detection » : ni la sortie `jouer` ni scripts/portee_cibles.py (#459)")
    return fautes


def autotest_workflow() -> bool:
    def job(nom, besoins="detection", macos=True):
        return (f"  {nom}:\n    needs: {besoins}\n    if: {garde(nom)}\n"
                + ("    runs-on: macos-latest\n" if macos else "") + "    steps: []\n")
    ci = ("name: CI\non:\n  pull_request:\n    types: [opened, synchronize, reopened, ready_for_review]\n"
          "jobs:\n  detection:\n    outputs:\n      jouer: ${{ steps.lue.outputs.jouer }}\n"
          f"    steps:\n      - env:\n          {BROUILLON}\n        run: python3 -I scripts/portee_cibles.py\n"
          + job("construire") + job("unitaires", "[detection, construire]") + job("interface", "[detection, construire]")
          + job("echantillons", "[detection, construire]") + job("archive-montre") + job("montre") + job("ecran-de-hall")
          + "  ios:\n" + "".join(AGREGAT_D_UN_BROUILLON) + f"    steps:\n      - env:\n          {BROUILLON}\n"
          + "          JOUER: ${{ needs.detection.outputs.jouer }}\n")
    ok = ecarts_workflow(ci) == []
    ok &= len(ecarts_workflow(ci.replace(garde("montre"), "needs.detection.outputs.macos == 'true'"))) == 1
    ok &= len(ecarts_workflow(ci + job("neuf"))) == 1                                  # un job macOS non déclaré
    ok &= len(ecarts_workflow(ci.replace("needs: detection\n    if: " + garde("ecran-de-hall"),
                                         "needs: [detection, interface]\n    if: " + garde("ecran-de-hall")))) == 1
    ok &= len(ecarts_workflow(ci.replace("JOUER: ${{ needs.detection.outputs.jouer }}", "X: y"))) == 1
    ok &= len(ecarts_workflow(ci.replace(", ready_for_review", ""))) == 1          # « prête » ne lance rien
    ok &= len(ecarts_workflow(ci.replace("synchronize, ", ""))) == 1               # un type par défaut perdu
    ok &= len(ecarts_workflow(ci.replace(BROUILLON, "X: y"))) == 2                 # ni détection ni agrégat
    ok &= len(ecarts_workflow(ci.replace(" && !github.event.pull_request.draft", ""))) == 1    # un brouillon rouge (#856)
    ok &= len(ecarts_workflow(ci.replace("github.event.pull_request.draft && ", ""))) == 1     # sauté sous le nom requis
    ok &= ecarts_workflow("name: CI\n")[0].startswith("❓")
    return bool(ok)


def autotest() -> int:
    projet = """name: X
targets:
  CoproFirst:
    sources:
      - path: CoproFirst
      - path: LICENSES/Apache-2.0.txt
  CoproFirstTV:
    sources:
      - path: CoproFirstTV
      - path: CoproFirst/Charte
        excludes:
          - "Genere/*.swift"
      - path: CoproFirstUITests/Attente.swift
    dependencies:
      - target: CoproFirst
    settings:
      base:
        INFOPLIST_FILE: CoproFirstTV/Info.plist
        GENERATE_INFOPLIST_FILE: "YES"
  CoproFirstUITests:
    sources:
      - CoproFirstUITests
    settings:
      base:
        TEST_TARGET_NAME: CoproFirst
  CoproFirstWatchWidget:
    sources:
      - path: CoproFirstWatchWidget
      - path: CoproFirst/Charte
schemes:
  CoproFirst: {}
"""
    existants = {"CoproFirst", "LICENSES/Apache-2.0.txt", "CoproFirstTV", "CoproFirst/Charte",
                 "CoproFirstUITests/Attente.swift", "CoproFirstTV/Info.plist", "CoproFirstUITests",
                 "CoproFirstWatchWidget"}
    lue = carte(projet, existants.__contains__)
    iphone = sorted(set(SOCLE) | set(JOBS["iphone"]))
    cas = {
        "TV seule": (["CoproFirstTV/EcranDeHall.swift"], sorted(set(SOCLE) | set(JOBS["tv"]))),
        "montre seule": (["CoproFirstWatchWidget/Cloche.swift"], sorted(set(SOCLE) | set(JOBS["montre"]))),
        "iPhone seul": (["CoproFirst/Fonctions/FAQ/FAQView.swift"], iphone),
        "partagé : toutes les cibles qui le lisent": (["CoproFirst/Charte/Charte.swift"], list(TOUS)),
        "attente partagée": (["CoproFirstUITests/Attente.swift"], sorted(set(iphone) | set(JOBS["tv"]))),
        "Info.plist cité par une autre clé": (["CoproFirstTV/Info.plist"], sorted(set(SOCLE) | set(JOBS["tv"]))),
        "inconnu : tout": (["Paquets/ClientAPI/Package.swift"], list(TOUS)),
        "project.yml : tout": (["project.yml"], list(TOUS)),
        "une inclusion de project.yml : tout": (["project-montre.yml"], list(TOUS)),
        "un script : tout": (["scripts/tests-simulateur.sh"], list(TOUS)),
        "liste vide : tout": ([], list(TOUS)),
        "documentation seule : rien": (["README.md", "docs/guide.html"], []),
        "documentation et TV": (["CLAUDE.md", "CoproFirstTV/A.swift"], sorted(set(SOCLE) | set(JOBS["tv"]))),
        "hors build seul : rien": ([".github/dependabot.yml"], []),
    }
    ok = True
    for nom, (chemins, attendu) in cas.items():
        if (obtenu := jouer(chemins, lue)[0]) != attendu:
            print(f"❌ autotest : « {nom} » : {obtenu} au lieu de {attendu}")
            ok = False
    if any(jouer(c, lue, brouillon=True)[0] for c in ([], ["Paquets/ClientAPI/Package.swift"], ["CoproFirst/Charte/Charte.swift"])):
        print("❌ autotest : un brouillon joue un job macOS (#826)")
        ok = False
    if jouer(["CoproFirstTV/A.swift"], {})[0] != list(TOUS):
        print("❌ autotest : une carte illisible ne joue pas tout")
        ok = False
    if not any("« AutreCible »" in e for e in ecarts(projet.replace("  CoproFirstWatchWidget:", "  AutreCible:"),
                                                    existants.__contains__)):
        print("❌ autotest : une cible sans famille n'est pas refusée")
        ok = False
    if jouer(["CoproFirstWatchWidget/A.swift"], carte(projet.replace("  CoproFirstWatchWidget:", "  AutreCible:"),
                                                     existants.__contains__))[0] != list(TOUS):
        print("❌ autotest : un fichier d'une cible sans famille ne joue pas tout")
        ok = False
    if ecarts(projet, existants.__contains__):
        print(f"❌ autotest : la carte conforme est refusée : {ecarts(projet, existants.__contains__)}")
        ok = False
    if not autotest_workflow():
        print("❌ autotest : la tenue du workflow (ecarts_workflow) est mal jugée")
        ok = False
    if not ci_documentation_seule.autotest():
        print("❌ autotest : celui de ci_documentation_seule.py en échec")
        ok = False
    return 0 if ok else 1


def juger_workflow(racine: pathlib.Path = RACINE) -> list[str]:
    """Les écarts du workflow du dépôt (lancé aussi par scripts/verifier-ci.py)."""
    ci = racine / ".github" / "workflows" / "ci.yml"
    return ecarts_workflow(ci.read_text(encoding="utf-8")) if ci.is_file() else ["❓ INCONNU : ci.yml absent"]


def lire_carte() -> dict[str, list[str]]:
    try:
        texte = projet_entier.texte()
    except projet_entier.Illisible:
        texte = ""  # la carte vide : tout se joue
    return carte(texte, lambda c: (RACINE / c).exists())


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        code = autotest()
        print("✅ autotest de la portée par cible" if code == 0 else "❌ autotest de la portée par cible en échec")
        return code
    if sys.argv[1:] == ["--verifier"]:
        try:
            projet = projet_entier.texte()
        except projet_entier.Illisible as erreur:
            print(f"❓ INCONNU : {erreur}")
            return 2
        fautes = ecarts(projet, lambda c: (RACINE / c).exists()) + juger_workflow()
        for f in fautes:
            print(f)
        return 2 if fautes and all(f.startswith("❓") for f in fautes) else (1 if fautes else 0)
    jobs, motif = jouer(sys.stdin.read().splitlines(), lire_carte(), os.environ.get("BROUILLON") == "true")
    print(motif, file=sys.stderr)
    print(f"jouer={json.dumps(jobs)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
