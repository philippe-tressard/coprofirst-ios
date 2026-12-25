# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""La peinture du PLAN DES LOTS (#747) : la couleur de chaque zone (`teintesPlan`) et le pictogramme
de chaque signe (`signesPlan`), publiés pour les apps (coprofirst#4048).
→ `CoproFirst/Commun/Plan/Genere/TablesPlan.swift`.
"""

from __future__ import annotations

import pathlib
import re

from generateurs._commun import propriete

SOURCES: list[str] = []
SORTIE = pathlib.Path("CoproFirst/Commun/Plan/Genere/TablesPlan.swift")
JETON = re.compile(r"^var\(--((?:color|fil)-[a-z0-9-]+)\)$")


def jeton(valeur: str) -> str:
    """`var(--fil-cyan)` → `\\.filCyan` ; toute autre écriture arrête la génération."""
    if m := JETON.match(valeur):
        return "\\." + propriete(m.group(1))
    raise SystemExit(f"❌ plan : « {valeur} » n'est pas un jeton de la charte")


def teinte(nom: str, lue: dict) -> str:
    champs = [f"fond: {jeton(lue['fond'])}", f"trait: {jeton(lue['trait'])}"]
    if inconnus := set(lue) - {"fond", "trait", "voile"}:
        raise SystemExit(f"❌ teintesPlan.{nom} : champ(s) inconnu(s) {sorted(inconnus)}")
    if voile := lue.get("voile"):
        champs.append(f"voile: VoileDuPlan(teinte: {jeton(voile['teinte'])}, part: {float(voile['part']):g})")
    return f'            "{nom}": TeinteDuPlan({", ".join(champs)}),\n'


def generer(ctx) -> str:
    teintes, signes = ctx.table("teintesPlan"), ctx.table("signesPlan")
    if "commune" not in teintes:
        raise SystemExit("❌ teintesPlan : pas de teinte « commune », le repli d'une teinte inconnue")
    corps = ctx.entete(ctx.provenance_tables("teintesPlan", "signesPlan"))
    corps += "\n/// La couleur de chaque zone du plan et le pictogramme de chaque signe, comme le site.\n"
    corps += "enum TablesPlan {\n    static var teintes: [String: TeinteDuPlan] {\n        [\n"
    corps += "".join(teinte(n, t) for n, t in teintes.items())
    corps += "        ]\n    }\n\n    static var signes: [String: PictogrammeDuPlan] {\n        [\n"
    corps += "".join(
        f'            "{n}": PictogrammeDuPlan(icone: "{s["icone"]}", fond: {jeton(s["fond"])}),\n'
        for n, s in signes.items())
    corps += "        ]\n    }\n}\n"
    ctx.ecrire(SORTIE, corps)
    return f"plan : {len(teintes)} teintes, {len(signes)} signes"
