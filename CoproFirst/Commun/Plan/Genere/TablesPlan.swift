// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.5.0 (commit a5eb984788c2c9813f3bdf3cf998c069c5eaea19), front/src/lib/plan/teintes.ts#TEINTES_PLAN (de v4.40.0, au-dessus du plancher), front/src/lib/plan/signes.ts#SIGNES_PLAN (de v4.40.0, au-dessus du plancher) (tables-clients.json).

/// La couleur de chaque zone du plan et le pictogramme de chaque signe, comme le site.
enum TablesPlan {
    static var teintes: [String: TeinteDuPlan] {
        [
            "logement": TeinteDuPlan(fond: \.primaryLight, trait: \.primary),
            "appartement": TeinteDuPlan(fond: \.primaryLight, trait: \.primary),
            "commerce": TeinteDuPlan(fond: \.filAmbreFond, trait: \.filAmbre),
            "cave": TeinteDuPlan(fond: \.filVioletFond, trait: \.filViolet),
            "parking": TeinteDuPlan(fond: \.filCyanFond, trait: \.filCyan),
            "box": TeinteDuPlan(fond: \.surface, trait: \.text, voile: VoileDuPlan(teinte: \.filCyan, part: 0.35)),
            "divers": TeinteDuPlan(fond: \.filRoseFond, trait: \.filRose),
            "balcon": TeinteDuPlan(fond: \.filOliveFond, trait: \.filOlive),
            "terrasse": TeinteDuPlan(fond: \.filVertFond, trait: \.filVert),
            "escalier": TeinteDuPlan(fond: \.neutreBordure, trait: \.textMuted),
            "ascenseur": TeinteDuPlan(fond: \.border, trait: \.textMuted),
            "cage": TeinteDuPlan(fond: \.neutreBordure, trait: \.textMuted),
            "local_technique": TeinteDuPlan(fond: \.jauneFond, trait: \.jauneTexte),
            "mon_lot": TeinteDuPlan(fond: \.accentPlein, trait: \.text),
            "autre_lot": TeinteDuPlan(fond: \.surface, trait: \.border),
            "commune": TeinteDuPlan(fond: \.neutreFond, trait: \.textMuted),
            "lot": TeinteDuPlan(fond: \.surface, trait: \.warningTexte),
        ]
    }

    static var signes: [String: PictogrammeDuPlan] {
        [
            "extincteur": PictogrammeDuPlan(icone: "fire-extinguisher", fond: \.dangerPlein),
            "bac_sable": PictogrammeDuPlan(icone: "box", fond: \.dangerPlein),
            "plan_incendie": PictogrammeDuPlan(icone: "file-text", fond: \.dangerPlein),
            "bacs_tri": PictogrammeDuPlan(icone: "recycle", fond: \.successPlein),
            "sortie_parking": PictogrammeDuPlan(icone: "arrow-up", fond: \.successPlein),
        ]
    }
}
