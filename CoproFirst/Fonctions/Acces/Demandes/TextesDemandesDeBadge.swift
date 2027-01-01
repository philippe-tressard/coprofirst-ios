// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots d'une demande de badge, ceux du site (`FormulaireDemandeAcces.svelte`, `MesDemandesAcces.svelte`,
/// `demandes-acces.ts`).
enum TextesDemandesDeBadge {
    // Le formulaire
    static var perte: String { Langue.texte("Perte") }
    static var vol: String { Langue.texte("Vol") }
    static var supplementaire: String { Langue.texte("Supplémentaire") }
    static var nonPrecise: String { Langue.texte("non précisé") }
    static var commentaire: String { Langue.texte("Commentaire") }
    static var commentaireIndication: String { Langue.texte("Une précision, vos heures de présence…") }
    static var commentaireLecture: String { Langue.texte("Lu par vous et par le conseil syndical.") }

    // Ce que la demande coûtera
    static func bailleurFacture(_ montant: String) -> String {
        Langue.texte("Votre bailleur sera facturé \(montant).")
    }
    static var bailleurFactureSansPrix: String { Langue.texte("Votre bailleur sera facturé.") }
    static var bailleurPrevenu: String {
        Langue.texte("Le syndic lui enverra la facture, et il est prévenu de votre demande, sans votre commentaire.")
    }
    static func vousFacture(_ montant: String) -> String { Langue.texte("Le syndic vous facturera \(montant).") }

    // Mes demandes
    static var mesDemandes: String { Langue.texte("Mes demandes") }
    static var illisibles: String { Langue.texte("Impossible d’afficher vos demandes") }
    static func demandeLe(_ date: String) -> String { Langue.texte("Demandé le \(date)") }
    static func motif(_ motif: String) -> String { Langue.texte("motif : \(motif)") }
    static func motifDuRefus(_ motif: String) -> String { Langue.texte("Motif du refus : \(motif)") }
    static var saisieParLeConseil: String {
        Langue.texte("Enregistrée en votre nom par le conseil syndical.")
    }
    static var listeARelire: String {
        Langue.texte(
            """
            Le conseil syndical vous demande de relire vos badges et télécommandes : signalez ceux que vous avez \
            perdus, déclarez ceux qui manquent.
            """)
    }
    static var listeAJour: String { Langue.texte("Ma liste est à jour") }
    static var conseilInforme: String { Langue.texte("Merci, le conseil syndical en est informé") }
}
