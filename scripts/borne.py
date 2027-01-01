# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Lancer une commande sous une limite de temps qui COUPE : son groupe de processus entier.

    python3 -I scripts/borne.py [--silence S] SECONDES LIBELLE -- commande [arguments…]

Le 18/11/2026 (#293), `concordance.py` est resté figé 32 min au poste, et
`timeout 600 bash scripts/verifier-depot.sh` ne l'a pas arrêté : le signal touchait le
bash parent, l'enfant python continuait. Ici la commande tourne dans sa PROPRE session
(donc son propre groupe) ; à l'expiration, tout le groupe reçoit TERM, puis KILL après
un délai de grâce — aucun descendant ne survit, sauf celui qui ouvrirait lui-même une
nouvelle session (aucun des contrôles distants ne le fait), ou qu'on n'a pas le droit
d'arrêter : le message le nomme alors, il ne dit jamais « tout arrêté » sans l'avoir lu (#949).

Sortie : celle de la commande, ou 2 (INCONNU) à l'expiration — jamais 0, même si la
commande allait finir bien (standards/04 §1). Un TERM, INT ou HUP reçu par ce lanceur
coupe aussi le groupe, puis sort en 128 + signal.

`--silence S` (#457) coupe aussi une commande MUETTE : sa sortie (et son erreur, mêlées) passe
par le lanceur, et S secondes sans un octet coupent le groupe, sortie INCONNU, avec un message
qui le dit (`muet depuis S s`). Le 29/11/2026, un xcodebuild figé après un « Failed to launch »
n'a rien écrit pendant 63 min, jusqu'à la coupure du job à 70 min (#455, lot 6).

La durée de l'étape s'écrit sur la sortie d'erreur (`⏱ LIBELLE : N s`) : une lenteur se
mesure, elle ne se devine pas (#293, `reuse lint` donné à plus de 6 min).

`--autotest` lance de vrais processus : la coupure d'un petit-enfant, un enfant qui
ignore TERM, le TERM reçu par le lanceur, un signal refusé, et les sorties transmises.
"""

from __future__ import annotations

import os
import signal
import subprocess
import sys
import tempfile
import threading
import time

GRACE = 5.0
INCONNU = 2


def verdict(code: int, expire: bool) -> int:
    """La sortie du lanceur : INCONNU à l'expiration, quel que soit le code ; sinon celui de la commande."""
    return INCONNU if expire else code


def _arret(restants: list[int] | None) -> str:
    """Ce que la coupure a fait du groupe : tout arrêté, ou ce qui vit encore (`None` : illisible)."""
    if restants is None:
        return "arrêt demandé, sans pouvoir lire ce qui vit encore"
    if restants:
        return f"arrêt refusé à {len(restants)} processus encore vivant(s) : {', '.join(map(str, restants))}"
    return "arrêté avec tous ses descendants (groupe de processus)"


def message_expiration(libelle: str, limite: float, restants: list[int] | None) -> str:
    return (f"❓ INCONNU : {libelle} — plus de {limite:g} s, {_arret(restants)} : "
            "rien n'a été jugé, ce n'est pas un vert.")


def message_silence(libelle: str, silence: float, restants: list[int] | None) -> str:
    return (f"❓ INCONNU : {libelle} — muet depuis {silence:g} s, {_arret(restants)} : "
            "rien n'a été jugé, ce n'est pas un vert.")


def _relayer(processus: subprocess.Popen, vu: list[float]) -> threading.Thread:
    """Recopie la sortie de la commande, octet pour octet ; `vu[0]` : l'instant du dernier octet."""
    def relayer() -> None:
        while bloc := os.read(processus.stdout.fileno(), 65536):
            vu[0] = time.monotonic()
            try:
                os.write(sys.stdout.fileno(), bloc)
            except OSError:
                pass  # le lecteur est parti : la commande se draine quand même, jamais bloquée.
    fil = threading.Thread(target=relayer, daemon=True)
    fil.start()
    return fil


def _attendre(processus: subprocess.Popen, limite: float, silence: float | None,
             vu: list[float]) -> tuple[int, str | None]:
    """(code de la commande, None), ou (-1, « expire » | « muet »)."""
    if silence is None:
        try:
            return processus.wait(timeout=limite), None
        except subprocess.TimeoutExpired:
            return -1, "expire"
    debut = vu[0]
    while processus.poll() is None:
        maintenant = time.monotonic()
        if maintenant - debut >= limite:
            return -1, "expire"
        if maintenant - vu[0] >= silence:
            return -1, "muet"
        try:  # rend la main dès que la commande finit
            processus.wait(timeout=min(1.0, silence / 4))
        except subprocess.TimeoutExpired:
            pass
    return processus.returncode, None


def _vivants(pgid: int) -> list[int] | None:
    """Les processus du groupe qui travaillent encore, zombis exclus ; `None` si `ps` ne le dit pas."""
    try:
        lu = subprocess.run(["ps", "-axo", "pid=,pgid=,stat="], capture_output=True, text=True, timeout=10)
        lignes = [ligne.split() for ligne in lu.stdout.splitlines()]
        vivants = [int(pid) for pid, groupe, etat in lignes if int(groupe) == pgid and not etat.startswith("Z")]
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None
    return vivants if lu.returncode == 0 and lignes else None


def _signaler(pgid: int, sig: int) -> bool:
    """`sig` au groupe ; `False` quand plus rien n'y vit.

    macOS refuse (EPERM) un groupe qui n'a plus que des zombis, comme celui qu'on n'a pas le droit
    d'arrêter (#949) : ce qui vit se lit alors, et chacun reçoit le signal."""
    try:
        os.killpg(pgid, sig)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        vivants = _vivants(pgid)
    for pid in vivants or []:
        try:
            os.kill(pid, sig)
        except (ProcessLookupError, PermissionError):
            pass  # fini entre-temps, ou refusé : la dernière lecture du groupe le dira.
    return vivants != []


def _tuer_groupe(pgid: int, processus: subprocess.Popen, grace: float) -> list[int] | None:
    """TERM au groupe, puis KILL au groupe après `grace` s — même si le chef est déjà mort.

    Rend ce qui vit encore : vide, tout est arrêté ; `None`, on ne sait pas."""
    for sig, attente in ((signal.SIGTERM, grace), (signal.SIGKILL, grace)):
        if not _signaler(pgid, sig):
            return []
        try:
            processus.wait(timeout=attente)
        except subprocess.TimeoutExpired:
            continue
        # Le chef est mort ; un descendant peut vivre encore : le groupe reçoit la suite.
        if sig == signal.SIGTERM:
            time.sleep(0.2)
    fin = time.monotonic() + grace  # un KILL n'est pas instantané : ce qui meurt a le temps de mourir.
    while (restants := _vivants(pgid)) and time.monotonic() < fin:
        time.sleep(0.1)
    return restants


def borner(limite: float, libelle: str, commande: list[str], grace: float = GRACE,
           silence: float | None = None) -> int:
    debut = time.monotonic()
    tube = {} if silence is None else {"stdout": subprocess.PIPE, "stderr": subprocess.STDOUT}
    processus = subprocess.Popen(commande, start_new_session=True, **tube)
    pgid = processus.pid  # chef de sa propre session, donc de son groupe

    def interrompre(signum, _frame):
        if (restants := _tuer_groupe(pgid, processus, grace)) != []:
            print(f"⚠️ {libelle} — {_arret(restants)}", file=sys.stderr)
        sys.exit(128 + signum)

    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(sig, interrompre)
    vu = [debut]
    fil = None if silence is None else _relayer(processus, vu)
    code, coupure = _attendre(processus, limite, silence, vu)
    # Le chef a fini ou expiré : ses descendants restés dans le groupe ne lui survivent pas.
    restants = _tuer_groupe(pgid, processus, grace)
    if fil is not None:
        fil.join(timeout=grace)  # le groupe mort, le tube se ferme : la sortie entière est passée.
    duree = time.monotonic() - debut
    if coupure == "expire":
        print(message_expiration(libelle, limite, restants), file=sys.stderr)
    elif coupure == "muet":
        print(message_silence(libelle, silence, restants), file=sys.stderr)
    elif restants != []:  # la commande a rendu son verdict, mais elle laisse quelque chose derrière elle.
        print(f"⚠️ {libelle} — {_arret(restants)}", file=sys.stderr)
    print(f"⏱ {libelle} : {duree:.0f} s", file=sys.stderr)
    return verdict(code, coupure is not None)


# ── Autotest ────────────────────────────────────────────────────────────────────
def _vivant(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    # Un zombie n'est plus un processus qui travaille.
    etat = subprocess.run(["ps", "-o", "stat=", "-p", str(pid)], capture_output=True, text=True).stdout
    return bool(etat.strip()) and not etat.strip().startswith("Z")


def _pid_ecrit(fichier: str, attente: float = 5.0) -> int:
    fin = time.monotonic() + attente
    while time.monotonic() < fin:
        try:
            with open(fichier, encoding="utf-8") as f:
                texte = f.read().strip()
            if texte:
                return int(texte)
        except (FileNotFoundError, ValueError):
            pass
        time.sleep(0.05)
    raise SystemExit(f"❌ autotest : {fichier} jamais écrit")


def _lancer(limite: float, script: str, journal: str, grace: float = 1.0, silence: float | None = None,
            relais: str = os.devnull) -> subprocess.Popen:
    """Le lanceur lui-même, dans un processus à part, comme l'appelle controles-distants.sh.

    Sa sortie d'erreur va dans un FICHIER : un descendant survivant tiendrait un tube
    ouvert, et l'autotest d'un lanceur fautif resterait figé au lieu de rougir. Sa sortie
    standard va dans `relais` : ce que `--silence` recopie de la commande."""
    options = ["--grace", str(grace)] + ([] if silence is None else ["--silence", str(silence)])
    with open(journal, "w", encoding="utf-8") as sortie, open(relais, "w", encoding="utf-8") as recu:
        return subprocess.Popen(
            [sys.executable, "-I", __file__, *options, str(limite), "étape d'essai", "--",
             "bash", "-c", script], stdin=subprocess.DEVNULL, stdout=recu, stderr=sortie)


def _finir(lanceur: subprocess.Popen, journal: str) -> tuple[int | None, str]:
    """(sortie du lanceur, ce qu'il a écrit) ; None s'il n'a pas fini en 30 s."""
    try:
        code = lanceur.wait(timeout=30)
    except subprocess.TimeoutExpired:
        lanceur.kill()
        code = None
    with open(journal, encoding="utf-8") as f:
        return code, f.read()


def _attendre_mort(pid: int, attente: float = 5.0) -> bool:
    fin = time.monotonic() + attente
    while time.monotonic() < fin:
        if not _vivant(pid):
            return True
        time.sleep(0.05)
    return False


def _autotest_silence(d: str, f: str, j: str) -> list[str]:
    """`--silence` (#457) : un muet coupé, nommé, avant sa limite ; un bavard jamais ; tout recopié."""
    rates, r = [], os.path.join(d, "relais")
    os.path.exists(f) and os.remove(f)
    debut = time.monotonic()
    lanceur = _lancer(300, f"echo avant le gel; sleep 300 & echo $! > {f}; wait", j, silence=1, relais=r)
    pid = _pid_ecrit(f)
    code, erreur = _finir(lanceur, j)
    with open(r, encoding="utf-8") as recu:
        relaye = recu.read()
    if code != INCONNU or "muet depuis 1 s" not in erreur or "avant le gel" not in relaye:
        rates.append(f"muet : sortie {code} (attendu {INCONNU}), message {erreur!r}, recopié {relaye!r}")
    if not _attendre_mort(pid):
        rates.append(f"muet : le descendant {pid} survit à la coupure")
        os.kill(pid, signal.SIGKILL)
    if time.monotonic() - debut > 15:
        rates.append("muet : la coupure a pris plus de 15 s, la limite de 300 s a parlé à sa place ?")
    # Bavard pendant 3 s, sous un silence de 1 s : chaque ligne repousse la coupure.
    code, erreur = _finir(_lancer(30, "for i in $(seq 12); do echo $i; sleep 0.25; done", j, silence=1, relais=r), j)
    with open(r, encoding="utf-8") as recu:
        relaye = recu.read()
    if code != 0 or "INCONNU" in erreur or relaye.split() != [str(i) for i in range(1, 13)]:
        rates.append(f"bavard : sortie {code}, message {erreur!r}, recopié {relaye!r}")
    return rates


def _autotest_refus(d: str, f: str, j: str) -> list[str]:
    """`killpg` refusé (#949) : un groupe de zombis est arrêté ; un vivant qu'on n'atteint pas se nomme."""
    rates = []
    # Le chef meurt au TERM ; reste dans son groupe un zombi, que son parent — sorti du groupe — ne relève pas.
    os.path.exists(f) and os.remove(f)
    parent = ("import os,time; z = os.fork(); z or os._exit(0); os.setpgid(0, 0); "
              f"open({f!r}, 'w').write(str(os.getpid())); time.sleep(60)")
    lanceur = _lancer(1, f'{sys.executable} -I -c "{parent}" & sleep 300', j)
    pid = _pid_ecrit(f)
    code, erreur = _finir(lanceur, j)
    os.kill(pid, signal.SIGKILL)
    if code != INCONNU or "arrêté avec tous ses descendants" not in erreur or "Traceback" in erreur:
        rates.append(f"groupe de zombis : sortie {code} (attendu {INCONNU}), message {erreur!r}")
    # Un vrai refus, joué : le groupe refuse, chacun s'arrête — ou refuse aussi, et survit.
    vrais = os.killpg, os.kill

    def refuser(*_):
        raise PermissionError(1, "Operation not permitted")

    for nom, kill, attendu in (("le groupe seul refuse", os.kill, False), ("chacun refuse", refuser, True)):
        processus = subprocess.Popen(["sleep", "300"], start_new_session=True)
        try:
            os.killpg, os.kill = refuser, kill
            restants = _tuer_groupe(processus.pid, processus, 0.5)
        except PermissionError as refus:
            restants = refus
        finally:
            os.killpg, os.kill = vrais
        vit = _vivant(processus.pid)
        if restants != ([processus.pid] if attendu else []) or vit != attendu:
            rates.append(f"{nom} : rendu {restants!r}, vivant {vit} (attendu {attendu})")
        processus.kill()
        processus.wait()
    dit = message_expiration("étape", 9, [41, 42])
    if "plus de 9 s" not in dit or "41, 42" not in dit or "arrêté avec tous" in dit:
        rates.append(f"survivants : message {dit!r}")
    return rates


def autotest() -> int:
    rates = []
    if verdict(0, True) != INCONNU or verdict(1, True) != INCONNU or verdict(0, False) != 0 or verdict(3, False) != 3:
        rates.append("verdict : une expiration doit rendre INCONNU, jamais le code de la commande")
    with tempfile.TemporaryDirectory(prefix="borne-") as d:
        f, j = os.path.join(d, "pid"), os.path.join(d, "journal")
        cas = [
            # Le cas du 18/11 : un enfant figé derrière un parent qui attend.
            ("petit-enfant figé", f"sleep 300 & echo $! > {f}; wait", 1.0),
            # Un enfant qui ignore TERM : KILL après la grâce.
            ("enfant sourd à TERM", f"trap '' TERM; (trap '' TERM; sleep 300) & echo $! > {f}; wait", 1.0),
        ]
        for nom, script, limite in cas:
            os.path.exists(f) and os.remove(f)
            debut = time.monotonic()
            lanceur = _lancer(limite, script, j)
            pid = _pid_ecrit(f)
            code, erreur = _finir(lanceur, j)
            if code != INCONNU or "INCONNU" not in erreur:
                rates.append(f"{nom} : sortie {code} (attendu {INCONNU}), message {erreur!r}")
            if not _attendre_mort(pid):
                rates.append(f"{nom} : le descendant {pid} survit à l'expiration")
                os.kill(pid, signal.SIGKILL)
            if time.monotonic() - debut > 15:
                rates.append(f"{nom} : la coupure a pris plus de 15 s")
        # Le lanceur reçoit TERM (un `timeout` extérieur, un arrêt à la main) : le groupe suit.
        os.remove(f)
        lanceur = _lancer(300, f"sleep 300 & echo $! > {f}; wait", j)
        pid = _pid_ecrit(f)
        lanceur.send_signal(signal.SIGTERM)
        code, _ = _finir(lanceur, j)
        if code != 128 + signal.SIGTERM:
            rates.append(f"TERM reçu : sortie {code} (attendu {128 + signal.SIGTERM})")
        if not _attendre_mort(pid):
            rates.append(f"TERM reçu : le descendant {pid} survit au lanceur")
            os.kill(pid, signal.SIGKILL)
        # Sous la limite, le code de la commande passe tel quel, et la durée se dit.
        for code in (0, 1, 2):
            rendu, erreur = _finir(_lancer(30, f"exit {code}", j), j)
            if rendu != code or "⏱ étape d'essai :" not in erreur or "INCONNU" in erreur:
                rates.append(f"sortie {code} sous la limite : rendu {rendu}, message {erreur!r}")
        rates += _autotest_silence(d, f, j)
        rates += _autotest_refus(d, f, j)
    for r in rates:
        print(f"❌ {r}")
    print("✅ borne : autotest" if not rates else f"── {len(rates)} cas en échec")
    return 0 if not rates else 1


def main(argv: list[str]) -> int:
    if argv == ["--autotest"]:
        return autotest()
    options = {"--grace": GRACE, "--silence": None}
    try:
        while argv[:1] and argv[0] in options and len(argv) > 1:
            options[argv[0]], argv = float(argv[1]), argv[2:]
        limite = float(argv[0]) if argv else None
    except ValueError:
        print(f"❓ INCONNU : durée illisible ({' '.join(argv[:2])!r})", file=sys.stderr)
        return INCONNU
    if limite is None or len(argv) < 4 or argv[2] != "--":
        print("usage : borne.py [--grace S] [--silence S] SECONDES LIBELLE -- commande [arguments…] | --autotest",
              file=sys.stderr)
        return INCONNU
    return borner(limite, argv[1], argv[3:], options["--grace"], options["--silence"])


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
