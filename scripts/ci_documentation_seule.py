# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Une PR qui ne touche ni au build ni aux tests de l'app n'occupe pas les exécutants macOS (#204, #486).

Chaque exécution de la CI prenait 4 jobs macOS, servis à 2 ou 3 à la fois : le 15/11/2026,
sept exécutions attendaient en file, dont une PR qui ne changeait que `CLAUDE.md`. Ce
script lit la liste des fichiers changés (un chemin par ligne, sur l'entrée standard) et
dit si TOUS sont de la documentation ou de l'outillage hors build :

- un fichier `*.md`, où qu'il soit ;
- tout fichier sous `docs/` ;
- tout fichier sous `.claude/`, sauf un script (`.sh`, `.py`) : un hook s'exécute ;
- un fichier de la liste déclarée `scripts/hors_build.py` : ce qu'aucun job macOS ne lit — le
  job « Dépôt », sur Linux, reste son juge (#486).

Sortie : `macos=false` (build et tests sautés) ou `macos=true`, seule ligne de la sortie
standard ; le motif va sur l'erreur standard. Défaut fermé : une liste vide ou illisible, un
fichier que rien ne classe, donnent `macos=true` — un saut ne se justifie que par une liste lue.
`--autotest` prouve qu'un fichier `.swift` relance bien les jobs macOS, et ce script lui-même aussi.
"""

from __future__ import annotations

import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import hors_build  # noqa: E402  (la liste déclarée et son juge, #486)

DOCUMENTATION = (
    re.compile(r"\.md$"),
    re.compile(r"^docs/"),
    re.compile(r"^\.claude/(?!.*\.(?:sh|py)$)"),
)


def hors_macos(chemin: str) -> bool:
    """Vrai si ce chemin est de la documentation, ou déclaré hors build."""
    return any(m.search(chemin) for m in DOCUMENTATION) or hors_build.hors_build(chemin)


def documentation_seule(chemins: list[str]) -> bool:
    """Vrai si la liste n'est pas vide et qu'aucun chemin n'entre dans le build ni dans les tests."""
    chemins = [c.strip() for c in chemins if c.strip()]
    return bool(chemins) and all(hors_macos(c) for c in chemins)


def autotest() -> bool:
    cas = {
        ("CLAUDE.md",): True,
        ("README.md", "Parite/PARITE.md", "docs/guide.html"): True,
        (".claude/skills/swiftui-patterns/SKILL.md", ".claude/coprofirst-ios-preflight.md"): True,
        ("CLAUDE.md", "CoproFirst/Fonctions/FAQ/FAQView.swift"): False,
        ("CoproFirst/Commun/Composants/RangeesQuiPassent.swift",): False,
        (".claude/hooks/session-start.sh",): False,
        (".claude/bin/outil.py",): False,
        ("scripts/verifier-depot.sh",): True,  # joué par le job « Dépôt » (Linux) et le hook, par aucun job macOS
        (".github/workflows/ci.yml",): False,
        (".github/actions/preparer-macos/action.yml",): False,
        ("project.yml",): False,
        ("LICENSES/LicenseRef-CoproFirst-AppStore.txt",): False,
        (): False,
        # #481, la PR du ticket : deux `.md` et un script que seul un workflow Linux joue.
        (".claude/skills/publication-app-store/SKILL.md", ".claude/skills/publication-app-store/confidentialite.md",
         "scripts/verifier_publication.py"): True,
        (".github/dependabot.yml", "scripts/generateurs/charte.py"): True,
        ("scripts/verifier_publication.py", "scripts/tests-simulateur.sh"): False,
        ("scripts/installer-outillage-ci.sh",): False,
        ("scripts/signaler_rouge.py",): False,
        ("scripts/ci_documentation_seule.py",): False,
        ("scripts/hors_build.py",): False,
        ("scripts/portee.py",): False,  # importé par la liste : il décide du saut, lui aussi
        ("scripts/script_neuf.py",): False,
        ("scripts/generateurs.py",): False,
        (".github/workflows/concordance.yml",): False,
        ("outillage.env",): False,
    }
    return all(documentation_seule(list(chemins)) == attendu for chemins, attendu in cas.items())


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        ok = autotest()
        print("✅ autotest de la détection « documentation seule »" if ok else "❌ autotest de la détection en échec")
        return 0 if ok else 1
    chemins = [c.strip() for c in sys.stdin.read().splitlines() if c.strip()]
    seule = documentation_seule(chemins)
    retenus = [c for c in chemins if not hors_macos(c)]
    print(f"{len(chemins)} fichier(s), tous hors du build et des tests : macOS sauté (#204, #486)." if seule else
          f"macOS joué : {len(retenus)} fichier(s) sur {len(chemins)} entrent dans le build ou les tests, ou ne sont "
          f"classés par rien — {', '.join(retenus[:5]) or 'liste vide'}", file=sys.stderr)
    print(f"macos={'false' if seule else 'true'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
