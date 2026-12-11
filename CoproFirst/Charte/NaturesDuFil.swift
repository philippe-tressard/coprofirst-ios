// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.135.0 (commit b5acee75545bc897cfed675ffe2ed1a434282c14), front/src/lib/flux.ts#NATURES_DU_FIL (tables-clients.json).

/// Ce que le fil montre de chaque type d'élément : libellé, teinte, pictogramme (Lucide).
enum NaturesDuFil {
    static var parType: [String: NatureDuFil] {
        [
            "ticket_resolu": NatureDuFil(libelle: Langue.texte("Affaire résolue"), couleur: \.filRouge, fond: \.filRougeFond, icone: "circle-check"),
            "ticket_ouvert": NatureDuFil(libelle: Langue.texte("Affaire"), couleur: \.filRouge, fond: \.filRougeFond, icone: "wrench"),
            "ticket_mis_a_jour": NatureDuFil(libelle: Langue.texte("Affaire mise à jour"), couleur: \.filRouge, fond: \.filRougeFond, icone: "refresh-cw"),
            "annonce": NatureDuFil(libelle: Langue.texte("Petite annonce"), couleur: \.orange, fond: \.orangeFond, icone: "heart-handshake"),
            "point_conseil": NatureDuFil(libelle: Langue.texte("Point CS / Syndic"), couleur: \.filAmbre, fond: \.filAmbreFond, icone: "users"),
            "diagnostic": NatureDuFil(libelle: Langue.texte("Diagnostic"), couleur: \.filOlive, fond: \.filOliveFond, icone: "activity"),
            "annuaire": NatureDuFil(libelle: Langue.texte("Annuaire"), couleur: \.filVert, fond: \.filVertFond, icone: "users"),
            "prestataire": NatureDuFil(libelle: Langue.texte("Prestataire"), couleur: \.filSarcelle, fond: \.filSarcelleFond, icone: "hard-hat"),
            "idee": NatureDuFil(libelle: Langue.texte("Boîte à idées"), couleur: \.filCyan, fond: \.filCyanFond, icone: "lightbulb"),
            "publication": NatureDuFil(libelle: Langue.texte("Actualité"), couleur: \.primary, fond: \.primaryLight, icone: "newspaper"),
            "document": NatureDuFil(libelle: Langue.texte("Document"), couleur: \.filIndigo, fond: \.filIndigoFond, icone: "file-text"),
            "sondage_clos": NatureDuFil(libelle: Langue.texte("Sondage clos"), couleur: \.filViolet, fond: \.filVioletFond, icone: "bar-chart-3"),
            "sondage_ouvert": NatureDuFil(libelle: Langue.texte("Sondage"), couleur: \.filViolet, fond: \.filVioletFond, icone: "bar-chart-3"),
            "faq": NatureDuFil(libelle: Langue.texte("Question fréquente"), couleur: \.filFuchsia, fond: \.filFuchsiaFond, icone: "help-circle"),
            "question_reglement": NatureDuFil(libelle: Langue.texte("Question au règlement"), couleur: \.filRose, fond: \.filRoseFond, icone: "book-open"),
        ]
    }
}
