#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Rien ne part sans compiler, tests compris (#856) : `python3 -I scripts/essai_envoi.py --autotest`.

De vrais `git push`, vers un dépôt jetable, par le vrai pre-push. Seuls `tests-simulateur.sh` et
`generer-projet.sh` sont remplacés : le premier note l'appareil qu'il bâtit et rend le code voulu. Joué
par `verifier-depot.sh`, comme tout autotest.
"""

from __future__ import annotations

import os
import pathlib
import shutil
import subprocess
import sys
import tempfile
import unittest

RACINE = pathlib.Path(__file__).resolve().parent.parent
IPHONE, TV, MONTRE = "CoproFirst/Fonctions/A.swift", "CoproFirstTV/A.swift", "CoproFirstWatch/A.swift"


class AvantEnvoi(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.depot, self.notes = self.tmp / "depot", self.tmp / "appareils"
        for dossier in (".githooks", "scripts"):
            (self.depot / dossier).mkdir(parents=True)
        shutil.copy(RACINE / ".githooks" / "pre-push", self.depot / ".githooks")
        # La vraie portée : les vrais scripts, le vrai project.yml.
        for script in (RACINE / "scripts" / "compiler-avant-envoi.sh", *(RACINE / "scripts").glob("*.py")):
            shutil.copy(script, self.depot / "scripts")
        for projet in RACINE.glob("project*.yml"):
            shutil.copy(projet, self.depot)
        (self.depot / "scripts" / "generer-projet.sh").write_text("exit 0\n", encoding="utf-8")
        (self.depot / "scripts" / "tests-simulateur.sh").write_text(
            f'echo "$CONSTRUIRE_SEUL-$APPAREIL${{GIT_DIR:-}}" >> "{self.notes}"\nexit "$(cat "{self.tmp}/$APPAREIL" 2>/dev/null || echo 0)"\n',
            encoding="utf-8")
        (self.depot / ".gitignore").write_text("/.build/\n__pycache__/\n", encoding="utf-8")
        self.git("init", "-q", "-b", "main")
        self.git("init", "-q", "--bare", str(self.tmp / "distant"))
        self.git("remote", "add", "origin", str(self.tmp / "distant"))
        for chemin in (IPHONE, TV, MONTRE):
            self.ecrire(chemin, "un")
        self.commit()
        self.assertEqual(self.git("push", "-q", "origin", "main").returncode, 0)
        self.git("config", "core.hooksPath", ".githooks")
        self.git("switch", "-q", "-c", "lot")

    def git(self, *args: str, **extra: str) -> subprocess.CompletedProcess[str]:
        propre = {c: v for c, v in os.environ.items() if not c.startswith(("GIT_", "ENVOI_"))}
        env = {**propre, "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1", "VERROU_POSTE": "/absent",
               "GIT_AUTHOR_NAME": "x", "GIT_AUTHOR_EMAIL": "x@example.com", "GIT_COMMITTER_NAME": "x",
               "GIT_COMMITTER_EMAIL": "x@example.com", **extra}
        return subprocess.run(["git", *args], cwd=self.depot, text=True, capture_output=True, env=env)

    def ecrire(self, chemin: str, texte: str) -> None:
        (self.depot / chemin).parent.mkdir(parents=True, exist_ok=True)
        (self.depot / chemin).write_text(texte, encoding="utf-8")

    def commit(self, *chemins: str) -> None:
        for chemin in chemins:
            self.ecrire(chemin, (self.git("rev-parse", "HEAD").stdout or "x") + chemin)
        self.git("add", "-A")
        self.assertEqual(self.git("commit", "-q", "-m", "x").returncode, 0)

    def envoi(self, *args: str, **extra: str) -> tuple[bool, list[str], str]:
        """(parti, appareils bâtis par CET envoi, message)."""
        self.notes.unlink(missing_ok=True)
        r = self.git("push", "-q", "origin", *(args or ("lot",)), **extra)
        return r.returncode == 0, self.notes.read_text().split() if self.notes.exists() else [], r.stderr

    def test_les_cibles_touchees_et_elles_seules(self) -> None:
        self.commit(MONTRE)
        self.assertEqual(self.envoi()[:2], (True, ["oui-iphone", "oui-montre"]), "l'iPhone porte les unitaires (SOCLE)")
        self.assertEqual(self.envoi("lot:autre")[:2], (True, []), "un arbre compilé ne se recompile pas")
        self.commit("CoproFirst/Charte/Charte.swift")
        self.assertEqual(self.envoi()[:2], (True, ["oui-iphone", "oui-tv", "oui-montre"]), "un fichier partagé")
        self.commit(TV)
        self.assertEqual(self.envoi(GIT_DIR=str(self.depot / ".git"))[:2], (True, ["oui-iphone", "oui-tv", "oui-montre"]),
                         "le dépôt que git nomme à ses crochets ne passe pas à Xcode")

    def test_ce_qui_ne_compile_pas_ne_part_pas(self) -> None:
        self.commit(MONTRE)
        (self.tmp / "iphone").write_text("1", encoding="utf-8")
        parti, batis, dit = self.envoi()
        self.assertEqual((parti, batis), (False, ["oui-iphone", "oui-montre"]), "toutes se disent, même après un échec")
        self.assertIn("une cible ne compile pas", dit)
        (self.tmp / "montre").write_text("2", encoding="utf-8")
        self.assertIn("INCONNU", self.envoi()[2])
        self.assertTrue(self.envoi(ENVOI_SANS_COMPILER="essai")[0])
        self.assertIn("essai", (self.depot / ".git" / "envois-sans-compiler.log").read_text(encoding="utf-8"))

    def test_un_fichier_oublie_ou_un_autre_commit_est_refuse(self) -> None:
        self.commit(TV)
        self.ecrire("CoproFirstTV/Oublie.swift", "oublié")
        parti, batis, dit = self.envoi()
        self.assertEqual((parti, batis), (False, []))
        self.assertIn("CoproFirstTV/Oublie.swift", dit)
        (self.depot / "CoproFirstTV/Oublie.swift").unlink()
        self.git("switch", "-q", "main")
        self.assertEqual(self.envoi()[:2], (False, []))

    def test_rien_a_compiler(self) -> None:
        self.commit("README.md")
        self.assertEqual(self.envoi()[:2], (True, []))
        self.commit(TV)
        self.git("tag", "v1")
        self.assertEqual(self.envoi("refs/tags/v1")[:2], (True, []))
        self.assertEqual(self.envoi("main:copie")[:2], (True, []), "déjà sur origin/main")
        self.assertEqual(self.envoi(":lot")[:2], (True, []), "un retrait de branche")
        shutil.copytree(self.depot / ".githooks", self.tmp / "crochets")
        self.git("config", "core.hooksPath", str(self.tmp / "crochets"))
        (self.depot / "scripts" / "compiler-avant-envoi.sh").unlink()
        self.commit(TV)
        self.assertEqual(self.envoi()[:2], (True, []), "une branche d'avant la règle, sous les crochets du clone")


if __name__ == "__main__":
    unittest.main(argv=[a for a in sys.argv if a != "--autotest"])
