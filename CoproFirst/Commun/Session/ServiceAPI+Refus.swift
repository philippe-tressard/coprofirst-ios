// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// Lire un refus du serveur (`RefusDuServeur`) dans la réponse du client généré :
/// `Self.refus(statut, reponse)` (`LitLesRefus`, partagé avec l'Apple TV).
extension ServiceAPI: LitLesRefus {
    /// Un 422 que le contrat documente en erreur de validation (`HTTPValidationError`,
    /// une LISTE) mais que le serveur sert avec SA phrase (`{"detail": "…"}`) — « un
    /// interlocuteur sans téléphone », #55 : le client généré ne le décode pas, la phrase
    /// se lit dans son erreur. Rien pour toute autre erreur.
    static func refusSousValidation(_ erreur: any Error) async -> ErreurService? {
        guard let erreur = erreur as? ClientError, erreur.response?.status.code == 422,
            let flux = erreur.responseBody, let corps = try? await Data(collecting: flux, upTo: RefusDuServeur.plafond),
            let refus = RefusDuServeur.lu(corps)
        else { return nil }
        return .refus(refus)
    }

    /// Le refus d'une ENTRÉE (mot de passe, passkey) : la phrase du serveur, même sur un 401,
    /// qui dit ici des identifiants refusés et non une session expirée ; sans phrase, le cas
    /// que dit le statut (`ErreurService.depuis(statut:)`).
    static func refusALEntree(_ statut: Int, _ reponse: UndocumentedPayload) async -> ErreurService {
        await corpsRefuse(reponse).flatMap(RefusDuServeur.lu).map(ErreurService.refus) ?? .depuis(statut: statut)
    }
}
