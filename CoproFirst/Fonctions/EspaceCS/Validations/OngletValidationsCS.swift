// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Espace CS › Comptes & accès : la file de travail commune, puis les départs, que le site suit seul (#840).
/// « À traiter » du Paramétrage n'a que la file, comme le site.
struct OngletValidationsCS: OngletDePage {
    let contexte: ContexteOnglet

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            OngletComptesCS(contexte: contexte)
            if contexte.installation.sert(.secondsLocataires),
                let service = contexte.service as? any ServiceLocatairesDUnLot {
                SecondsLocataires(contexte: contexte, service: service)
            }
            if contexte.installation.sert(.plancher) {
                VStack(alignment: .leading, spacing: 0) {
                    TitreFile(texte: TextesDeparts.titre)
                    RenvoiAuSite(
                        texte: TextesDeparts.surLeSite, route: TablesEspaceCS.routes["validations"],
                        identifiant: "cs.departs.sur-le-site", adresse: contexte.installation.adresse)
                }
            }
        }
    }
}

enum TextesDeparts {
    static var titre: String { Langue.texte("Départs") }
    static var surLeSite: String {
        Langue.texte("Les comptes des personnes parties, et leur fermeture, se suivent sur le site.")
    }
}
