// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import OSLog

/// Une réponse reçue mais illisible se retrouve dans le journal de l'appareil (#726) :
/// le CHEMIN du champ en cause (`[0].nom_affiche`), jamais sa valeur ni la réponse.
enum DiagnosticDecodage {
    private static let journal = Logger(subsystem: "fr.coprofirst.app", category: "decodage")

    /// Le chemin du champ qui ne s'est pas décodé (`[0].nom_affiche`), `nil` pour toute
    /// autre erreur. Les index de listes s'écrivent entre crochets ; aucune valeur n'y entre.
    static func chemin(_ erreur: any Error) -> String? {
        guard let erreur = erreur as? DecodingError else { return nil }
        let contexte: DecodingError.Context
        var cle: (any CodingKey)?
        switch erreur {
        case .keyNotFound(let manquante, let c): (contexte, cle) = (c, manquante)
        case .typeMismatch(_, let c), .valueNotFound(_, let c), .dataCorrupted(let c): contexte = c
        @unknown default: return nil
        }
        let etapes = contexte.codingPath + (cle.map { [$0] } ?? [])
        return etapes.reduce("") { chemin, etape in
            if let index = etape.intValue { return chemin + "[\(index)]" }
            return chemin + (chemin.isEmpty ? "" : ".") + etape.stringValue
        }
    }

    static func noter(_ erreur: any Error) {
        guard let chemin = chemin(erreur) else { return }
        let message: String = "Réponse illisible au champ \(chemin)"  // langue : journal, jamais affiché
        journal.error("\(message, privacy: .public)")
    }
}
