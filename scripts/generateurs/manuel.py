# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le chemin du manuel utilisateur dans chaque langue : `cheminsDuManuel` de
`constantes-clients.json` 1.7.0 (coprofirst#3355, servi depuis v3.149.0), qui remplace la
table écrite dans l'app (#554, #569). Le chemin se joint à l'adresse de l'installation.

Une langue par `case` d'un `switch` sans `default` : une langue que le serveur ajoute sans
que l'app l'ait, ou une langue de l'app que le serveur ne sert pas, ne compile pas.

→ `CoproFirst/Fonctions/FAQ/Genere/CheminsDuManuel.swift`.
"""

from __future__ import annotations

import pathlib
import re

from generateurs._commun import chaine, ecrire_table

SOURCES: list[str] = []  # cheminsDuManuel de constantes-clients.json (coprofirst#3355)
SORTIE = pathlib.Path("CoproFirst/Fonctions/FAQ/Genere/CheminsDuManuel.swift")
CHEMIN = re.compile(r"^/[a-z0-9.-]+\.html$")


def generer(ctx) -> str:
    publies = ctx.constante("cheminsDuManuel")
    if (not isinstance(publies, dict) or not publies
            or not all(isinstance(c, str) and re.fullmatch(r"[a-z]{2}", c) for c in publies)
            or not all(isinstance(v, str) and CHEMIN.match(v) for v in publies.values())):
        raise SystemExit(f"❌ cheminsDuManuel : forme inattendue ({publies!r}) — l'app doit l'apprendre")
    # `/manuel-utilisateur.html` : la barre de tête tombe, l'adresse de l'installation la porte.
    cas = "".join(f"        case .{langue}: {chaine(chemin.lstrip('/'))}\n" for langue, chemin in publies.items())
    corps = ("    /// Le chemin du manuel de `langue`, relatif à l'adresse de l'installation.\n"
             f"    static func chemin(_ langue: Langue) -> String {{\n        switch langue {{\n{cas}        }}\n    }}\n")
    ecrire_table(ctx, SORTIE, ctx.provenance_constantes("cheminsDuManuel"), "CheminsDuManuel",
                 "Le manuel utilisateur, un document par langue, aux mêmes ancres (coprofirst#3339).", corps)
    return f"{len(publies)} manuels ({', '.join(publies)})"
