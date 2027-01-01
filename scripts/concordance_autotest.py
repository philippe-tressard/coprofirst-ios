# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Les autotests de `scripts/concordance.py`, qui les joue à son option d'autotest, hors réseau : un cas zéro
passe, chaque forme d'écart posée exprès est vue, et ce qui ne se prouve pas rend INCONNU.

Ce qu'un cas remplace (la mesure, la génération) se pose sur le module jugé, et se remet en place.
"""

from __future__ import annotations

import contextlib
import http.server
import io
import json
import pathlib
import socket
import tempfile
import threading
import time

import concordance
from concordance import (ce_qu_elle_apporte, cible, comparer, exigences, generes_du_depot, sous_le_plancher,
                         version_hors_provenance)
from generateurs import _source
from generateurs._commun import SIGNATURE
from generateurs._source import SourceIllisible
from generateurs.contrat import CONTRAT


def _autotest_comparer(dossier: pathlib.Path) -> None:
    depot, genere = dossier / "depot", dossier / "genere"
    entete = f"// {SIGNATURE}\n// Source : philippe-tressard/coprofirst v1.2.3 (commit {'a' * 40}), x.\n"
    for racine in (depot, genere):
        (racine / "CoproFirst").mkdir(parents=True)
        (racine / "CoproFirst" / "T.swift").write_text(entete + "let a = 1\n", encoding="utf-8")
    declares, ecrits = generes_du_depot(depot), ["CoproFirst/T.swift"]
    if declares != ecrits or comparer(depot, genere, ecrits, declares):
        raise SystemExit("❌ autotest : le cas zéro doit passer")
    (genere / "CoproFirst" / "T.swift").write_text(entete.replace("v1.2.3", "v1.2.4") + "let a = 1\n", "utf-8")
    if len(comparer(depot, genere, ecrits, declares)) != 1 or comparer(depot, genere, ecrits, declares,
                                                                       a_l_octet=False):
        raise SystemExit("❌ autotest : une autre version sans changement est un écart à l'octet seulement")
    for texte, attendu in ((entete, 0), (entete.replace(", x.", ", release v1.2.3."), 1)):
        (genere / "CoproFirst" / "T.swift").write_text(texte, encoding="utf-8")
        if len(version_hors_provenance(genere, ecrits, "v1.2.3")) != attendu:
            raise SystemExit("❌ autotest : la version redite hors de la provenance, et elle seule, est un écart")
    (genere / "CoproFirst" / "T.swift").write_text(entete + "let a = 2\n", encoding="utf-8")
    ecarts = comparer(depot, genere, ecrits, declares)
    if len(ecarts) != 1 or "CoproFirst/T.swift" not in ecarts[0] or "+let a = 2" not in ecarts[0]:
        raise SystemExit(f"❌ autotest : un écart posé exprès doit être vu ({ecarts})")
    (depot / "CoproFirst" / "Vieux.swift").write_text(entete, encoding="utf-8")
    orphelins = comparer(depot, depot, ecrits, generes_du_depot(depot))
    if len(orphelins) != 1 or "plus aucun générateur" not in orphelins[0]:
        raise SystemExit(f"❌ autotest : un fichier généré orphelin doit être vu ({orphelins})")


def autotest() -> None:
    """Hors réseau : un cas zéro passe, un écart posé exprès est vu, chaque forme d'écart."""
    with tempfile.TemporaryDirectory() as dossier:
        _autotest_comparer(pathlib.Path(dossier))
    ancien = {"paths": {"/a": {}, "/b": {}}, "components": {"schemas": {
        "T": {"required": ["id"], "properties": {"id": {}, "vieux": {}}}, "E": {"enum": ["x", "y"]}, "R": {}}}}
    nouveau = {"paths": {"/a": {}}, "components": {"schemas": {
        "T": {"required": ["id", "neuf"], "properties": {"id": {}, "neuf": {}}}, "E": {"enum": ["x"]}}}}
    attendu = ["route retirée : `/b`", "schéma retiré : `R`", "`E` : valeur(s) retirée(s) de l'énumération — y",
               "`T` : champ(s) devenu(s) requis — `neuf`", "`T` : propriété(s) retirée(s) — `vieux`"]
    ouvrir = lambda e: {"anyOf": [e, {"type": "string"}]}  # noqa: E731 — la forme de #444
    ouverts = json.loads(json.dumps(nouveau))
    ouverts["components"]["schemas"]["E"] = ouvrir(nouveau["components"]["schemas"]["E"])
    if exigences(ancien, ouverts) != attendu:
        raise SystemExit(f"❌ autotest : une valeur retirée d'une énumération ouverte doit se voir ({exigences(ancien, ouverts)})")
    if exigences(ancien, nouveau) != attendu or exigences(ancien, ancien):
        raise SystemExit(f"❌ autotest : exigences d'une montée ({exigences(ancien, nouveau)})")
    _autotest_mesure()
    _autotest_rien_a_monter()
    _autotest_delai()
    _autotest_reessais()
    print("✅ autotest : cas zéro, version seule, écart posé exprès, orphelin, exigences d'une montée, "
          "plancher mesuré, rien à monter, appel figé coupé, 502/503/504 réessayée")


def _autotest_delai() -> None:
    """Un serveur qui accepte et ne répond jamais (#293) : l'appel est coupé, nommé, et la
    concordance qui en dépend rend INCONNU — jamais un vert, jamais une attente sans fin."""
    with socket.socket() as muet:
        muet.bind(("127.0.0.1", 0))
        muet.listen()
        url = f"http://127.0.0.1:{muet.getsockname()[1]}/figee"
        debut = time.monotonic()
        try:
            _source._lire(url, delai=1)
        except SourceIllisible as erreur:
            if url not in str(erreur) or "délai de 1 s dépassé" not in str(erreur):
                raise SystemExit(f"❌ autotest : l'appel figé coupé doit se nommer ({erreur})") from erreur
        else:
            raise SystemExit("❌ autotest : un appel figé doit lever SourceIllisible")
        if time.monotonic() - debut > 5:
            raise SystemExit("❌ autotest : l'appel figé n'est pas coupé à son délai")
        # La première lecture de --plancher (la mesure des installations) figée : INCONNU.
        vraie = concordance.mesurer
        concordance.mesurer = lambda: _source._lire(url, delai=0.5)  # noqa: E731
        try:
            code, texte = concordance.executer("plancher", False)
        finally:
            concordance.mesurer = vraie
    if code != 2 or "INCONNU" not in texte or "délai de 0.5 s dépassé" not in texte:
        raise SystemExit(f"❌ autotest : un appel coupé doit rendre la concordance INCONNU ({code}, {texte!r})")


def _autotest_reessais() -> None:
    """Une bascule de serveur (#778) : 503 puis 200 se lit ; 503 sans fin rend INCONNU après
    plusieurs essais, chacun au journal ; 404 rend INCONNU au premier. Serveur local, sans réseau."""
    codes: list[int] = []
    recus: list[str] = []

    class Serveur(http.server.BaseHTTPRequestHandler):
        def do_GET(self):  # noqa: N802 — le nom qu'attend http.server
            recus.append(self.path)
            self.send_response(codes.pop(0) if len(codes) > 1 else codes[0])
            self.send_header("Content-Length", "2")
            self.end_headers()
            self.wfile.write(b"ok")

        def log_message(self, *arguments):
            pass

    def lire(*reponses: int) -> tuple[bytes | None, str, str, int]:
        codes[:] = reponses
        recus.clear()
        journal = io.StringIO()
        with contextlib.redirect_stderr(journal):
            try:
                corps, motif = _source._lire(url), ""
            except SourceIllisible as erreur:
                corps, motif = None, str(erreur)
        return corps, motif, journal.getvalue(), len(recus)

    vraies = (_source.PAUSE_REESSAI, _source.DUREE_REESSAIS)
    with http.server.ThreadingHTTPServer(("127.0.0.1", 0), Serveur) as serveur:
        threading.Thread(target=serveur.serve_forever, daemon=True).start()
        url = f"http://127.0.0.1:{serveur.server_address[1]}/api/config"
        _source.PAUSE_REESSAI, _source.DUREE_REESSAIS = 0.05, 0.3
        try:
            for passagere in (502, 503, 504):
                _source.oublier_reessais()
                corps, motif, journal, essais = lire(passagere, 200)
                if corps != b"ok" or essais != 2 or journal.count("↻") != 1 or str(passagere) not in journal:
                    raise SystemExit(f"❌ autotest : {passagere} puis 200 doit se lire ({corps}, {motif}, {journal!r})")
            _source.oublier_reessais()
            corps, motif, journal, essais = lire(503)
            if corps is not None or essais < 3 or journal.count("↻") != essais or "503" not in motif:
                raise SystemExit(f"❌ autotest : 503 sans fin doit rendre INCONNU, chaque essai dit "
                                 f"({essais} essais, {motif!r}, {journal!r})")
            # Le budget est celui du PASSAGE : épuisé, une autre lecture n'attend plus.
            if lire(503)[3] != 1:
                raise SystemExit("❌ autotest : le budget de réessais est commun à tout le passage")
            vraie = concordance.mesurer
            concordance.mesurer = lambda: _source._lire(url)  # noqa: E731
            try:
                with contextlib.redirect_stderr(io.StringIO()):
                    code, texte = concordance.executer("plancher", False)
            finally:
                concordance.mesurer = vraie
            if code != 2 or "INCONNU" not in texte:
                raise SystemExit(f"❌ autotest : 503 sans fin doit rendre la concordance INCONNU ({code})")
            _source.oublier_reessais()
            corps, motif, journal, essais = lire(404, 200)
            if corps is not None or essais != 1 or journal or "404" not in motif:
                raise SystemExit(f"❌ autotest : 404 rend INCONNU au premier essai ({essais}, {motif!r}, {journal!r})")
        finally:
            _source.PAUSE_REESSAI, _source.DUREE_REESSAIS = vraies
            _source.oublier_reessais()
            serveur.shutdown()


def _autotest_rien_a_monter() -> None:
    """Une version au-dessus qui n'apporte rien (#946) : la fonction pure, puis `montee()` de bout en bout sur
    des générations posées — même contrat et rien qui bouge : 4 ; un seul écart : 3 ; rien de prouvé : 2."""
    cas = [(("2.0.0", "2.0.0", [], [], []), 4), (("2.0.0", "2.1.0", [], [], []), 3)]
    cas += [(("2.0.0", "2.0.0", *[["x"] if i == j else [] for j in range(3)]), 3) for i in range(3)]
    for arguments, attendu in cas:
        if ce_qu_elle_apporte(*arguments) != attendu:
            raise SystemExit(f"❌ autotest : {arguments} doit rendre {attendu}")

    def muette() -> dict[str, str]:
        raise SourceIllisible("installation muette")

    def jouer(haut: dict[str, str] | None, contrat: str | None = "2.0.0", mesure=lambda: {"a.test": "2.0.0"}) -> int:
        def generer_pose(etiquette: str, sortie: pathlib.Path, simuler: bool = False) -> list[str]:
            au_dessus = etiquette == "v9.9.9"
            if au_dessus and haut is None:
                raise SystemExit("table absente")
            fichiers = haut if au_dessus else {"T.swift": "let a = 1\n", "U.swift": "let u = 1\n"}
            version = contrat if au_dessus else "2.0.0"
            for nom, texte in {**fichiers, CONTRAT: json.dumps({"info": {"version": version}})}.items():
                (sortie / nom).parent.mkdir(parents=True, exist_ok=True)
                (sortie / nom).write_text(texte, encoding="utf-8")
            return list(fichiers)
        remplacants = {"derniere_version": lambda: "v9.9.9", "generer_dans": generer_pose, "mesurer": mesure,
                       "juger_fixtures": lambda contrat: []}
        vrais = {nom: getattr(concordance, nom) for nom in remplacants}
        vars(concordance).update(remplacants)
        try:
            return concordance.executer("montee", False)[0]
        finally:
            vars(concordance).update(vrais)

    pareil = {"T.swift": "let a = 1\n", "U.swift": "let u = 1\n"}
    bouts = [("rien ne bouge", (pareil,), 4), ("le contrat bouge", (pareil, "2.1.0"), 3),
             ("un fichier change", ({**pareil, "T.swift": "let a = 2\n"},), 3),
             ("un fichier ne s'écrit plus", ({"T.swift": "let a = 1\n"},), 3),
             ("un générateur échoue", (None,), 2), ("aucun fichier écrit", ({},), 2),
             ("contrat illisible", (pareil, None), 2), ("installation muette", (pareil, "2.0.0", muette), 2)]
    for nom, arguments, attendu in bouts:
        if (code := jouer(*arguments)) != attendu:
            raise SystemExit(f"❌ autotest : montée, {nom} : {code}, attendu {attendu}")


def _autotest_mesure() -> None:
    """Le plancher MESURÉ (#83) : une installation sous le plancher est vue, par ses nombres."""
    if sous_le_plancher({"a.test": "1.14.0", "b.test": "1.18.0"}, "1.14.0"):
        raise SystemExit("❌ autotest : au plancher et au-dessus, aucun écart")
    fautif = sous_le_plancher({"a.test": "1.12.0", "b.test": "1.18.0"}, "1.14.0")
    if len(fautif) != 1 or "`a.test`" not in fautif[0]:
        raise SystemExit(f"❌ autotest : une installation sous le plancher doit être vue ({fautif})")
    if len(sous_le_plancher({"a.test": "1.9.0"}, "1.15.0")) != 1:
        raise SystemExit("❌ autotest : 1.9.0 < 1.15.0 — une version se compare par ses nombres")
    contrats = [("v4", "1.18.0"), ("v3", "1.15.0"), ("v2", "1.14.0"), ("v1", "1.14.0")]
    if cible(contrats, "1.14.0") != "v2" or cible(contrats, "1.16.0") != "v3" or cible(contrats, "1.0.0"):
        raise SystemExit("❌ autotest : la cible d'une montée est la release la plus récente au contrat ≤ mesuré")
