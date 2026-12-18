# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""L'empreinte des sources des tests d'interface, compilée dans le binaire JOUÉ (#328).

Le 22/11/2026, au poste, un passage a joué l'app de test du passage PRÉCÉDENT (un mutant,
ses traces au journal) alors que le source était restauré, recompilé, et le binaire
construit juste : il s'est dit vert. Un passage ne prouve donc rien du code qu'il juge tant
qu'il ne prouve pas le binaire qu'il a joué (standards/04).

CHAQUE paquet de tests d'interface (`type: bundle.ui-testing` de `project.yml` : l'iPhone et
l'iPad, la montre, et l'Apple TV le jour où elle a le sien) se prouve ainsi, sur les sources
que `project.yml` lui fait compiler — jamais une seconde liste (#431 : sur la montre et l'Apple
TV, le résumé disait « n'a pas joué » d'un paquet qui avait joué, sans rien prouver).

- `ecrire` — l'empreinte de chaque paquet (SHA-256 de ses `*.swift`, chemin et contenu, hors
  le fichier écrit) dans `EmpreinteSources.swift`, au premier dossier de ses sources : le
  binaire porte l'empreinte des sources dont il est fait. Le fichier ne change que si elle
  change. Affiche celle de l'iPhone (`CoproFirstUITests`).
- `verifier <journal>` — le binaire joué imprime son empreinte au chargement
  (`EmpreinteDesTests`, principal du paquet) ; elle doit être celle du source de CHAQUE paquet
  d'interface dont la suite a joué. Sortie 0 si le journal dit exactement celles-là, ou si
  aucun paquet d'interface n'a joué (les seuls tests unitaires) ; 2 (INCONNU) si une autre
  paraît — un binaire périmé —, si aucune ne paraît, ou si une suite d'interface inconnue de
  `project.yml` a joué.
- `verifier-projet` — chaque paquet d'interface de `project.yml` a le principal
  (`INFOPLIST_KEY_NSPrincipalClass: EmpreinteDesTests`, et compile `EmpreinteDesTests.swift`) :
  sans lui, son binaire ne dirait rien et chaque passage serait INCONNU. Joué par
  `verifier-depot.sh`.
- `verifier-app <journal de l'app> <journal des tests>` — l'APP jouée, de même : en Debug, elle
  dit au lancement, au journal du simulateur, l'empreinte des sources de `CoproFirst/`
  (`EmpreinteApp.swift`, même règle d'écriture). Les tests d'interface joués, elle doit paraître
  et être celle du source ; sinon (tests unitaires seuls), elle ne doit pas en contredire.
  Un correctif ou un mutant de l'app se jugeait sinon, sans le savoir, sur l'app d'avant.
- `--autotest` — un journal qui dit l'empreinte passe, un autre binaire ou un journal muet
  rend INCONNU, et l'empreinte suit le contenu (pas la date) des sources.
"""

import hashlib
import pathlib
import re
import sys
import tempfile

DOSSIER = "CoproFirstUITests"
FICHIER = "EmpreinteSources.swift"
PRINCIPAL = "EmpreinteDesTests"
LIGNE = "Empreinte des tests jouée : "
MOTIF = re.compile(re.escape(LIGNE) + r"([0-9a-f]{16})")
SUITE = "Test Suite 'CoproFirstUITests.xctest' started"
SUITE_JOUEE = re.compile(r"^Test Suite '(\w+)\.xctest' started", re.M)
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))  # sous `python3 -I` aussi
import projet_entier  # noqa: E402  (project.yml et ses inclusions, en un texte, #675)

PROJET = projet_entier.PROJET
# L'app : toutes ses sources, sous-dossiers compris ; le fichier écrit, à côté de la simulation.
DOSSIER_APP = "CoproFirst"
FICHIER_APP = "Donnees/EmpreinteApp.swift"
LIGNE_APP = "Empreinte de l'app jouée : "
MOTIF_APP = re.compile(re.escape(LIGNE_APP) + r"([0-9a-f]{16})")

ENTETE = """// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

// Écrit par scripts/empreinte_tests.py, jamais à la main ni versionné (#328).
enum EmpreinteSources {
    static let valeur = "{valeur}"
}
"""

ENTETE_APP = """// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

// Écrit par scripts/empreinte_tests.py, jamais à la main ni versionné (#328). Dite au
// lancement par `LancementSimule.direLEmpreinte()` : Debug seul, rien en Release.
#if DEBUG
enum EmpreinteApp {
    static let valeur = "{valeur}"
}
#endif
"""


def empreinte(dossier: pathlib.Path, fichier: str = FICHIER, motif: str = "*.swift") -> str:
    """Les 16 premiers chiffres du SHA-256 des sources (chemin relatif et contenu, dans
    l'ordre des chemins), hors le fichier écrit."""
    somme = hashlib.sha256()
    for f in sorted(dossier.glob(motif)):
        nom = f.relative_to(dossier).as_posix()
        if nom == fichier:
            continue
        somme.update(nom.encode() + b"\0" + f.read_bytes() + b"\0")
    return somme.hexdigest()[:16]


def cibles(projet: str) -> dict[str, dict]:
    """Les cibles de `project.yml` : nom → {type, sources (chemins), reglages (texte)}. Lu
    à l'indentation (2 espaces la cible, 4 ses clés, 6 ses sources) : la forme qu'écrit le dépôt."""
    bloc = projet.split("\ntargets:\n", 1)[-1].split("\nschemes:\n", 1)[0]
    trouvees: dict[str, dict] = {}
    for morceau in re.split(r"(?m)^(?=  \w[\w-]*:\s*$)", bloc):
        tete = re.match(r"  (\w[\w-]*):\s*$", morceau.split("\n", 1)[0])
        if not tete:
            continue
        genre = re.search(r"(?m)^    type: (\S+)", morceau)
        sources = re.search(r"(?ms)^    sources:\n(.*?)(?=^    \S|\Z)", morceau)
        chemins = re.findall(r"(?m)^      - (?:path: )?(\S+)\s*$", sources.group(1)) if sources else []
        trouvees[tete.group(1)] = {"type": genre.group(1) if genre else "", "sources": chemins, "texte": morceau}
    return trouvees


def paquets_ui(racine: pathlib.Path) -> dict[str, list[str]]:
    """Les paquets de tests d'interface : nom de la cible (celui de sa suite) → ses sources."""
    texte = projet_entier.texte(projet_entier.lecteur(racine))
    return {nom: c["sources"] for nom, c in cibles(texte).items() if c["type"] == "bundle.ui-testing"}


def empreinte_paquet(racine: pathlib.Path, sources: list[str]) -> str:
    """Les 16 premiers chiffres du SHA-256 des `*.swift` qu'un paquet compile (chemin depuis la
    racine et contenu, dans l'ordre des chemins), hors les `EmpreinteSources.swift` écrits."""
    fichiers: set[pathlib.Path] = set()
    for chemin in sources:
        cible = racine / chemin
        fichiers |= set(cible.rglob("*.swift")) if cible.is_dir() else ({cible} if cible.suffix == ".swift" else set())
    somme = hashlib.sha256()
    for f in sorted(fichiers):
        if f.name == FICHIER:
            continue
        somme.update(f.relative_to(racine).as_posix().encode() + b"\0" + f.read_bytes() + b"\0")
    return somme.hexdigest()[:16]


def ecrire_paquets(racine: pathlib.Path) -> dict[str, str]:
    """Le fichier de chaque paquet d'interface, au premier dossier de ses sources."""
    ecrites = {}
    for nom, sources in paquets_ui(racine).items():
        dossier = next((racine / c for c in sources if (racine / c).is_dir()), None)
        if dossier is None:
            raise SystemExit(f"❓ INCONNU : {nom} n'a pas de dossier de sources où écrire {FICHIER}")
        valeur = empreinte_paquet(racine, sources)
        texte = ENTETE.replace("{valeur}", valeur)
        cible = dossier / FICHIER
        if not cible.exists() or cible.read_text(encoding="utf-8") != texte:
            cible.write_text(texte, encoding="utf-8")
        ecrites[nom] = valeur
    return ecrites


def verifier_projet(racine: pathlib.Path) -> list[str]:
    """Chaque paquet d'interface a le principal qui dit son empreinte : sinon, INCONNU à chaque passage."""
    fautes = []
    texte = projet_entier.texte(projet_entier.lecteur(racine))
    for nom, c in cibles(texte).items():
        if c["type"] != "bundle.ui-testing":
            continue
        if f"INFOPLIST_KEY_NSPrincipalClass: {PRINCIPAL}" not in c["texte"]:
            fautes.append(f"{nom} : sans INFOPLIST_KEY_NSPrincipalClass: {PRINCIPAL}")
        compile_ = any(
            (racine / s).is_file() and (racine / s).name == f"{PRINCIPAL}.swift"
            or (racine / s / f"{PRINCIPAL}.swift").is_file() for s in c["sources"])
        if not compile_:
            fautes.append(f"{nom} : ne compile pas {PRINCIPAL}.swift ({DOSSIER}/{PRINCIPAL}.swift)")
    return fautes


def _ecrire(dossier: pathlib.Path, fichier: str, motif: str, entete: str) -> str:
    valeur = empreinte(dossier, fichier, motif)
    cible = dossier / fichier
    texte = entete.replace("{valeur}", valeur)
    if not cible.exists() or cible.read_text(encoding="utf-8") != texte:
        cible.write_text(texte, encoding="utf-8")
    return valeur


def ecrire_app(dossier: pathlib.Path) -> str:
    return _ecrire(dossier, FICHIER_APP, "**/*.swift", ENTETE_APP)


def _lire(journal: pathlib.Path) -> str | None:
    try:
        return journal.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return None


def verifier(journal: pathlib.Path, racine: pathlib.Path) -> tuple[int, str]:
    texte = _lire(journal)
    if texte is None:
        return 2, f"INCONNU — journal illisible ({journal}) : le binaire joué ne se prouve pas"
    paquets = paquets_ui(racine)
    jouees = set(SUITE_JOUEE.findall(texte))
    inconnues = sorted(n for n in jouees if n.endswith("UITests") and n not in paquets)
    if inconnues:
        return 2, f"INCONNU — suite d'interface hors de {PROJET} : {', '.join(inconnues)} (#431)"
    jouees &= set(paquets)
    vues = set(MOTIF.findall(texte))
    if not vues and not jouees:
        return 0, "sans objet — aucun paquet de tests d'interface n'a joué"
    attendues = {n: empreinte_paquet(racine, paquets[n]) for n in sorted(jouees)}
    dit = ", ".join(f"empreinte {v}" for v in attendues.values()) + (
        f") — {', '.join(attendues)}" if attendues else ")")
    if not vues:
        return 2, f"INCONNU — le binaire joué n'a pas dit son empreinte (attendue : {dit}"
    if vues != set(attendues.values()):
        autres = ", ".join(sorted(vues - set(attendues.values()))) or "aucune pour une suite jouée"
        return 2, f"INCONNU — binaire joué {autres}, source ({dit} : un binaire périmé a joué (#328)"
    return 0, f"celui du source ({dit}"


def verifier_app(journal_app: pathlib.Path, journal_tests: pathlib.Path,
                 dossier: pathlib.Path) -> tuple[int, str]:
    attendue = empreinte(dossier, FICHIER_APP, "**/*.swift")
    app, tests = _lire(journal_app), _lire(journal_tests)
    if app is None or tests is None:
        return 2, "INCONNU — journal illisible : l'app jouée ne se prouve pas"
    vues = set(MOTIF_APP.findall(app))
    if not vues and SUITE not in tests:
        return 0, "sans objet — aucun test d'interface n'a lancé l'app"
    if not vues:
        return 2, f"INCONNU — l'app jouée n'a pas dit son empreinte au journal du simulateur (attendue {attendue})"
    if vues != {attendue}:
        autres = ", ".join(sorted(vues - {attendue}))
        return 2, f"INCONNU — app jouée {autres}, source {attendue} : une app périmée a joué (#328)"
    return 0, f"celle du source (empreinte {attendue})"


PROJET_ESSAI = """targets:
  CoproFirstUITests:
    type: bundle.ui-testing
    sources:
      - path: CoproFirstUITests
    settings:
      base:
        INFOPLIST_KEY_NSPrincipalClass: EmpreinteDesTests
  CoproFirstWatchUITests:
    type: bundle.ui-testing
    sources:
      - path: CoproFirstWatchUITests
      - path: CoproFirstUITests/Attente.swift
      - path: CoproFirstUITests/EmpreinteDesTests.swift
    settings:
      base:
        INFOPLIST_KEY_NSPrincipalClass: EmpreinteDesTests
  CoproFirstTests:
    type: bundle.unit-test
    sources:
      - path: CoproFirstTests
schemes:
  CoproFirst:
    build: {}
"""


def autotest() -> int:
    erreurs = []
    with tempfile.TemporaryDirectory() as d:
        racine = pathlib.Path(d)
        (racine / PROJET).write_text(PROJET_ESSAI, encoding="utf-8")
        for f, t in {"CoproFirstUITests/A.swift": "let a = 1\n", "CoproFirstUITests/Attente.swift": "let t = 1\n",
                     "CoproFirstUITests/EmpreinteDesTests.swift": "// p\n", "CoproFirstWatchUITests/M.swift": "let m = 1\n"}.items():
            (racine / f).parent.mkdir(exist_ok=True)
            (racine / f).write_text(t, encoding="utf-8")
        valeurs = ecrire_paquets(racine)
        iphone, montre = valeurs.get("CoproFirstUITests"), valeurs.get("CoproFirstWatchUITests")
        if set(valeurs) != {"CoproFirstUITests", "CoproFirstWatchUITests"}:
            erreurs.append(f"les paquets d'interface ne se lisent pas de {PROJET} : {sorted(valeurs)}")
        if f'"{montre}"' not in (racine / "CoproFirstWatchUITests" / FICHIER).read_text(encoding="utf-8"):
            erreurs.append("l'empreinte de la montre n'est pas écrite dans son dossier")
        if ecrire_paquets(racine) != valeurs:
            erreurs.append("le fichier écrit change l'empreinte")
        if verifier_projet(racine):
            erreurs.append(f"un projet conforme est refusé : {verifier_projet(racine)}")
        journal = racine / "tests.log"

        def juge(texte: str) -> tuple[int, str]:
            journal.write_text(texte, encoding="utf-8")
            return verifier(journal, racine)

        if juge(f"{SUITE}\n{LIGNE}{iphone}\n")[0] != 0:
            erreurs.append("le binaire du source n'est pas reconnu")
        if juge(f"{SUITE}\n** TEST SUCCEEDED **\n")[0] != 2:
            erreurs.append("un journal muet n'est pas INCONNU")
        if juge("Test Suite 'CoproFirstTests.xctest' started\n")[0] != 0:
            erreurs.append("un passage des seuls tests unitaires n'est pas sans objet")
        montre_jouee = "Test Suite 'CoproFirstWatchUITests.xctest' started\n"
        if juge(f"{montre_jouee}{LIGNE}{montre}\n")[0] != 0:
            erreurs.append("la montre, binaire du source, n'est pas reconnue")
        code, motif = juge(montre_jouee)
        if code != 2 or "sans objet" in motif:
            erreurs.append("une suite de la montre, muette, n'est pas INCONNU (#431 : « n'a pas joué »)")
        if juge(f"{montre_jouee}{LIGNE}{iphone}\n")[0] != 2:
            erreurs.append("l'empreinte de l'iPhone dans un passage de la montre n'est pas INCONNU")
        if juge(f"Test Suite 'CoproFirstTVUITests.xctest' started\n{LIGNE}{iphone}\n")[0] != 2:
            erreurs.append("une suite d'interface hors du projet n'est pas INCONNU")
        (racine / "CoproFirstUITests/Attente.swift").write_text("let t = 2\n", encoding="utf-8")
        code, motif = juge(f"{montre_jouee}{LIGNE}{montre}\n")
        if code != 2 or "périmé" not in motif:
            erreurs.append("une source partagée (Attente.swift) changée ne périme pas le binaire de la montre")
        if juge(f"{SUITE}\n{LIGNE}{iphone}\n{LIGNE}{empreinte_paquet(racine, ['CoproFirstUITests'])}\n")[0] != 2:
            erreurs.append("deux binaires dans un passage ne sont pas INCONNU")
        if verifier(racine / "absent.log", racine)[0] != 2:
            erreurs.append("un journal absent n'est pas INCONNU")
        (racine / PROJET).write_text(PROJET_ESSAI.replace(
            "      - path: CoproFirstUITests/EmpreinteDesTests.swift\n", "").replace(
            "        INFOPLIST_KEY_NSPrincipalClass: EmpreinteDesTests\n  CoproFirstTests", "  CoproFirstTests"),
            encoding="utf-8")
        if len(verifier_projet(racine)) != 2:
            erreurs.append(f"un paquet sans principal n'est pas refusé : {verifier_projet(racine)}")
    erreurs += autotest_app()
    for e in erreurs:
        print(f"❌ {e}", file=sys.stderr)
    if not erreurs:
        print("✅ empreinte_tests.py : chaque binaire joué se prouve, un périmé ou un muet rend INCONNU")
    return 1 if erreurs else 0


def autotest_app() -> list[str]:
    """L'app jouée : sous-dossiers compris, une app périmée ou muette rend INCONNU (#328)."""
    erreurs = []
    with tempfile.TemporaryDirectory() as d:
        dossier = pathlib.Path(d)
        (dossier / "Donnees").mkdir()
        (dossier / "Donnees/B.swift").write_text("let b = 1\n", encoding="utf-8")
        valeur = ecrire_app(dossier)
        if f'"{valeur}"' not in (dossier / FICHIER_APP).read_text(encoding="utf-8") or ecrire_app(dossier) != valeur:
            erreurs.append("app : l'empreinte écrite change l'empreinte, ou ne s'écrit pas")
        app, tests = dossier / "app.log", dossier / "tests.log"
        tests.write_text(f"{SUITE}\n", encoding="utf-8")
        app.write_text(f"CoproFirst: {LIGNE_APP}{valeur}\n", encoding="utf-8")
        if verifier_app(app, tests, dossier)[0] != 0:
            erreurs.append("app : celle du source n'est pas reconnue")
        app.write_text("", encoding="utf-8")
        if verifier_app(app, tests, dossier)[0] != 2:
            erreurs.append("app : une app muette, des tests d'interface joués, n'est pas INCONNU")
        tests.write_text("Test Suite 'CoproFirstTests.xctest' started\n", encoding="utf-8")
        if verifier_app(app, tests, dossier)[0] != 0:
            erreurs.append("app : un passage des seuls tests unitaires n'est pas sans objet")
        (dossier / "Donnees/B.swift").write_text("let b = 2\n", encoding="utf-8")  # un sous-dossier change
        app.write_text(f"{LIGNE_APP}{valeur}\n", encoding="utf-8")
        code, motif = verifier_app(app, tests, dossier)
        if code != 2 or "périmée" not in motif:
            erreurs.append("app : une app périmée (source d'un sous-dossier changé) n'est pas INCONNU")
        if verifier_app(dossier / "absent.log", tests, dossier)[0] != 2:
            erreurs.append("app : un journal absent n'est pas INCONNU")
    return erreurs


def main(arguments: list[str]) -> int:
    if arguments[:1] == ["--autotest"]:
        return autotest()
    if arguments == ["ecrire"]:
        # L'app ET chaque paquet d'interface : les fichiers que le build compile.
        ecrire_app(pathlib.Path(DOSSIER_APP))
        print(ecrire_paquets(pathlib.Path("."))[DOSSIER])
        return 0
    if arguments[:1] == ["verifier"] and len(arguments) == 2:
        code, motif = verifier(pathlib.Path(arguments[1]), pathlib.Path("."))
        print(motif)
        return code
    if arguments == ["verifier-projet"]:
        fautes = verifier_projet(pathlib.Path("."))
        for faute in fautes:
            print(f"❌ {PROJET} : {faute} — le binaire joué ne se prouverait pas (#328, #431)")
        return 1 if fautes else 0
    if arguments[:1] == ["verifier-app"] and len(arguments) >= 3:
        dossier = pathlib.Path(arguments[3] if len(arguments) > 3 else DOSSIER_APP)
        code, motif = verifier_app(pathlib.Path(arguments[1]), pathlib.Path(arguments[2]), dossier)
        print(motif)
        return code
    print("usage : empreinte_tests.py ecrire | verifier <journal> | verifier-projet"
          " | verifier-app <journal de l'app> <journal des tests> [dossier] | --autotest", file=sys.stderr)
    return 2


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except projet_entier.Illisible as erreur:  # le projet entier ne se lit pas : rien ne se prouve
        print(f"INCONNU — {erreur}")
        sys.exit(2)
