// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// La mesure d'audience de l'iPhone : le lot commun (`EnvoiAudience`), par la session de la
/// résidence ouverte.
extension ServiceAPI: ServiceAudience {
    func envoyer(_ pages: [String], appareil: AppareilAudience, a installation: Installation) async throws {
        try await appeler {
            try await EnvoiAudience.poster(pages, appareil: appareil, par: client(installation.adresse))
        }
    }
}
