// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// La proposition de reclassement d'un dossier Bug (coprofirst#3733, lot 2c, #717) : l'éditeur
/// juge que le dossier ne parle pas du site mais de la copropriété, et propose une catégorie.
/// Telle que la SERT `GET /tickets/{id}/reclassement` (contrat 3.17.0, au-dessus du plancher :
/// porte `VersionContrat.reclassement`) — à l'auteur d'un dossier Bug ouvert seulement.
///
/// 🔴 L'app ne décide pas qui la voit ni ce que le dossier deviendra : la route ne la sert
/// qu'à qui peut décider, et la pastille de qui lira est celle que le serveur compose.
struct PropositionReclassement: Hashable, Sendable {
    /// Le code de la catégorie proposée (`panne`).
    let categorie: String
    /// Son libellé, dans la langue du compte (« Panne »).
    let libelle: String
    /// Qui lira le dossier reclassé, avec tout son fil.
    let lecture: Lecture

    /// La catégorie d'un dossier Bug, la seule à qui la route sert une proposition.
    static let categorieBug = "bug"
}

extension PropositionReclassement {
    /// La proposition SERVIE, lue par le type généré.
    init(_ servie: Components.Schemas.PropositionReclassement) {
        self.init(categorie: servie.categorie, libelle: servie.libelle, lecture: Lecture(servie.lecture))
    }
}
