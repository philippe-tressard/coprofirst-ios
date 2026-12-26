#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La trace du focus de la connexion (#736) : lue après un passage, refusée dans une archive.

Sur un runner lent, le curseur n'attend parfois pas dans le mot de passe ; le poste ne le reproduit
pas. L'app le dit donc au journal du simulateur (`TraceDuFocus.swift`, Debug et `-api-simulee`).

- `lire <journal>` — une ligne par écran de connexion, et ce qu'elle veut dire (`SENS`),
  pour les seuls lancements dont un écran est anormal (ses autres écrans compris : on y voit une
  reconstruction) ; `--tout` : tous. Une information : elle ne change jamais le verdict du passage,
  et sort toujours en 0. Un journal illisible se dit INCONNU.
  Le mot de passe reçoit le focus par DEUX chemins : le préremplissage (`prevue`), et la touche
  Retour du courriel (`retour`), jugée à partir d'elle — le rouge du 26/12/2026 est venu par là, et
  la trace, qui ne lisait que les écrans préremplis, n'en disait rien.
- `archive <dossier>` — les binaires d'un `.xcarchive` (ou d'une app) ne portent pas la trace.
  Sortie 0 absente ; 1 présente ; 2 (INCONNU) si aucun témoin (`TEMOINS`), un texte que l'app
  livrée porte toujours, ne s'y trouve : rien n'a été lu.
- `--autotest`.
"""

from __future__ import annotations

import pathlib
import re
import sys
import tempfile
from datetime import datetime

RACINE = pathlib.Path(__file__).resolve().parents[1]
LIGNE = re.compile(
    r"^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d+).*?\[(\d+):.*?Trace du focus : (\w+) ecran=(\d+) champ=(\w+) app=([\w-]+) premier=(\w+)")
MARQUES = (b"Trace du focus", b"TraceDuFocus", b"SuiviDuFocus")
#: Un identifiant d'écran par app livrée seule, et son source : l'iPhone, l'Apple TV.
TEMOINS = {b"connexion.motDePasse": "CoproFirst/Entree/Connexion/ConnexionView.swift",
           b"hall.a-propos.version": "CoproFirstTV/APropos/AProposTVView.swift"}
JUGEABLE = 4.8  # secondes : le deuxième relevé, à 5 s de l'apparition ; avant, rien ne se juge

SENS = {
    "sain": "le clavier est venu et le focus est resté",
    "écran quitté tôt": "l'app a retiré cet écran avant 5 s ; un autre écran du même lancement l'a peut-être remplacé",
    "app arrêtée tôt": "le lancement a fini avant 5 s : rien à juger",
    "focus déjà ailleurs": "un champ l'avait avant l'affectation : l'app n'y touche pas",
    "retenu derrière une résidence ouverte": "voulu (#787) : cet écran, reconstruit après une connexion, est caché",
    "jamais affecté": "la tâche de 450 ms n'a pas repris : chercher un fil principal bloqué, pas le focus",
    "affecté, jamais pris": "SwiftUI a ignoré l'affectation : attendre l'état qui manquait (l'app active ?), pas un délai",
    "pris puis perdu, sans clavier": "un autre élément, ou une reconstruction de l'écran, l'a repris",
    "pris, sans clavier": "le focus est juste, le clavier du simulateur n'est pas venu : le test juge le système",
    "clavier venu, puis focus rendu": "normal après un envoi ; sinon, perdu après coup",
    "Retour suivi": "le mot de passe a pris le focus après la touche Retour",
    "Retour suivi, puis focus rendu": "normal après un envoi ; sinon, perdu après coup",
    "Retour sans suite": "la touche est reçue et le mot de passe demandé, mais SwiftUI ne lui a pas donné le focus",
    "courriel quitté sans Retour": "le mot de passe a pris le focus autrement, par un toucher",
    "Retour jamais reçu": "le courriel avait le focus et ne l'a pas passé : normal si le test n'envoie pas Retour, "
                          "sinon la touche s'est perdue avant l'app",
    "rien de saisi": "aucun champ n'a pris le focus, et aucun n'y était attendu",
}
ORDINAIRES = {"sain", "écran quitté tôt", "app arrêtée tôt", "focus déjà ailleurs", "clavier venu, puis focus rendu",
              "retenu derrière une résidence ouverte", "Retour suivi", "Retour suivi, puis focus rendu",
              "courriel quitté sans Retour", "Retour jamais reçu", "rien de saisi"}

#: (quand, moment, champ, état de l'app, un premier répondant ?)
Evenement = tuple[datetime, str, str, str, str]


def ouvertures(texte: str) -> list[tuple[str, list[Evenement]]]:
    """Les événements de chaque écran : (pid du lancement, événements), dans l'ordre."""
    ecrans: dict[tuple[str, str], list[Evenement]] = {}
    for ligne in texte.splitlines():
        lu = LIGNE.match(ligne)
        if lu:
            quand, pid, moment, ecran, champ, app, premier = lu.groups()
            ecrans.setdefault((pid, ecran), []).append((datetime.fromisoformat(quand), moment, champ, app, premier))
    return sorted(((pid, e) for (pid, _), e in ecrans.items()), key=lambda o: o[1][0][0])


def cas_du_retour(ouverture: list[Evenement]) -> str:
    """Un écran où le courriel se tape : jugé depuis la DERNIÈRE touche Retour, s'il y en a une."""
    pris = {e[2] for e in ouverture if e[1] == "changement"}
    retours = [i for i, e in enumerate(ouverture) if e[1] == "retour"]
    if not retours:
        return ("courriel quitté sans Retour" if "motDePasse" in pris else
                "Retour jamais reçu" if "courriel" in pris else "rien de saisi")
    debut, suite = ouverture[retours[-1]][0], ouverture[retours[-1] + 1:]
    vus = [e for e in suite if e[1] != "disparition"]
    if any(e[1] == "changement" and e[2] == "motDePasse" for e in vus):
        return "Retour suivi" if vus[-1][2] == "motDePasse" else "Retour suivi, puis focus rendu"
    if not any(e[1] == "releve" and (e[0] - debut).total_seconds() >= JUGEABLE for e in vus):
        return "écran quitté tôt" if len(vus) < len(suite) else "app arrêtée tôt"
    return "Retour sans suite"


def cas(ouverture: list[Evenement]) -> str:
    moments = {e[1] for e in ouverture}
    if "prevue" not in moments or "retour" in moments:
        return cas_du_retour(ouverture)
    debut = ouverture[0][0]
    vus = [e for e in ouverture if e[1] != "disparition"]
    tardifs = [e for e in vus if e[1] == "releve" and (e[0] - debut).total_seconds() >= JUGEABLE]
    affectation = next((e for e in vus if e[1] == "affectation"), None)
    pris = any(e[1] == "changement" and e[2] == "motDePasse" for e in vus)
    if any(e[1] == "retenue" for e in vus):
        return "retenu derrière une résidence ouverte"
    if affectation and affectation[2] != "aucun":
        return "focus déjà ailleurs"
    if pris and any(e[1] == "clavier" for e in vus):
        return "clavier venu, puis focus rendu" if vus[-1][2] == "aucun" else "sain"
    if not tardifs:
        return "écran quitté tôt" if len(vus) < len(ouverture) else "app arrêtée tôt"
    if not affectation:
        return "jamais affecté"
    if not pris:
        return "affecté, jamais pris"
    return "pris, sans clavier" if tardifs[-1][2] == "motDePasse" else "pris puis perdu, sans clavier"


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
    lues = ouvertures(texte)
    anormaux = {pid for pid, o in lues if cas(o) not in ORDINAIRES}
    return [f"{raconter(o)} (lancement {pid})" for pid, o in lues if tout or pid in anormaux]


def archive(dossier: pathlib.Path) -> tuple[int, str]:
    portent, temoin = [], False
    for f in sorted(dossier.rglob("*")) if dossier.is_dir() else []:
        if f.is_symlink() or not f.is_file():
            continue
        try:
            octets = f.read_bytes()
        except OSError as erreur:
            return 2, f"INCONNU — {f} illisible ({erreur.strerror}) : la trace du focus ne se juge pas"
        temoin = temoin or any(t in octets for t in TEMOINS)
        if any(m in octets for m in MARQUES):
            portent.append(f.relative_to(dossier).as_posix())
    if portent:
        return 1, f"la trace du focus (#736) est dans {', '.join(portent)} : elle ne part que dans un build de test"
    if not temoin:
        return 2, f"INCONNU — aucun texte de l'app reconnu dans {dossier} : elle n'a pas été lue"
    return 0, "la trace du focus (#736) n'est pas dans l'archive"


def autotest() -> bool:
    def journal(*pas: tuple[float, str], pid: int = 7, ecran: int = 1) -> str:
        return "".join(f"2026-12-24 11:10:{s:06.3f} Df CoproFirst[{pid}:5be] (Foundation) Trace du focus : "
                       f"{suite.replace(' ', f' ecran={ecran} ', 1)}\n" for s, suite in pas)

    def lus(texte: str) -> list[str]:
        return [cas(o) for _, o in ouvertures(texte)]
    prevue = (2.0, "prevue champ=aucun app=inactive premier=non")
    affecte = (2.5, "affectation champ=aucun app=active premier=non")
    pris = (2.6, "changement champ=motDePasse app=active premier=oui")
    clavier = (2.8, "clavier champ=motDePasse app=active premier=oui")
    reste = (7.1, "releve champ=motDePasse app=active premier=oui")
    vide = (7.1, "releve champ=aucun app=active premier=non")
    parti = (3.1, "disparition champ=aucun app=active premier=non")
    courriel = (1.0, "changement champ=courriel app=active premier=oui")
    retour = (2.0, "retour champ=courriel app=active premier=oui")
    fige = (7.1, "releve champ=courriel app=active premier=oui")
    attendus = {
        "sain": journal(prevue, affecte, pris, clavier, reste),
        "écran quitté tôt": journal(prevue, affecte, pris, parti),
        "app arrêtée tôt": journal(prevue, affecte, (3.0, "releve champ=aucun app=active premier=non")),
        "focus déjà ailleurs": journal(prevue, (2.5, "affectation champ=courriel app=active premier=oui"), vide),
        "retenu derrière une résidence ouverte": journal(
            prevue, (2.5, "retenue champ=aucun app=active premier=non"), vide),
        "jamais affecté": journal(prevue, vide),
        "affecté, jamais pris": journal(prevue, affecte, vide),
        "pris puis perdu, sans clavier": journal(prevue, affecte, pris, vide),
        "pris, sans clavier": journal(prevue, affecte, pris, reste),
        "clavier venu, puis focus rendu": journal(prevue, affecte, pris, clavier, vide),
        "Retour suivi": journal(courriel, retour, pris, reste),
        "Retour suivi, puis focus rendu": journal(courriel, retour, pris, vide),
        "Retour sans suite": journal(courriel, retour, fige),
        "courriel quitté sans Retour": journal(courriel, pris, clavier),
        "Retour jamais reçu": journal(courriel, fige),
        "rien de saisi": journal(vide, parti),
    }
    ok = set(attendus) == set(SENS) and ORDINAIRES <= set(SENS)
    ok = ok and all(lus(t) == [nom] for nom, t in attendus.items())
    # Retour reçu sans que le focus passe, le courriel rendu ou non ; et trop tôt pour en juger.
    ok = ok and lus(journal(courriel, retour, vide)) == ["Retour sans suite"]
    ok = ok and lus(journal(courriel, retour, parti)) == ["écran quitté tôt"]
    ok = ok and lus(journal(courriel, retour)) == ["app arrêtée tôt"]
    # Prérempli, puis le courriel corrigé et validé : c'est Retour qui se juge.
    ok = ok and lus(journal((0.5, prevue[1]), courriel, retour, fige)) == ["Retour sans suite"]
    # Deux écrans mêlés d'un même lancement ne se confondent pas.
    remplace = journal(prevue, affecte, parti) + journal(prevue, affecte, vide, ecran=2)
    ok = ok and lus(remplace) == ["écran quitté tôt", "affecté, jamais pris"]
    meles = remplace + journal(prevue, affecte, pris, clavier, reste, pid=8)
    # Un témoin renommé dans l'app rendrait toute archive INCONNUE le jour de la soumission.
    ok = ok and all(b'"' + t + b'"' in (RACINE / source).read_bytes() for t, source in TEMOINS.items())
    with tempfile.TemporaryDirectory() as d:
        app = pathlib.Path(d) / "Products"
        ok = ok and archive(app)[0] == 2
        app.mkdir()
        (app / "autre").write_bytes(b"rien")
        ok = ok and archive(app)[0] == 2
        (app / "CoproFirst").write_bytes(b"\0connexion.motDePasse\0")
        ok = ok and archive(app)[0] == 0
        (app / "CoproFirst").write_bytes(b"\0hall.a-propos.version\0")  # l'archive de l'Apple TV seule
        ok = ok and archive(app)[0] == 0
        for marque in MARQUES:
            (app / "autre").write_bytes(b"\0" + marque + b"\0")
            ok = ok and archive(app)[0] == 1
        j = pathlib.Path(d) / "j.log"
        ok = ok and "INCONNU" in lire(j, False)[0]
        j.write_text(meles, encoding="utf-8")
        ok = ok and len(lire(j, False)) == 2 and len(lire(j, True)) == 3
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
