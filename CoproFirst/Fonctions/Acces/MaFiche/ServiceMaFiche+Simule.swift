// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// « Ma fiche » simulée : Camille, le compte du parcours simulé. Le PDF est le document fictif de l'API simulée.
extension ServiceSimule: ServiceMaFiche {
    func maFiche(_ installation: Installation) async throws -> FicheDePersonne {
        try await Task.sleep(for: .milliseconds(300))
        return try FixturesMaFiche.fiche()
    }

    func pdfDeMaFiche(_ installation: Installation) async throws -> URL {
        try await document(0, nom: "ma-fiche.pdf", dans: installation)
    }
}
#endif
