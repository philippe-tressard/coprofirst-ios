# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le GLOSSAIRE de la copropriété (#540) : le vocabulaire unique, en français et en
anglais, que le serveur tient (`api/app/contrat/glossaire.json`, coprofirst#3296) et que
chaque release joint (`glossaire.json`, depuis v3.135.0) — le même que sert `GET /glossaire`.
Il se lit à la version que déclare `_plancher.PIECES_AU_DESSUS` (1.1.0, #552) : `court`, la
seule forme courte admise, et `retirees`, les traductions que le catalogue refuse, s'y gardent.

L'app ne retraduit jamais un terme de copropriété : `scripts/catalogue.py verifier` refuse
une traduction du catalogue qui emploie un terme du glossaire sans sa traduction servie.

→ `Langue/Glossaire.json` (données, sans en-tête : `REUSE.toml` le déclare).
"""

from __future__ import annotations

import json
import pathlib

SOURCES: list[str] = []  # la pièce jointe glossaire.json de la release

GLOSSAIRE = pathlib.Path("Langue/Glossaire.json")
#: La version MAJEURE du format que ce générateur sait lire.
FORMAT = 1


def termes(publie: dict) -> dict[str, dict]:
    """`{code: {fr, en, court?, retirees?}}` de la pièce publiée ; une forme inattendue arrête la
    génération. `court` et `retirees` sont facultatifs, jamais `null` (format 1, coprofirst#3344)."""
    if publie.get("format") != FORMAT or not isinstance(publie.get("termes"), dict) or not publie["termes"]:
        raise SystemExit("❌ glossaire.json : format ou termes inattendus — l'app doit l'apprendre")
    lus = {}
    for code, terme in sorted(publie["termes"].items()):
        if not isinstance(terme, dict) or not all(isinstance(terme.get(c), str) and terme[c] for c in ("fr", "en")):
            raise SystemExit(f"❌ glossaire.json : le terme « {code} » n'a pas son français et son anglais")
        lu = {"fr": terme["fr"], "en": terme["en"]}
        if "court" in terme:
            if not isinstance(terme["court"], str) or not terme["court"]:
                raise SystemExit(f"❌ glossaire.json : la forme courte de « {code} » n'est pas un texte")
            lu["court"] = terme["court"]
        if "retirees" in terme:
            retirees = terme["retirees"]
            if not isinstance(retirees, list) or not all(isinstance(r, str) and r for r in retirees) or not retirees:
                raise SystemExit(f"❌ glossaire.json : les traductions retirées de « {code} » ne sont pas "
                                 "une liste de textes")
            lu["retirees"] = retirees
        lus[code] = lu
    return lus


def generer(ctx) -> str:
    piece, provenance = ctx.piece("glossaire.json")
    publie = json.loads(piece)
    lus = termes(publie)
    contenu = {
        "source": f"{provenance}, glossaire.json de la release (GÉNÉRÉ par scripts/generer.py)",
        "version": publie.get("version"),
        "termes": lus,
    }
    ctx.ecrire(GLOSSAIRE, json.dumps(contenu, ensure_ascii=False, indent=2) + "\n")
    return f"{len(lus)} termes du glossaire {publie.get('version')}"


def autotest() -> None:
    bon = {"format": 1, "version": "1.0.0", "termes": {"lot": {"fr": "lot", "en": "unit", "quoi": "x"}}}
    assert termes(bon) == {"lot": {"fr": "lot", "en": "unit"}}
    v2 = {"format": 1, "termes": {"ag": {"fr": "AG", "en": "general meeting", "court": "Meeting",
                                         "retirees": ["GM"], "note": "n"}}}
    assert termes(v2) == {"ag": {"fr": "AG", "en": "general meeting", "court": "Meeting", "retirees": ["GM"]}}
    for mauvais in ({"format": 1, "termes": {"ag": {"fr": "AG", "en": "x", "court": None}}},
                    {"format": 1, "termes": {"ag": {"fr": "AG", "en": "x", "retirees": "GM"}}},{"format": 2, "termes": bon["termes"]}, {"format": 1, "termes": {}},
                    {"format": 1, "termes": {"lot": {"fr": "lot"}}}):
        try:
            termes(mauvais)
        except SystemExit:
            continue
        raise AssertionError(f"glossaire : forme acceptée à tort — {mauvais}")
    _autotest_piece()


def _autotest_piece() -> None:
    """La pièce déclarée au-dessus du plancher : lue à sa version tant qu'elle dépasse celle qu'on
    génère, à la version générée sinon ; refusée dès que le plancher l'atteint."""
    import types

    from generateurs import _commun, _plancher

    # Une déclaration FICTIVE, juste au-dessus du plancher : l'autotest ne dépend pas de ce que
    # `PIECES_AU_DESSUS` déclare aujourd'hui (vide quand le plancher atteint la pièce, #569).
    plancher, declarees = _plancher.VERSION, dict(_plancher.PIECES_AU_DESSUS)
    majeure, mineure, _ = _commun._cle(plancher)
    au_dessus = f"v{majeure}.{mineure + 1}.0"
    _plancher.PIECES_AU_DESSUS["glossaire.json"] = (au_dessus, "autotest")
    lue = types.SimpleNamespace(etiquette=f"v{majeure}.{mineure + 2}.0", piece_jointe=lambda nom: b"generee")
    ctx = _commun.Contexte(racine=pathlib.Path("."), sortie=pathlib.Path("."), version=lue, commit="0" * 40)
    try:
        assert ctx.piece("glossaire.json")[0] == b"generee", "une version au-dessus se lit elle-même"
        assert ctx.piece("openapi.json")[0] == b"generee", "une pièce non déclarée : la version générée"
        _plancher.VERSION = au_dessus
        try:
            ctx.piece("glossaire.json")
        except SystemExit:
            pass
        else:
            raise AssertionError("glossaire : une déclaration au plancher doit arrêter la génération")
    finally:
        _plancher.VERSION = plancher
        _plancher.PIECES_AU_DESSUS.clear()
        _plancher.PIECES_AU_DESSUS.update(declarees)
