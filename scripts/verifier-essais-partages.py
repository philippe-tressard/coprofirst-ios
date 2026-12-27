#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Les essais d'interface partagés avec la montre et la TV compilent-ils dans LEUR cible ?

Le 27/12/2026, la PR réunie de la 1.5 a rougi en CI sur l'Apple Watch : `Gestes.swift`, partagé,
appelait `ecran`, déclaré dans `LancementCaptures.swift`, que la cible de la montre ne compile
pas. L'iPhone, qui compile tout le dossier, était vert au poste.

Chaque paquet d'interface qui prend des sources chez un autre (lu dans le projet entier,
aucune liste ici) passe par `swiftc -typecheck` : ses sources, sa plateforme, sa version
minimale. C'est le compilateur qui juge — chercher les noms au texte confondait `etat`, `lancer`
ou `titre` d'un fichier à l'autre —, sans construire l'app : quelques secondes.

Ce qu'il ne juge PAS : les paquets unitaires partagés, qui importent l'app et ne se vérifient
qu'en la construisant ; ce que fait un essai qui compile ; les avertissements, dont les réglages
diffèrent de ceux de Xcode. Quand le lot (depuis `origin/main`, index compris) touche un fichier
d'essais partagé, il nomme donc l'appareil à jouer — et se tait sinon : un rappel de chaque
passage ne se lit plus. Le code de l'APP partagé n'en déclenche pas (plus d'une fusion sur deux).

Au hook pre-commit seulement, jamais dans le job « Dépôt » (ubuntu, sans SDK d'Apple).
Sortie : 0 conforme, 1 une cible ne compile pas, 2 INCONNU (SDK absent, module introuvable,
délai dépassé, projet illisible). `--autotest` : la lecture du projet partout ; le vrai
compilateur, sur deux cibles d'essai, là où il y a un SDK de la montre.
"""

from __future__ import annotations

import concurrent.futures
import pathlib
import re
import subprocess
import sys
import tempfile

RACINE = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "scripts"))
import empreinte_tests  # noqa: E402  (les cibles, et l'empreinte écrite au build)
import portee_cibles  # noqa: E402  (la famille d'une cible : « montre », « tv », #459)
import projet_entier  # noqa: E402  (project.yml et ses inclusions, en un texte, #675)

LIMITE = 180
#: Plateforme de `project.yml` → (SDK du simulateur, système du triplet).
PLATEFORMES = {"iOS": ("iphonesimulator", "ios"), "tvOS": ("appletvsimulator", "tvos"),
               "watchOS": ("watchsimulator", "watchos")}
ERREUR = re.compile(r"(?m)^(/?[^\s:][^:\n]*\.swift:\d+:\d+: error: .*)$")
#: Une erreur d'outillage, pas de code : rien n'a été jugé.
OUTILLAGE = re.compile(r"no such module|unable to load standard library|could not build (?:Objective-C|C) module")


class Inconnu(ValueError):
    """Rien ne se juge : sortie 2, jamais un vert."""


def couvre(source: str, chemin: str) -> bool:
    """`chemin` est cette source, ou se trouve sous elle."""
    return chemin == source or chemin.startswith(source.rstrip("/") + "/")


def partages(projet: str, genre: str) -> dict[str, dict]:
    """PURE : les cibles de ce type qui prennent des sources, fichiers ou dossiers, chez une autre ;
    `communs` les nomme. Celle qui compile le dossier entier n'emprunte rien."""
    toutes = {nom: c for nom, c in empreinte_tests.cibles(projet).items() if c["type"] == genre}
    communs = {nom: [s for s in c["sources"] if any(couvre(t, s) and t != s for autre, d in toutes.items()
                                                    if autre != nom for t in d["sources"])]
               for nom, c in toutes.items()}
    return {nom: {**c, "communs": communs[nom]} for nom, c in toutes.items() if communs[nom]}


def reglages(projet: str, nom: str, texte: str) -> tuple[str, str, str]:
    """PURE : (SDK, triplet, version de Swift) d'une cible, lus dans le projet."""
    plateforme = re.search(r"(?m)^    platform: (\w+)\s*$", texte)
    if not plateforme or plateforme.group(1) not in PLATEFORMES:
        raise Inconnu(f"{nom} : plateforme illisible")
    if re.search(r"(?m)^\s+(?:-\s+)?(?:excludes|includes|deploymentTarget):", texte):
        raise Inconnu(f"{nom} : `excludes`, `includes` ou `deploymentTarget` propre, que ce contrôle ne sait pas lire")
    sdk, systeme = PLATEFORMES[plateforme.group(1)]
    minimale = re.search(rf'(?m)^    {plateforme.group(1)}: "([\d.]+)"', projet)
    swift = re.search(r'(?m)^    SWIFT_VERSION: "(\d+)(?:\.0)?"', projet)
    if not minimale or not swift:
        raise Inconnu(f"{nom} : version minimale ou SWIFT_VERSION illisible")
    return sdk, f"arm64-apple-{systeme}{minimale.group(1)}-simulator", swift.group(1)


def sources(racine: pathlib.Path, nom: str, chemins: list[str]) -> list[pathlib.Path]:
    """Les fichiers Swift de la cible, sans l'empreinte écrite au build (absente d'une copie neuve)."""
    trouves: set[pathlib.Path] = set()
    for chemin in chemins:
        cible = racine / chemin
        if not cible.exists():
            raise Inconnu(f"{nom} : source introuvable, {chemin}")
        trouves |= set(cible.rglob("*.swift")) if cible.is_dir() else {cible}
    return sorted(f for f in trouves if f.suffix == ".swift" and f.name != empreinte_tests.FICHIER)


def verdict(code: int, sortie: str) -> tuple[int, list[str]]:
    """PURE : (0, 1 ou 2, lignes à montrer) d'un passage du compilateur."""
    if code == 0:
        return 0, []
    fautes = sorted(set(ERREUR.findall(sortie)))
    if code != 1 or not fautes or OUTILLAGE.search(sortie):
        return 2, (sortie.strip().splitlines() or ["compilateur muet"])[-3:]
    return 1, fautes


def _sdk(sdk: str, quoi: str) -> str:
    try:
        lu = subprocess.run(["xcrun", "--sdk", sdk, quoi], capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired) as erreur:
        raise Inconnu(f"xcrun ne répond pas : {erreur}") from erreur
    if lu.returncode != 0 or not lu.stdout.strip():
        raise Inconnu(f"SDK {sdk} absent")
    return lu.stdout.strip()


def juger(racine: pathlib.Path, projet: str, nom: str, cible: dict) -> tuple[int, list[str]]:
    """Le verdict du compilateur sur une cible ; rien ne s'écrit dans le dépôt."""
    try:
        sdk, triplet, swift = reglages(projet, nom, cible["texte"])
        fichiers = sources(racine, nom, cible["sources"])
        plateforme = _sdk(sdk, "--show-sdk-platform-path")
        with tempfile.TemporaryDirectory() as temporaire:
            empreinte = pathlib.Path(temporaire) / empreinte_tests.FICHIER
            empreinte.write_text(empreinte_tests.ENTETE.replace("{valeur}", "essai"), encoding="utf-8")
            passage = subprocess.run(
                [sys.executable, "-I", str(RACINE / "scripts/borne.py"), str(LIMITE), nom, "--",
                 "xcrun", "--sdk", sdk, "swiftc", "-typecheck", "-swift-version", swift, "-target", triplet,
                 "-D", "DEBUG", "-module-name", nom, "-module-cache-path", f"{temporaire}/modules",
                 "-F", f"{plateforme}/Developer/Library/Frameworks", "-I", f"{plateforme}/Developer/usr/lib",
                 *(str(f.relative_to(racine)) for f in fichiers), str(empreinte)],
                cwd=racine, capture_output=True, text=True)
        return verdict(passage.returncode, passage.stdout + passage.stderr)
    except Inconnu as erreur:
        return 2, [str(erreur)]


def lot(racine: pathlib.Path) -> list[str] | None:
    """Les fichiers du lot : de la base commune avec `origin/main` à l'index. `None` : illisible."""
    lu = subprocess.run(["git", "diff", "--cached", "--name-only", "--no-renames", "--merge-base", "origin/main"],
                        cwd=racine, capture_output=True, text=True)
    return lu.stdout.splitlines() if lu.returncode == 0 else None


def rappels(projet: str, touches: list[str] | None) -> list[str]:
    """PURE : l'appareil à jouer pour chaque famille dont le lot touche un essai partagé. Un lot
    illisible (`None`) les nomme toutes."""
    familles: dict[str, set[str]] = {}
    for genre in ("bundle.ui-testing", "bundle.unit-test"):
        for nom, cible in partages(projet, genre).items():
            familles.setdefault(portee_cibles.famille_de_cible(nom) or nom, set()).update(cible["communs"])
    lignes = []
    for famille, communs in sorted(familles.items()):
        vus = sorted(communs if touches is None else {t for t in touches if any(couvre(c, t) for c in communs)})
        if vus:
            quoi = "lot illisible" if touches is None else ", ".join(pathlib.PurePosixPath(v).name for v in vus)
            lignes.append(f"👉 essais partagés touchés ({quoi}) : jouer aussi APPAREIL={famille} bash scripts/tests-simulateur.sh")
    return lignes


def controler(racine: pathlib.Path) -> int:
    try:
        projet = projet_entier.texte(projet_entier.lecteur(racine))
    except projet_entier.Illisible as erreur:
        print(f"❓ INCONNU : {erreur}")
        return 2
    cibles = partages(projet, "bundle.ui-testing")
    if not cibles:
        print("❓ INCONNU : aucun paquet d'interface à fichiers partagés dans le projet")
        return 2
    with concurrent.futures.ThreadPoolExecutor() as file:
        rendus = dict(zip(cibles, file.map(lambda n: juger(racine, projet, n, cibles[n]), cibles)))
    for nom, (code, lignes) in rendus.items():
        if code == 1:
            print(f"❌ {nom} ne compile pas : ajouter à ses `sources:` le fichier qui déclare ce qui manque, "
                  "ou déplacer la déclaration dans un fichier qu'elle compile déjà")
        elif code == 2:
            print(f"❓ INCONNU : {nom} non jugée")
        for ligne in lignes:
            print(f"   {ligne}")
    codes = {code for code, _ in rendus.values()}
    if codes == {0}:
        print(f"✅ essais partagés : {', '.join(rendus)} compilent dans leur cible")
    for ligne in rappels(projet, lot(racine)):
        print(ligne)
    return 1 if 1 in codes else max(codes)


#: Les noms des cibles de la montre sont les vrais : leur famille en dépend.
PROJET_ESSAI = """options:
  deploymentTarget:
    watchOS: "10.0"
settings:
  base:
    SWIFT_VERSION: "6.0"
targets:
  TelephoneUnitaires:
    type: bundle.unit-test
    platform: iOS
    sources:
      - path: Unitaires
  Telephone:
    type: bundle.ui-testing
    platform: iOS
    sources:
      - path: Telephone
  CoproFirstWatchUITests:
    type: bundle.ui-testing
    platform: watchOS
    sources:
      - path: Montre
      - path: Telephone/Gestes.swift
  CoproFirstWatchTests:
    type: bundle.unit-test
    platform: watchOS
    sources:
      - path: Unitaires/Formats.swift
"""
MONTRE = "CoproFirstWatchUITests"


def autotest() -> int:
    fautes: list[str] = []

    def attendre(vrai: bool, quoi: str) -> None:
        if not vrai:
            fautes.append(quoi)

    def refuse(texte: str, projet: str = PROJET_ESSAI) -> bool:
        try:
            reglages(projet, MONTRE, texte)
        except Inconnu:
            return True
        return False

    montre = partages(PROJET_ESSAI, "bundle.ui-testing")
    attendre(list(montre) == [MONTRE], "la cible qui partage se dérive du projet, celle du dossier entier n'en est pas")
    attendre(list(partages(PROJET_ESSAI, "bundle.unit-test")) == ["CoproFirstWatchTests"], "un paquet unitaire partagé se nomme")
    range_ = PROJET_ESSAI.replace("Telephone/Gestes.swift", "Telephone/Communs")
    attendre(list(partages(range_, "bundle.ui-testing")) == [MONTRE], "un DOSSIER partagé garde la cible jugée")
    attendre(len(rappels(range_, ["Telephone/Communs/Gestes.swift"])) == 1, "un fichier d'un dossier partagé se rappelle")
    bloc = montre[MONTRE]["texte"]
    attendre(reglages(PROJET_ESSAI, MONTRE, bloc) == ("watchsimulator", "arm64-apple-watchos10.0-simulator", "6"),
             "plateforme, version minimale et Swift se lisent dans le projet")
    attendre(refuse(bloc + "        excludes:\n"), "`excludes` : INCONNU")
    attendre(refuse(bloc.replace("watchOS", "visionOS")), "plateforme inconnue : INCONNU")
    attendre(refuse(bloc, PROJET_ESSAI.replace('watchOS: "10.0"', "")), "version minimale absente : INCONNU")
    faute = "Telephone/Gestes.swift:3:5: error: cannot find 'ecran' in scope\n"
    attendre(verdict(0, "a.swift:1:1: warning: x")[0] == 0, "un avertissement ne refuse pas")
    attendre(verdict(1, faute) == (1, [faute.strip()]), "une erreur de code refuse, sa ligne montrée")
    attendre(verdict(1, "a.swift:1:8: error: no such module 'XCTest'\n")[0] == 2, "module introuvable : INCONNU")
    attendre(verdict(1, "error: unable to find sdk\n")[0] == 2, "erreur sans fichier : INCONNU")
    attendre(verdict(2, faute)[0] == 2, "délai dépassé : INCONNU, même après une erreur")
    attendre(verdict(1, "")[0] == 2, "compilateur muet : INCONNU")

    # Le rappel : le lot touche un essai partagé, d'interface ou unitaire ; sinon, rien.
    for touche in ("Telephone/Gestes.swift", "Unitaires/Formats.swift"):
        dits = rappels(PROJET_ESSAI, ["README.md", touche])
        attendre(len(dits) == 1 and "APPAREIL=montre " in dits[0] and pathlib.PurePosixPath(touche).name in dits[0],
                 f"{touche} touché : l'appareil se nomme, {dits}")
    attendre(rappels(PROJET_ESSAI, ["Telephone/Captures.swift", "Montre/Essai.swift"]) == [], "rien de partagé : aucun rappel")
    attendre(len(rappels(PROJET_ESSAI, None)) == 1, "lot illisible : le rappel sort")

    # Le vrai compilateur, sur la faute du 27/12/2026 : l'aide d'un fichier que la montre ne prend pas.
    try:
        _sdk("watchsimulator", "--show-sdk-platform-path")
        joue = True
    except Inconnu:
        joue = False
    if joue:
        with tempfile.TemporaryDirectory() as temporaire:
            racine = pathlib.Path(temporaire)
            for chemin, texte in {
                "Telephone/Gestes.swift": "func toucher() -> Int { ecran() }\n",
                "Telephone/Captures.swift": "func ecran() -> Int { 1 }\n",
                "Montre/Essai.swift": "import XCTest\nlet vu = (toucher(), EmpreinteSources.valeur)\n",
            }.items():
                (racine / chemin).parent.mkdir(exist_ok=True)
                (racine / chemin).write_text(texte, encoding="utf-8")
            code, lignes = juger(racine, PROJET_ESSAI, MONTRE, montre[MONTRE])
            attendre(code == 1 and len(lignes) == 1 and "Gestes.swift" in lignes[0] and "ecran" in lignes[0],
                     f"l'aide absente de la cible se refuse : {code} {lignes}")
            complete = {**montre[MONTRE], "sources": [*montre[MONTRE]["sources"], "Telephone/Captures.swift"]}
            code, lignes = juger(racine, PROJET_ESSAI, MONTRE, complete)
            attendre(code == 0, f"l'aide ajoutée à la cible, tout compile : {code} {lignes}")
            perdue = {**complete, "sources": ["Montre", "Telephone/Perdu.swift"]}
            attendre(juger(racine, PROJET_ESSAI, MONTRE, perdue)[0] == 2, "source introuvable : INCONNU")
    for quoi in fautes:
        print(f"❌ {quoi}")
    if not fautes:
        print("✅ essais partagés : autotest, " + ("vrai compilateur compris" if joue else "sans SDK de la montre : compilateur NON joué"))
    return 1 if fautes else 0


if __name__ == "__main__":
    sys.exit(autotest() if "--autotest" in sys.argv[1:] else controler(RACINE))
