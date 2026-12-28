#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Dix règles de la CI, lues dans `.github/workflows/ci.yml` — la neuvième, dans chaque workflow
et chaque action du dépôt.

1. Le job « Dépôt » n'a qu'une étape `run`, et c'est `verifier-depot.sh` (#241) — outre l'alerte
   d'un rouge, le dernier pas de chaque job.

Le poste, le hook pre-commit et la CI jouent alors exactement la même chose (le hook y
ajoute SwiftLint, que le job « Unitaires » joue en CI : `style-avant-commit.sh`, #491) : le
16/11/2026, #240 est passée au poste puis a rougi en CI sur `verifier-logo.sh`, une
étape que seul le job jouait. Un contrôle de plus s'ajoute DANS `verifier-depot.sh`
(ou `scripts/controles-distants.sh`), jamais en étape du job.

2. Chaque job macOS a son `timeout-minutes` et figure dans les `needs` de l'agrégat
   (`ios`, le check que la protection de `main` exige), qui juge `toJSON(needs)` en
   entier (#288). Sinon un job neuf — les échantillons, la montre — peut rougir sans
   rendre la PR rouge. Et chacun a, sur `main`, SA file (`concurrency` du job, `cancel-in-progress:
   false`) : la poussée en cours va au bout, seule la dernière en attente se joue (#235, #397) —
   sans elle, chaque fusion rapprochée rejouait ~100 min-macOS sur 5 places (8 exécutions en
   file le 25/11/2026).

3. Une classe de tests qui se saute hors de l'iPad (`XCTSkipUnless(… == .pad`) est nommée
   en entier dans l'échantillon iPad (l'étape `APPAREIL: ipad`, #350) : le dernier lot
   d'interface tourne sur iPhone, où elle ne joue rien — sans l'échantillon, elle ne se
   jouait nulle part (`CarnetUITests`, jamais en CI jusqu'au 23/11/2026).

4. L'Apple TV (l'étape `APPAREIL: tv`) a son job à elle, sans autre passage de
   `tests-simulateur.sh` (#420) : derrière l'échantillon iPad, elle était sautée quand il
   rougissait et coupée par sa limite quand il était lent (run 45903270698).

5. L'app montre livrée se juge dépendante de l'iPhone (`WKRunsIndependentlyOfCompanionApp`)
   sur l'archive, une fois : `verifier-archive-montre.sh` y lit l'Info.plist de la montre
   EMBARQUÉE, et aucune étape ne relance `verifier-montre-dependante.sh` seul, qui reconstruisait
   la même montre en Release dans le job Apple Watch — 5 à 6 min, et deux coupures à 30 min le
   25/11/2026 (#406).

6. L'app de l'iPhone se bâtit UNE fois par exécution (#408, #461) : un seul job porte
   `CONSTRUIRE_SEUL`, et tout autre passage de `tests-simulateur.sh` hors de l'Apple TV et de la
   montre (qui ont leur schéma) porte `SANS_BUILD: oui`, son job ayant ce build dans ses `needs`.
   Le 29/11/2026, Unitaires et l'échantillon iPad rebâtissaient ce que les six lots recevaient
   déjà : 4 à 10 min et 12,5 min de macOS par exécution, sur 5 places.

7. Chaque job macOS se garde par la liste que sert la détection, et la famille qui le joue joue
   aussi ce qu'il attend (`scripts/portee_cibles.py`, `juger_workflow`, #459).

8. Chaque job qui joue `tests-simulateur.sh` passe par la préparation qui écrit son échéance, et
   sa limite (`timeout-minutes`) se lit : le passage se coupe avant le job (`echeance_job.py`, #523).

9. Une étape s'écrit en bloc (`- uses:` puis `with:` à la ligne), dans chaque workflow et chaque
   action du dépôt : jamais en style compact (`- {uses: …, with: {…}}`), la forme qui servait à
   tenir un fichier sous 500 lignes sans rien y factoriser (#611, standards/02 §6).

10. Une fusion épargne ce que sa PR a jugé vert sur le même arbre, la nuit joue tout, et un test
   d'interface tombé puis passé au rejeu se consigne (`deja_juge.py`, `fautes_ci`, #856).

Et chaque job de chaque workflow finit par l'alerte d'un rouge de main ou d'un passage planifié
(`scripts/signaler_rouge.py --verifier`, #362, standards/07 §1 bis).

Lecture au texte, sans PyYAML (absent de `python3 -I` sur le runner Linux) : le bloc
du job va de `  depot:` à la clé de job suivante, au même retrait.

Usage : python3 scripts/verifier-ci.py [--autotest]
Sortie : 0 conforme, 1 refus, 2 INCONNU (workflow ou job introuvable).
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "scripts"))
import deja_juge  # noqa: E402  (l'arbre déjà jugé, #856)
import echeance_job  # noqa: E402  (l'échéance du job, écrite avant les tests, #523)
import hors_build  # noqa: E402  (la liste « hors build » et son juge, #486)
import portee  # noqa: E402  (la liste des dossiers, #341)
import portee_cibles  # noqa: E402  (la portée par cible : chaque job macOS gardé par la liste lue, #459)
import signaler_rouge  # noqa: E402  (l'alerte d'un rouge, #362)

WORKFLOW = RACINE / ".github" / "workflows" / "ci.yml"
#: La garde d'une classe de l'iPad seul, dans son `setUp`.
IPAD_SEUL = re.compile(r"XCTSkipUnless\(\s*UIDevice\.current\.userInterfaceIdiom\s*==\s*\.pad\b")
JOB = "depot"
ATTENDU = "bash scripts/verifier-depot.sh"
AGREGAT = "ios"
#: Le groupe d'un job macOS sur `main` : un nom fixe par job (et par lot), jamais par commit.
FILE_DE_MAIN = re.compile(r"github\.event_name == 'push' && (?:format\()?'ci-[\w{}-]*-main\b")


def bloc_du_job(texte: str, job: str) -> list[str] | None:
    """Les lignes du job, ou None s'il n'existe pas."""
    lignes = texte.splitlines()
    try:
        debut = lignes.index(f"  {job}:")
    except ValueError:
        return None
    bloc = []
    for ligne in lignes[debut + 1:]:
        if re.match(r"^  [A-Za-z0-9_-]+:\s*$", ligne) or re.match(r"^\S", ligne):
            break
        bloc.append(ligne)
    return bloc


def refus_depot(texte: str) -> tuple[int, list[str]]:
    """Règle 1 — (code, messages) : 0 conforme, 1 refus, 2 INCONNU."""
    bloc = bloc_du_job(texte, JOB)
    if bloc is None:
        return 2, [f"❓ INCONNU : job « {JOB} » introuvable dans {WORKFLOW.name}"]
    runs = [l.split("run:", 1)[1].strip() for l in bloc if re.match(r"^\s+(- )?run:", l)]
    runs = [r for r in runs if r != signaler_rouge.PAS]
    if runs == [ATTENDU]:
        return 0, [f"✅ job « {JOB} » : une seule étape, {ATTENDU}"]
    return 1, [
        f"❌ job « {JOB} » : {len(runs)} étape(s) run ({', '.join(runs) or 'aucune'}) — "
        f"une seule, « {ATTENDU} » ; un contrôle de plus s'ajoute dans ce script (#241)"
    ]


def jobs(texte: str) -> list[str]:
    """Les clés de job, dans l'ordre : retrait de deux espaces, sous `jobs:`."""
    lignes = texte.splitlines()
    if "jobs:" not in lignes:
        return []
    noms = []
    for ligne in lignes[lignes.index("jobs:") + 1:]:
        if re.match(r"^\S", ligne):
            break
        m = re.match(r"^  ([A-Za-z0-9_-]+):\s*$", ligne)
        if m:
            noms.append(m.group(1))
    return noms


def refus_agregat(texte: str) -> tuple[int, list[str]]:
    """Règle 2 — chaque job macOS : un plafond, et exigé par l'agrégat qui juge tous ses needs."""
    agregat = bloc_du_job(texte, AGREGAT)
    if agregat is None:
        return 2, [f"❓ INCONNU : agrégat « {AGREGAT} » introuvable"]
    besoins = next((l.split("needs:", 1)[1].strip() for l in agregat if re.match(r"^    needs:", l)), "")
    exiges = set(re.findall(r"[A-Za-z0-9_-]+", besoins)) if besoins.startswith("[") else {besoins}
    macos = [j for j in jobs(texte) if any("runs-on: macos" in l for l in bloc_du_job(texte, j) or [])]
    if not macos:
        return 2, ["❓ INCONNU : aucun job macOS lu dans le workflow"]
    messages = []
    for job in macos:
        if job not in exiges:
            messages.append(f"❌ job macOS « {job} » absent des needs de « {AGREGAT} » : il rougirait sans rougir la PR")
        if not any(re.match(r"^    timeout-minutes: \d+", l) for l in bloc_du_job(texte, job) or []):
            messages.append(f"❌ job macOS « {job} » sans timeout-minutes : il tiendrait 6 h un exécutant rare")
        file = re.search(r"^    concurrency:\n(?:      .*\n)+", "\n".join(bloc_du_job(texte, job) or []) + "\n", re.M)
        if not file or not FILE_DE_MAIN.search(file.group(0)) or "cancel-in-progress: false" not in file.group(0):
            messages.append(f"❌ job macOS « {job} » sans sa file sur main (concurrency du job, la dernière poussée "
                            "en attente seule) : chaque fusion le rejouerait en entier (#397)")
    if not any("toJSON(needs)" in l for l in agregat):
        messages.append(f"❌ « {AGREGAT} » ne juge pas toJSON(needs) : un job de needs pourrait n'être lu par personne")
    if messages:
        return 1, messages
    return 0, [f"✅ {len(macos)} job(s) macOS ({', '.join(macos)}) : plafonnés, exigés par « {AGREGAT} », une file chacun sur main"]


def etapes(texte: str) -> list[str]:
    """Les étapes d'un workflow ou d'un job, chacune en un texte."""
    return re.split(r"\n\s+- (?=name:|uses:|run:|env:)", texte)


def nommees_sur_ipad(texte: str) -> set[str]:
    """Les `-only-testing:<cible>/<Classe>` entiers des étapes `APPAREIL: ipad`."""
    nommees: set[str] = set()
    for etape in etapes(texte):
        if re.search(r"^\s+APPAREIL:\s*ipad\s*$", etape, re.MULTILINE):
            nommees |= set(re.findall(r"-only-testing:([A-Za-z0-9_]+/[A-Za-z0-9_]+)\s*$", etape, re.MULTILINE))
    return nommees


def parties_ipad(texte: str) -> tuple[set[str], set[str]]:
    """Les `PARTIE_n` écrites dans les étapes de l'iPad, et celles que joue la matrice (`partie: [1, 2]`)."""
    ecrites = {n for e in etapes(texte) if re.search(r"^\s+APPAREIL:\s*ipad\s*$", e, re.M)
               for n in re.findall(r"^\s+PARTIE_(\d+):", e, re.M)}
    matrice = re.search(r"^\s+partie:\s*\[([\d, ]+)\]\s*$", texte, re.M)
    return ecrites, set(re.findall(r"\d+", matrice.group(1))) if matrice else set()


def classes_ipad_seul(racine: Path = RACINE) -> list[str]:
    """`<cible>/<Classe>` de chaque classe de tests qui se saute hors de l'iPad."""
    trouvees = []
    for f in portee.fichiers(racine, portee.TESTS):
        texte = f.read_text(encoding="utf-8")
        if IPAD_SEUL.search(texte):
            cible = f.relative_to(racine).parts[0]
            trouvees += [f"{cible}/{c}" for c in re.findall(r"class\s+(\w+)\s*:\s*XCTestCase", texte)]
    return sorted(trouvees)


def refus_ipad(texte: str, classes: list[str]) -> tuple[int, list[str]]:
    """Règle 3 — chaque classe de l'iPad seul est nommée dans l'échantillon iPad."""
    if not classes:
        return 2, ["❓ INCONNU : aucune classe de l'iPad seul lue (BarreLaterale, ListeEtFiche, Carnet…)"]
    ecrites, jouees = parties_ipad(texte)
    if ecrites != jouees:
        return 1, [f"❌ échantillon iPad : parties écrites {sorted(ecrites)}, parties jouées {sorted(jouees)} — "
                   "une partie hors de la matrice ne se joue nulle part (#780)"]
    nommees = nommees_sur_ipad(texte)
    manquantes = [c for c in classes if c not in nommees]
    if manquantes:
        return 1, [f"❌ {c} se saute hors de l'iPad et n'est pas nommée dans l'échantillon iPad : "
                   "elle ne se joue nulle part en CI (#350)" for c in manquantes]
    return 0, [f"✅ {len(classes)} classe(s) de l'iPad seul, toutes dans l'échantillon iPad"]


def refus_tv(texte: str) -> tuple[int, list[str]]:
    """Règle 4 — l'étape `APPAREIL: tv` est le seul passage au simulateur de son job."""
    avec_tv = [j for j in jobs(texte) if any(re.match(r"^\s+APPAREIL:\s*tv\s*$", l) for l in bloc_du_job(texte, j) or [])]
    if not avec_tv:
        return 1, ["❌ aucune étape APPAREIL: tv : l'écran de hall (Apple TV) ne se joue nulle part en CI (#420)"]
    messages = [f"❌ job « {j} » : l'Apple TV y suit un autre passage au simulateur — sautée s'il rougit, "
                "coupée s'il est lent ; son job à elle (#420)"
                for j in avec_tv if sum("tests-simulateur.sh" in l for l in bloc_du_job(texte, j) or []) != 1]
    if messages:
        return 1, messages
    return 0, [f"✅ l'Apple TV seule dans son job ({', '.join(avec_tv)})"]


ARCHIVE_MONTRE = "bash scripts/verifier-archive-montre.sh"
DEPENDANTE = 'bash scripts/verifier-montre-dependante.sh "$MONTRE/Info.plist"'


def refus_montre(texte: str, archive: str | None) -> tuple[int, list[str]]:
    """Règle 5 — la montre livrée se juge dépendante sur l'archive, et nulle part en double."""
    if archive is None:
        return 2, ["❓ INCONNU : scripts/verifier-archive-montre.sh illisible"]
    lignes = [l.strip().removeprefix("- ") for l in texte.splitlines()]
    messages = []
    if f"run: {ARCHIVE_MONTRE}" not in lignes:
        messages.append("❌ aucune étape ne joue verifier-archive-montre.sh : la montre livrée n'est jugée nulle part (#324)")
    if not any(l.strip().startswith(DEPENDANTE) for l in archive.splitlines()):
        messages.append("❌ verifier-archive-montre.sh ne juge plus la montre EMBARQUÉE dépendante de l'iPhone (#226)")
    if any(re.search(r"verifier-montre-dependante\.sh\s*$", l) for l in lignes if l.startswith("run:")):
        messages.append("❌ une étape relance verifier-montre-dependante.sh seul : un build Release que l'archive "
                        "fait déjà (#406)")
    return (1, messages) if messages else (0, ["✅ la montre livrée se juge sur l'archive, une fois"])


def refus_build(texte: str) -> tuple[int, list[str]]:
    """Règle 6 — un seul build de l'app iPhone : les autres passages jouent ses produits."""
    # Les passages de l'app iPhone : (job, ses needs, l'étape) — l'Apple TV et la montre ont leur schéma.
    passages = []
    for job in jobs(texte):
        bloc = bloc_du_job(texte, job) or []
        besoins = next((l.split("needs:", 1)[1] for l in bloc if re.match(r"^    needs:", l)), "")
        passages += [(job, set(re.findall(r"[A-Za-z0-9_-]+", besoins)), e) for e in etapes("\n".join(bloc))
                     if "tests-simulateur.sh" in e and not re.search(r"^\s+APPAREIL:\s*(tv|montre)\s*$", e, re.M)]
    seul = re.compile(r"^\s+CONSTRUIRE_SEUL:\s*oui\s*$", re.M)
    builds = [job for job, _, e in passages if seul.search(e)]
    messages, sans = [], 0
    for job, besoins, etape in passages:
        if seul.search(etape):
            continue
        if not re.search(r"^\s+SANS_BUILD:\s*oui\s*$", etape, re.M):
            messages.append(f"❌ job « {job} » : un passage de tests-simulateur.sh rebâtit l'app de l'iPhone — "
                            "SANS_BUILD: oui dans l'env de l'étape, sur les produits du job du build (#461)")
        elif not besoins & set(builds):
            messages.append(f"❌ job « {job} » : SANS_BUILD sans le job du build dans ses needs — "
                            "ses produits n'existeraient pas encore (#408)")
        else:
            sans += 1
    if len(builds) != 1:
        messages.append(f"❌ {len(builds)} job(s) avec CONSTRUIRE_SEUL ({', '.join(builds) or 'aucun'}) : un seul "
                        "bâtit l'app de l'iPhone, avant ceux qui la jouent (#408)")
    if messages:
        return 1, messages
    return 0, [f"✅ un seul build de l'app iPhone (job « {builds[0]} »), joué sans rebuild par {sans} passage(s)"]


#: Une étape en style compact : un mapping YAML en ligne derrière le tiret d'une liste.
COMPACTE = re.compile(r"^\s*- \{\s*(?:uses|run|name|id|if|env|with)\s*:", re.M)


def refus_compactes(fichiers: dict[str, str]) -> list[str]:
    """Règle 9 — les étapes en style compact, nommées par fichier et par ligne (#611)."""
    return [f"❌ {nom}, ligne {texte.count(chr(10), 0, m.start()) + 1} : une étape en style compact "
            "(`- {uses: …}`) — en bloc, `- uses:` puis `with:` à la ligne (#611)"
            for nom, texte in fichiers.items() for m in COMPACTE.finditer(texte)]


def workflows_et_actions(racine: Path = RACINE) -> dict[str, str]:
    """Chaque workflow et chaque action du dépôt, par chemin relatif."""
    github = racine / ".github"
    return {str(f.relative_to(racine)): f.read_text(encoding="utf-8")
            for f in sorted([*github.glob("workflows/*.yml"), *github.glob("actions/*/action.yml")])}


def refus(texte: str, classes: list[str] | None = None, archive: str | None = None) -> tuple[int, list[str]]:
    """Les six règles : le code le plus grave (INCONNU l'emporte sur le vert, jamais sur le refus)."""
    reelles = ([lambda t: refus_ipad(t, classes), refus_tv, lambda t: refus_montre(t, archive), refus_build]
               if classes is not None else [])
    regles = [refus_depot, refus_agregat] + reelles
    codes, messages = zip(*(r(texte) for r in regles))
    code = 1 if 1 in codes else max(codes)
    return code, [m for ms in messages for m in ms]


def autotest() -> int:
    FILE = "    concurrency:\n      group: ${{ github.event_name == 'push' && 'ci-%s-main' || github.run_id }}\n      cancel-in-progress: false\n"  # noqa: N806
    conforme = (
        "jobs:\n  depot:\n    runs-on: ubuntu-latest\n    steps:\n"
        "      - uses: actions/checkout@x\n      - name: Dépôt\n"
        f"        run: {ATTENDU}\n  detection:\n    steps:\n      - run: autre\n"
        "  unitaires:\n    runs-on: macos-latest\n    timeout-minutes: 70\n" + FILE % "unitaires" +
        "    steps:\n      - run: x\n"
        "  echantillons:\n    runs-on: macos-latest\n    timeout-minutes: 40\n" + FILE % "echantillons" +
        "    steps:\n      - run: x\n"
        f"  {AGREGAT}:\n    needs: [detection, unitaires, echantillons]\n    runs-on: ubuntu-latest\n"
        "    steps:\n      - env:\n          BESOINS: ${{ toJSON(needs) }}\n        run: juger\n"
    )
    deux = conforme.replace("  detection:", "      - run: bash scripts/verifier-logo.sh\n  detection:")
    autre = conforme.replace(f"run: {ATTENDU}", "run: bash scripts/autre.sh")
    bloc = conforme.replace(f"run: {ATTENDU}", f"run: |\n          {ATTENDU}")
    cas = [
        (conforme, 0, "un job conforme"),
        (deux, 1, "une deuxième étape run"),
        (autre, 1, "une étape qui n'est pas verifier-depot.sh"),
        (bloc, 1, "un bloc run: | qui pourrait enchaîner d'autres commandes"),
        (conforme.replace("  depot:", "  dépôt:"), 2, "un job introuvable"),
        (conforme.replace("unitaires, echantillons]", "unitaires]"), 1, "un job macOS hors des needs"),
        (conforme.replace("    timeout-minutes: 40\n", ""), 1, "un job macOS sans plafond"),
        (conforme.replace("${{ toJSON(needs) }}", "${{ needs.unitaires.result }}"), 1, "un agrégat qui ne juge pas tout"),
        (conforme.replace(f"  {AGREGAT}:", "  agregat:"), 2, "un agrégat introuvable"),
        (conforme.replace("macos-latest", "ubuntu-latest"), 2, "aucun job macOS"),
        (conforme.replace(FILE % "echantillons", ""), 1, "un job macOS sans sa file sur main"),
        (conforme.replace("'ci-echantillons-main'", "github.sha"), 1, "une file par commit"),
        (conforme.replace("cancel-in-progress: false\n    steps:\n      - run: x\n  " + AGREGAT,
                          "cancel-in-progress: true\n    steps:\n      - run: x\n  " + AGREGAT), 1,
         "une file qui annule la poussée en cours"),
    ]
    etape = "      - name: iPad\n        env:\n          APPAREIL: ipad\n        run: >-\n          bash t.sh\n"
    ipad = conforme.replace("      - run: x\n  " + AGREGAT, etape + "          -only-testing:UI/CarnetUITests\n  " + AGREGAT)
    parties = ("          APPAREIL: ipad\n          PARTIE_1: >-\n            -only-testing:UI/VitrineUITests\n"
               "          PARTIE_2: >-\n            -only-testing:UI/CarnetUITests\n        run: bash t.sh\n")
    en_deux = "strategy:\n        partie: [1, 2]\n" + conforme.replace(
        "      - run: x\n  " + AGREGAT, "      - name: iPad\n        env:\n" + parties + "  " + AGREGAT)
    ko = [nom for texte, code, nom in cas if refus(texte)[0] != code]
    cas_ipad = [
        (ipad, ["UI/CarnetUITests"], 0, "une classe de l'iPad seul nommée"),
        (conforme, ["UI/CarnetUITests"], 1, "une classe de l'iPad seul absente"),
        (ipad.replace("CarnetUITests", "CarnetUITests/testUn"), ["UI/CarnetUITests"], 1, "un seul de ses tests nommé"),
        (ipad.replace("APPAREIL: ipad", "APPAREIL: tv"), ["UI/CarnetUITests"], 1, "nommée sur l'Apple TV"),
        (ipad, [], 2, "aucune classe lue"),
        (en_deux, ["UI/CarnetUITests"], 0, "l'échantillon iPad en deux parties"),
        (en_deux.replace("[1, 2]", "[1]"), ["UI/CarnetUITests"], 1, "une partie hors de la matrice"),
        (en_deux.replace("PARTIE_2", "AUTRE_2"), ["UI/CarnetUITests"], 1, "une partie jouée sans être écrite"),
    ]
    ko += [nom for texte, classes, code, nom in cas_ipad if refus_ipad(texte, classes)[0] != code]
    tv = "      - env:\n          APPAREIL: tv\n        run: bash scripts/tests-simulateur.sh\n"
    seule = conforme.replace("      - run: x\n  " + AGREGAT, tv + "  " + AGREGAT)
    derriere = seule.replace(tv, "      - run: bash scripts/tests-simulateur.sh\n" + tv)
    cas_tv = [(seule, 0, "l'Apple TV seule dans son job"), (derriere, 1, "l'Apple TV derrière l'iPad"),
              (conforme, 1, "aucune étape Apple TV")]
    ko += [nom for texte, code, nom in cas_tv if refus_tv(texte)[0] != code]
    arch = conforme.replace("      - run: x\n  " + AGREGAT, f"      - run: {ARCHIVE_MONTRE}\n  " + AGREGAT)
    double = arch.replace("  echantillons:", "      - run: bash scripts/verifier-montre-dependante.sh\n  echantillons:")
    juge = f"ARCHIVE=x\n{DEPENDANTE} || exit $?\n"
    cas_montre = [(arch, juge, 0, "la montre jugée sur l'archive"), (double, juge, 1, "un build Release en double"),
                  (conforme, juge, 1, "aucune archive jouée"), (arch, "ARCHIVE=x\n", 1, "l'archive sans le juge"),
                  (arch, None, 2, "le script de l'archive illisible")]
    ko += [nom for texte, a, code, nom in cas_montre if refus_montre(texte, a)[0] != code]
    passage = "      - env:\n          %s\n        run: bash scripts/tests-simulateur.sh\n"
    un = (conforme.replace("      - run: x\n  echantillons:", passage % "CONSTRUIRE_SEUL: oui" + "  echantillons:")
          .replace("timeout-minutes: 40\n", "timeout-minutes: 40\n    needs: [detection, unitaires]\n")
          .replace("      - run: x\n  " + AGREGAT, passage % "SANS_BUILD: oui" + "  " + AGREGAT))
    cas_build = [
        (un, 0, "un build, joué sans rebuild"),
        (un.replace("SANS_BUILD: oui", "LOT: 1"), 1, "un passage qui rebâtit"),
        (un.replace("SANS_BUILD: oui", "APPAREIL: ipad"), 1, "l'iPad qui rebâtit"),
        (un.replace("SANS_BUILD: oui", "APPAREIL: tv"), 0, "l'Apple TV, son propre build"),
        (un.replace("    needs: [detection, unitaires]\n", "    needs: detection\n"), 1, "SANS_BUILD sans le build en needs"),
        (un.replace("SANS_BUILD: oui", "CONSTRUIRE_SEUL: oui"), 1, "deux builds"),
        (un.replace("CONSTRUIRE_SEUL: oui", "SANS_BUILD: oui"), 1, "aucun build"),
        (un.replace("  echantillons:", "      - run: bash scripts/tests-simulateur.sh -only-testing:X\n  echantillons:"), 1,
         "un passage qui rebâtit dans le job du build"),
    ]
    ko += [nom for texte, code, nom in cas_build if refus_build(texte)[0] != code]
    cas_compactes = [
        ("      - uses: ./a\n        with:\n          nom: x\n", 0, "une étape en bloc"),
        ("      - {uses: ./a, with: {nom: x}}\n", 1, "une étape compacte"),
        ("    steps:\n      - { run: echo }\n", 1, "une étape compacte espacée"),
        ("        matrix:\n          lot: [1, 2]\n          inclure: {a: 1}\n", 0, "un mapping en ligne qui n'est pas une étape"),
    ]
    ko += [nom for texte, n, nom in cas_compactes if len(refus_compactes({"w.yml": texte})) != n]
    for nom in ko:
        print(f"❌ autotest : {nom} mal jugé")
    return 1 if ko else 0


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        return autotest()
    if not WORKFLOW.is_file():
        print(f"❓ INCONNU : {WORKFLOW} absent")
        return 2
    archive = RACINE / "scripts" / "verifier-archive-montre.sh"
    code, messages = refus(WORKFLOW.read_text(encoding="utf-8"), classes_ipad_seul(),
                           archive.read_text(encoding="utf-8") if archive.is_file() else None)
    alertes = signaler_rouge.ecarts({f.name: f.read_text(encoding="utf-8")
                                     for f in sorted(WORKFLOW.parent.glob("*.yml"))})
    messages += alertes or ["✅ chaque job de chaque workflow finit par l'alerte d'un rouge (#362)"]
    hors = hors_build.juger(RACINE)
    messages += hors or ["✅ aucune entrée « hors build » n'est atteinte par un job que la détection saute (#486)"]
    alertes += hors
    cibles = portee_cibles.juger_workflow(RACINE)
    messages += cibles or ["✅ chaque job macOS gardé par la portée lue, sans saut en cascade (#459)"]
    alertes += cibles
    compactes = refus_compactes(workflows_et_actions())
    messages += compactes or ["✅ chaque étape de chaque workflow et de chaque action écrite en bloc (#611)"]
    alertes += compactes
    echeance = [f"❌ {f}" for f in echeance_job.refus(WORKFLOW.read_text(encoding="utf-8"))]
    messages += echeance or ["✅ chaque job qui joue les tests écrit son échéance, sous sa limite lisible (#523)"]
    alertes += echeance
    juges = deja_juge.fautes_ci(WORKFLOW.read_text(encoding="utf-8"), (RACINE / deja_juge.APPELANT).read_text(encoding="utf-8"))
    messages += juges or ["✅ une fusion épargne ce que sa PR a jugé vert, la nuit joue tout, un test instable se consigne (#856)"]
    alertes += juges
    code = 1 if code == 1 or any(m.startswith("❌") for m in alertes) else max(code, 2 if alertes else 0)
    print("\n".join(messages))
    return code


if __name__ == "__main__":
    sys.exit(main())
