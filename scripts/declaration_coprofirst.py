#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La version est-elle DÉCLARÉE dans coprofirst ? Jugé AVANT son étiquette (#789).

La CI du site refuse toute étiquette de l'app qu'il ne déclare pas : posée d'abord, elle rougit
toutes ses PR, jusqu'à une mise en ligne (Android, 24/12/2026). L'ordre est donc : déclarer,
puis étiqueter, puis soumettre (coprofirst#4008). Une version annoncée a deux lignes sur la
branche `main` de coprofirst : son entrée dans `EN_CIRCULATION` (le plancher) et une `Annonce`
(le commit que l'étiquette désignera, et le jour). `main`, pas `dev` : déclarée sur `dev`
seulement, elle laisserait rouge une mise en ligne.

Une LECTURE, jamais une écriture chez coprofirst, et jamais une exécution de son code : les deux
fichiers se lisent par l'arbre syntaxique. Illisible : INCONNU, jamais « pas déclarée ».
Ce n'est pas une génération : la règle « une version publiée » (`_source.py`) ne s'applique pas.

Appelé par `avant_soumission.py`. Usage direct : declaration_coprofirst.py --autotest
"""

from __future__ import annotations

import ast
import datetime
import pathlib
import subprocess
import sys
from dataclasses import dataclass

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
OK, ROUGE, INCONNU = "✅", "❌", "❓"
APP = "coprofirst-ios"
DEPOT = "philippe-tressard/coprofirst"
VERSIONS, ANNONCES = "api/app/contrat/versions_publiees.py", "api/app/contrat/annonces.py"


@dataclass(frozen=True)
class Declarations:
    versions: list[dict]  #: app, plancher, etiquette
    annonces: list[dict]  #: app, etiquette, commit, le
    delai: int  #: `DELAI_ANNONCE_JOURS`, le temps laissé pour poser l'étiquette


def _affectation(texte: str, nom: str) -> ast.expr:
    for noeud in ast.parse(texte).body:
        cibles = ([noeud.target] if isinstance(noeud, ast.AnnAssign)
                  else noeud.targets if isinstance(noeud, ast.Assign) else [])
        if noeud.__dict__.get("value") is not None and any(
                isinstance(c, ast.Name) and c.id == nom for c in cibles):
            return noeud.value
    raise ValueError(f"{nom} introuvable")


def _entrees(texte: str, nom: str, classe: str, champs: tuple, utiles: tuple) -> list[dict]:
    """Les `classe(…)` du tuple `nom`, leurs champs `utiles` ; toute autre forme : ValueError."""
    valeur = _affectation(texte, nom)
    if not isinstance(valeur, ast.Tuple):
        raise ValueError(f"{nom} n'est pas un tuple écrit")
    entrees = []
    for appel in valeur.elts:
        if not (isinstance(appel, ast.Call) and isinstance(appel.func, ast.Name) and appel.func.id == classe):
            raise ValueError(f"{nom} : élément qui n'est pas un {classe}(…)")
        lus = dict(zip(champs, appel.args))
        lus.update({k.arg: k.value for k in appel.keywords if k.arg in champs})
        if not set(utiles) <= set(lus):
            raise ValueError(f"{classe} : champ illisible parmi {', '.join(utiles)}")
        entrees.append({c: ast.literal_eval(lus[c]) for c in utiles})
    return entrees


def analyser(versions: str, annonces: str) -> Declarations:
    """Les deux fichiers du serveur (fonction pure) ; ValueError ou SyntaxError s'ils ne se lisent pas."""
    delai = ast.literal_eval(_affectation(annonces, "DELAI_ANNONCE_JOURS"))
    if not isinstance(delai, int):
        raise ValueError("DELAI_ANNONCE_JOURS n'est pas un nombre")
    champs_annonce = ("app", "etiquette", "commit", "le")
    return Declarations(
        _entrees(versions, "EN_CIRCULATION", "VersionPubliee",
                 ("app", "version", "plancher", "preuve", "etiquette"), ("app", "plancher", "etiquette")),
        _entrees(annonces, "ANNONCEES", "Annonce", champs_annonce, champs_annonce),
        delai)


def lire() -> tuple[Declarations | None, str]:
    """Sur `main` de coprofirst : (les déclarations, « ») ou (None, la raison de l'INCONNU)."""
    textes = []
    for chemin in (VERSIONS, ANNONCES):
        commande = ["gh", "api", f"repos/{DEPOT}/contents/{chemin}?ref=main",
                    "-H", "Accept: application/vnd.github.raw"]
        try:
            fini = subprocess.run(commande, capture_output=True, text=True, timeout=60, check=False)
        except (OSError, subprocess.TimeoutExpired) as erreur:
            return None, f"{chemin} : {erreur}"
        if fini.returncode != 0:
            return None, f"{chemin} : {fini.stderr.strip()[:120] or fini.returncode}"
        textes.append(fini.stdout)
    try:
        return analyser(*textes), ""
    except (ValueError, SyntaxError) as erreur:
        return None, f"coprofirst illisible : {erreur}"


def juger(lues: Declarations | None, raison: str, etiquette: str, plancher: str, sha: str,
          porte: str | None, jour: datetime.date) -> tuple[str, str]:
    """Fonction pure : l'app, la version, le plancher et le commit. `porte` : le commit qui porte
    déjà l'étiquette ; sur le commit jugé, l'annonce n'est plus attendue."""
    if porte not in (None, sha):
        return ROUGE, f"{etiquette} déjà posée sur {porte[:7]} : monter MARKETING_VERSION"
    if lues is None:
        return INCONNU, raison
    cle = (APP, etiquette)
    entrees = [v for v in lues.versions if (v["app"], v["etiquette"]) == cle]
    if not entrees:
        return ROUGE, f"{etiquette} absente d'EN_CIRCULATION sur main de coprofirst"
    autres = [v["plancher"] for v in entrees if v["plancher"] != plancher]
    if autres:
        return ROUGE, f"{etiquette} déclarée au plancher {autres[0]}, l'app est générée au plancher {plancher}"
    annonces = [a for a in lues.annonces if (a["app"], a["etiquette"]) == cle]
    ailleurs = [a["commit"] for a in annonces if a["commit"] != sha]
    if ailleurs:
        return ROUGE, (f"{etiquette} annoncée au commit {ailleurs[0][:7]}, le commit jugé est {sha[:7]} "
                       "(--commit-archive si main a avancé depuis l'archive)")
    if porte == sha:
        return OK, f"{etiquette} déclarée au plancher {plancher}, étiquette déjà posée sur ce commit"
    if not annonces:
        return ROUGE, f"{etiquette} sans `Annonce` sur main de coprofirst : rien ne dit son commit"
    try:
        annoncee = datetime.date.fromisoformat(annonces[0]["le"])
    except (ValueError, TypeError):
        return ROUGE, f"annonce de {etiquette} : date « {annonces[0]['le']} » illisible"
    echeance = annoncee + datetime.timedelta(days=lues.delai)
    if not annoncee <= jour <= echeance:
        return ROUGE, f"annonce de {etiquette} du {annoncee}, hors délai ({lues.delai} jours) : la redater"
    return OK, f"{etiquette} déclarée : plancher {plancher}, commit {sha[:7]}, à étiqueter avant le {echeance}"


def a_proposer(etat: str, clone: str, porte: str | None, sha: str) -> bool:
    """Une déclaration ne se propose que pour une version pas encore étiquetée ailleurs (sinon
    le texte réécrirait l'entrée de la version en magasin, à un autre plancher), et sur un clone
    jugé bon (sinon le commit proposé n'est pas celui qui se soumettra)."""
    return etat == ROUGE and clone == OK and porte in (None, sha)


def a_declarer(etiquette: str, plancher: str, sha: str, greffes: dict | None = None,
               methodes: dict | None = None) -> str:
    """Ce que coprofirst doit déclarer AVANT l'étiquette, prêt à coller (#354, #789)."""
    if greffes is None:  # lu ici seulement : le passage « Publication constatée » n'en a pas l'usage
        from generateurs.contrat import AU_DESSUS_DU_PLANCHER as greffes
        from generateurs.contrat import METHODES_AJOUTEES as methodes
    methodes = methodes or {}
    version = etiquette.lstrip("v").removesuffix(".0")
    ajouts = ((release, (*chemins, *methodes.get(porte, ()))) for porte, (release, _, chemins) in greffes.items())
    routes = " ; ".join(f"{release} : {', '.join(a)}" for release, a in ajouts if a)  # porte seule : rien à greffer
    return (f"→ À déclarer dans {DEPOT}, sur main, AVANT l'étiquette : « contrat figé de {APP} {version} "
            f"au plancher {plancher} » — son entrée dans `EN_CIRCULATION` (étiquette {etiquette}), son "
            f"contrat figé et ses greffes (`--figer-greffes`{' — ' + routes if routes else ''}), puis une "
            f"`Annonce` (app/contrat/annonces.py) : {APP}, {etiquette}, commit {sha} (celui de l'archive), le jour. "
            "L'étiquette se pose ensuite sur ce même commit, sous le délai d'annonces.py.")


def autotest() -> int:
    """Chaque cas dans les deux sens (standards/04 §46), hors réseau, aux formes du serveur."""
    a, b, jour = "a" * 40, "b" * 40, datetime.date(2026, 12, 24)
    versions = ('EN_CIRCULATION: tuple[VersionPubliee, ...] = (\n'
                ' VersionPubliee("coprofirst-ios", "1.5", "v4.0.0", "lu au " "plancher", "v1.5.0",\n'
                '  "App Store", greffes=(Greffe("v4.6.0", ("/x",)),)),\n'
                ' VersionPubliee("coprofirst-android", "1.5", "v3.0.0", "p", "v1.5.0", "Play"),\n)\n')

    def annonces(commit: str = a, le: str = "2026-12-20", app: str = APP) -> str:
        return ('DELAI_ANNONCE_JOURS = 14\n'
                f'ANNONCEES: tuple[Annonce, ...] = (Annonce("{app}", "v1.5.0", "{commit}", le="{le}"),)\n')

    vide = 'DELAI_ANNONCE_JOURS = 14\nANNONCEES: tuple[Annonce, ...] = ()\n'
    rate = []
    cas = [  # (annonces, étiquette, plancher, commit de l'étiquette, attendu)
        (annonces(), "v1.5.0", "v4.0.0", None, OK),
        (annonces(), "v1.6.0", "v4.0.0", None, ROUGE),                      # absente
        (annonces(), "v1.6.0", "v4.0.0", a, ROUGE),                       # absente, même étiquetée
        (annonces(), "v1.5.0", "v4.1.0", None, ROUGE),                      # autre plancher
        (annonces(commit=b), "v1.5.0", "v4.0.0", None, ROUGE),              # autre commit
        (annonces(commit=a[:7]), "v1.5.0", "v4.0.0", None, ROUGE),          # commit abrégé
        (annonces(app="coprofirst-android"), "v1.5.0", "v4.0.0", None, ROUGE),
        (vide, "v1.5.0", "v4.0.0", None, ROUGE),                            # entrée sans annonce
        (vide, "v1.5.0", "v4.0.0", a, OK),                                # déjà étiquetée
        (annonces(commit=b), "v1.5.0", "v4.0.0", a, ROUGE),
        (annonces(le="2026-12-10"), "v1.5.0", "v4.0.0", None, OK),          # dernier jour
        (annonces(le="2026-12-09"), "v1.5.0", "v4.0.0", None, ROUGE),       # échue
        (annonces(le="2026-12-25"), "v1.5.0", "v4.0.0", None, ROUGE),       # à venir
        (annonces(le="demain"), "v1.5.0", "v4.0.0", None, ROUGE),
        (annonces(), "v1.5.0", "v4.0.0", b, ROUGE),                         # étiquetée ailleurs
    ]
    for texte, etiquette, plancher, porte, attendu in cas:
        rendu = juger(analyser(versions, texte), "", etiquette, plancher, a, porte, jour)
        if rendu[0] != attendu:
            rate.append(f"{etiquette} {plancher} porte={porte and porte[:7]} : {attendu} attendu, {rendu}")
    if juger(None, "réseau", "v1.5.0", "v4.0.0", a, None, jour) != (INCONNU, "réseau"):
        rate.append("coprofirst injoignable : INCONNU attendu")
    for v, an in [("", vide), (versions, ""), ("EN_CIRCULATION = tuple(AUTRES)\n", vide),
                  ("EN_CIRCULATION = (CONSTANTE,)\n", vide), (versions, "ANNONCEES = ()\n"),
                  (versions, 'DELAI_ANNONCE_JOURS = 14\nANNONCEES = (Annonce("x"),)\n'), ("<html>", vide)]:
        try:
            analyser(v, an)
            rate.append(f"forme illisible acceptée : {v[:40]!r} / {an[:40]!r}")
        except (ValueError, SyntaxError):
            pass
    for etat, porte, attendu in [(ROUGE, None, True), (ROUGE, a, True), (ROUGE, b, False),
                                 (OK, None, False), (INCONNU, None, False)]:
        if a_proposer(etat, OK, porte, a) != attendu:
            rate.append(f"à proposer {etat} porte={porte and porte[:7]} : {attendu} attendu")
    if a_proposer(ROUGE, ROUGE, None, a):
        rate.append("à proposer sur un clone refusé : rien attendu")
    texte = a_declarer("v1.5.0", "v4.0.0", a, {"p": ("v4.6.0", "quoi", ("/x", "/y"))})
    if not all(m in texte for m in ("coprofirst-ios 1.5 au plancher v4.0.0", "EN_CIRCULATION", "v1.5.0",
                                    "--figer-greffes", "v4.6.0 : /x, /y", "`Annonce`", a)):
        rate.append(f"à déclarer : {texte}")
    greffee = a_declarer("v1.5.0", "v4.0.0", a, {"p": ("v4.6.0", "quoi", ())}, {"p": ("/x:delete",)})
    if "v4.6.0 : /x:delete" not in greffee:
        rate.append(f"à déclarer : une méthode ajoutée se dit ({greffee})")
    nue = a_declarer("v1.5.0", "v4.0.0", a, {"p": ("v4.7.0", "quoi", ()), "q": ("v4.8.0", "quoi", ("/z",))})
    if "v4.7.0" in nue or "--figer-greffes` — v4.8.0 : /z)" not in nue:
        rate.append(f"à déclarer : une porte sans chemin ne s'écrit pas ({nue})")
    if "1.5.1" not in a_declarer("v1.5.1", "v4.0.0", a):
        rate.append("à déclarer : un correctif garde ses trois nombres")
    for r in rate:
        print(f"❌ autotest : {r}")
    print("✅ declaration_coprofirst : autotest" if not rate else f"── {len(rate)} cas en échec")
    return 1 if rate else 0


if __name__ == "__main__":
    if sys.argv[1:] != ["--autotest"]:
        sys.exit("usage : declaration_coprofirst.py --autotest (appelé par avant_soumission.py)")
    sys.exit(autotest())
