#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Ce qu'aucun job macOS ne lit : la liste déclarée, et le juge qui la tient (#486).

Le 30/11/2026, la PR #481 — deux `.md` et `scripts/verifier_publication.py` — a joué toute la
CI macOS, environ 360 minutes, pour un script qu'aucun de ces jobs n'appelle. `HORS_BUILD` nomme
ces fichiers : une PR qui ne touche qu'eux (et de la documentation) saute le build et les tests,
`scripts/portee_cibles.py` le décide (par `ci_documentation_seule.py`, qu'il importe ; #459). Le job « Dépôt », requis et sur Linux, reste leur
juge : il rejoue l'autotest de chaque script.

Défaut fermé, à trois endroits :
- un fichier absent de la liste lance tout — un script neuf s'y DÉCLARE, il n'y entre pas seul ;
- le détecteur et ce qu'il importe (cette liste, ses racines) n'y entrent jamais, même par un
  dossier : ce qui décide du saut ne se dispense pas ;
- `--verifier` (lancé par `scripts/verifier-ci.py`) refuse une entrée qu'un job sauté atteint.

« Atteint » se lit au texte, en partant de ce que la détection saute : TOUS les jobs de `ci.yml`
hors ceux déclarés joués quoi qu'il arrive (`JOUES_TOUJOURS` — un job neuf est donc une racine
sans rien déclarer), les actions composites, les projets XcodeGen, la configuration de
SwiftLint, `outillage.env` et le code Swift de l'app et de ses tests. De là, de proche en proche :
un fichier atteint qui cite un script par son nom, l'importe, ou cite son dossier, l'atteint.
Seuls les commentaires en ligne entière et les docstrings sont ôtés : un commentaire en fin de
ligne compte comme un appel. Ce que ce texte ne voit pas — un nom fabriqué à l'exécution — rend
rouge dès qu'un fichier atteint adresse `scripts/` en bloc (variable, joker). La liste reste une
déclaration : le juge est un filet, pas une preuve.

Sortie de `--verifier` : 0 conforme, 1 écart, 2 INCONNU (rien lu). `--autotest`.
"""

from __future__ import annotations

import ast
import pathlib
import re
import sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "scripts"))
import portee  # noqa: E402  (les dossiers du code Swift, #341)
import signaler_rouge  # noqa: E402  (les jobs d'un workflow, au texte)

#: Jamais dans la liste, pas plus que ce qu'il importe : ce qui décide du saut ne se dispense pas.
DETECTEUR = "scripts/portee_cibles.py"
#: Les jobs de `ci.yml` qui jouent même quand macOS est sauté ; tout autre job est une racine.
JOUES_TOUJOURS = ("depot", "detection", "ios")
#: La condition d'un job que la détection saute.
SAUTE = re.compile(r"(?m)^    if: .*needs\.detection\.outputs\.jouer")
#: La liste des fichiers changés : sans `--no-renames`, un `.swift` déplacé sous `docs/` ne montre
#: que sa destination et passe pour de la documentation (vu au poste le 30/11/2026).
DIFF = re.compile(r"git diff --name-only (?!--no-renames )")
#: `scripts/` adressé en bloc : un nom fabriqué à l'exécution, que la lecture au texte ne suit pas.
EN_BLOC = re.compile(r"scripts/[\"']?[$*?{\[]|[\"']scripts/?[\"']")
#: Ce qui se lit avec le build, hors `scripts/` et hors Swift.
AVEC_LE_BUILD = ("project.yml", "project-archive.yml", "project-schemas.yml", "project-montre.yml", "project-avertissement.yml", ".swiftlint.yml", "outillage.env")

#: Un dossier (barre finale) vaut pour tout ce qu'il contient, fichiers à venir compris.
HORS_BUILD = (
    # Lu par Dependabot seul, par aucun job (#484).
    ".github/dependabot.yml",
    # Les garde-fous du dépôt : joués par le job « Dépôt » (Linux) et le hook de commit.
    "scripts/verifier-depot.sh", "scripts/regles-depot.sh", "scripts/controles-distants.sh", "scripts/plancher.sh",
    "scripts/verifier-ci.py", "scripts/verifier-confidentialite.py",
    "scripts/confidentialite_autotest.py", "scripts/confidentialite_cibles.py", "scripts/verifier-dependances.py",
    "scripts/verifier-lectures-projet.py",
    "scripts/verifier-descriptifs.py", "scripts/verifier-ecritures-vues.py", "scripts/verifier-essais-partages.py",
    "scripts/verifier-fixtures.py",
    "scripts/verifier-hotes.py", "scripts/verifier-identifiants.py", "scripts/verifier-identites.py",
    "scripts/verifier-jetons.py", "scripts/verifier-logo.sh", "scripts/verifier-numeros.py",
    "scripts/verifier-parite.py", "scripts/verifier-refus.py", "scripts/verifier-regles-servies.py",
    "scripts/verifier-renvois.py", "scripts/verifier-replis.py", "scripts/verifier-separateurs.py",
    "scripts/verifier-simule.py", "scripts/verifier-touchers.sh", "scripts/touchers_onglets.py",
    # Les workflows planifiés et ceux de `main` (Linux) : concordance, santé, dépôt à jour, publication.
    "scripts/concordance.py", "scripts/concordance_autotest.py",
    "scripts/tickets_concordance.py", "scripts/sante_main.py", "scripts/depot_a_jour.py",
    "scripts/equilibre_lots.py", "scripts/alerte_planifiee.sh",
    "scripts/verifier_publication.py", "scripts/fiche_magasin.py", "scripts/avant_soumission.py",
    "scripts/ecran_pliable.py",
    # Le garde d'envoi, au poste (#856).
    "scripts/compiler-avant-envoi.sh", "scripts/essai_envoi.py",
    "scripts/declaration_coprofirst.py",
    # Ce qui ÉCRIT des fichiers suivis, au poste : un résultat changé est un fichier changé, qui lance tout.
    "scripts/generer.py", "scripts/generateurs/", "scripts/images_logo.py", "scripts/importer-logo.sh",
    "scripts/rendre-icone.swift", "scripts/rendre-symbole-hors-ligne.swift",
)


def hors_build(chemin: str, liste: tuple[str, ...] = HORS_BUILD) -> bool:
    """Vrai si ce chemin est dans la liste, ou sous un de ses dossiers."""
    return any(chemin == e or (e.endswith("/") and chemin.startswith(e)) for e in liste)


def code(nom: str, texte: str) -> str:
    """Le texte sans ses commentaires en ligne entière ; d'un `.py`, ses imports et ses chaînes
    hors docstrings. Illisible comme Python : lu ligne à ligne, comme le reste."""
    if nom.endswith(".py"):
        try:
            arbre = ast.parse(texte)
        except SyntaxError:
            arbre = None
        if arbre is not None:
            muets = {id(n.body[0].value) for n in ast.walk(arbre)
                     if isinstance(n, (ast.Module, ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)) and n.body
                     and isinstance(n.body[0], ast.Expr) and isinstance(n.body[0].value, ast.Constant)}
            lignes = []
            for n in ast.walk(arbre):
                if isinstance(n, ast.Import):
                    lignes += [f"import {a.name}" for a in n.names]
                elif isinstance(n, ast.ImportFrom):
                    lignes += [f"import {n.module or ''}.{a.name}" for a in n.names]
                elif isinstance(n, ast.Constant) and isinstance(n.value, str) and id(n) not in muets:
                    lignes.append(repr(n.value))
            return "\n".join(lignes)
    marque = "//" if nom.endswith(".swift") else "#"
    return "\n".join(ligne for ligne in texte.splitlines() if not ligne.lstrip().startswith(marque))


def lecteur(scripts: list[str]):
    """Rend `cites(code) -> scripts cités` : par son nom de fichier, par son module importé, ou par
    son dossier (`scripts/<dossier>/…` : le dossier cité atteint tout ce qu'il contient). Un seul
    motif pour tous les noms : chaque texte se lit une fois."""
    par_nom: dict[str, set[str]] = {}
    par_module: dict[str, set[str]] = {}
    for script in scripts:
        nom = pathlib.PurePosixPath(script)
        par_nom.setdefault(nom.name, set()).add(script)
        if len(nom.parts) > 2:
            par_nom.setdefault(nom.parts[1], set()).add(script)
        if nom.suffix == ".py":
            par_module.setdefault(nom.stem, set()).add(script)
    noms = re.compile(r"(?<![\w.-])(" + "|".join(map(re.escape, sorted(par_nom, key=len, reverse=True))) + r")(?![\w-])")

    def cites(texte: str) -> set[str]:
        vus = {s for nom in set(noms.findall(texte)) for s in par_nom[nom]}
        for ligne in re.findall(r"(?m)^import .*$", texte):
            vus |= {s for mot in re.findall(r"\w+", ligne) for s in par_module.get(mot, ())}
        return vus
    return cites


def atteints(lus: dict[str, str], racines: list[str], scripts: list[str], liste: tuple[str, ...] = ()) -> dict[str, str]:
    """PURE : script atteint → par qui. `lus` : chemin → son code (`code`), racines et scripts.
    Un script de `liste` atteint ne se suit pas plus loin : lui seul est la faute, pas ce qu'il appelle."""
    cites = lecteur(scripts)
    vus: dict[str, str] = {}
    file = list(racines)
    while file:
        depuis = file.pop()
        for script in sorted(cites(lus[depuis]) - {depuis} - set(vus)):
            vus[script] = depuis
            if not hors_build(script, liste):
                file.append(script)
    return vus


def racines_ci(ci: str) -> tuple[dict[str, str], list[str]]:
    """PURE : les jobs de `ci.yml` que la détection saute (nom lisible → texte), et les écarts du workflow."""
    lus = signaler_rouge.jobs(ci)
    fautes = [f"❌ ci.yml : le job « {j} », déclaré joué quoi qu'il arrive (JOUES_TOUJOURS), "
              + ("est absent — le retirer" if j not in lus else "est conditionné par la détection — c'est une racine")
              for j in JOUES_TOUJOURS if j not in lus or SAUTE.search(lus[j])]
    if DIFF.search(lus.get("detection", "")) or "--no-renames" not in lus.get("detection", ""):
        fautes.append("❌ ci.yml, job « detection » : `git diff --name-only --no-renames` — sans lui, un fichier "
                      "déplacé ne montre que sa destination, et un `.swift` rangé sous `docs/` saute macOS (#486)")
    return {f"ci.yml, job « {j} »": corps for j, corps in lus.items() if j not in JOUES_TOUJOURS}, fautes


def decideurs(lus: dict[str, str], scripts: list[str]) -> set[str]:
    """PURE : le détecteur et les scripts qu'il importe, de proche en proche — les imports seuls."""
    modules = {pathlib.PurePosixPath(s).stem: s for s in scripts if s.endswith(".py")}
    vus, file = {DETECTEUR}, [DETECTEUR]
    while file:
        for ligne in re.findall(r"(?m)^import .*$", lus.get(file.pop(), "")):
            for script in {modules[m] for m in re.findall(r"\w+", ligne) if m in modules} - vus:
                vus.add(script)
                file.append(script)
    return vus


def ecarts(liste: tuple[str, ...], racines: dict[str, str], scripts: dict[str, str], existants: set[str]) -> list[str]:
    """PURE : les messages du juge, `❌` un écart, `❓` rien de jugé."""
    if not racines or not scripts:
        return ["❓ INCONNU : aucun job sauté ou aucun script lu — la liste « hors build » n'est pas jugée"]
    lus = {nom: code(nom, texte) for nom, texte in {**racines, **scripts}.items()}
    vus = atteints(lus, list(racines), list(scripts), liste)
    if not vus:
        return ["❓ INCONNU : aucun script atteint depuis les jobs sautés — lecture à vide, rien n'est jugé"]
    fautes = [f"❌ {i} : ce qui décide du saut (le détecteur, ce qu'il importe) n'entre pas dans la liste "
              "« hors build », ni par un dossier" for i in sorted(decideurs(lus, list(scripts))) if hors_build(i, liste)]
    fautes += [f"❌ {e} : entrée « hors build » sans objet (fichier absent) — la retirer" for e in liste
               if not (e.endswith("/") and any(x.startswith(e) for x in existants)) and e not in existants]
    fautes += [f"❌ {script} : déclaré « hors build », mais atteint par {depuis} — le retirer de la liste (#486)"
               for script, depuis in sorted(vus.items()) if hors_build(script, liste)]
    fautes += [f"❌ {nom} : adresse `scripts/` en bloc (variable ou joker) — la lecture au texte ne le suit pas, "
               "aucune liste « hors build » ne tient (#486)"
               for nom in sorted({*racines, *vus}) if nom not in liste and EN_BLOC.search(lus[nom])]
    return fautes


def lire(racine: pathlib.Path) -> tuple[dict[str, str], dict[str, str], set[str]]:
    """Ce que le juge lit du dépôt : les racines, les scripts, et les chemins qui existent."""
    def texte(f: pathlib.Path) -> str:
        return f.read_text(encoding="utf-8", errors="replace")
    ci = racine / ".github" / "workflows" / "ci.yml"
    racines = racines_ci(texte(ci))[0] if ci.is_file() else {}
    if racines:  # sans job sauté, rien d'autre ne fait une racine : INCONNU
        actions = racine / ".github" / "actions"
        avec = [*actions.rglob("action.yml"), *(racine / n for n in AVEC_LE_BUILD + portee.MANIFESTES),
                *portee.fichiers(racine, portee.CODE + portee.TESTS)]
        racines |= {f.relative_to(racine).as_posix(): texte(f) for f in avec if f.is_file()}
    dossier = racine / "scripts"
    scripts = {f.relative_to(racine).as_posix(): texte(f) for f in sorted(dossier.rglob("*"))
               if f.is_file() and "__pycache__" not in f.parts}
    existants = set(scripts) | {e for e in HORS_BUILD if (racine / e).exists()}
    return racines, scripts, existants


def juger(racine: pathlib.Path = RACINE) -> list[str]:
    """Les écarts du dépôt : ceux du workflow, puis ceux de la liste."""
    ci = racine / ".github" / "workflows" / "ci.yml"
    fautes = racines_ci(ci.read_text(encoding="utf-8"))[1] if ci.is_file() else []
    return fautes + ecarts(HORS_BUILD, *lire(racine))


def autotest() -> bool:
    job = "    if: contains(fromJSON(needs.detection.outputs.jouer), 'a')\n    steps:\n      - run: bash scripts/tests.sh\n"
    racines = {"ci.yml, job « a »": job}
    scripts = {
        "scripts/tests.sh": "#!/bin/bash\n# voir scripts/juge.py\npython3 scripts/borne.py \"$@\"\n",
        "scripts/borne.py": '"""Voir scripts/juge.py."""\nimport outil\n',
        "scripts/outil.py": "x = 1\n",
        "scripts/juge.py": "import outil\n",
        "scripts/paquet/un.py": "x = 1\n",
        "scripts/charge.py": "import importlib\nimportlib.import_module('paquet.un')\n",
    }
    existants = set(scripts)
    vus = atteints({n: code(n, x) for n, x in {**racines, **scripts}.items()}, list(racines), list(scripts))
    ok = set(vus) == {"scripts/tests.sh", "scripts/borne.py", "scripts/outil.py"}      # direct, puis de proche en proche
    ok &= ecarts(("scripts/juge.py", "scripts/paquet/"), racines, scripts, existants) == []   # un commentaire, une docstring
    ok &= len(ecarts(("scripts/tests.sh",), racines, scripts, existants)) == 1                  # appelé par un job sauté
    ok &= len(ecarts(("scripts/outil.py",), racines, scripts, existants)) == 1                  # atteint par un import
    fin = {**scripts, "scripts/tests.sh": "python3 scripts/borne.py  # puis scripts/juge.py\n"}
    ok &= len(ecarts(("scripts/juge.py",), racines, fin, existants)) == 1                       # commentaire de FIN de ligne
    paquet = {**scripts, "scripts/borne.py": "import charge\n"}
    ok &= len(ecarts(("scripts/paquet/",), racines, paquet, existants)) == 1                    # le dossier cité, tout atteint
    avec = {**scripts, DETECTEUR: "import liste\n", "scripts/liste.py": "import outil2\n", "scripts/outil2.py": "x = 'juge.py'\n"}
    for entree in (DETECTEUR, "scripts/liste.py", "scripts/outil2.py", "scripts/"):                # ni lui, ni ses imports
        ok &= any("décide du saut" in m for m in ecarts((entree,), racines, avec, existants | set(avec)))
    ok &= ecarts(("scripts/juge.py",), racines, avec, existants | set(avec)) == []                 # une chaîne n'est pas un import
    ok &= len(ecarts(("scripts/fantome.py",), racines, scripts, existants)) == 1                # entrée sans objet
    bloc = {**scripts, "scripts/tests.sh": "python3 scripts/borne.py\nfor f in scripts/*.py; do python3 \"$f\"; done\n"}
    ok &= len(ecarts(("scripts/juge.py",), racines, bloc, existants)) == 1                      # joker sur scripts/
    ok &= ecarts(("scripts/juge.py",), {}, scripts, existants)[0].startswith("❓")              # aucun job sauté
    ok &= ecarts(("scripts/juge.py",), {"ci.yml, job « a »": "    steps: []\n"}, scripts, existants)[0].startswith("❓")
    pas = "    steps:\n      - run: git diff --name-only --no-renames \"$BASE...$TETE\"\n"
    ci = f"name: CI\njobs:\n  depot:\n    steps: []\n  detection:\n{pas}  ios:\n    if: always()\n  neuf:\n    needs: [x]\n  a:\n{job}"
    ok &= racines_ci(ci)[1] == [] and set(racines_ci(ci)[0]) == {"ci.yml, job « neuf »", "ci.yml, job « a »"}  # sans `if` : racine
    ok &= len(racines_ci(ci.replace("  ios:\n    if: always()\n", ""))[1]) == 1                    # déclaré, absent
    ok &= len(racines_ci(ci.replace("    if: always()", "    if: contains(fromJSON(needs.detection.outputs.jouer), 'ios')"))[1]) == 1
    ok &= len(racines_ci(ci.replace(" --no-renames", ""))[1]) == 1                                   # un déplacement caché
    ok &= hors_build("scripts/paquet/un.py", ("scripts/paquet/",)) and not hors_build("scripts/paquet.py", ("scripts/paquet/",))
    return bool(ok)


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        ok = autotest()
        print("✅ autotest de la liste « hors build »" if ok else "❌ autotest de la liste « hors build » en échec")
        return 0 if ok else 1
    if sys.argv[1:] == ["--verifier"]:
        fautes = juger()
        print("\n".join(fautes) if fautes else
              f"✅ {len(HORS_BUILD)} entrées « hors build » : aucune n'est atteinte par un job que la détection saute (#486)")
        return 0 if not fautes else 2 if all(f.startswith("❓") for f in fautes) else 1
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
