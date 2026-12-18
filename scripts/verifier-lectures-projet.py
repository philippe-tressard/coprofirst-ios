#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Aucun juge ne lit `project.yml` sans ses inclusions (#675).

Les juges des cibles — portée des tests, empreinte des paquets, confidentialité, dépendances,
catalogue — lisent le projet ENTIER par `projet_entier.texte()` : une cible déplacée dans une
inclusion ne leur échappe pas. Ce contrôle refuse un script Python de `scripts/` qui écrit le nom
`"project.yml"` en littéral hors du lecteur, sauf les exceptions déclarées (`NOMME_SANS_JUGER` :
le compte exact de chacune, et sa raison — une lecture de plus dans l'une d'elles rougit aussi) ;
et une inclusion conditionnelle (`enable:`), que le lecteur ne fusionne pas, sans la déclaration
de qui la lit (`CONDITIONNELLES`). Une déclaration qui ne sert plus rougit. Le projet lui-même
doit se lire entier : sinon INCONNU (sortie 2).

Limite : les scripts shell ne sont pas lus — aucun ne juge les cibles (`verifier-depot.sh` lit
la liste des inclusions elle-même, `generer-projet.sh` passe le projet à XcodeGen).
Hors du build (job « Dépôt » et hook) : il nomme des scripts et parcourt `scripts/` en bloc.
"""
from __future__ import annotations

import pathlib
import re
import sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "scripts"))  # sous `python3 -I` aussi
import projet_entier  # noqa: E402

#: Le nom du projet écrit en littéral dans un script Python.
NOM = re.compile(r"(?<![\w/.-])[\"']project\.yml[\"']")
#: Une lecture par le nom gardé dans une constante (`PROJET = projet_entier.PROJET`) : `(racine /
#: PROJET).read_text()`, `open(PROJET)` — sans exception, puisque le lecteur existe.
PAR_CONSTANTE = re.compile(r"\bPROJET\b\)?\.read_(?:text|bytes)\(|\bopen\([^)]*\bPROJET\b")
#: Les inclusions conditionnelles : non fusionnées, lues à part par celui qui les juge.
CONDITIONNELLES = {
    "project-archive.yml": "la montre embarquée dans l'iPhone, à l'archive seulement (#226) : "
                           "lue à part par verifier-dependances.py (EMBARQUEE_DANS)",
}
#: Les scripts qui écrivent le nom sans juger les cibles : combien de fois, et pourquoi.
NOMME_SANS_JUGER = {
    "scripts/avant_soumission.py": (1, "la version et le build (MARKETING_VERSION), que project.yml porte lui-même"),
    "scripts/verifier_publication.py": (1, "la version voulue, lue par avant_soumission.version"),
    "scripts/hors_build.py": (1, "le nom, dans la liste de ce qui se lit avec le build"),
    "scripts/ci_documentation_seule.py": (1, "le nom, dans un cas de l'autotest de la documentation seule"),
    "scripts/portee_cibles.py": (1, "le nom, dans un cas de l'autotest de la portée (« project.yml : tout »)"),
    "scripts/verifier-confidentialite.py": (2, "l'origine d'un droit ou d'une autorisation, dans ses messages"),
}
#: Le lecteur et ce contrôle : ils nomment le projet pour le lire, ou pour juger.
LECTEURS = ("scripts/projet_entier.py", "scripts/verifier-lectures-projet.py")


def ecarts(projet: str, scripts: dict[str, str]) -> list[str]:
    """PURE : les inclusions conditionnelles non déclarées, les scripts qui nomment le projet hors
    du lecteur, et les déclarations qui ne servent plus."""
    conditionnelles = {c for c, permanente in projet_entier.inclusions(projet) if not permanente}
    fautes = [f"❌ project.yml : inclusion conditionnelle {c} non déclarée (CONDITIONNELLES, "
              "scripts/verifier-lectures-projet.py) — qui la lit ?" for c in sorted(conditionnelles - set(CONDITIONNELLES))]
    fautes += [f"❌ CONDITIONNELLES : {c} n'est plus une inclusion conditionnelle de project.yml — retirer la ligne"
               for c in sorted(set(CONDITIONNELLES) - conditionnelles)]
    comptes = {chemin: len(NOM.findall(code)) for chemin, code in scripts.items() if chemin not in LECTEURS}
    fautes += [f"❌ {c} : lit project.yml sans projet_entier.texte() — une cible d'une inclusion lui échapperait (#675)"
               for c, n in sorted(comptes.items()) if n and c not in NOMME_SANS_JUGER]
    fautes += [f"❌ NOMME_SANS_JUGER : {c} nomme project.yml {comptes.get(c, 0)} fois, déclaré {n} — une lecture de "
               "plus passe par projet_entier.texte() ; une de moins, corriger le compte"
               for c, (n, _) in sorted(NOMME_SANS_JUGER.items()) if comptes.get(c, 0) != n]
    fautes += [f"❌ {c} : lit project.yml par sa constante, sans projet_entier.texte() (#675)"
               for c, code in sorted(scripts.items()) if c not in LECTEURS and PAR_CONSTANTE.search(code)]
    return fautes


def autotest() -> int:
    projet = "include:\n  - path: project-archive.yml\n    enable: ${X}\n  - path: b.yml\ntargets:\n  A:\n    t: 1\n"
    scripts = {"scripts/x.py": 'P = RACINE / "project.yml"\n', "scripts/y.py": "# lit `project.yml` (doc)\n",
               LECTEURS[0]: '"project.yml"', **{c: "'project.yml'\n" * n for c, (n, _) in NOMME_SANS_JUGER.items()}}
    erreurs = []
    if ecarts(projet, scripts) != [f for f in ecarts(projet, scripts) if "x.py" in f] or len(ecarts(projet, scripts)) != 1:
        erreurs.append(f"seule la lecture directe de x.py devait rougir : {ecarts(projet, scripts)}")
    scripts["scripts/hors_build.py"] = ""
    scripts["scripts/portee_cibles.py"] += 'RACINE / "project.yml"'
    fautes = ecarts(projet, scripts)
    if len(fautes) != 3 or "hors_build" not in fautes[1] or "portee_cibles" not in fautes[2]:
        erreurs.append(f"une exception sans objet, ou dépassée, passe : {fautes}")
    for lecture in ("t = (racine / PROJET).read_text()\n", "with open(RACINE / PROJET) as f:\n"):
        if not any("par sa constante" in f for f in ecarts(projet, {**scripts, "scripts/z.py": lecture})):
            erreurs.append(f"une lecture par la constante passe : {lecture.strip()}")
    if not any("non déclarée" in f for f in ecarts(projet.replace("project-archive.yml", "a.yml"), {})):
        erreurs.append("une inclusion conditionnelle non déclarée passe")
    if not any("n'est plus une inclusion" in f for f in ecarts("targets:\n  A:\n    t: 1\n", {})):
        erreurs.append("une inclusion conditionnelle déclarée et disparue passe")
    for e in erreurs:
        print(f"❌ {e}")
    return 1 if erreurs else 0


def main(arguments: list[str]) -> int:
    if arguments == ["--autotest"]:
        code = autotest()
        print("✅ autotest des lectures de project.yml" if code == 0 else "❌ autotest des lectures de project.yml en échec")
        return code
    try:
        projet = projet_entier.lecteur(RACINE)(projet_entier.PROJET)
        if projet is None:
            raise projet_entier.Illisible("project.yml illisible")
        permanentes = [c for c, p in projet_entier.inclusions(projet) if p]
        projet_entier.texte()
    except projet_entier.Illisible as erreur:
        print(f"❓ INCONNU : {erreur}")
        return 2
    scripts = {p.relative_to(RACINE).as_posix(): p.read_text(encoding="utf-8")
               for p in sorted((RACINE / "scripts").rglob("*.py"))}
    fautes = ecarts(projet, scripts)
    for f in fautes:
        print(f)
    if not fautes:
        print(f"✅ project.yml lu entier ({', '.join(permanentes) or 'aucune inclusion'}) par chaque juge "
              f"des {len(scripts)} scripts")
    return 1 if fautes else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
