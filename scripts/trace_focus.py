#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La trace du focus de la connexion (#736) : lue après un passage, refusée dans une archive.

Sur un runner lent, le curseur n'attend parfois pas dans le mot de passe ; le poste ne le reproduit
pas. L'app le dit donc au journal du simulateur (`TraceDuFocus.swift`, Debug et `-api-simulee`).

- `lire <journal>` — une ligne par ouverture de la connexion qui n'est pas saine, et ce qu'elle
  veut dire (`SENS`) ; `--tout` : toutes. Une information : elle ne change jamais le verdict du
  passage, et sort toujours en 0. Un journal illisible se dit INCONNU.
- `archive <dossier>` — les binaires d'un `.xcarchive` (ou d'une app) ne portent pas la trace.
  Sortie 0 absente ; 1 présente ; 2 (INCONNU) si le témoin, un texte que l'app livrée porte
  toujours, ne s'y trouve pas : rien n'a été lu.
- `--autotest`.
"""

from __future__ import annotations

import pathlib
import re
import sys
import tempfile
from datetime import datetime

LIGNE = re.compile(
    r"^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d+).*?\[(\d+):.*?Trace du focus : (\w+) champ=(\w+) app=([\w-]+) premier=(\w+)")
MARQUES = (b"Trace du focus", b"TraceDuFocus")
TEMOIN = b"connexion.motDePasse"
JUGEABLE = 5.0  # secondes : le deuxième relevé ; avant, l'écran a pu être quitté

SENS = {
    "sain": "le clavier est venu et le focus est resté",
    "écran quitté tôt": "moins de 5 s : rien à juger",
    "focus déjà ailleurs": "un champ l'avait avant l'affectation : l'app n'y touche pas",
    "jamais affecté": "la tâche de 450 ms n'a pas repris : chercher un fil principal bloqué, pas le focus",
    "affecté, jamais pris": "SwiftUI a ignoré l'affectation : attendre l'état qui manquait (l'app active ?), pas un délai",
    "pris puis perdu, sans clavier": "un autre élément, ou une reconstruction de l'écran, l'a repris",
    "pris, sans clavier": "le focus est juste, le clavier du simulateur n'est pas venu : le test juge le système",
    "clavier venu, puis focus rendu": "normal après un envoi ; sinon, perdu après coup",
}
ORDINAIRES = {"sain", "écran quitté tôt", "focus déjà ailleurs", "clavier venu, puis focus rendu"}

Evenement = tuple[datetime, str, str, str, str]


def ouvertures(texte: str) -> list[list[Evenement]]:
    """Les événements de chaque ouverture : un lancement (son pid), coupé à chaque apparition."""
    par_pid: dict[str, list[list[Evenement]]] = {}
    for ligne in texte.splitlines():
        lu = LIGNE.match(ligne)
        if not lu:
            continue
        quand, pid, moment, champ, app, premier = lu.groups()
        siennes = par_pid.setdefault(pid, [])
        if moment == "apparition":
            siennes.append([])
        if siennes:  # avant toute apparition : une connexion sans courriel retenu, hors du sujet
            siennes[-1].append((datetime.fromisoformat(quand), moment, champ, app, premier))
    return sorted((o for siennes in par_pid.values() for o in siennes), key=lambda o: o[0][0])


def cas(ouverture: list[Evenement]) -> str:
    debut = ouverture[0][0]
    releves = [e for e in ouverture if e[1] == "releve"]
    affectation = next((e for e in ouverture if e[1] == "affectation"), None)
    pris = any(e[1] == "changement" and e[2] == "motDePasse" for e in ouverture)
    clavier = any(e[1] == "clavier" for e in ouverture)
    tardif = bool(releves) and (releves[-1][0] - debut).total_seconds() >= JUGEABLE
    if affectation and affectation[2] != "aucun":
        return "focus déjà ailleurs"
    if clavier and pris:
        return "clavier venu, puis focus rendu" if ouverture[-1][2] == "aucun" else "sain"
    if not tardif:
        return "écran quitté tôt"
    if not affectation:
        return "jamais affecté"
    if not pris:
        return "affecté, jamais pris"
    return "pris, sans clavier" if releves[-1][2] == "motDePasse" else "pris puis perdu, sans clavier"


def raconter(ouverture: list[Evenement]) -> str:
    debut = ouverture[0][0]
    pas = " ; ".join(f"+{(t - debut).total_seconds():.1f} s {moment} (champ {champ}, app {app}, premier répondant {premier})"
                     for t, moment, champ, app, premier in ouverture)
    nom = cas(ouverture)
    return f"Focus de la connexion (#736), {debut:%H:%M:%S} : {nom} — {SENS[nom]}. {pas}"


def lire(journal: pathlib.Path, tout: bool) -> list[str]:
    try:
        texte = journal.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return [f"Focus de la connexion (#736) : INCONNU — journal illisible ({journal})"]
    return [raconter(o) for o in ouvertures(texte) if tout or cas(o) not in ORDINAIRES]


def archive(dossier: pathlib.Path) -> tuple[int, str]:
    portent, temoin = [], False
    for f in sorted(dossier.rglob("*")) if dossier.is_dir() else []:
        if f.is_symlink() or not f.is_file():
            continue
        try:
            octets = f.read_bytes()
        except OSError as erreur:
            return 2, f"INCONNU — {f} illisible ({erreur.strerror}) : la trace du focus ne se juge pas"
        temoin = temoin or TEMOIN in octets
        if any(m in octets for m in MARQUES):
            portent.append(f.relative_to(dossier).as_posix())
    if portent:
        return 1, f"la trace du focus (#736) est dans {', '.join(portent)} : elle ne part que dans un build de test"
    if not temoin:
        return 2, f"INCONNU — « {TEMOIN.decode()} » introuvable dans {dossier} : l'app n'a pas été lue"
    return 0, "la trace du focus (#736) n'est pas dans l'archive"


def autotest() -> bool:
    def journal(*pas: tuple[float, str], pid: int = 7) -> str:
        return "".join(f"2026-12-24 11:10:{s:06.3f} Df CoproFirst[{pid}:5be] (Foundation) Trace du focus : {suite}\n"
                       for s, suite in pas)
    apparu = (2.0, "apparition champ=aucun app=inactive premier=non")
    affecte = (2.5, "affectation champ=aucun app=active premier=non")
    pris = (2.6, "changement champ=motDePasse app=active premier=oui")
    clavier = (2.8, "clavier champ=motDePasse app=active premier=oui")
    reste = (7.1, "releve champ=motDePasse app=active premier=oui")
    vide = (7.1, "releve champ=aucun app=active premier=non")
    attendus = {
        "sain": journal(apparu, affecte, pris, clavier, reste),
        "écran quitté tôt": journal(apparu, affecte, (3.0, "releve champ=aucun app=active premier=non")),
        "focus déjà ailleurs": journal(apparu, (2.5, "affectation champ=courriel app=active premier=oui"), vide),
        "jamais affecté": journal(apparu, vide),
        "affecté, jamais pris": journal(apparu, affecte, vide),
        "pris puis perdu, sans clavier": journal(apparu, affecte, pris, vide),
        "pris, sans clavier": journal(apparu, affecte, pris, reste),
        "clavier venu, puis focus rendu": journal(apparu, affecte, pris, clavier, vide),
    }
    ok = set(attendus) == set(SENS) and ORDINAIRES <= set(SENS)
    ok = ok and all([cas(o) for o in ouvertures(t)] == [nom] for nom, t in attendus.items())
    # Deux lancements mêlés ne se confondent pas ; deux apparitions d'un même lancement se séparent.
    meles = journal(apparu, affecte, vide) + journal(apparu, affecte, pris, clavier, reste, pid=8)
    ok = ok and sorted(cas(o) for o in ouvertures(meles)) == ["affecté, jamais pris", "sain"]
    ok = ok and len(ouvertures(journal(apparu, vide, apparu, vide))) == 2 and ouvertures(journal(pris)) == []
    with tempfile.TemporaryDirectory() as d:
        app = pathlib.Path(d) / "Products"
        ok = ok and archive(app)[0] == 2
        app.mkdir()
        (app / "autre").write_bytes(b"rien")
        ok = ok and archive(app)[0] == 2
        (app / "CoproFirst").write_bytes(b"\0" + TEMOIN + b"\0")
        ok = ok and archive(app)[0] == 0
        for marque in MARQUES:
            (app / "autre").write_bytes(b"\0" + marque + b"\0")
            ok = ok and archive(app)[0] == 1
        j = pathlib.Path(d) / "j.log"
        ok = ok and "INCONNU" in lire(j, False)[0]
        j.write_text(meles, encoding="utf-8")
        ok = ok and len(lire(j, False)) == 1 and len(lire(j, True)) == 2
    return ok


def main() -> int:
    arguments = sys.argv[1:]
    if arguments == ["--autotest"]:
        ok = autotest()
        print("✅ autotest de la trace du focus" if ok else "❌ autotest de la trace du focus en échec")
        return 0 if ok else 1
    if len(arguments) >= 2 and arguments[0] == "lire":
        for ligne in lire(pathlib.Path(arguments[1]), "--tout" in arguments):
            print(ligne)
        return 0
    if len(arguments) == 2 and arguments[0] == "archive":
        code, phrase = archive(pathlib.Path(arguments[1]))
        print({0: "✅ ", 1: "❌ ", 2: "❓ "}[code] + phrase)
        return code
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
