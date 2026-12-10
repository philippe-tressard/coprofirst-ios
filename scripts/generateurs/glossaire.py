# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le GLOSSAIRE de la copropriété (#540) : le vocabulaire unique, en français et en
anglais, que le serveur tient (`api/app/contrat/glossaire.json`, coprofirst#3296) et que
chaque release joint (`glossaire.json`, depuis v3.135.0) — le même que sert `GET /glossaire`.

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


def termes(publie: dict) -> dict[str, dict[str, str]]:
    """`{code: {fr, en}}` de la pièce publiée ; une forme inattendue arrête la génération."""
    if publie.get("format") != FORMAT or not isinstance(publie.get("termes"), dict) or not publie["termes"]:
        raise SystemExit("❌ glossaire.json : format ou termes inattendus — l'app doit l'apprendre")
    lus = {}
    for code, terme in sorted(publie["termes"].items()):
        if not isinstance(terme, dict) or not all(isinstance(terme.get(c), str) and terme[c] for c in ("fr", "en")):
            raise SystemExit(f"❌ glossaire.json : le terme « {code} » n'a pas son français et son anglais")
        lus[code] = {"fr": terme["fr"], "en": terme["en"]}
    return lus


def generer(ctx) -> str:
    publie = json.loads(ctx.version.piece_jointe("glossaire.json"))
    lus = termes(publie)
    contenu = {
        "source": f"{ctx.provenance}, glossaire.json de la release (GÉNÉRÉ par scripts/generer.py)",
        "version": publie.get("version"),
        "termes": lus,
    }
    ctx.ecrire(GLOSSAIRE, json.dumps(contenu, ensure_ascii=False, indent=2) + "\n")
    return f"{len(lus)} termes du glossaire {publie.get('version')}"


def autotest() -> None:
    bon = {"format": 1, "version": "1.0.0", "termes": {"lot": {"fr": "lot", "en": "unit", "quoi": "x"}}}
    assert termes(bon) == {"lot": {"fr": "lot", "en": "unit"}}
    for mauvais in ({"format": 2, "termes": bon["termes"]}, {"format": 1, "termes": {}},
                    {"format": 1, "termes": {"lot": {"fr": "lot"}}}):
        try:
            termes(mauvais)
        except SystemExit:
            continue
        raise AssertionError(f"glossaire : forme acceptée à tort — {mauvais}")
