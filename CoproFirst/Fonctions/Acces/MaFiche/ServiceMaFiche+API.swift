// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

extension ServiceAPI: ServiceMaFiche {
    func maFiche(_ installation: Installation) async throws -> FicheDePersonne {
        let sortie = try await appeler { try await client(installation.adresse).getMaFiche() }
        switch sortie {
        case .ok(let ok): return FicheDePersonne(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func pdfDeMaFiche(_ installation: Installation) async throws -> URL {
        let client = client(installation.adresse)
        return try await Self.fichierServi(nom: "ma-fiche.pdf", defaut: "ma-fiche.pdf") {
            let sortie = try await client.getMaFichePdf()
            if case .undocumented(let statut, _) = sortie { throw ErreurService.depuisLecture(statut) }
        }
    }
}
