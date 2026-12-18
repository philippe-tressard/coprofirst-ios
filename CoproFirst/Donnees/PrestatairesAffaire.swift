// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Un prestataire d'une affaire, tel que le serveur le sert (`TicketRead.prestataires`,
/// `PrestataireDeLAffaire`, #181) : l'affaire en porte plusieurs, dans l'ordre de saisie.
struct PrestataireAffaire: Identifiable, Hashable, Sendable {
    let id: Int?
    let nom: String

    /// Les prestataires servis d'une affaire.
    static func liste(_ ticket: Components.Schemas.TicketRead) -> [PrestataireAffaire] {
        (ticket.prestataires ?? []).map { PrestataireAffaire(id: $0.id, nom: $0.nom) }
    }
}

enum TextesPrestatairesAffaire {
    static var section: String { Langue.texte("Prestataires") }
    static var ajouter: String { Langue.texte("Ajouter un prestataire") }
    static var aucun: String { Langue.texte("Aucun prestataire pour l'instant.") }
    static var tousChoisis: String { Langue.texte("Tous les prestataires de la résidence sont déjà sur le dossier.") }
    static var catalogueIllisible: String {
        Langue.texte("La liste des prestataires de la résidence n'a pas pu être lue.")
    }
    static var pied: String { Langue.texte("Le premier est celui que montre le Kanban.") }
    static func retirer(_ nom: String) -> String { Langue.texte("Retirer \(nom)") }
    static var monter: String { Langue.texte("Monter") }
    static var descendre: String { Langue.texte("Descendre") }
    /// « Intervenants : A, B · ↺ Mensuel » — ce que VoiceOver lit de la fiche.
    static func intervenant(_ phrase: String, nombre: Int) -> String {
        nombre > 1 ? Langue.texte("Intervenants : \(phrase)") : Langue.texte("Intervenant : \(phrase)")
    }

    /// « Ascenseurs du Parc +1 » : le premier, et combien d'autres — la carte du Kanban
    /// (arbitrage Q6 de coprofirst#2704). `nil` sans prestataire.
    static func carte(_ noms: [String]) -> String? {
        guard let premier = noms.first else { return nil }
        return noms.count > 1 ? "\(premier) +\(noms.count - 1)" : premier
    }
}
